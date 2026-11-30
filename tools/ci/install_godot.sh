#!/usr/bin/env bash
# Downloads the official Godot editor for Linux into ~/godot/godot,
# verifying its SHA-512 checksum.
#
# Usage: GODOT_VERSION=4.7.2 tools/ci/install_godot.sh
set -euo pipefail

: "${GODOT_VERSION:?GODOT_VERSION must be set}"
base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
zip="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"

mkdir -p ~/godot
cd ~/godot
curl -fsSL -o "$zip" "$base/$zip"
curl -fsSL -o SHA512-SUMS.txt "$base/SHA512-SUMS.txt"
grep " $zip\$" SHA512-SUMS.txt | sha512sum --check -
unzip -q -o "$zip"
mv "Godot_v${GODOT_VERSION}-stable_linux.x86_64" godot
rm "$zip" SHA512-SUMS.txt
