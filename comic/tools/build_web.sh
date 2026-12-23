#!/bin/bash
# Builds the comic game for the browser into build/comic: index.html and its files. The live game in game/ has
# its own script and is not touched. Needs Godot 4.3 with its web export templates. The engine is cut into parts
# (hosts take files up to a certain size) and the data pack goes along as base64 text, as for the live game.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/comic
find build/comic -type f -delete
godot --headless --path comic --import >/dev/null 2>&1 || true
log=$(mktemp)
if ! godot --headless --path comic --export-release Web "$PWD/build/comic/index.html" >"$log" 2>&1 \
	|| grep -qE "SCRIPT ERROR|Parse Error|Failed loading resource|export template" "$log"; then
	cat "$log"
	echo "EXPORT FAILED" >&2
	exit 1
fi
cd build/comic
for f in index.html index.js index.wasm index.pck; do
	[ -s $f ] || { cat "$log"; echo "EXPORT FAILED: no $f" >&2; exit 1; }
done
ls -l index.pck | awk '{printf "the game itself (index.pck): %.2f MB\n", $5/1048576}'
split -b 18M -d -a 1 --additional-suffix=.wasm index.wasm engine
python3 - <<'PY'
import base64, json
b = open("index.pck", "rb").read()
n = 3 * 65536
rows = [base64.b64encode(b[i:i + n]).decode() for i in range(0, len(b), n)]
json.dump({"what": "The game's data pack (index.pck) as base64 rows", "size": len(b), "rows": rows}, open("game-data.json", "w"), indent=0)
PY
find . \( -name index.wasm -o -name index.pck -o -name index.png \) -delete
parts=$(ls engine?.wasm | sed 's/.*/"&"/' | paste -sd,)
sed -i "s|\$VS_WASM_PARTS|[$parts]|" index.html
cp ../../comic/web/loading.jpg .
# WEB_VERSION=<commit> stamps the files, as for the live game, so that no browser mixes an old engine with new data.
if [ -n "${WEB_VERSION:-}" ]; then
	sed -i -E "s/\"(engine[0-9]\.wasm|loading\.jpg|index\.js)\"/\"\1?v=$WEB_VERSION\"/g; s/'game-data\.json'/'game-data.json?v=$WEB_VERSION'/" index.html
	for f in engine0.wasm engine1.wasm loading.jpg index.js game-data.json; do
		grep -qF "$f?v=$WEB_VERSION" index.html || { echo "$f was not stamped with the version" >&2; exit 1; }
	done
fi
ls -l | awk 'NR>1{print $5, $9; t+=$5} END {printf "%.1f MB in all\n", t/1048576}'
