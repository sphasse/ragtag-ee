#!/usr/bin/env python3
"""The combat lab: series of unattended fights (the Combat Arena's SIM), run in several headless
EmptyEpsilon games at once, and a summary of what they showed.

    python3 tools/combat_lab.py --ee <EmptyEpsilon dir>                          # mirror matches, dials 0.8-1.5
    python3 tools/combat_lab.py --ee <dir> --kind mirror --dials 1.0 --repeats 10 # the natural noise only
    python3 tools/combat_lab.py --ee <dir> --kind singles --pilot veteran          # a PILOT-flown Light Freighter
    python3 tools/combat_lab.py --ee <dir> --dials 1.0 --enemy-ai fighter --repeats 10  # fighter AI vs a base-AI twin
    python3 tools/combat_lab.py --summary lab_runs/<file>.json                     # read an earlier run again

Kinds (SIM.KINDS in ee/ragtag/experiments/arena/sim.lua):
  mirror   each ship type against its twin (even on paper: the spread of the results is the noise)
  singles  a Light Freighter stand-in (--loadout, --pilot) against each ship type alone
  spread   the stand-in against groups chosen across R 0.5 to 2.6
Every matchup is fought --repeats times at each dial in --dials (the difficulty dial, TRIM.dialSettings, on
the enemies only). --enemy-ai sets the enemies' combat AI (as built by default; "hull" is the campaign's
AI by hull, TUNE.HULL_AI; or one engine AI for all): in mirror matches the stand-in keeps its own, so
"--enemy-ai fighter" asks whether a hull fights better as a fighter. The matchups are shared out over --jobs games (each its own HOME and port; the repo is
installed with --labs first). Fights run in real time, up to --max-secs each: plan on about two minutes a
fight, divided by --jobs.

The rows (one per fight, the fight log's fields: BOUT in ee/ragtag/world/combat/bout.lua) are saved as JSON
in lab_runs/ (or --out), and summarised per matchup and dial: fights, wins, hull lost and fight length (mean
and spread), the model's R and how much of each side's predicted damage landed.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
from game_tests import find_ee  # noqa: E402

ARENA_SCENARIO = ROOT / "scenarios" / "arena" / "scenario_65_arena.lua"
SCENARIO_PREFIX = "scenario_96_combatlab_"   # 96: not a number check.py hands out; removed after the run
RUNS = ROOT / "lab_runs"


def lua_value(v) -> str:
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, (list, tuple)):
        return "{" + ", ".join(lua_value(x) for x in v) + "}"
    if isinstance(v, dict):
        return "{" + ", ".join(f"{k} = {lua_value(x)}" for k, x in v.items()) + "}"
    raise TypeError(v)


def scenario_text(cfg: dict, shard: int) -> str:
    return "\n".join([
        f"-- Name: Combat lab {shard}",
        "-- Description: tools/combat_lab.py: an unattended SIM series. Removed after the run.",
        "-- Type: Development",
        "",
        f"LAB_CONFIG = {lua_value(cfg)}",
        f'require("{ARENA_SCENARIO.name}")',
        'require("ragtag/experiments/arena/lab.lua")',
        "local _init, _update = init, update",
        "function init() _init(); LAB.run(LAB_CONFIG) end",
        "function update(delta) _update(delta); LAB.tick() end",
        "",
    ])


def run_game(name: str, res: Path, binary: Path, port: int, timeout: float, log_dir: Path) -> dict:
    home = Path(tempfile.mkdtemp(prefix=f"combatlab_{name}_"))
    (home / ".emptyepsilon").mkdir()
    log_path = log_dir / f"{name}.log"
    env = dict(os.environ, HOME=str(home), SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
    started, ended, seen = time.time(), "timeout", 0
    with open(log_path, "wb") as log:
        proc = subprocess.Popen([str(binary), f"headless={SCENARIO_PREFIX}{name}.lua", f"server_port={port}"],
                                cwd=res, env=env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            while time.time() - started < timeout:
                time.sleep(2)
                text = log_path.read_text(encoding="utf-8", errors="replace")
                n = text.count("[LAB] ROW ")
                if n != seen:
                    seen = n
                    print(f"  {name}: {n} fight(s) done ({time.time() - started:.0f}s)", flush=True)
                if "[LAB] DONE" in text:
                    ended = "done"
                    break
                if proc.poll() is not None:
                    ended = f"EmptyEpsilon exited ({proc.returncode})"
                    break
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(5)
                except subprocess.TimeoutExpired:
                    proc.kill()
    shutil.rmtree(home, ignore_errors=True)
    rows, errors, note = [], [], None
    lines = log_path.read_text(encoding="utf-8", errors="replace").splitlines()
    for i, line in enumerate(lines):
        m = re.search(r"\[LAB\] ROW (.*)$", line)
        if m:
            try:
                rows.append(json.loads(m.group(1)))
            except json.JSONDecodeError:
                errors.append("unreadable row: " + m.group(1)[:200])
        elif "[LAB] NOTHING" in line:
            note = line.split("[LAB] NOTHING", 1)[1].strip()
        elif "LUA-Error" in line:
            errors.append(" / ".join(s.strip() for s in lines[i:i + 3]))
    return {"name": name, "rows": rows, "errors": errors, "ended": ended, "note": note, "log": log_path,
            "seconds": time.time() - started}


# ── The summary ──────────────────────────────────────────────────────────────
def _mean_sd(xs: list[float]) -> str:
    xs = [x for x in xs if x is not None]
    if not xs:
        return "-"
    if len(xs) == 1:
        return f"{xs[0]:.0f}"
    return f"{statistics.mean(xs):.0f}±{statistics.stdev(xs):.0f}"


def _mean(xs: list) -> float | None:
    xs = [x for x in xs if isinstance(x, (int, float))]
    return statistics.mean(xs) if xs else None


def matchup(r: dict) -> str:
    stand_in = r.get("sim_stand_in") or "Light Freighter"
    ai = r.get("enemy_ai")
    return f"{stand_in} vs {r.get('enemy_types', '?')}" + (f" ({ai} AI)" if ai and ai != "built" else "")


def summary(rows: list[dict]) -> str:
    groups: dict[tuple, list[dict]] = defaultdict(list)
    for r in rows:
        groups[(matchup(r), r.get("sim_dial"))].append(r)
    out = [f"{'matchup':44} {'dial':>5} {'n':>3} {'won':>5} {'hull lost %':>12} {'secs':>9} "
           f"{'R':>6} {'landed me/them':>15}"]
    for (m, dial), rs in sorted(groups.items(), key=lambda kv: (kv[0][0], kv[0][1] or 0)):
        n = len(rs)
        won = sum(1 for r in rs if r.get("outcome") == "won")
        to = sum(1 for r in rs if r.get("outcome") == "timeout")
        R = _mean([r.get("predicted_r") for r in rs])
        lm, le = _mean([r.get("land_ratio_me") for r in rs]), _mean([r.get("land_ratio_enemy") for r in rs])
        landed = f"{lm:.2f}/{le:.2f}" if lm is not None and le is not None else "-"
        out.append(f"{m[:44]:44} {('%.2f' % dial) if dial else '-':>5} {n:>3} "
                   f"{won:>2}/{n:<2}{'*' if to else ' '} {_mean_sd([r.get('hull_lost_pct') for r in rs]):>12} "
                   f"{_mean_sd([r.get('secs') for r in rs]):>9} {('%.2f' % R) if R else '-':>6} {landed:>15}")
    out.append("(won: the stand-in's wins; * some fights timed out. hull lost: the stand-in's, mean±spread.)")
    # The dial's effect, all matchups together: how far each measure moved from dial 1.
    by_dial: dict = defaultdict(list)
    for r in rows:
        if r.get("sim_dial") is not None:
            by_dial[r["sim_dial"]].append(r)
    if len(by_dial) > 1:
        out.append("\nBy dial, every matchup together:")
        for d in sorted(by_dial):
            rs = by_dial[d]
            won = sum(1 for r in rs if r.get("outcome") == "won")
            out.append(f"  dial {d:.2f}: {len(rs):>3} fights, stand-in won {won / len(rs) * 100:>3.0f}%, "
                       f"hull lost {_mean_sd([r.get('hull_lost_pct') for r in rs])}%, "
                       f"{_mean_sd([r.get('secs') for r in rs])}s")
    # Mirror matches: the noise floor (a type against its twin should win half).
    mirror = [r for r in rows if r.get("sim_kind") == "mirror" and r.get("sim_dial") in (None, 1, 1.0)
              and r.get("enemy_ai") in (None, "built")]
    if mirror:
        won = sum(1 for r in mirror if r.get("outcome") == "won")
        p = won / len(mirror)
        se = math.sqrt(0.25 / len(mirror))
        out.append(f"\nMirror matches at dial 1: {len(mirror)} fights, the stand-in won {p * 100:.0f}% "
                   f"(even would be 50% ± {se * 200:.0f} points at 95%); hull lost "
                   f"{_mean_sd([r.get('hull_lost_pct') for r in mirror])}%, {_mean_sd([r.get('secs') for r in mirror])}s.")
    return "\n".join(out)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ee", default=os.environ.get("EE_DIR"), help="EmptyEpsilon folder (or set EE_DIR)")
    ap.add_argument("--kind", default="mirror", choices=["mirror", "singles", "spread"])
    ap.add_argument("--dials", default="0.8,1.0,1.25,1.5", help="comma-separated dials (empty: as built, no dial)")
    ap.add_argument("--repeats", type=int, default=3, help="fights per matchup and dial")
    ap.add_argument("--pilot", choices=["rookie", "veteran", "ace"], help="PILOT flies the stand-in (default: the engine's AI)")
    ap.add_argument("--loadout", default="decent", help="the Light Freighter stand-in's loadout (SIM.LOADOUTS)")
    ap.add_argument("--enemy-ai", choices=["hull", "default", "fighter", "missilevolley", "evasion"],
                    help="the enemies' combat AI (default: as built)")
    ap.add_argument("--max-secs", type=int, default=240, help="a fight not over by then is a timeout")
    ap.add_argument("--jobs", type=int, default=6, help="games at once")
    ap.add_argument("--port", type=int, default=21000,
                    help="first game server port (below 32768, Linux's ephemeral range: see game_tests.py's Ports)")
    ap.add_argument("--out", help="where to save the rows (default lab_runs/<kind>_<time>.json)")
    ap.add_argument("--logs", help="keep the games' logs in this folder")
    ap.add_argument("--no-install", action="store_true", help="skip tools/install.py --labs")
    ap.add_argument("--summary", help="only summarise a saved run (a JSON file this tool wrote)")
    args = ap.parse_args()

    if args.summary:
        data = json.loads(Path(args.summary).read_text(encoding="utf-8"))
        print(summary(data["rows"]))
        return 0
    if not args.ee:
        ap.error("give --ee <EmptyEpsilon folder> or set EE_DIR")

    dials = [float(x) for x in args.dials.split(",") if x.strip()]
    res, binary = find_ee(Path(args.ee))
    scripts = res / "scripts"
    if not args.no_install:
        r = subprocess.run([sys.executable, str(ROOT / "tools" / "install.py"), "--ee", str(res), "--labs"],
                           capture_output=True, text=True)
        if r.returncode != 0:
            print(r.stdout + r.stderr)
            return 1

    jobs = max(1, args.jobs)
    log_dir = Path(args.logs).expanduser() if args.logs else Path(tempfile.mkdtemp(prefix="combatlab_logs_"))
    log_dir.mkdir(parents=True, exist_ok=True)
    names = [f"{i + 1}of{jobs}" for i in range(jobs)]
    generated = [scripts / f"{SCENARIO_PREFIX}{n}.lua" for n in names]
    per_game = 16 * len(dials or [1]) * args.repeats   # an upper bound on one game's fights (16 ship types)
    timeout = per_game * (args.max_secs + 5) / jobs + 600
    try:
        for i, path in enumerate(generated):
            cfg = {"kind": args.kind, "repeats": args.repeats, "dials": dials, "pilot": args.pilot,
                   "loadout": args.loadout, "shard": [i + 1, jobs], "max_secs": args.max_secs,
                   "enemy_ai": args.enemy_ai}
            path.write_text(scenario_text(cfg, i + 1), encoding="utf-8")
        print(f"Combat lab: {args.kind}, dials {dials or 'none'}, enemy AI {args.enemy_ai or 'as built'}, "
              f"{args.repeats} each, {jobs} games "
              f"(EmptyEpsilon: {binary})", flush=True)
        with ThreadPoolExecutor(max_workers=jobs) as pool:
            futures = [pool.submit(run_game, n, res, binary, args.port + i, timeout, log_dir)
                       for i, n in enumerate(names)]
            results = [f.result() for f in futures]
    finally:
        for path in generated:
            path.unlink(missing_ok=True)

    rows = [row for r in results for row in r["rows"]]
    ok = True
    for r in results:
        bad = r["errors"] or (r["ended"] != "done")
        ok = ok and not bad
        if bad or r["note"]:
            print(f"{r['name']}: {r['ended']}, {len(r['rows'])} rows" + (f" ({r['note']})" if r["note"] else ""))
            for e in r["errors"][:5]:
                print("  " + e[:300])
            if bad:
                print(f"  log: {r['log']}")

    out = Path(args.out) if args.out else RUNS / f"{args.kind}_{time.strftime('%Y%m%d_%H%M%S')}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"kind": args.kind, "dials": dials, "repeats": args.repeats, "pilot": args.pilot,
                               "enemy_ai": args.enemy_ai,
                               "loadout": args.loadout, "rows": rows}, indent=1), encoding="utf-8")
    print(f"\n{len(rows)} fights saved to {out}\n")
    print(summary(rows))
    if ok and not args.logs:
        shutil.rmtree(log_dir, ignore_errors=True)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
