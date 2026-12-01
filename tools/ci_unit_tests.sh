#!/bin/bash
# Runs the unit tests (source/MeridianTests.mc) in the Connect IQ simulator
# on a virtual display, and fails unless they ran and every one passed.
#
#   tools/ci_unit_tests.sh <sdk bin dir> <test .prg> <device id>
#
# CI runs this as root in an Ubuntu 22.04 container (see .github/workflows/
# build.yml): the Linux simulator links libwebkit2gtk-4.0, which Ubuntu
# releases after 22.04 no longer ship.
set -euo pipefail

bin="$1"
prg="$2"
device="$3"

echo "::group::Install the simulator's libraries"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    xvfb xauth libwebkit2gtk-4.0-37 libgtk-3-0 libusb-1.0-0 libsecret-1-0 \
    libsm6 libjpeg-turbo8 fonts-dejavu-core ca-certificates > /dev/null
missing=$(ldd "$bin/simulator" | awk '/not found/ {print $1}')
if [ -n "$missing" ]; then
    echo "::error::The simulator is missing libraries: $missing"
    exit 1
fi
echo "::endgroup::"

Xvfb :99 -screen 0 1280x1024x24 -nolisten tcp > xvfb.log 2>&1 &
export DISPLAY=:99
"$bin/simulator" > simulator.log 2>&1 &
sim=$!

# monkeydo talks to the simulator on port 1234
up=""
for i in $(seq 60); do
    if ! kill -0 "$sim" 2> /dev/null; then
        echo "::error::The simulator exited"; cat simulator.log; exit 1
    fi
    if (exec 3<> /dev/tcp/127.0.0.1/1234) 2> /dev/null; then
        up=1; echo "Simulator up after ${i}s"; break
    fi
    sleep 1
done
if [ -z "$up" ]; then
    echo "::error::The simulator didn't start"; cat simulator.log; exit 1
fi

# monkeydo (SDK 9.3) exits 1 whether the tests pass or fail, so its exit
# code says nothing; the result is read from its summary instead:
#   Ran 9 tests
#   PASSED (passed=9, failed=0, errors=0)    or    FAILED (passed=8, ...)
# Passing needs "Ran N tests" with N > 0 and every one of them passed, so a
# crash, a hang or a run in which no test executed fails too.
status=0
timeout 300 "$bin/monkeydo" "$prg" "$device" -t 2>&1 | tr -d '\r' | tee test-output.txt || status=$?
if [ "$status" -eq 124 ]; then
    echo "::error::The unit tests timed out"
    echo "::group::simulator.log"; cat simulator.log; echo "::endgroup::"
    exit 1
fi
summary=$(grep -E '^(PASSED|FAILED) \(' test-output.txt || true)
ran=$(sed -nE 's/^Ran ([0-9]+) tests?$/\1/p' test-output.txt)
if [ -z "$ran" ] || [ "$ran" -eq 0 ] \
        || ! grep -qE "^PASSED \(passed=$ran, failed=0, errors=0\)$" test-output.txt; then
    echo "::error::Unit tests failed or did not run: ${summary:-no summary line}"
    echo "::group::simulator.log"; cat simulator.log; echo "::endgroup::"
    exit 1
fi
echo "All $ran unit tests passed"
