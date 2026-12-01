#!/usr/bin/env bash
# Validates the Godot project: imports all assets, runs the main scene
# headlessly and runs the unit tests in tests/, failing if Godot reports any
# error (including GDScript parse/runtime errors, which do not change Godot's
# exit code).
#
# Usage: GODOT=/path/to/godot tools/ci/validate.sh
set -uo pipefail

GODOT="${GODOT:-godot}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG_DIR="$(mktemp -d)"
status=0

run_step() {
	local name="$1"
	shift
	local log="$LOG_DIR/$name.log"
	echo "::group::$name"
	timeout 300 "$GODOT" --headless --path "$PROJECT_DIR" "$@" 2>&1 | tee "$log"
	local code=${PIPESTATUS[0]}
	echo "::endgroup::"
	if [[ $code -ne 0 ]]; then
		echo "::error::$name: Godot exited with code $code"
		status=1
	fi
	if grep -E '^(SCRIPT )?ERROR:|Parse Error|Failed to load' "$log" >/dev/null; then
		echo "::error::$name: Godot reported errors:"
		grep -E -A2 '^(SCRIPT )?ERROR:|Parse Error|Failed to load' "$log"
		status=1
	fi
}

"$GODOT" --headless --version
"$PROJECT_DIR/tools/ci/register_extensions.sh" "$PROJECT_DIR"
run_step import --import
run_step run-main-scene --quit-after 10
run_step unit-tests --script res://tests/run_tests.gd

if [[ $status -eq 0 ]]; then
	echo "Godot project validated successfully."
fi
exit $status
