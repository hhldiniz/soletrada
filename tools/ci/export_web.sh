#!/usr/bin/env bash
# Exports the "Web" preset to build/web/, using the Godot editor in
# ~/godot/godot and the web templates in ~/godot/templates (see
# install_godot.sh and install_export_templates.sh).
#
# Usage: GODOT_VERSION=4.7.2 tools/ci/export_web.sh
set -euo pipefail

: "${GODOT_VERSION:?GODOT_VERSION must be set}"
godot=~/godot/godot

dest="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
mkdir -p "$dest"
cp ~/godot/templates/* "$dest/"

rm -rf build/web
mkdir -p build/web
tools/ci/register_extensions.sh
"$godot" --headless --path . --import
"$godot" --headless --path . --export-release "Web" build/web/index.html

for file in index.html index.js index.wasm index.pck; do
	test -s "build/web/$file"
done
ls -lh build/web
