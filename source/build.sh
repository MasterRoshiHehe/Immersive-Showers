#!/bin/sh
# VISE = a checkout of VISE 1.2.1; OUT = the .asi to write
set -e; cd "$(dirname "$0")"
x86_64-w64-mingw32-g++ -std=c++20 -O2 -Wall -Wextra -s -static -shared -I"$VISE/sdk/include" -o "$OUT" immersive_showers_voice.cpp
