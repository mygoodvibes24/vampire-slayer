#!/bin/bash
# Builds the web version into build/web: index.html and its files, ready to publish as they are.
# Needs Godot 4.3 with its web export templates. The host takes files up to 32 MiB, and the engine
# is a little more, so it is cut into two parts that index.html joins again.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/web
find build/web -type f -delete
godot --headless --path game --import >/dev/null 2>&1 || true
godot --headless --path game --export-release Web "$PWD/build/web/index.html" 2>&1 | grep -E "ERROR" || true
cd build/web
[ -s index.wasm ] && [ -s index.pck ] || { echo "export failed"; exit 1; }
split -b 18M -d -a 1 --additional-suffix=.wasm index.wasm engine
find . -name index.wasm -delete
parts=$(ls engine?.wasm | sed 's/.*/"&"/' | paste -sd,)
sed -i "s|\$VS_WASM_PARTS|[$parts]|" index.html
cp ../../game/web/loading.jpg .
ls -l | awk 'NR>1{print $5, $9; t+=$5} END {printf "%.1f MB in all\n", t/1048576}'
