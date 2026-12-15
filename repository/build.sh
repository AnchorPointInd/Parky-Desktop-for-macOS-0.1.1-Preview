#!/bin/bash
set -euo pipefail

if [[ $# != 2 ]]; then
    printf 'Usage: %s <Parky web assets directory> <Parky icon PNG>\n' "$0" >&2
    exit 2
fi

project="$(cd "$(dirname "$0")" && pwd -P)"
web="$1"
icon="$2"
for asset in index.html index.bundle.js bundle.json fonts/ParkyIcons.ttf; do
    if [[ ! -r "$web/$asset" ]]; then
        printf 'Missing Parky web asset %s\n' "$web/$asset" >&2
        exit 1
    fi
done
if [[ ! -r "$icon" ]]; then
    printf 'Cannot read icon %s\n' "$icon" >&2
    exit 1
fi

scratch="$(mktemp -d "${TMPDIR:-/tmp}/parky-build.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
stage="$scratch/Parky Desktop.app"
resources="$stage/Contents/Resources"
iconset="$scratch/Parky.iconset"
output="$project/dist/Parky Desktop.app"
if [[ -e "$output" ]]; then
    printf 'Move the existing build before rebuilding: %s\n' "$output" >&2
    exit 1
fi
mkdir -p "$stage/Contents/MacOS" "$resources/web/fonts" "$iconset"
cp "$project/Sources/Info.plist" "$stage/Contents/Info.plist"
cp "$project/Sources/Bridge.js" "$resources/Bridge.js"
cp "$web/index.html" "$web/index.bundle.js" "$web/bundle.json" "$resources/web/"
cp "$web/fonts/ParkyIcons.ttf" "$resources/web/fonts/"

for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$icon" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    retina=$((size * 2))
    sips -z "$retina" "$retina" "$icon" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns -o "$resources/Parky.icns" "$iconset"

export CLANG_MODULE_CACHE_PATH="$scratch/module-cache"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    xcrun swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -swift-version 5 \
        -sdk "$sdk" -target "$arch-apple-macosx14.0" \
        "$project/Sources/ParkyDesktop.swift" -o "$scratch/$arch"
done
lipo -create "$scratch/arm64" "$scratch/x86_64" -output "$stage/Contents/MacOS/ParkyDesktop"
codesign --force --sign - "$stage"
codesign --verify --strict --all-architectures "$stage"
plutil -lint "$stage/Contents/Info.plist"
mkdir -p "$project/dist"
mv "$stage" "$output"
printf 'Built %s\n' "$output"
