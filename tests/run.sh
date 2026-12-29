#!/bin/sh
# Runs the offline tests: needs luau (github.com/luau-lang/luau releases) on PATH or in $LUAU_BIN.
set -e
cd "$(dirname "$0")"
mkdir -p build
for t in scenario scen2 scen3 scen4; do
  { cat harness.luau; echo; echo "do"; cat ../scripts/better_shower.luau; echo; echo "end"; cat $t.luau; } > build/$t.luau
  echo "== $t"; ${LUAU_BIN:-}luau build/$t.luau
done
