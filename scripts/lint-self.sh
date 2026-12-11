#!/usr/bin/env bash
# Lints this repository with its own rules. GODOT names the engine binary (default: godot on PATH).
set -euo pipefail
cd "$(dirname "$0")/.."
# A fresh checkout has no global class cache, so the class_name scripts cannot resolve until the project is imported.
mkdir -p tmp
"${GODOT:-godot}" --headless --path . --import > tmp/import.log 2>&1
exec "${GODOT:-godot}" --headless --fixed-fps 60 --script res://addons/gateri_lint/cli.gd -- --config=res://lint.tres "$@"
