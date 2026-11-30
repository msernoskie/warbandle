#!/bin/sh
# Builds the game for the browser, seeds the coming days, serves it and opens it in a tab.
#
#   ./run_debug.sh            seed the next 7 days, build, serve, open the browser
#   ./run_debug.sh 14         seed the next 14 days instead
#   ./run_debug.sh --desktop  skip the browser build and open the game as a desktop window
#
# Settings, all optional:
#   GODOT=/path/to/godot   which Godot to use (otherwise found on the PATH or in /Applications)
#   PORT=8780              port for the local server
#   NO_OPEN=1              do not open a browser tab
#
# The page opens with ?admin so the developer tabs (Scenarios, Units) are there.
# Stop the server with Ctrl+C.
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
PORT="${PORT:-8780}"
DAYS=7
DESKTOP=0
for a in "$@"; do
	case "$a" in
		--desktop) DESKTOP=1 ;;
		*[!0-9]*|"") echo "unknown option: $a"; exit 1 ;;
		*) DAYS="$a" ;;
	esac
done

# Find Godot.
if [ -z "$GODOT" ]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT=godot
	elif command -v godot4 >/dev/null 2>&1; then
		GODOT=godot4
	elif [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
		GODOT=/Applications/Godot.app/Contents/MacOS/Godot
	else
		echo "Godot 4.7 or newer was not found."
		echo "Install it from https://godotengine.org/download (on a Mac: brew install --cask godot),"
		echo "or point at it: GODOT=/path/to/godot ./run_debug.sh"
		exit 1
	fi
fi
echo "using $("$GODOT" --version 2>/dev/null | head -1) ($GODOT)"

cd "$ROOT/godot"
echo "importing the project..."
"$GODOT" --headless --import >/dev/null 2>&1 || true

echo "seeding the next $DAYS days (each one is proven beatable, so this takes a minute)..."
"$GODOT" --headless -s tools/generate.gd -- --days="$DAYS" 2>/dev/null | grep -E "^[0-9]{4}-|^wrote" \
	|| echo "seeding reported a problem; carrying on with the days that are there"

if [ "$DESKTOP" = 1 ]; then
	echo "opening the desktop game..."
	exec "$GODOT" --path .
fi

echo "building the browser version..."
mkdir -p export
rm -f export/index.html
"$GODOT" --headless --export-release "Web" export/index.html >export/build.log 2>&1 || true
if [ ! -f export/index.html ]; then
	echo "The browser build failed. The usual cause is missing web export templates."
	echo "Open the project in the Godot editor once, then Editor > Manage Export Templates > Download and Install."
	echo "Build log: $ROOT/godot/export/build.log"
	echo "To play without a browser build: ./run_debug.sh --desktop"
	exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
	echo "python3 is needed for the local server. Serve $ROOT/godot/export with any static file server instead."
	exit 1
fi
URL="http://localhost:$PORT/?admin"
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory export >/dev/null 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null' EXIT INT TERM
sleep 1
if ! kill -0 $SERVER 2>/dev/null; then
	echo "Could not start the server on port $PORT (is it in use?). Try: PORT=8790 ./run_debug.sh"
	exit 1
fi
echo "Warbandle is running at $URL"
echo "Press Ctrl+C to stop."
if [ -z "$NO_OPEN" ]; then
	if command -v open >/dev/null 2>&1; then
		open "$URL"
	elif command -v xdg-open >/dev/null 2>&1; then
		xdg-open "$URL" >/dev/null 2>&1 &
	elif command -v start >/dev/null 2>&1; then
		start "$URL"
	fi
fi
wait $SERVER
