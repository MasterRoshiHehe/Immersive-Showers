#!/usr/bin/env bash
# Packs dist/Immersive-Showers-<version>.zip.
set -euo pipefail
cd "$(dirname "$0")/.."
zip="$PWD/dist/Immersive-Showers-$(cat release/VERSION).zip"
rm -rf dist
mkdir dist
zip -qr "$zip" scripts README.md CHANGELOG.md LICENSE
unzip -l "$zip"
