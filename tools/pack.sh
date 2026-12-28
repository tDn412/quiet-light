#!/bin/sh
# Writes quiet_light-<version>.hshader to dist/. The same sources give the same bytes.
# `pack.sh lamps` writes quiet_light_lamps-<version>.hshader instead: placed lamps throw their own colour
# too, at the price of a hitch every 16 blocks (lamps.wgsl).
set -eu
cd "$(dirname "$0")/.."
v=$(sed -n 's/^version = "\(.*\)"/\1/p' horizon-shaders.toml)
id=quiet_light; [ "${1:-}" != lamps ] || id=quiet_light_lamps
out="$PWD/dist/$id-$v.hshader"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p dist "$t/post"
cp horizon-shaders.toml *.wgsl README.md LICENSE icon.png "$t/"
cp post/*.wgsl "$t/post/"
if [ "$id" = quiet_light_lamps ]; then
    sed -i -e 's/^id = "quiet_light"$/id = "quiet_light_lamps"/' -e 's/^name = "Quiet Light"$/name = "Quiet Light: coloured lamps"/' \
        -e 's/a light in your hand throws/a lamp throws/' "$t/horizon-shaders.toml"
    sed -i -e '/^\/\/ None here/,/^\/\/ `tools/d' -e 's/return vec4<f32>(0.0);/return block_light_color(position);/' "$t/lamps.wgsl"
fi
find "$t" -exec env TZ=UTC touch -d '2026-01-01 00:00:00' {} +
rm -f "$out"
(cd "$t" && TZ=UTC zip -qXD "$out" $(cd "$t" && find . -type f | sed "s|^\./||" | LC_ALL=C sort))
sha256sum "$out"
