"""Per-session records (brain.py): every event of a session kept in sessions/<key>.events.jsonl, and its summary and
"Last time..." recap saved when the GM shows the end-of-session report (a "session_report" event), or at the next
session's start when one ended without it. Run: python -m unittest discover -s director -p "test_*.py"."""

from __future__ import annotations

import json
import sys
import tempfile
import time
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from brain import Director, fight_line  # noqa: E402


class FakeLLM:
    """The summary reply main.py's FakeLLM gives (main.py itself needs Python 3.11's tomllib)."""
    model = "fake-llm"
    last_latency = 0.0

    def chat(self, messages):
        assert "Summarise the session" in messages[-1]["content"]
        return json.dumps({"title": "A Fake Haul", "summary": ["The crew hauled cargo (fake summary)."],
                           "recap": "Last time, the crew hauled cargo (fake recap).",
                           "npcs": {"Mags Oduya": "fixer, amused by the crew"}})

class ReplyLLM:
    """Gives one canned reply, and keeps the prompts it was shown."""
    model = "reply-llm"
    last_latency = 0.0

    def __init__(self, reply):
        self.reply = reply
        self.seen = []

    def chat(self, messages):
        self.seen.append(messages)
        return json.dumps(self.reply)


class NotesOnly(unittest.TestCase):
    """The model writes a note and nothing else (observation only, 2026-12-27): no actions list in its prompt, an
    invented action ("undock") goes nowhere and is not fed back, and the GM's own console actions never show as its."""

    def _director(self, reply):
        tmp = Path(tempfile.mkdtemp())
        cfg = {"director": {"memory_file": str(tmp / "memory.json"), "sessions_dir": str(tmp / "sessions")}}
        llm = ReplyLLM(reply)
        d = Director(cfg, object(), llm, HERE)
        d._new_run("run-1")
        return d, llm

    def test_a_note_becomes_a_gm_note(self):
        d, _ = self._director({"intent": "x", "note": "Magpie docked at Halcyon Rest, 45% hull."})
        d._think([], [])
        self.assertEqual([c["action"] for c in d.outgoing], ["gm_note"])
        self.assertEqual(d.outgoing[0]["args"]["text"], "Magpie docked at Halcyon Rest, 45% hull.")

    def test_an_empty_note_sends_nothing(self):
        d, _ = self._director({"intent": "quiet", "note": ""})
        d._think([], [])
        self.assertEqual(d.outgoing, [])

    def test_invented_actions_are_ignored_and_not_fed_back(self):
        d, llm = self._director({"intent": "x", "actions": [
            {"action": "undock", "args": {}}, {"action": "say", "args": {"speaker": "A", "text": "hi"}},
            {"action": "gm_note", "args": {"text": "Crew left Port Vesper."}}]})
        d._think([], [])
        self.assertEqual([c["action"] for c in d.outgoing], ["gm_note"])
        self.assertEqual(list(d.rejections), [])
        d._think([], [])
        situation = llm.seen[-1][1]["content"]
        self.assertNotIn("undock", situation)
        self.assertNotIn("rejected", situation)

    def test_the_prompt_offers_no_actions(self):
        d, llm = self._director({"intent": "x", "note": ""})
        d.queue_action("say", {"speaker": "Port Vesper", "text": "Welcome."}, "gm")   # the GM's, from the console
        d._think([], [])
        system, situation = llm.seen[-1][0]["content"], llm.seen[-1][1]["content"]
        self.assertNotIn('"actions"', system)
        self.assertIn('"note"', system)
        self.assertNotIn("{{", system)
        self.assertNotIn("Welcome.", situation)          # the GM's line is not shown as the model's
        self.assertNotIn("yours to control", situation)
        self.assertNotIn("you may fire", situation)


FIGHT = {"ship": "Magpie", "region": "the Shroud", "secs": 100, "enemies": "2 x MT52 Hornet",
         "factions": "Shroud Raiders", "count": 2, "kills": 2, "hull_lost_pct": 59, "min_hull_pct": 41,
         "outcome": "won", "odds": 1.3, "odds_text": "even", "toughness": "hard"}


