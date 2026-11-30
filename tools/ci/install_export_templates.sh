#!/usr/bin/env bash
# Downloads the official Godot export templates, verifying their SHA-512
# checksum, and keeps only the given template files in ~/godot/templates.
#
# Usage: GODOT_VERSION=4.7.2 tools/ci/install_export_templates.sh android_debug.apk android_release.apk
set -euo pipefail

: "${GODOT_VERSION:?GODOT_VERSION must be set}"
if [[ $# -eq 0 ]]; then
	echo "Usage: $0 <template file>..." >&2
	exit 2
fi
base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
tpz="Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
work="$(mktemp -d)"

curl -fsSL -o "$work/$tpz" "$base/$tpz"
curl -fsSL -o "$work/SHA512-SUMS.txt" "$base/SHA512-SUMS.txt"
(cd "$work" && grep " $tpz\$" SHA512-SUMS.txt | sha512sum --check -)

members=(templates/version.txt)
for file in "$@"; do
	members+=("templates/$file")
done
mkdir -p ~/godot/templates
unzip -q -o -j "$work/$tpz" "${members[@]}" -d ~/godot/templates
rm -rf "$work"
ls -l ~/godot/templates
