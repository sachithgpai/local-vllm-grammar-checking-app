#!/usr/bin/env bash
#
# stop.sh — Gracefully stop the Local Grammar Checker.
#
# It will:
#   1. Read the app's PID from .server.pid (written by start.sh).
#   2. Send SIGTERM — the graceful signal: Uvicorn finishes in-flight requests
#      and releases the port cleanly.
#   3. Wait a few seconds; only if it refuses to exit does it force-kill (SIGKILL).
#
# Usage:
#   ./stop.sh                # stop the app (leave Ollama running)
#   ./stop.sh --with-ollama  # also stop the Ollama server
#
# Ollama is left running by default, since other tools on your machine may use it.

# Note: no `set -e` here — many commands below are allowed to "fail" (e.g. signalling
# an already-dead process), and we handle those cases explicitly.
set -uo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PID_FILE="$PROJECT_DIR/.server.pid"

# Gracefully stop a process: SIGTERM, wait, then SIGKILL as a last resort.
#   $1 = pid, $2 = human-readable label
stop_pid() {
  pid="$1"
  label="$2"
  if ! kill -0 "$pid" 2>/dev/null; then
    echo "… $label (PID $pid) is not running"
    return 0
  fi
  echo "… stopping $label (PID $pid) with SIGTERM"
  kill -TERM "$pid" 2>/dev/null || true
  # Give it up to ~10s to shut down on its own.
  for _ in $(seq 1 20); do
    if ! kill -0 "$pid" 2>/dev/null; then
      echo "✓ $label stopped gracefully"
      return 0
    fi
    sleep 0.5
  done
  echo "! $label didn't exit in time — sending SIGKILL (forced)"
  kill -KILL "$pid" 2>/dev/null || true
}

# --- Stop the app ----------------------------------------------------------
if [ -f "$PID_FILE" ]; then
  stop_pid "$(cat "$PID_FILE")" "app"
  rm -f "$PID_FILE"
elif pgrep -f "uvicorn app.main:app" >/dev/null 2>&1; then
  # No PID file (app wasn't started via start.sh) — match by command line instead.
  echo "… no .server.pid found; stopping uvicorn by process match (SIGTERM)"
  pkill -TERM -f "uvicorn app.main:app" 2>/dev/null || true
  # Wait up to ~10s for graceful exit, then force-kill any survivors.
  for _ in $(seq 1 20); do
    pgrep -f "uvicorn app.main:app" >/dev/null 2>&1 || break
    sleep 0.5
  done
  if pgrep -f "uvicorn app.main:app" >/dev/null 2>&1; then
    echo "! didn't exit in time — sending SIGKILL (forced)"
    pkill -KILL -f "uvicorn app.main:app" 2>/dev/null || true
  else
    echo "✓ app stopped gracefully"
  fi
else
  echo "✓ app is not running"
fi

# --- Optionally stop Ollama too --------------------------------------------
if [ "${1:-}" = "--with-ollama" ]; then
  if pgrep -x ollama >/dev/null 2>&1; then
    echo "… stopping Ollama with SIGTERM"
    pkill -TERM -x ollama || true
    echo "✓ Ollama stopped"
  else
    echo "✓ Ollama is not running"
  fi
fi
