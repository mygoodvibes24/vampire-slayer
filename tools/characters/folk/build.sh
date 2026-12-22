#!/bin/bash
# Builds one vampire from nothing: tools/characters/folk/build.sh driver
# CHAR_WORK holds the MakeHuman packs (dl/x/<pack>/) and the stages; PY is a Python with Blender's bpy in it.
# After it: godot --headless --path game --import, tools/retarget.gd (stagger, death), tools/bake_moves.gd.
set -euo pipefail
cd "$(dirname "$0")"
who=$1
export CHAR_OUT="${CHAR_OUT:-$CHAR_WORK/out/$who}"
mkdir -p "$CHAR_OUT"
"$PY" model.py "$who"
"$PY" bake.py "$who" 1024
"$PY" export.py "$who"
