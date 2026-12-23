#!/usr/bin/env python3
"""Run the in-game regression tests against a headless EmptyEpsilon: story arcs
(tests/arcs/*.lua), the job board (tests/jobs/*.lua), the world plugins (tests/world/*.lua)
and core (tests/core/*.lua: ship records, the event bus, the director's mailbox, the GM console).

    python3 tools/game_tests.py --ee <EmptyEpsilon dir>            # everything
    python3 tools/game_tests.py --ee <EmptyEpsilon dir> ledger -v  # one test, every check listed
    python3 tools/game_tests.py --ee <EmptyEpsilon dir> jobs       # one folder (arcs | jobs | world | core)
    python3 tools/game_tests.py --ee <EmptyEpsilon dir> world/salvage   # a name two folders share
    EE_DIR=<EmptyEpsilon dir> python3 tools/game_tests.py

--ee is what tools/install.py takes (the folder with scripts/), or an EmptyEpsilon checkout with
a _build/ in it. Each test file runs in its own EmptyEpsilon process with its own empty HOME, so tests
start from a fresh campaign and never touch a real save. The repo is installed into that
EmptyEpsilon first (same as tools/install.py); the test files are copied in for the run and
removed afterwards.

A game that crashes in its first seconds (an occasional EmptyEpsilon startup crash, seen on CI) is run once
more; its log is kept as <test>.crash.log. With EE_WRAPPER set (CI sets it to gdb in batch mode), every game
runs under that command, and a crash's backtrace (every thread) is printed and kept in the log.

How it works: for each test file a scenario is generated that loads the real sandbox
scenario, then tests/_harness.lua, then the test. The harness drives the game from inside
(GM jumps, teleports, real comms) and prints "[ARCTEST] PASS|FAIL ..." lines, which this script
collects from the log. A LUA-Error anywhere in the log fails the arc. Tests run in real time:
about one minute per file, in parallel.
"""

from __future__ import annotations

import argparse
import os
import re
import shlex
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / "tests"
SUITES = ("arcs", "jobs", "world", "core")   # tests/<suite>/<name>.lua; a test is "<suite>/<name>"
BASE_SCENARIO = ROOT / "scenarios" / "sandbox" / "scenario_80_ragtag.lua"
SCRIPT_DIR_NAME = "ragtag_arctests"          # under EmptyEpsilon's scripts/
SCENARIO_PREFIX = "scenario_97_arctest_"     # 97: not a number check.py hands out


def find_ee(path: Path) -> tuple[Path, Path]:
    """Return (resources dir holding scripts/, binary) for an EmptyEpsilon folder."""
    path = path.expanduser().resolve()
    bundle = "_build/EmptyEpsilon.app/Contents/Resources"
    for res in (path, path / bundle, path / "EmptyEpsilon" / bundle):
        if not (res / "scripts").is_dir():
            continue
        for binary in (res.parent / "MacOS" / "EmptyEpsilon",      # macOS app bundle
                       res / "_build" / "EmptyEpsilon",            # Linux checkout
                       res / "EmptyEpsilon"):                      # installed copy
            if binary.is_file() and os.access(binary, os.X_OK):
                return res, binary
    raise SystemExit(f"No EmptyEpsilon with a scripts/ folder and a binary under {path}.")


def slug(test: str) -> str:
    """File-name form of a test id: "world/salvage" -> "world_salvage"."""
    return test.replace("/", "_")


def scenario_text(arc: str) -> str:
    """The base scenario's header (so its settings and defaults apply), then base + harness + test."""
    header = []
    for line in BASE_SCENARIO.read_text(encoding="utf-8").splitlines():
        if not line.startswith("--"):
            break
        header.append(f"-- Name: Game test {arc}" if line.startswith("-- Name:") else line)
    body = [
        f'require("{BASE_SCENARIO.name}")',
        f'require("{SCRIPT_DIR_NAME}/_harness.lua")',
        f'require("{SCRIPT_DIR_NAME}/{arc}.lua")',
    ]
    return "\n".join(header + [""] + body) + "\n"


STARTUP_CRASH_SECS = 10   # a game that dies this soon, before any test output, crashed starting up
# A crash as gdb reports it (EE_WRAPPER runs the game under gdb: it exits normally, but says so in the log).
# gdb: 'Program received signal SIGSEGV' or 'Thread 1 "EmptyEpsilon" received signal SIGSEGV'.
_SIGNAL_RE = re.compile(r"^.*received signal (SIGSEGV|SIGABRT|SIGBUS|SIGFPE|SIGILL)", re.MULTILINE)
# EE_WRAPPER: a command the game is run under, e.g. CI's
#   gdb -batch -ex "set pagination off" -ex run -ex bt -ex "thread apply all bt" --args
# so a crash leaves every thread's backtrace in the test's log. Unset (the default): the game runs bare.
WRAPPER = shlex.split(os.environ.get("EE_WRAPPER", ""))


