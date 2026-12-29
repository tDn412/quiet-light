#!/bin/sh
# check.sh [edition...]: builds editions and runs the registry's checker (cargo-horizon-mod, on PATH) on each.
set -eu
cd "$(dirname "$0")/.."
bad=0
for e in ${@:-lite standard ultra rt super}; do
    f=$(python tools/build.py "$e" | cut -d' ' -f2)
    cargo-horizon-mod check "$f" || bad=1
done
exit $bad
