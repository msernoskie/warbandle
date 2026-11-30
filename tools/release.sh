#!/bin/sh
# Generate and prove the coming days, then rebuild the browser version.
#   tools/release.sh        the next 7 days
#   tools/release.sh 14     the next 14 days
#   tools/release.sh 0      skip the days, just rebuild
# Run it nightly or weekly. The result is godot/export, ready to serve.
#
# If godot/templates/web_nothreads_release.zip exists (the slim engine, see tools/web_template),
# the build uses it, which keeps index.wasm under the 25 MiB limit of Cloudflare Worker assets.
set -e
cd "$(dirname "$0")/../godot"
DAYS="${1:-7}"
godot --headless --import >/dev/null 2>&1 || true
if [ "$DAYS" != "0" ]; then
	godot --headless -s tools/generate.gd -- --days="$DAYS"
fi
mkdir -p export
SLIM="$(pwd)/templates/web_nothreads_release.zip"
if [ -f "$SLIM" ]; then
	# The export preset has no command line switch for a custom template, so it is set for the
	# length of this build and put back afterwards.
	cp export_presets.cfg export_presets.cfg.bak
	trap 'mv -f export_presets.cfg.bak export_presets.cfg' EXIT
	sed "s|^custom_template/release=\"\"|custom_template/release=\"$SLIM\"|" export_presets.cfg.bak > export_presets.cfg
	echo "using the slim engine template"
fi
godot --headless --export-release "Web" export/index.html >/dev/null 2>&1
SIZE=$(wc -c < export/index.wasm | tr -d ' ')
echo "browser build ready in $(pwd)/export (index.wasm is $SIZE bytes)"
if [ "$SIZE" -gt 26214400 ]; then
	echo "note: index.wasm is over 25 MiB, too big for Cloudflare Worker assets. Build the slim template: tools/web_template/README.md"
fi
