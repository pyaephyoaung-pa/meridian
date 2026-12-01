#!/bin/sh
# Builds the unit tests (source/MeridianTests.mc) and runs them in the
# Connect IQ simulator, starting it if needed. Exits 0 only when every
# test ran and passed, 1 otherwise. monkeydo's own exit code says nothing
# (SDK 9.3 exits 1 either way), so the result is read from its summary, with
# the same rule as CI (tools/ci_unit_tests.sh).
#
#   tools/run_tests.sh [device]        (default venu445mm)
#
# Needs the SDK (monkeyc on PATH, or the one SDK Manager selected) and a
# developer_key.der in the project root. The simulator needs a display;
# on a headless Linux machine run this under xvfb-run.
set -eu
cd "$(dirname "$0")/.."
DEVICE="${1:-venu445mm}"
PRG="bin/Meridian-test.prg"
LOG="bin/test-results.txt"

if command -v monkeyc >/dev/null 2>&1; then
    BIN="$(dirname "$(command -v monkeyc)")"
else
    BIN=""
    for cfg in "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg" \
               "$HOME/.Garmin/ConnectIQ/current-sdk.cfg"; do
        if [ -f "$cfg" ]; then
            BIN="$(cat "$cfg")/bin"
            break
        fi
    done
    if [ -z "$BIN" ]; then
        echo "Connect IQ SDK not found: put monkeyc on PATH or select an SDK in SDK Manager" >&2
        exit 1
    fi
fi

mkdir -p bin
"$BIN/monkeyc" -d "$DEVICE" -f monkey.jungle -o "$PRG" -y developer_key.der -l 3 --unit-test

start_simulator() {
    if [ "$(uname)" = Darwin ]; then
        open "$BIN/ConnectIQ.app"
    else
        "$BIN/simulator" >/dev/null 2>&1 &
    fi
}

# The simulator may be closed (a test run quits it) or still starting
tries=0
while :; do
    "$BIN/monkeydo" "$PRG" "$DEVICE" -t >"$LOG" 2>&1 || true
    if ! grep -q "Unable to connect to simulator" "$LOG"; then
        break
    fi
    tries=$((tries + 1))
    if [ "$tries" -gt 15 ]; then
        echo "The simulator didn't start" >&2
        exit 1
    fi
    [ "$tries" -eq 1 ] && start_simulator
    sleep 2
done

sed -n '/^RESULTS/,$p' "$LOG"
# Passing needs "Ran N tests" with N > 0 and all N passed: a crash or a
# run in which no test executed fails too
ran=$(tr -d '\r' < "$LOG" | sed -n 's/^Ran \([0-9][0-9]*\) tests*$/\1/p')
if [ -n "$ran" ] && [ "$ran" -gt 0 ] \
        && tr -d '\r' < "$LOG" | grep -q "^PASSED (passed=$ran, failed=0, errors=0)$"; then
    exit 0
fi
echo "Unit tests failed or did not run; full output in $LOG" >&2
exit 1
