#!/bin/sh
# Writes quiet_light-<version>.hshader to dist/. The same sources give the same bytes.
set -eu
cd "$(dirname "$0")/.."
v=$(sed -n 's/^version = "\(.*\)"/\1/p' horizon-shaders.toml)
out="$PWD/dist/quiet_light-$v.hshader"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p dist "$t/post"
cp horizon-shaders.toml common.wgsl README.md LICENSE icon.png "$t/"
cp post/*.wgsl "$t/post/"
find "$t" -exec env TZ=UTC touch -d '2026-01-01 00:00:00' {} +
rm -f "$out"
(cd "$t" && TZ=UTC zip -qXD "$out" LICENSE README.md common.wgsl horizon-shaders.toml icon.png post/grade.wgsl post/white_balance.wgsl)
sha256sum "$out"
