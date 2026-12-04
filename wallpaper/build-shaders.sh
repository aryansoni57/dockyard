#!/usr/bin/env bash
# Compile shader-src/*.glsl (prefixed with common.glsl) to contents/shaders/*.frag.qsb.
set -euo pipefail
cd "$(dirname "$0")"
QSB=$(command -v qsb6 || command -v qsb || echo /usr/lib/qt6/bin/qsb)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p contents/shaders
for f in shader-src/*.glsl; do
    n=$(basename "$f" .glsl); [ "$n" = common ] && continue
    cat shader-src/common.glsl "$f" > "$tmp/$n.frag"
    "$QSB" --qt6 --glsl "100 es,120,150,300 es" --hlsl 50 --msl 12 -o "contents/shaders/$n.frag.qsb" "$tmp/$n.frag"
    echo "built $n"
done