def _crash(r: dict) -> str | None:
    """Why the game died, if it crashed: a signal number from the OS, or the one gdb reported."""
    if r["ended"].startswith("EmptyEpsilon exited (-"):
        return r["ended"]
    m = _SIGNAL_RE.search(r["text"])
    if m and r["ended"].startswith("EmptyEpsilon exited"):
        return f"EmptyEpsilon crashed: {m.group(1)}"
    return None


def backtrace(text: str, limit: int = 60) -> str:
    """The lines from gdb's 'received signal' on (its backtraces), or '' when there are none."""
    m = _SIGNAL_RE.search(text)
    if not m:
        return ""
    lines = text[m.start():].splitlines()
    return "\n".join(lines[:limit])


class Ports:
    """Game server ports, one per run, each checked free just before it is handed out.

    A headless EmptyEpsilon that cannot bind its port does not say so: EpsilonServer leaves gameGlobalInfo
    unset and main.cpp's headless path calls gameGlobalInfo->startScenario on it, a segfault in the game's
    first second (CI's backtrace, 2026-12-23: GameGlobalInfo::reset (this=0x0) <- startScenario <-
    returnToMainMenu). So the ports start at 20000, below Linux's ephemeral range (32768-60999), where the
    kernel hands out ports for outgoing connections; a port that is taken (TCP or UDP: the game uses both)
    is skipped; and a retry gets a new port, never the one that just failed."""

    def __init__(self, first: int):
        self._next = first
        self._lock = threading.Lock()

    @staticmethod
    def _free(port: int) -> bool:
        for kind in (socket.SOCK_STREAM, socket.SOCK_DGRAM):
            with socket.socket(socket.AF_INET, kind) as s:
                try:
                    s.bind(("", port))
                except OSError:
                    return False
        return True

    def take(self) -> int:
        with self._lock:
            while True:
                port, self._next = self._next, self._next + 1
                if self._free(port):
                    return port


def run_arc(arc: str, res: Path, binary: Path, ports: Ports, timeout: float, log_dir: Path) -> dict:
    """Run one test file. EmptyEpsilon now and then crashes (a signal) in its first second, before any
    scenario Lua runs (seen on CI, a different test each time; one cause found: its port taken, see Ports):
    such a run is tried once more, on a new port, and the result says so. The crashed run's log is kept
    beside the retry's (<test>.crash.log), with gdb's backtrace in it when EE_WRAPPER runs the game under gdb."""
    r = _run_arc_once(arc, res, binary, ports.take(), timeout, log_dir)
    why = _crash(r)
    if why and r["seconds"] < STARTUP_CRASH_SECS and not r["passed"] and not r["failed_checks"]:
        crash_log = r["log"].with_suffix(".crash.log")
        shutil.move(str(r["log"]), str(crash_log))
        r2 = _run_arc_once(arc, res, binary, ports.take(), timeout, log_dir)
        r2["retried"] = f"retried after a startup crash ({why}; log: {crash_log})"
        r2["crash_log"], r2["crash_trace"] = crash_log, backtrace(r["text"])
        return r2
    if why:
        r["crash_trace"] = backtrace(r["text"])
    return r


def _stop(proc: subprocess.Popen) -> None:
    """Stop the game and anything it runs under (its own process group: gdb and the game in it)."""
    if proc.poll() is not None:
        return
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(proc.pid, sig)
        except ProcessLookupError:
            return
        try:
            proc.wait(5)
            return
        except subprocess.TimeoutExpired:
            continue


