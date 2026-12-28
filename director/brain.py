"""The AI director: an observer. It reads the scenario mailbox (events and state), asks the model now and then
for a short note for the GM, keeps every event and note of a session, and writes the session's summary for the
campaign log. Nothing goes back to the game (2026-12-27): its side of the mailbox is a heartbeat."""

from __future__ import annotations

import collections
import json
import re
import threading
import time
from pathlib import Path
from typing import Any

from ee_link import EELink, EEError
from llm import LLMClient, LLMError, parse_json_reply

PROTO = 2   # 2 (2026-12-27): the mailbox carries no commands

# Per-session records: events not worth keeping for a session's summary (periodic, or the crew asking for news).
_UNARCHIVED = {"tick", "comms_ask"}
# How many of a session's events (the latest) go into its summary prompt, besides the report and the fights.
SUMMARY_EVENTS = 80
# How many of the observer's notes during play (the latest) go into it.
SUMMARY_NOTES = 40


def fight_line(f: dict) -> str:
    """A fight as the game's session report words it (ENCOUNTER.line, ee/ragtag/world/combat/encounter.lua)."""
    secs = int(f.get("secs") or 0)
    outcome = "ship lost" if f.get("outcome") == "lost" else str(f.get("outcome") or "?")
    odds = f"; the odds {f['odds_text']}" if f.get("odds_text") else ""
    return (f"{str(f.get('toughness') or '?').capitalize()}: {f.get('enemies')} ({f.get('factions')}) in "
            f"{f.get('region')}, {secs // 60}m{secs % 60:02d}s; {f.get('ship')} down to {f.get('min_hull_pct')}% hull; "
            f"{f.get('kills', 0)} destroyed, {outcome}{odds}")


def _fmt_time(seconds: Any) -> str:
    try:
        s = int(seconds)
    except (TypeError, ValueError):
        return "--:--"
    return f"{s // 60:02d}:{s % 60:02d}"


def _compact(obj: Any, limit: int = 300) -> str:
    s = json.dumps(obj, separators=(",", ":"), ensure_ascii=False)
    return s if len(s) <= limit else s[: limit - 3] + "..."


def _write_atomic(path: Path, text: str) -> None:
    """Write a file whole or not at all: a reader never sees it half-written (a session summary is written from a
    background thread while the console or a test may be reading it; CI caught a test reading it empty, 2026-12-20)."""
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    tmp.replace(path)


