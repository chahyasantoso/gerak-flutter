#!/bin/sh
# Builds the demo as a folder of static files that asks no other host for anything.
# Usage: tool/build_site.sh <output folder>
set -eu
out=${1:?usage: tool/build_site.sh <output folder>}
cd "$(dirname "$0")/.."
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --no-source-maps
mkdir -p "$out/canvaskit"
cp -R build/web/index.html build/web/flutter_bootstrap.js build/web/main.dart.js build/web/assets "$out/"
cp build/web/canvaskit/canvaskit.js build/web/canvaskit/canvaskit.wasm "$out/canvaskit/"
