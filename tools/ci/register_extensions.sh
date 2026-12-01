#!/usr/bin/env bash
# Lists the project's GDExtensions (e.g. the WebRTC plugin) in
# .godot/extension_list.cfg before Godot runs for the first time.
#
# Without it, Godot discovers them while importing a fresh checkout, loads
# them on the fly, and crashes when it quits (exit code 134).
#
# Usage: tools/ci/register_extensions.sh [project dir]
set -euo pipefail

project="${1:-.}"
mkdir -p "$project/.godot"
(cd "$project" && find . -name '*.gdextension' -not -path './.godot/*' | sed 's|^\./|res://|' | sort) \
	> "$project/.godot/extension_list.cfg"
cat "$project/.godot/extension_list.cfg"
