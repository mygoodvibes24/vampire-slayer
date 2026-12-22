#!/bin/bash
# Builds Dominic from nothing to game/assets/characters/dominic/. About five minutes.
# CHAR_WORK: a scratch folder with dl/x/<pack>/ (the CC0 packs named in CREDITS.md, unzipped)
# PY: a Python with bpy 5.x, numpy, scipy, pillow and the MPFB add-on; also needs ImageMagick's convert.
#   build.sh            everything
#   build.sh paint      colours and surfaces only (after changing colours in look.py)
#   build.sh parts      hair, beard, gear, triangles and colours (after changing those in look.py)
set -euo pipefail
cd "$(dirname "$0")"
: "${CHAR_WORK:?}" "${PY:?}"
from=${1:-all}
if [ "$from" = all ]; then for s in body jacket trousers boots folds; do "$PY" $s.py; done; fi
if [ "$from" != paint ]; then "$PY" parts.py; fi
SHEETS=body "$PY" texture.py 1024 1 & a=$!
SHEETS=head,hair "$PY" texture.py 1024 1 & b=$!
wait $a; wait $b
"$PY" export.py "$PWD/../../game/assets/characters/dominic/dominic.glb" 1024 --no-images
