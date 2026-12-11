#!/usr/bin/env bash
# One-command smoke test: the test suite, the self-lint, and the demo (which must report its 6 planted findings).
# GODOT names the engine binary (default: godot on PATH).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p tmp
godot_bin="${GODOT:-godot}"

bash scripts/run-tests.sh 2>&1 | tee tmp/tests.log
grep -q " 0 failed" tmp/tests.log
grep -Eq "tests: [1-9][0-9]* checks" tmp/tests.log

bash scripts/lint-self.sh 2>&1 | tee tmp/self.log
grep -q ": 0 finding(s)" tmp/self.log

set +e
"$godot_bin" --headless --fixed-fps 60 --script res://addons/gateri_lint/cli.gd -- --config=res://demo/lint.tres > tmp/demo.log 2>&1
code=$?
set -e
[ "$code" -eq 1 ] || { echo "smoke: demo exited $code, expected 1"; exit 1; }
grep -q ": 6 finding(s)" tmp/demo.log || { echo "smoke: demo did not report 6 findings"; exit 1; }
echo "smoke: ok"
