#!/usr/bin/env bash
#
# start.sh — Launch the Local Grammar Checker.
#
# It will:
#   1. Make sure Ollama (the local model server) is running, starting it if not.
#   2. Warn if the configured model hasn't been pulled yet.
#   3. Start the FastAPI app with Uvicorn in the background.
#   4. Record the app's PID in .server.pid (so stop.sh can shut it down cleanly)
#      and write its output to server.log.
#
# Usage:
#   ./start.sh              # serve on http://localhost:8000
#   PORT=9000 ./start.sh    # serve on a different port
#
# Stop it again with:  ./stop.sh

set -euo pipefail

# Resolve the project directory (where this script lives) so it works from anywhere.
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

# --- Settings (override via environment if you like) -----------------------
HOST="${HOST:-127.0.0.1}"
PORT="${PORT:-8000}"
OLLAMA_URL="http://localhost:11434"
PID_FILE="$PROJECT_DIR/.server.pid"
LOG_FILE="$PROJECT_DIR/server.log"
PYTHON="$PROJECT_DIR/.venv/bin/python"
# Use `ollama` from PATH, falling back to the default Homebrew location.
OLLAMA_BIN="$(command -v ollama || echo /opt/homebrew/bin/ollama)"

# --- 0. Make sure the app is installed -------------------------------------
if [ ! -x "$PYTHON" ]; then
  echo "✗ Virtualenv missing. First run:"
  echo "    python3 -m venv .venv && .venv/bin/pip install -r requirements.txt"
  exit 1
fi

# --- 0b. Don't start a second copy -----------------------------------------
if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "✓ App is already running (PID $(cat "$PID_FILE")) at http://$HOST:$PORT"
  exit 0
fi

# --- 1. Ensure Ollama is running -------------------------------------------
if curl -sf --max-time 2 "$OLLAMA_URL/api/version" >/dev/null 2>&1; then
  echo "✓ Ollama already running"
else
  if [ ! -x "$OLLAMA_BIN" ] && ! command -v ollama >/dev/null 2>&1; then
    echo "✗ Ollama isn't running and the 'ollama' command wasn't found."
    echo "  Install it with:  brew install ollama"
    exit 1
  fi
  echo "… starting Ollama"
  nohup "$OLLAMA_BIN" serve >"$PROJECT_DIR/ollama.log" 2>&1 &
  # Wait up to ~15s for it to accept connections.
  for _ in $(seq 1 30); do
    if curl -sf --max-time 2 "$OLLAMA_URL/api/version" >/dev/null 2>&1; then break; fi
    sleep 0.5
  done
  if curl -sf --max-time 2 "$OLLAMA_URL/api/version" >/dev/null 2>&1; then
    echo "✓ Ollama is up"
  else
    echo "✗ Ollama did not start in time — see ollama.log"
    exit 1
  fi
fi

# --- 2. Warn if the configured model isn't pulled --------------------------
MODEL_NAME="$(grep -E '^MODEL_NAME=' .env 2>/dev/null | head -1 | cut -d= -f2)"
MODEL_NAME="${MODEL_NAME:-qwen2.5:7b}"
if ! "$OLLAMA_BIN" list 2>/dev/null | awk '{print $1}' | grep -qx "$MODEL_NAME"; then
  echo "! Model '$MODEL_NAME' isn't pulled yet. Get it with:  ollama pull $MODEL_NAME"
  echo "  (Starting anyway — corrections will fail until the model is available.)"
fi

# --- 3. Start the FastAPI app in the background ----------------------------
echo "… starting app on http://$HOST:$PORT"
nohup "$PYTHON" -m uvicorn app.main:app --host "$HOST" --port "$PORT" \
  --app-dir "$PROJECT_DIR" >"$LOG_FILE" 2>&1 &
APP_PID=$!
echo "$APP_PID" >"$PID_FILE"

# --- 4. Wait for it to become healthy -------------------------------------
# Cold starts can take a while (interpreter + importing uvicorn/fastapi), so we
# poll for up to ~30s.
for _ in $(seq 1 60); do
  if curl -sf --max-time 2 "http://$HOST:$PORT/api/health" >/dev/null 2>&1; then
    echo "✓ App running (PID $APP_PID) — open http://$HOST:$PORT"
    echo "  Logs:  tail -f server.log     Stop:  ./stop.sh"
    exit 0
  fi
  # If the process died on its own, stop waiting and show why.
  if ! kill -0 "$APP_PID" 2>/dev/null; then
    echo "✗ App process exited during startup. Last lines of server.log:"
    tail -n 20 "$LOG_FILE" 2>/dev/null || true
    rm -f "$PID_FILE"
    exit 1
  fi
  sleep 0.5
done

# Timed out, but the process is still alive — stop it so we don't leave an orphan.
echo "✗ App didn't become healthy within ~30s. Stopping it. Last lines of server.log:"
tail -n 20 "$LOG_FILE" 2>/dev/null || true
kill -TERM "$APP_PID" 2>/dev/null || true
rm -f "$PID_FILE"
exit 1