def _start(d: Director, num: int) -> None:
    d._on_event({"type": "session_start", "t": 0, "data": {"session": {
        "id": "sandbox", "campaign": "sandbox", "title": f"Open Play (Session {num})", "num": num}}})


class SessionRecords(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.cfg = {"director": {"memory_file": str(self.tmp / "memory.json"),
                                 "sessions_dir": str(self.tmp / "sessions")}}
        self.d = Director(self.cfg, object(), FakeLLM(), HERE)

    def test_fight_line_reads_like_the_game_report(self):
        self.assertEqual(fight_line(FIGHT), "Hard: 2 x MT52 Hornet (Shroud Raiders) in the Shroud, 1m40s; "
                                            "Magpie down to 41% hull; 2 destroyed, won; the odds even")
        self.assertIn("ship lost", fight_line(dict(FIGHT, outcome="lost", toughness="brutal")))

    def test_a_session_is_kept_and_summarised_at_the_report(self):
        _start(self.d, 12)
        self.assertEqual(self.d.session_key, "sandbox-s012")
        self.d._on_event({"type": "tick", "t": 30, "data": {}})                       # not kept
        self.d._on_event({"type": "fight", "t": 60, "data": FIGHT})
        self.d._on_event({"type": "job_complete", "t": 90, "data": {"job": "delivery"}})
        events = self.d._read_events("sandbox-s012")
        self.assertEqual([e["type"] for e in events], ["session_start", "fight", "job_complete"])
        # The GM shows the crews the report: the summary (synchronously here; _on_event starts it on a thread).
        ev = {"type": "session_report", "t": 120, "data": {"text": "END OF SESSION 12\n\nFIGHTS\n  Hard: ...",
                                                           "fights": [FIGHT], "session_num": 12}}
        self.d._summarise_session(ev, "sandbox-s012")
        rec = json.loads((self.tmp / "sessions" / "sandbox-s012.summary.json").read_text(encoding="utf-8"))
        self.assertEqual(rec["title"], "A Fake Haul")
        self.assertIn("Last time", rec["recap"])
        self.assertEqual(rec["fights"], [FIGHT])
        self.assertIn("END OF SESSION 12", rec["report"])
        md = (self.tmp / "sessions" / "sandbox-s012.md").read_text(encoding="utf-8")
        for part in ("# A Fake Haul", "## Last time...", "## What happened", "## Fights", fight_line(FIGHT),
                     "## End-of-session report"):
            self.assertIn(part, md)
        log = self.d.memory["campaign_log"][-1]
        self.assertEqual(log["session"], "sandbox-s012")
        self.assertIn("Last time", log["recap"])
        self.assertEqual(self.d.memory["npcs"].get("Mags Oduya"), "fixer, amused by the crew")

    def test_the_prompt_holds_the_facts(self):
        _start(self.d, 3)
        self.d._on_event({"type": "fight", "t": 60, "data": FIGHT})
        p = self.d._summary_prompt("sandbox-s003", "Open Play (Session 3)", "END OF SESSION 3", [FIGHT],
                                   self.d._read_events("sandbox-s003"), "")
        self.assertIn("Use ONLY the facts below", p)
        self.assertIn(fight_line(FIGHT), p)
        self.assertIn("END OF SESSION 3", p)
        self.assertIn("(easy, solid, hard, brutal)", p)

    def test_a_session_without_a_report_is_summarised_at_the_next_start(self):
        _start(self.d, 7)
        self.d._on_event({"type": "fight", "t": 60, "data": FIGHT})
        # The game is closed without the report; a later run of the director sees session 8 begin.
        d2 = Director(self.cfg, object(), FakeLLM(), HERE)
        _start(d2, 8)
        path = self.tmp / "sessions" / "sandbox-s007.summary.json"
        for _ in range(50):
            if path.exists():
                break
            time.sleep(0.1)
        self.assertTrue(path.exists(), "session 7 summarised when session 8 began")
        rec = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(rec["fights"], [FIGHT])       # the fights from its own record of events
        self.assertIn("without an end-of-session report", rec["outcome"])
        self.assertEqual(d2.memory["open_session"], "sandbox-s008")


if __name__ == "__main__":
    unittest.main()
