#!/bin/sh
# Full quality gate: pub, fix, fCheck (root + example), format, analyze, tests,
# OCR results log and dependency graph.
#
# Every step runs even if an earlier one fails; the script exits non-zero at the
# end when any step failed, listing which ones.

cd "$(dirname "$0")/.." || exit 1

FCHECK_VERSION=1.6.9
FCHECK_CACHE="$PWD/.dart_tool/fcheck_pub_cache"
LOG_DIR="$PWD/.dart_tool/check_logs"
VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: *//' | tr '.' '_')
RESULTS_FILE="./test/test_results_$VERSION.txt"
FAILED=""

mkdir -p "$FCHECK_CACHE" "$LOG_DIR"

# step <title> <command...>: run a command with a header and elapsed time,
# recording the title in FAILED when it exits non-zero.
step() {
  title=$1
  shift
  printf '↓------------------ %s ------------------↓\n' "$title"
  start=$(date +%s)
  "$@"
  status=$?
  if [ "$status" -ne 0 ]; then
    FAILED="$FAILED\n  - $title (exit $status)"
    printf '✗ %s failed (exit %s)\n' "$title" "$status"
  fi
  printf '  (%ss)\n' "$(($(date +%s) - start))"
  return "$status"
}

# quiet <command...>: hide output on success, show it on failure.
quiet() {
  log="$LOG_DIR/quiet.log"
  "$@" > "$log" 2>&1
  status=$?
  [ "$status" -ne 0 ] && cat "$log"
  return "$status"
}

fcheck() {
  PUB_CACHE="$FCHECK_CACHE" dart pub global run fcheck "$@"
}

# Install the pinned fCheck into the isolated cache only when it is missing,
# avoiding a network round-trip on every run.
fcheck_install() {
  if PUB_CACHE="$FCHECK_CACHE" dart pub global list 2>/dev/null |
    grep -q "^fcheck $FCHECK_VERSION\$"; then
    return 0
  fi
  quiet env PUB_CACHE="$FCHECK_CACHE" dart pub global activate fcheck "$FCHECK_VERSION"
}

# Unit tests: everything except the OCR evaluation, which runs once below
# (it is ~90% of the test time and its verbose output is the results log).
unit_tests() {
  # shellcheck disable=SC2046
  flutter test --no-pub $(ls test/*_test.dart | grep -v 'z_ocr_eval_test.dart')
}

ocr_eval() {
  TEXTIFY_TEST_VERBOSE=1 flutter test --no-pub test/z_ocr_eval_test.dart \
    -r expanded > "$RESULTS_FILE"
  status=$?
  grep -E "OCR eval \(dict:(off|on) *\):" "$RESULTS_FILE" |
    sed -E 's/^.*(OCR eval \(dict:(off|on) *\):.*)$/\1/'
  [ "$status" -ne 0 ] && tail -40 "$RESULTS_FILE"
  return "$status"
}

# `pub upgrade` also resolves the nested example package.
step "Pub Upgrade" quiet flutter pub upgrade

# The graph needs network (npx) and is independent of the other steps:
# build it in the background while the rest runs.
tool/graph.sh > "$LOG_DIR/graph.log" 2>&1 &
GRAPH_PID=$!

step "Dart Fix" dart fix --apply

step "fCheck install" fcheck_install &&
  step "fCheck" fcheck --strict --svg --fix --list full
# --strict exits with (100 - score) when the example is below 100%.
step "fCheck example" fcheck --strict --list full example

step "Format" dart format .

# Analyzes the root package and the nested example package.
step "Analyze" flutter analyze --no-pub

step "Unit Tests" unit_tests
step "OCR Eval → $RESULTS_FILE" ocr_eval

printf '↓------------------ Graph ------------------↓\n'
if ! wait "$GRAPH_PID"; then
  cat "$LOG_DIR/graph.log"
  FAILED="$FAILED\n  - Graph"
fi

if [ -n "$FAILED" ]; then
  printf '\n✗ check.sh failed:%b\n' "$FAILED"
  exit 1
fi
printf '\n✓ All checks passed\n'
