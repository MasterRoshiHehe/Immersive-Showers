#!/usr/bin/env bash
# Packs dist/Immersive-Showers-<version>.zip.
set -euo pipefail
cd "$(dirname "$0")/.."
zip="$PWD/dist/Immersive-Showers-$(cat release/VERSION).zip"
rm -rf dist
mkdir dist
(cd release/plugins && sha256sum --check --quiet ../SHA256SUMS)
(cd release && zip -qr "$zip" plugins)
zip -qr "$zip" scripts mods README.md CHANGELOG.md LICENSE
unzip -l "$zip"
