#!/usr/bin/env bash
# Fire physics GPU checks: the fluid against the reference, the ground fire's rules.
# They need a renderer: under xvfb on a server, or as is on a desktop.
# Usage: GODOT=/path/to/godot tests/fire_gpu/run_fire_gpu_checks.sh
set -uo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
RUN=("$GODOT" --path . tests/fire_gpu/fire_gpu_checks.tscn)
if [[ -z "${DISPLAY:-}" ]] && command -v xvfb-run > /dev/null; then RUN=(xvfb-run -a "${RUN[@]}"); fi
timeout 900 "${RUN[@]}" 2>&1 | grep -E "FIRE GPU|SCRIPT ERROR"
exit "${PIPESTATUS[0]}"
