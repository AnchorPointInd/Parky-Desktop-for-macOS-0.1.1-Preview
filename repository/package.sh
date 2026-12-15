#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")" && pwd -P)"
app="$project/dist/Parky Desktop.app"
if [[ ! -d "$app" ]]; then
    printf 'Run build.sh before packaging.\n' >&2
    exit 1
fi

scratch="$(mktemp -d "${TMPDIR:-/tmp}/parky-package.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
codesign --verify --strict --all-architectures "$app"
plutil -create xml1 "$scratch/requirements.plist"
plutil -insert os -json '["14.0"]' "$scratch/requirements.plist"
plutil -insert arch -json '["arm64","x86_64"]' "$scratch/requirements.plist"
productbuild --product "$scratch/requirements.plist" --component "$app" /Applications \
    "$scratch/Parky-Desktop-Installer.pkg"
ditto -c -k --keepParent "$app" "$scratch/Parky-Desktop-macOS.zip"
(
    cd "$scratch"
    shasum -a 256 Parky-Desktop-Installer.pkg Parky-Desktop-macOS.zip > SHA256SUMS.txt
)
mv "$scratch"/{Parky-Desktop-Installer.pkg,Parky-Desktop-macOS.zip,SHA256SUMS.txt} "$project/dist/"
