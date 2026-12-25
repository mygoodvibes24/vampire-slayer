#!/bin/bash
# Builds the game for the browser into build/comic: index.html and its files. Needs Godot 4.3 with its web export
# templates. The engine is cut into parts (hosts take files up to a certain size).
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
# The host serves no .pck: the data goes as game0.wasm. WEB_TEXT_COPY=0 leaves out the copy as base64 text, which the page
# only fetches if game0.wasm does not come whole.
cp index.pck game0.wasm
if [ "${WEB_TEXT_COPY:-1}" = 1 ]; then
	python3 - <<'PY'
import base64, json
b = open("index.pck", "rb").read()
n = 3 * 65536
rows = [base64.b64encode(b[i:i + n]).decode() for i in range(0, len(b), n)]
json.dump({"what": "The game's data pack (index.pck) as base64 rows", "size": len(b), "rows": rows}, open("game-data.json", "w"), indent=0)
PY
fi
python3 - <<'PY'
import glob, json, os
size = os.path.getsize
data = {"part": "game0.wasm", "size": size("game0.wasm")}
if os.path.exists("game-data.json"):
    data |= {"text": "game-data.json", "text_size": size("game-data.json")}
page = open("index.html").read()
for name, is_ in (("$VS_WASM_PARTS", sorted(glob.glob("engine?.wasm"))), ("$VS_ENGINE_SIZE", size("index.wasm")), ("$VS_DATA", data)):
    assert page.count(name) == 1, name
    page = page.replace(name, json.dumps(is_))
open("index.html", "w").write(page)
PY
find . \( -name index.wasm -o -name index.pck -o -name index.png \) -delete
cp ../../comic/web/loading.jpg .
# WEB_VERSION=<commit> stamps the files, so that no browser mixes an old engine with new data.
if [ -n "${WEB_VERSION:-}" ]; then
	sed -i -E "s/\"(engine[0-9]\.wasm|game0\.wasm|game-data\.json|loading\.jpg|index\.js)\"/\"\1?v=$WEB_VERSION\"/g" index.html
	for f in *.wasm *.jpg *.js *.json; do
		[ -e "$f" ] || continue
		case $f in *.worklet.js) continue ;; esac # (the engine asks for it by itself)
		grep -qF "\"$f?v=$WEB_VERSION\"" index.html || { echo "$f was not stamped with the version" >&2; exit 1; }
	done
fi
ls -l | awk 'NR>1{print $5, $9; t+=$5} END {printf "%.1f MB in all\n", t/1048576}'
# What a player fetches (everything but the copy as text), as it lies here and packed as the host sends it. More is too much.
python3 - <<'PY'
import glob, gzip, os, sys
files = [f for f in glob.glob("*") if f != "game-data.json"]
disk = sum(os.path.getsize(f) for f in files) / 1048576
line = sum(min(os.path.getsize(f), len(gzip.compress(open(f, "rb").read(), 6))) for f in files) / 1048576
print("a player fetches %.1f MB (54 at most), %.1f MB of it over the line with gzip (28 at most)" % (disk, line))
sys.exit("TOO MUCH TO DOWNLOAD" if disk > 54 or line > 28 else 0)
PY