def _run_arc_once(arc: str, res: Path, binary: Path, port: int, timeout: float, log_dir: Path) -> dict:
    home = Path(tempfile.mkdtemp(prefix=f"arctest_{slug(arc)}_"))
    (home / ".emptyepsilon").mkdir()
    log_path = log_dir / f"{slug(arc)}.log"
    env = dict(os.environ, HOME=str(home), SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
    started = time.time()
    with open(log_path, "wb") as log:
        proc = subprocess.Popen(
            WRAPPER + [str(binary), f"headless={SCENARIO_PREFIX}{slug(arc)}.lua", f"server_port={port}"],
            cwd=res, env=env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        ended = "timeout"
        try:
            while time.time() - started < timeout:
                time.sleep(1)
                text = log_path.read_text(encoding="utf-8", errors="replace")
                if "[ARCTEST] DONE" in text:
                    ended = "done"
                    break
                if proc.poll() is not None:
                    ended = f"EmptyEpsilon exited ({proc.returncode})"
                    break
        finally:
            _stop(proc)
    shutil.rmtree(home, ignore_errors=True)

    text = log_path.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()
    passed, failed, lua_errors = [], [], []
    for i, line in enumerate(lines):
        m = re.search(r"\[ARCTEST\] (PASS|FAIL) (.*)", line)
        if m:
            (passed if m.group(1) == "PASS" else failed).append(m.group(2))
        elif "LUA-Error" in line:
            lua_errors.append(" / ".join(s.strip() for s in lines[i:i + 3]))
    failed_checks = list(failed)
    if ended != "done":
        failed.append(f"run did not finish: {ended} after {time.time() - started:.0f}s")
    return {"arc": arc, "passed": passed, "failed": failed, "failed_checks": failed_checks, "lua_errors": lua_errors,
            "seconds": time.time() - started, "log": log_path, "ended": ended, "text": text}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("arcs", nargs="*", help="tests to run: names, <folder>/<name>, or a folder (arcs, jobs, world, core); default everything")
    ap.add_argument("--ee", default=os.environ.get("EE_DIR"), help="EmptyEpsilon folder (or set EE_DIR)")
    ap.add_argument("--jobs", type=int, default=4, help="EmptyEpsilon processes to run at once (default 4)")
    ap.add_argument("--timeout", type=float, default=420, help="seconds before one arc's run is abandoned")
    ap.add_argument("--port", type=int, default=20000,
                    help="first game server port (one per run, each checked free; keep below 32768, Linux's ephemeral range)")
    ap.add_argument("--logs", help="keep the EmptyEpsilon logs in this folder")
    ap.add_argument("--no-install", action="store_true", help="skip tools/install.py (the repo is already installed)")
    ap.add_argument("-v", "--verbose", action="store_true", help="list every check, not only failures")
    args = ap.parse_args()
    if not args.ee:
        ap.error("give --ee <EmptyEpsilon folder> or set EE_DIR")

    by_suite = {su: sorted(f"{su}/{p.stem}" for p in (TESTS / su).glob("*.lua") if not p.name.startswith("_"))
                for su in SUITES}
    available = [n for su in SUITES for n in by_suite[su]]
    arcs, unknown = [], []
    for a in (args.arcs or available):
        if a in by_suite:
            arcs += by_suite[a]
        elif a in available:
            arcs.append(a)
        else:                                   # a bare name: fine when only one folder has it
            hits = [n for n in available if n.split("/", 1)[1] == a]
            if len(hits) == 1:
                arcs += hits
            elif hits:
                raise SystemExit(f"'{a}' is in several folders: say which ({', '.join(hits)}).")
            else:
                unknown.append(a)
    if unknown:
        raise SystemExit(f"No test for: {', '.join(unknown)}. Available: {', '.join(available)}")
    arcs = list(dict.fromkeys(arcs))

    res, binary = find_ee(Path(args.ee))
    scripts = res / "scripts"
    if not args.no_install:
        r = subprocess.run([sys.executable, str(ROOT / "tools" / "install.py"), "--ee", str(res)],
                           capture_output=True, text=True)
        if r.returncode != 0:
            print(r.stdout + r.stderr)
            return 1

    log_dir = Path(args.logs).expanduser() if args.logs else Path(tempfile.mkdtemp(prefix="arctest_logs_"))
    log_dir.mkdir(parents=True, exist_ok=True)
    test_dir = scripts / SCRIPT_DIR_NAME
    generated = [scripts / f"{SCENARIO_PREFIX}{slug(a)}.lua" for a in arcs]
    try:
        if test_dir.exists():
            shutil.rmtree(test_dir)
        test_dir.mkdir()
        shutil.copy2(TESTS / "_harness.lua", test_dir / "_harness.lua")
        for su in SUITES:
            (test_dir / su).mkdir()
            for f in (TESTS / su).glob("*.lua"):
                shutil.copy2(f, test_dir / su / f.name)
        for arc, path in zip(arcs, generated):
            path.write_text(scenario_text(arc), encoding="utf-8")
        print(f"Game tests: {', '.join(arcs)}  (EmptyEpsilon: {binary})")
        ports = Ports(args.port)
        with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
            futures = [pool.submit(run_arc, arc, res, binary, ports, args.timeout, log_dir) for arc in arcs]
            results = [f.result() for f in futures]
    finally:
        shutil.rmtree(test_dir, ignore_errors=True)
        for path in generated:
            path.unlink(missing_ok=True)

    ok = True
    for r in results:
        bad = len(r["failed"]) + len(r["lua_errors"])
        ok = ok and bad == 0
        print(f"\n{r['arc']}: {len(r['passed'])} passed, {len(r['failed'])} failed, "
              f"{len(r['lua_errors'])} Lua errors  ({r['seconds']:.0f}s)"
              + (f"  [{r['retried']}]" if r.get("retried") else ""))
        if args.verbose:
            for name in r["passed"]:
                print(f"  PASS  {name}")
        for name in r["failed"]:
            print(f"  FAIL  {name}")
        for err in r["lua_errors"]:
            print(f"  LUA   {err[:300]}")
        if bad:
            print(f"  log: {r['log']}")
        if r.get("crash_trace"):
            print("  CRASH: gdb's backtrace (the whole log: " + str(r.get("crash_log") or r["log"]) + ")")
            for line in r["crash_trace"].splitlines():
                print("    " + line)
    crashed = any(r.get("retried") or r.get("crash_trace") for r in results)
    if ok and not args.logs and not crashed:   # a crash's logs are kept even when the retry passed
        shutil.rmtree(log_dir, ignore_errors=True)
    elif crashed and not args.logs:
        print(f"\nLogs, with the crash: {log_dir}")
    print("\nAll game tests passed." if ok else "\nGame tests FAILED.")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
