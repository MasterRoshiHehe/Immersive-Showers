#!/bin/sh
# Runs the offline tests: needs luau (github.com/luau-lang/luau releases) on PATH or in $LUAU_BIN.
set -e
cd "$(dirname "$0")"
mkdir -p build
for t in scenario scen2 scen3 scen4 scen5 scen6 scen7; do
  { { [ $t = scen5 ] || [ $t = scen7 ]; } && echo "WITH_UNDRESS = true"; [ $t = scen6 ] && echo "math = table.clone(math)"; cat harness.luau; echo; echo "do"; cat ../scripts/better_shower.luau; echo; echo "end"; cat $t.luau; } > build/$t.luau
  echo "== $t"; ${LUAU_BIN:-}luau build/$t.luau
done
