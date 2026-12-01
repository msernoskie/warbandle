#!/bin/sh
# Opens a local admin copy of the game: the Scenarios and Units tabs, and a "Publish to live"
# button that checks your levels and stat changes and loads them into the site's database.
#
#   ./run_admin.sh           build the browser version, start the helper, open the admin copy
#
# Settings, all optional:
#   PORT=8780                     port for the admin copy (the player preview uses the next one)
#   WARBANDLE_PUBLISH=/path       the site's loader script. Without it you can check but not send.
#   WARBANDLE_PUBLISH_ARGS=...    extra arguments for the loader, for example --local
# These can also be kept in tools/local.env (one NAME=value per line, not in git).
#   NO_OPEN=1                     do not open a browser tab
#
# What you publish starts with tomorrow's battle (Eastern time). See tools/admin_server.py.
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
PORT="${PORT:-8780}"
cd "$ROOT"
if [ -f tools/local.env ]; then
	set -a
	. tools/local.env
	set +a
fi
echo "building the browser version..."
tools/release.sh 0
URL="http://localhost:$PORT/?admin"
python3 tools/admin_server.py "$PORT" &
SERVER=$!
trap 'kill $SERVER 2>/dev/null' EXIT INT TERM
sleep 1
if ! kill -0 $SERVER 2>/dev/null; then
	echo "Could not start the helper on ports $PORT and $((PORT + 1)) (in use?). Try: PORT=8790 ./run_admin.sh"
	exit 1
fi
echo "Press Ctrl+C to stop."
if [ -z "$NO_OPEN" ] && command -v open >/dev/null 2>&1; then
	open "$URL"
fi
wait $SERVER
