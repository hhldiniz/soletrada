#!/usr/bin/env bash
# Downloads the official Godot export templates, verifying their SHA-512
# checksum, and keeps only the Android ones in ~/godot/templates.
#
# Usage: GODOT_VERSION=4.7.2 tools/ci/install_android_templates.sh
set -euo pipefail

: "${GODOT_VERSION:?GODOT_VERSION must be set}"
base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
tpz="Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
work="$(mktemp -d)"

curl -fsSL -o "$work/$tpz" "$base/$tpz"
curl -fsSL -o "$work/SHA512-SUMS.txt" "$base/SHA512-SUMS.txt"
(cd "$work" && grep " $tpz\$" SHA512-SUMS.txt | sha512sum --check -)

mkdir -p ~/godot/templates
unzip -q -o -j "$work/$tpz" templates/android_debug.apk templates/android_release.apk templates/version.txt -d ~/godot/templates
rm -rf "$work"
ls -l ~/godot/templates
