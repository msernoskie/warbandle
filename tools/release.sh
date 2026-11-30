#!/bin/sh
# Generate and prove the coming days, then rebuild the browser version.
#   tools/release.sh        the next 7 days
#   tools/release.sh 14     the next 14 days
# Run it nightly or weekly. The result is godot/export, ready to serve.
set -e
cd "$(dirname "$0")/../godot"
godot --headless --import >/dev/null 2>&1 || true
godot --headless -s tools/generate.gd -- --days="${1:-7}"
mkdir -p export
godot --headless --export-release "Web" export/index.html >/dev/null 2>&1
echo "browser build ready in $(pwd)/export"
