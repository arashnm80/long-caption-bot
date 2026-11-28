#!/bin/bash
set -euo pipefail

# this script restarts long caption bot
# it closes the processes from before and starts it again

SCRIPT_NAME="long_caption_bot.py"
SCRIPT_DIR=$(dirname "$(realpath "$0")")
cd "$SCRIPT_DIR"

# private-router sits next to this repo; set PRIVATE_ROUTER_DIR to use another copy
PRIVATE_ROUTER_DIR="${PRIVATE_ROUTER_DIR:-$SCRIPT_DIR/../private-router}"

# private-router must be up (owns Telethon)
if ! curl -sf http://127.0.0.1:3010/health >/dev/null; then
    echo "private-router is down — starting it first..."
    "$PRIVATE_ROUTER_DIR/restart.sh"
    sleep 2
fi

# The bot's PID is saved here at start, so a restart stops exactly that process.
PID_FILE="$SCRIPT_DIR/long-caption-bot.pid"
BOT_COMMAND="python3 $SCRIPT_NAME"

# Use the saved PID only if it still runs this bot (Linux reuses PIDs).
# Without one (first run, or the file was lost), match the whole command line
# exactly, so editors, shells or log viewers that mention the name are never hit.
echo "Finding and stopping the old process..."
PIDS=""
if [ -f "$PID_FILE" ]; then
    SAVED_PID=$(cat "$PID_FILE")
    if [ "$(ps -o args= -p "$SAVED_PID" 2>/dev/null)" = "$BOT_COMMAND" ]; then
        PIDS="$SAVED_PID"
    fi
fi
if [ -z "$PIDS" ]; then
    PIDS=$(pgrep -x -f "$BOT_COMMAND" || true)
fi
if [ -n "$PIDS" ]; then
    echo "Stopping process(es): $PIDS"
    # shellcheck disable=SC2086
    kill $PIDS 2>/dev/null || true
    # Give it up to 10 seconds to exit cleanly, then force it.
    for _ in $(seq 10); do
        # shellcheck disable=SC2086
        kill -0 $PIDS 2>/dev/null || break
        sleep 1
    done
    # shellcheck disable=SC2086
    kill -9 $PIDS 2>/dev/null || true
else
    echo "No running process found."
fi
rm -f "$PID_FILE"

# shellcheck disable=SC1091
set -a
if [ -f "$PRIVATE_ROUTER_DIR/.env" ]; then
    # shellcheck disable=SC1091
    . "$PRIVATE_ROUTER_DIR/.env"
fi
set +a

# activate virtual environment
# shellcheck disable=SC1091
source "$SCRIPT_DIR/venv/bin/activate"
"$SCRIPT_DIR/venv/bin/pip" install -q -r "$SCRIPT_DIR/requirements.txt"

nohup python3 "$SCRIPT_NAME" > /dev/null 2>&1 &
echo $! > "$PID_FILE"
echo "long-caption-bot started"