class Director:
    def __init__(self, cfg: dict, ee: EELink, llm: LLMClient, base_dir: Path):
        self.cfg = cfg
        dcfg = cfg.get("director", {})
        self.ee = ee
        self.llm = llm
        self.base_dir = base_dir
        self.lock = threading.RLock()

        self.paused = False
        self.min_gap_high = float(dcfg.get("min_seconds_between_urgent_calls", 4))
        self.min_gap_normal = float(dcfg.get("min_seconds_between_calls", 20))
        self.react_to_ticks = bool(dcfg.get("react_to_ticks", True))

        prompt_path = base_dir / dcfg.get("system_prompt", "prompts/system.md")
        self.system_template = prompt_path.read_text(encoding="utf-8")
        # The universe description is generated from ee/ragtag/verse (tools/gen_world.py);
        # each campaign's story bible lives at scenarios/<campaign>/bible.md.
        world_path = base_dir / dcfg.get("world_file", "generated/world.md")
        self.world = world_path.read_text(encoding="utf-8") if world_path.exists() else ""
        self.campaigns_dir = (base_dir / dcfg.get("campaigns_dir", "../scenarios")).resolve()
        fallback = dcfg.get("campaign_bible", "")
        fb_path = base_dir / fallback if fallback else None
        self.bible = fb_path.read_text(encoding="utf-8") if fb_path and fb_path.exists() else ""
        self.campaign = ""
        self.memory_path = base_dir / dcfg.get("memory_file", "director_memory.json")
        self.memory = self._load_memory()
        # Per-session records (2026-12-17): every event of a session in sessions/<key>.events.jsonl; its summary in
        # sessions/<key>.summary.json and <key>.md once the GM shows the end-of-session report (or, when a session
        # ended without one, at the next session's start). <key> is the campaign and session number, "sandbox-s012".
        self.sessions_dir = base_dir / dcfg.get("sessions_dir", "sessions")
        self.session_key = ""

        # Mailbox state
        self.run: str | None = None
        self.hb = 0
        self.event_ack = 0
        self.state: dict = {}
        self.session: dict = {}
        self.ee_online = False
        self.last_ee_error = ""
        self.last_scenario_seq = None
        self.gm_view_until = 0.0   # the console is open until then: the game sends its GM panels

        # Thinking state
        self.history: collections.deque = collections.deque(maxlen=40)   # events for context
        self.pending: list[dict] = []                                    # events not yet shown to the model
        self.gm_prompts: list[str] = []
        self.recent_own: collections.deque = collections.deque(maxlen=10)   # the model's last notes
        self.rejections: collections.deque = collections.deque(maxlen=6)    # (a reply that wasn't JSON)
        self.busy = False
        self.last_call = 0.0
        self.last_intent = ""

        self.log: collections.deque = collections.deque(maxlen=400)
        self._log("info", f"Director ready (observing). Model={llm.model}.")

    # ------------------------------------------------------------------ memory

    def _load_memory(self) -> dict:
        base = {"campaign_log": [], "npcs": {}, "notes": []}
        if self.memory_path.exists():
            try:
                data = json.loads(self.memory_path.read_text(encoding="utf-8"))
                base.update(data)
            except ValueError:
                pass
        return base

    def save_memory(self) -> None:
        _write_atomic(self.memory_path, json.dumps(self.memory, indent=2, ensure_ascii=False))

    # --------------------------------------------------------------------- log

    def _log(self, kind: str, text: str) -> None:
        with self.lock:
            self.log.append({"t": time.strftime("%H:%M:%S"), "kind": kind, "text": text})
        print(f"[{kind}] {text}", flush=True)

    # ----------------------------------------------------------------- mailbox

    def poll(self) -> None:
        """One sync cycle with the game. Call every ~1.5 s."""
        try:
            msg = self.ee.read_scenario()
            if not self.ee_online:
                self._log("info", "Connected to EmptyEpsilon.")
            self.ee_online = True
            self.last_ee_error = ""
        except EEError as e:
            if self.ee_online or self.last_ee_error != str(e):
                self._log("error", str(e))
            self.ee_online = False
            self.last_ee_error = str(e)
            return

        if not msg:
            if not hasattr(self, "_warned_empty"):
                self._log("info", "Mailbox: read succeeded but JSON was empty or unparseable.")
                self._warned_empty = True
            return
        if msg.get("proto") != PROTO:
            if not hasattr(self, "_warned_proto"):
                self._log("info", f"Mailbox: proto={msg.get('proto')!r} expected {PROTO} — ignoring. (Version mismatch?)")
                self._warned_proto = True
            return
        self._warned_empty = False
        self._warned_proto = False

        with self.lock:
            if msg.get("run") != self.run:
                self._new_run(msg.get("run"))

            for ev in msg.get("events") or []:
                if not isinstance(ev, dict):
                    continue
                eid = int(ev.get("id", 0))
                if eid <= self.event_ack:
                    continue
                self.event_ack = eid
                self._on_event(ev)

            if isinstance(msg.get("state"), dict):
                self.state = msg["state"]
                ses = self.state.get("session")
                if isinstance(ses, dict) and ses.get("id") and ses.get("id") != self.session.get("id"):
                    # Joined mid-session (or missed session_start): adopt the briefing.
                    self.session = ses
                    self._load_campaign_bible(str(ses.get("campaign") or ""))
                    self._start_session(ses)

            self.hb += 1
            # A heartbeat and nothing else: what has been read, and whether the console is open (then the game
            # sends its GM status panels, state.gm).
            out = {"proto": PROTO, "run": self.run, "hb": self.hb, "event_ack": self.event_ack,
                   "gm": 1 if time.time() < self.gm_view_until else 0}
        try:
            self.ee.write_director(out)
        except EEError as e:
            self._log("error", f"write failed: {e}")

    def _new_run(self, run: str | None) -> None:
        self.run = run
        self.session = {}
        self.event_ack = 0
        self.pending = []
        self.history.clear()
        self.recent_own.clear()
        self._log("info", f"New scenario run detected: {run}")

    def _on_event(self, ev: dict) -> None:
        etype = ev.get("type")
        if etype == "session_start":
            self.session = (ev.get("data") or {}).get("session") or {}
            self._load_campaign_bible(str(self.session.get("campaign") or ""))
            self._start_session(self.session)
        self.history.append(ev)
        self.pending.append(ev)
        self._archive(ev)
        self._log("event", f"[{_fmt_time(ev.get('t'))}] {etype} {_compact(ev.get('data'), 200)}")
        # The end of a session: the GM showed the crews the end-of-session report (or an older "session_end").
        if etype in ("session_report", "session_end"):
            threading.Thread(target=self._summarise_session, args=(ev, self.session_key), daemon=True).start()

    # ------------------------------------------------------- per-session records

    def _session_key(self, ses: dict) -> str:
        camp = str(ses.get("campaign") or self.campaign or "campaign")
        num = ses.get("num")
        ident = f"s{int(num):03d}" if isinstance(num, (int, float)) else str(ses.get("id") or "session")
        return re.sub(r"[^A-Za-z0-9_.-]+", "_", f"{camp}-{ident}")

    def _events_path(self, key: str) -> Path:
        return self.sessions_dir / f"{key}.events.jsonl"

    def _summary_path(self, key: str) -> Path:
        return self.sessions_dir / f"{key}.summary.json"

    def _start_session(self, ses: dict) -> None:
        """A session begins: its records start. The last one, if it ended without a report, is summarised now."""
        key = self._session_key(ses)
        if key == self.session_key:
            return
        self.session_key = key
        prev = self.memory.get("open_session")
        if prev and prev != key and self._events_path(prev).exists() and not self._summary_complete(prev):
            ev = {"type": "session_end", "data": {"outcome": "ended without an end-of-session report"}}
            threading.Thread(target=self._summarise_session, args=(ev, prev), daemon=True).start()
        with self.lock:
            self.memory["open_session"] = key
            self.save_memory()

    def _archive(self, ev: dict) -> None:
        """Keep the event in its session's record (every event but the periodic and noisy ones)."""
        if not self.session_key or ev.get("type") in _UNARCHIVED:
            return
        try:
            self.sessions_dir.mkdir(parents=True, exist_ok=True)
            with open(self._events_path(self.session_key), "a", encoding="utf-8") as f:
                f.write(json.dumps({"t": ev.get("t"), "type": ev.get("type"), "data": ev.get("data")},
                                   ensure_ascii=False) + "\n")
        except OSError as e:
            self._log("error", f"Could not keep the event in {self.session_key}: {e}")

    def _read_events(self, key: str) -> list[dict]:
        path = self._events_path(key)
        if not path.exists():
            return []
        out = []
        for line in path.read_text(encoding="utf-8").splitlines():
            try:
                out.append(json.loads(line))
            except ValueError:
                pass
        return out

    def _load_campaign_bible(self, campaign: str) -> None:
        self.campaign = campaign
        if not campaign or "/" in campaign or "\\" in campaign or campaign.startswith("."):
            return
        path = self.campaigns_dir / campaign / "bible.md"
        if path.exists():
            self.bible = path.read_text(encoding="utf-8")
            self._log("info", f"Loaded campaign bible for '{campaign}'.")
        else:
            self._log("info", f"No bible at {path}; using the default.")

    # ------------------------------------------------------------------- notes

    def add_note(self, text: str, intent: str = "") -> bool:
        """The model's note for the GM: shown on the console and kept in the session's record (so it feeds the
        session's summary). It never reaches the game."""
        text = str(text or "").strip()[:400]
        if not text:
            return False
        with self.lock:
            self.recent_own.append(text[:160])
            t = (self.state or {}).get("time")
        self._archive({"t": t, "type": "director_note", "data": {"text": text}})
        self._log("note", text)
        return True

    # -------------------------------------------------------------- GM inputs

    def gm_prompt(self, text: str) -> None:
        """A question or request from the GM ("summarise the last stretch"): answered in the next note."""
        text = text.strip()
        if not text:
            return
        with self.lock:
            self.gm_prompts.append(text)
        self._log("gm", f"Asked: {text}")

    def summarise_now(self) -> tuple[bool, str]:
        """Write the current session's summary now (the GM's button), marked partial: the end-of-session report,
        or the next session's start, writes it again in full."""
        key = self.session_key
        if not key:
            return False, "no session yet"
        ev = {"type": "session_end", "data": {"outcome": "Summarised by the GM during play."}}
        threading.Thread(target=self._summarise_session, args=(ev, key, False), daemon=True).start()
        return True, f"writing the summary of {key}"

    # ---------------------------------------------------------------- thinking

    def maybe_think(self) -> None:
        with self.lock:
            if self.busy or self.paused or self.run is None or not self.ee_online:
                return
            now = time.time()
            since = now - self.last_call
            has_gm = bool(self.gm_prompts)
            high = [e for e in self.pending if e.get("pri") == "high" and e.get("type") != "session_end"]
            normal = [e for e in self.pending if e.get("pri") == "normal"]
            ticks = [e for e in self.pending if e.get("type") == "tick"]
            go = False
            if has_gm or (high and since >= self.min_gap_high):
                go = True
            elif normal and since >= self.min_gap_normal:
                go = True
            elif ticks and self.react_to_ticks and since >= 60:
                go = True
            if not go:
                return
            trigger = list(self.pending)
            self.pending = []
            gm = list(self.gm_prompts)
            self.gm_prompts = []
            self.busy = True
            self.last_call = now
        threading.Thread(target=self._think, args=(trigger, gm), daemon=True).start()

    def _system_prompt(self) -> str:
        mem = self.memory
        camp_log = "\n".join(f"- {line}" for s in mem.get("campaign_log", [])[-5:] for line in s.get("summary", [])) or "(no earlier sessions recorded)"
        npcs = "\n".join(f"- {k}: {v}" for k, v in list(mem.get("npcs", {}).items())[-20:]) or "(none yet)"
        notes = "\n".join(f"- {n}" for n in mem.get("notes", [])[-10:]) or "(none)"
        return (self.system_template
                .replace("{{WORLD}}", self.world.strip() or "(no world description generated)")
                .replace("{{BIBLE}}", self.bible.strip() or "(no campaign bible provided)")
                .replace("{{CAMPAIGN_LOG}}", camp_log)
                .replace("{{NPCS}}", npcs)
                .replace("{{NOTES}}", notes))

    def _situation(self, trigger: list[dict], gm: list[str]) -> str:
        st = self.state or {}
        ses = self.session or {}
        lines = []
        if ses:
            lines.append(f"## Session: {ses.get('title', '?')} ({ses.get('id', '?')})")
            lines.append(f"Premise: {ses.get('premise', '')}")
            if ses.get("tone"):
                lines.append(f"Tone: {ses['tone']}")
            for c in ses.get("cast") or []:
                lines.append(f"- Cast: {c.get('name')} ({c.get('where', '')}) - {c.get('role', '')}; voice: {c.get('voice', '')}")
            for loc in ses.get("locations") or []:
                lines.append(f"- Place: {loc.get('name')} - {loc.get('note', '')}")
            if ses.get("director_guidance"):
                lines.append(f"Scenario guidance for you: {ses['director_guidance']}")
        lines.append("")
        lines.append(f"## Current state (game time {_fmt_time(st.get('time'))})")
        lines.append(f"Objective: {st.get('objective') or '(none)'}")
        p = st.get("player") or {}
        if p.get("destroyed"):
            lines.append("The crew's ship has been destroyed.")
        elif p:
            lines.append(
                f"Ship {p.get('callsign')}: hull {p.get('hull')}/{p.get('hull_max')}, shields {'up' if p.get('shields_up') else 'down'}, "
                f"credits {p.get('credits')}, sector {p.get('sector')}, docked with {p.get('docked_with') or 'nothing'}, "
                f"missiles homing {p.get('homing')} / hvli {p.get('hvli')}")
            dmg = p.get("damaged_systems") or {}
            if dmg:
                lines.append("Damaged systems (% health): " + ", ".join(f"{k} {v}" for k, v in dmg.items()))
            near = p.get("nearby") or []
            if near:
                lines.append("Nearby (within 30u):")
                for n in near[:12]:
                    tag = " HOSTILE" if n.get("hostile") else ""
                    lines.append(f"  - {n.get('callsign')} ({n.get('faction')} {n.get('type')}, {n.get('dist_u')}u){tag}")
        beats = st.get("beats") or []
        if beats:
            lines.append("Story beats (the GM's):")
            for b in beats:
                mark = "x" if b.get("fired") else " "
                lines.append(f"  [{mark}] {b.get('id')}: {b.get('desc')}")
        if st.get("extra"):
            lines.append(f"Scenario details: {_compact(st['extra'], 400)}")
        camp = st.get("campaign") or {}
        if camp:
            flags = camp.get("flags") or {}
            lines.append(f"Campaign: upgrades {camp.get('upgrades') or []}; story flags {_compact(flags, 300)}")

        lines.append("")
        trigger_ids = {e.get("id") for e in trigger}
        older = [e for e in self.history if e.get("id") not in trigger_ids and e.get("type") != "session_start"][-15:]
        if older:
            lines.append("## Earlier this session (oldest first)")
            for e in older:
                lines.append(f"- [{_fmt_time(e.get('t'))}] {e.get('type')}: {_compact(e.get('data'), 220)}")
        if self.recent_own:
            lines.append("## Your recent notes to the GM")
            lines.extend(f"- {a}" for a in self.recent_own)
        if self.rejections:
            lines.append("## Problems with your earlier output")
            lines.extend(f"- {r}" for r in self.rejections)
        lines.append("")
        lines.append("## What just happened (respond to this)")
        if trigger:
            for e in trigger:
                if e.get("type") == "session_start":
                    lines.append(f"- [{_fmt_time(e.get('t'))}] session_start: the session has just begun.")
                else:
                    lines.append(f"- [{_fmt_time(e.get('t'))}] {e.get('type')}: {_compact(e.get('data'), 300)}")
        else:
            lines.append("- (nothing new)")
        for g in gm:
            lines.append(f"- THE GM ASKS (answer it in your note): {g}")
        lines.append("")
        lines.append('Reply with one JSON object: {"intent": "...", "note": "... or empty", "remember": "optional"}')
        return "\n".join(lines)

    def _think(self, trigger: list[dict], gm: list[str]) -> None:
        try:
            messages = [
                {"role": "system", "content": self._system_prompt()},
                {"role": "user", "content": self._situation(trigger, gm)},
            ]
            raw = self.llm.chat(messages)
            try:
                reply = parse_json_reply(raw)
            except ValueError:
                self._log("error", f"Model reply was not JSON: {raw[:200]}")
                with self.lock:
                    self.rejections.append("Your last reply was not valid JSON. Reply with JSON only.")
                return
            intent = str(reply.get("intent", ""))[:300]
            self.last_intent = intent
            self._log("think", f"({self.llm.last_latency:.1f}s) {intent}")
            with self.lock:
                self.rejections.clear()
            # The model writes a note and nothing else (observation only). An older-style "actions" list is still
            # read for its gm_note text; anything else in it is ignored, logged for the GM, and never fed back to the
            # model (a rejection listed in the next prompt only taught it the name).
            notes = []
            note = reply.get("note")
            if isinstance(note, str) and note.strip():
                notes.append(note.strip())
            acts = reply.get("actions") or []
            for item in acts if isinstance(acts, list) else []:
                if not isinstance(item, dict):
                    continue
                name = str(item.get("action", ""))
                args = item.get("args") if isinstance(item.get("args"), dict) else {}
                if name == "gm_note" and isinstance(args.get("text"), str) and args["text"].strip():
                    notes.append(args["text"].strip())
                elif name not in ("", "noop"):
                    self._log("ignore", f"model asked for '{name}' (it can only write notes): ignored")
            for text in notes[:2]:
                self.add_note(text, intent)
            remember = reply.get("remember")
            if isinstance(remember, str) and remember.strip():
                with self.lock:
                    self.memory["notes"].append(remember.strip()[:240])
                    self.memory["notes"] = self.memory["notes"][-40:]
                    self.save_memory()
        except LLMError as e:
            self._log("error", f"Model call failed: {e}")
            with self.lock:
                # Put high-priority events back so they are not lost.
                self.pending = [e2 for e2 in trigger if e2.get("pri") == "high"] + self.pending
                self.gm_prompts = gm + self.gm_prompts
        finally:
            with self.lock:
                self.busy = False

    def _summary_prompt(self, key: str, title: str, report: str, fights: list[dict], events: list[dict],
                        outcome: str) -> str:
        lines = [f"- [{_fmt_time(e.get('t'))}] {e.get('type')}: {_compact(e.get('data'), 160)}"
                 for e in events
                 if e.get("type") not in ("session_start", "session_report", "director_note")][-SUMMARY_EVENTS:]
        notes = [f"- [{_fmt_time(e.get('t'))}] {(e.get('data') or {}).get('text', '')}"
                 for e in events if e.get("type") == "director_note"][-SUMMARY_NOTES:]
        fight_text = "\n".join(f"- {fight_line(f)}" for f in fights) or "(no fights)"
        return (
            "You are the chronicler of a space-western bridge-simulator campaign. Summarise the session below for the "
            "campaign log, and write the 'Last time...' recap read to the crew at the start of the next session.\n"
            "Use ONLY the facts below: the end-of-session report, the fights, the events and the observer's notes "
            "made during play. Do not invent ships, people, places, cargo or outcomes. Describe each fight's "
            "difficulty with the word the record gives it (easy, solid, hard, brutal) and its odds (favoured, even, "
            "outmatched) when given.\n\n"
            f"Session {key}: {title}. {outcome}\n\n"
            f"## End-of-session report\n{report or '(none: the GM did not show one)'}\n\n"
            f"## Fights\n{fight_text}\n\n"
            f"## Events (oldest first)\n" + ("\n".join(lines) or "(none recorded)") + "\n\n"
            f"## The observer's notes during play (oldest first)\n" + ("\n".join(notes) or "(none)") + "\n\n"
            'Reply with JSON: {"title": "a short episode title", '
            '"summary": ["3-6 short past-tense bullet points: what the crew did and chose, and the hardest fights"], '
            '"recap": "3-5 sentences, past tense, addressed to the crew: Last time, ...", '
            '"npcs": {"Name": "one line: who they are and how they feel about the crew"}}'
        )

    def _summary_complete(self, key: str) -> bool:
        """A summary written once the session was over (not the GM's mid-session Summarise now)."""
        try:
            return json.loads(self._summary_path(key).read_text(encoding="utf-8")).get("complete", True) is not False
        except (OSError, ValueError):
            return False

    def _summarise_session(self, ev: dict, key: str | None = None, complete: bool = True) -> None:
        """Write and save a session's summary: its report and fights (when the GM showed the end-of-session report),
        its record of events and the notes made during play. Kept in sessions/<key>.summary.json and <key>.md, and
        in the campaign log. complete=False: the GM's Summarise now, mid-session (written again at its end)."""
        key = key or self.session_key or "session"
        data = ev.get("data") or {}
        events = self._read_events(key)
        report = str(data.get("text") or "")
        fights = data.get("fights")
        if not isinstance(fights, list):   # (no report: the fights the session's events recorded)
            fights = [e.get("data") for e in events if e.get("type") == "fight" and isinstance(e.get("data"), dict)]
        fights = [f for f in fights if isinstance(f, dict)]
        title = str(self.session.get("title") or "") if key == self.session_key else ""
        outcome = str(data.get("outcome") or ("The GM showed the end-of-session report." if report else ""))
        prompt = self._summary_prompt(key, title, report, fights, events, outcome)
        try:
            raw = self.llm.chat([{"role": "user", "content": prompt}])
            reply = parse_json_reply(raw)
        except (LLMError, ValueError) as e:
            self._log("error", f"Session summary failed: {e}")
            reply = {}
        summary = [str(s)[:240] for s in (reply.get("summary") or []) if s][:8]
        if not summary:   # no model: the facts, as they are
            summary = [fight_line(f) for f in fights[:5]] or [f"Session {key} ended. {outcome}".strip()]
        record = {
            "session": key, "session_title": title, "title": str(reply.get("title") or title or key)[:80],
            "summary": summary, "recap": str(reply.get("recap") or "")[:1200], "outcome": outcome,
            "fights": fights, "report": report, "events": len(events),
            "notes": sum(1 for e in events if e.get("type") == "director_note"),
            "complete": complete, "written": time.strftime("%Y-%m-%d %H:%M"),
        }
        try:
            self.sessions_dir.mkdir(parents=True, exist_ok=True)
            _write_atomic(self._summary_path(key), json.dumps(record, indent=2, ensure_ascii=False))
            partial = "" if complete else " (partial: written during play)"
            md = [f"# {record['title']}", "",
                  f"*{key}{(': ' + title) if title else ''}, written {record['written']}{partial}*", ""]
            if record["recap"]:
                md += ["## Last time...", "", record["recap"], ""]
            md += ["## What happened", ""] + [f"- {s}" for s in summary] + [""]
            if fights:
                md += ["## Fights", ""] + [f"- {fight_line(f)}" for f in fights] + [""]
            if report:
                md += ["## End-of-session report", "", "```", report, "```", ""]
            _write_atomic(self.sessions_dir / f"{key}.md", "\n".join(md))
        except OSError as e:
            self._log("error", f"Could not save the summary of {key}: {e}")
        with self.lock:
            self.memory["campaign_log"] = [s for s in self.memory["campaign_log"] if s.get("session") != key]
            self.memory["campaign_log"].append({"session": key, "title": record["title"], "summary": summary,
                                                "recap": record["recap"], "outcome": outcome})
            npcs = reply.get("npcs") or {}
            if isinstance(npcs, dict):
                for k, v in list(npcs.items())[:12]:
                    self.memory["npcs"][str(k)[:40]] = str(v)[:200]
            if self.memory.get("open_session") == key and key != self.session_key and complete:
                self.memory["open_session"] = None
            self.save_memory()
        self._log("info", f"Session {key} summarised: {self._summary_path(key).name} and {key}.md.")

    # ------------------------------------------------------------------ status

    def console_seen(self) -> None:
        """The console polled: keep asking the game for its GM panels a little longer."""
        self.gm_view_until = time.time() + 10

    def status(self) -> dict:
        with self.lock:
            return {
                "ee_online": self.ee_online, "ee_error": self.last_ee_error, "run": self.run,
                "busy": self.busy, "paused": self.paused, "model": self.llm.model,
                "last_intent": self.last_intent, "session": self.session, "session_key": self.session_key,
                "state": self.state, "log": list(self.log)[-150:],
                "campaign_log": self.memory.get("campaign_log", []), "npcs": self.memory.get("npcs", {}),
                "pending_events": len(self.pending),
            }
