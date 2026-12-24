#!/usr/bin/env bash
# Runs every tests/**/*_test.gd headless, each in its own Godot process with
# a fixed 60 fps frame step (deterministic, faster than real time). Tests run
# in parallel; results print in path order once all have finished.
#
#   tests/run_tests.sh              # all tests
#   tests/run_tests.sh drift        # only tests whose path contains "drift"
#   tests/run_tests.sh --quiet      # print only failures and the totals
#
# Set GODOT to the Godot binary if it isn't on PATH as "godot". Run
# `godot --headless --import` once first on a fresh checkout. TEST_JOBS sets
# how many tests run at once (default: the CPU count, at most 12; 1 runs them
# one at a time). Exits 1 if any test fails.
#
# Keeping it fast: each background job judges its own test, and the summary
# loop at the end uses only bash builtins plus grep for failures. Starting a
# process costs about 0.1 s in Git Bash on Windows, so a few extra commands
# per test there added 20+ s to the run. Rules for writing parallel-safe
# tests are in tests/CLAUDE.md.
set -u

QUIET=0
if [[ "${1:-}" == "--quiet" || "${1:-}" == "-q" ]]; then
	QUIET=1
	shift
fi
GODOT="${GODOT:-godot}"
FILTER="${1:-}"
TIMEOUT="${TEST_TIMEOUT:-120}"
cores=$(nproc 2>/dev/null || echo 4)
JOBS="${TEST_JOBS:-$(( cores < 12 ? cores : 12 ))}"
cd "$(dirname "$0")/.."

tests=()
while IFS= read -r test; do
	[[ -n "$FILTER" && "$test" != *"$FILTER"* ]] && continue
	tests+=("$test")
done < <(find tests -name '*_test.gd' | sort)

out_dir=$(mktemp -d)
trap 'rm -rf "$out_dir"' EXIT

# Each job judges its own test and writes one line, "ok", "crashed" or "FAIL <exit>",
# so the summary below needs no extra processes (each one is slow to start
# in Git Bash on Windows).
run_one() {
	local out="$out_dir/$1.out"
	timeout "$TIMEOUT" "$GODOT" --headless --fixed-fps 60 --path . -s "res://$2" > "$out" 2>&1
	local code=$?
	# Needs a clean exit, the final "FAILURES: 0" line and no script errors:
	# a script error inside run() abandons the rest of the test but can still
	# reach the end, so it would otherwise pass.
	# One exception: Godot itself sometimes crashes (139) while it quits, after the
	# test is over (see tests/CLAUDE.md). That passes, but is said.
	if [[ $code -eq 0 || $code -eq 139 ]] && grep -q "^FAILURES: 0" "$out" && ! grep -q "SCRIPT ERROR" "$out"; then
		[[ $code -eq 0 ]] && echo "ok" > "$out_dir/$1.res" || echo "crashed" > "$out_dir/$1.res"
	else
		echo "FAIL $code" > "$out_dir/$1.res"
	fi
}

running=0
for i in "${!tests[@]}"; do
	if (( running >= JOBS )); then
		wait -n
		running=$((running - 1))
	fi
	run_one "$i" "${tests[$i]}" &
	running=$((running + 1))
done
wait

passed=0
failed=()
for i in "${!tests[@]}"; do
	test="${tests[$i]}"
	result="FAIL 255"
	[[ -f "$out_dir/$i.res" ]] && read -r result < "$out_dir/$i.res"
	if [[ $result == ok ]]; then
		passed=$((passed + 1))
		[[ $QUIET -eq 1 ]] || echo "ok    $test"
	elif [[ $result == crashed ]]; then
		passed=$((passed + 1))
		echo "ok    $test (its checks passed, then Godot crashed while quitting)"
	else
		failed+=("$test")
		echo "FAIL  $test (exit ${result#FAIL })"
		grep -E "^FAIL |SCRIPT ERROR|^ERROR|Parse Error" "$out_dir/$i.out" | head -20 | sed 's/^/        /'
	fi
done

echo
echo "$passed passed, ${#failed[@]} failed"
[[ ${#failed[@]} -eq 0 ]]
