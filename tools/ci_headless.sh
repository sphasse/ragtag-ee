#!/usr/bin/env bash
# Build EmptyEpsilon (pinned), install this repo into it, run a scenario
# headless and drive it with tools/smoke_test.py, then run the story-arc
# regression tests (tools/game_tests.py). Used by CI; works locally too.
#
#   tools/ci_headless.sh                         # build EE into .ee-build/ (about 20 min the first time)
#   EE_DIR=~/src/EmptyEpsilon tools/ci_headless.sh   # use an existing build (needs _build/EmptyEpsilon)
#   SCENARIO=scenario_80_ragtag.lua tools/ci_headless.sh
#
# Diagnosing EmptyEpsilon's occasional startup crash (CI): the build has debug symbols (RelWithDebInfo:
# optimised, with function names and lines in backtraces), core dumps are allowed, EE_WRAPPER (CI sets it to
# gdb) runs the smoke game and every game test under a debugger that prints the crash's backtrace, and GAME_LOGS
# keeps every game's log in that folder (the smoke game's as smoke_test.log; CI uploads it). CI also turns any
# core dump into a backtrace on the runner (.github/workflows/ci.yml), the only place its binary exists.
#
# Linux only. Needs: git cmake ninja-build g++ libsdl2-dev python3 (and gdb for EE_WRAPPER).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EE_COMMIT="${EE_COMMIT:-310bebd12f14d82239070445ad190d13680f124b}"  # EE-2026.09.22PR
SP_COMMIT="${SP_COMMIT:-bbe714aac5a855108ccedb43a99d8334b18ce792}"
SCENARIO="${SCENARIO:-scenario_80_ragtag.lua}"
PORT="${PORT:-8080}"
# The game's own port: below 32768 (Linux's ephemeral range), not EmptyEpsilon's default 35666. A headless game that
# can't bind its port segfaults in its first second (see Ports in tools/game_tests.py).
GAME_PORT="${GAME_PORT:-22666}"

if [ -z "${EE_DIR:-}" ]; then
  EE_DIR="$ROOT/.ee-build/EmptyEpsilon"
  SP_DIR="$ROOT/.ee-build/SeriousProton"
  if [ ! -x "$EE_DIR/_build/EmptyEpsilon" ]; then
    mkdir -p "$ROOT/.ee-build"
    [ -d "$EE_DIR" ] || git clone https://github.com/daid/EmptyEpsilon.git "$EE_DIR"
    [ -d "$SP_DIR" ] || git clone https://github.com/daid/SeriousProton.git "$SP_DIR"
    git -C "$EE_DIR" fetch -q origin "$EE_COMMIT" && git -C "$EE_DIR" checkout -q "$EE_COMMIT"
    git -C "$SP_DIR" fetch -q origin "$SP_COMMIT" && git -C "$SP_DIR" checkout -q "$SP_COMMIT"
    cmake -S "$EE_DIR" -B "$EE_DIR/_build" -G Ninja -DSERIOUS_PROTON_DIR="$SP_DIR" \
      -DCMAKE_BUILD_TYPE="${EE_BUILD_TYPE:-RelWithDebInfo}"
    ninja -C "$EE_DIR/_build"
  fi
fi

python3 "$ROOT/tools/install.py" --ee "$EE_DIR"
ulimit -c unlimited 2>/dev/null || true         # a crash leaves a core file (where the kernel's core_pattern says)
export HOME="${CI_HOME:-$(mktemp -d)}"          # isolated scriptstorage.json
mkdir -p "$HOME/.emptyepsilon"

cd "$EE_DIR"
# The smoke game runs under EE_WRAPPER too (CI: gdb, so a crash prints its backtrace into the log; 2026-12-17: the
# smoke game crashed in its first second and, run bare, left only a core file nobody could read off the runner), in
# its own process group (stopping it stops the debugger and the game), and its log is kept in GAME_LOGS.
eval "WRAP=(${EE_WRAPPER:-})"
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy setsid "${WRAP[@]}" ./_build/EmptyEpsilon headless="$SCENARIO" \
  httpserver="$PORT" server_port="$GAME_PORT" > "$HOME/ee.log" 2>&1 &
EE_PID=$!
stop_smoke() { kill -TERM -- "-$EE_PID" 2>/dev/null || true; }
keep_smoke_log() {
  if [ -n "${GAME_LOGS:-}" ]; then mkdir -p "$GAME_LOGS"; cp "$HOME/ee.log" "$GAME_LOGS/smoke_test.log" 2>/dev/null || true; fi
}
trap 'stop_smoke; keep_smoke_log' EXIT

for i in $(seq 1 60); do
  if curl -s -m 2 --data 'return "up"' "http://127.0.0.1:$PORT/exec.lua" | grep -q up; then break; fi
  sleep 1
done
sleep 3

ARGS=(--ee "http://127.0.0.1:$PORT")
status=0
python3 "$ROOT/tools/smoke_test.py" "${ARGS[@]}" || status=$?

if grep -q "LUA-Error" "$HOME/ee.log"; then
  echo "Lua errors in the EmptyEpsilon log:"; grep -A4 "LUA-Error" "$HOME/ee.log" | head -40
  status=1
fi
# A crash under gdb: show its backtrace here (the whole log is kept as smoke_test.log).
if grep -q "Program received signal" "$HOME/ee.log"; then
  echo "The smoke game crashed: gdb's backtrace (whole log: smoke_test.log in the game-logs artifact):"
  grep -A80 "Program received signal" "$HOME/ee.log" | head -120
  status=1
fi
stop_smoke
keep_smoke_log

# Story arcs: one EmptyEpsilon per arc, each with its own empty HOME. ARC_TESTS=0 skips them.
if [ "${ARC_TESTS:-1}" = "1" ]; then
  LOG_ARGS=()
  if [ -n "${GAME_LOGS:-}" ]; then mkdir -p "$GAME_LOGS"; LOG_ARGS=(--logs "$GAME_LOGS"); fi
  python3 "$ROOT/tools/game_tests.py" --ee "$EE_DIR" --no-install "${LOG_ARGS[@]}" || status=1
fi
exit $status
