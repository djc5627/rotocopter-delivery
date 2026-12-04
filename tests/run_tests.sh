#!/usr/bin/env bash
# Runs every tests/**/*_test.gd headless, each in its own Godot process with
# a fixed 60 fps frame step (deterministic, faster than real time).
#
#   tests/run_tests.sh              # all tests
#   tests/run_tests.sh drift        # only tests whose path contains "drift"
#   tests/run_tests.sh --quiet      # print only failures and the totals
#
# Set GODOT to the Godot binary if it isn't on PATH as "godot". Run
# `godot --headless --import` once first on a fresh checkout. Exits 1 if any
# test fails.
set -u

QUIET=0
if [[ "${1:-}" == "--quiet" || "${1:-}" == "-q" ]]; then
	QUIET=1
	shift
fi
GODOT="${GODOT:-godot}"
FILTER="${1:-}"
TIMEOUT="${TEST_TIMEOUT:-120}"
cd "$(dirname "$0")/.."

passed=0
failed=()
while IFS= read -r test; do
	[[ -n "$FILTER" && "$test" != *"$FILTER"* ]] && continue
	output=$(timeout "$TIMEOUT" "$GODOT" --headless --fixed-fps 60 --path . -s "res://$test" 2>&1)
	code=$?
	# Needs a clean exit, the final "FAILURES: 0" line and no script errors:
	# a script error inside run() abandons the rest of the test but can still
	# reach the end, so it would otherwise pass.
	if [[ $code -eq 0 ]] && grep -q "^FAILURES: 0" <<< "$output" && ! grep -q "SCRIPT ERROR" <<< "$output"; then
		passed=$((passed + 1))
		[[ $QUIET -eq 1 ]] || echo "ok    $test"
	else
		failed+=("$test")
		echo "FAIL  $test (exit $code)"
		grep -E "^FAIL |SCRIPT ERROR|^ERROR|Parse Error" <<< "$output" | head -20 | sed 's/^/        /'
	fi
done < <(find tests -name '*_test.gd' | sort)

echo
echo "$passed passed, ${#failed[@]} failed"
[[ ${#failed[@]} -eq 0 ]]
