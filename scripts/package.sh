#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="work/拾帧.app"
codesign --verify --deep --strict "$app"
mkdir -p dist work
stage="$(mktemp -d "$PWD/work/volume.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
ditto --noextattr --noqtn --norsrc "$app" "$stage/拾帧.app"
cp LICENSE "$stage/LICENSE.txt"
cp THIRD_PARTY.md "$stage/Credits.txt"
cp docs/Install.txt "$stage/Install.txt"
ln -s /Applications "$stage/Applications"
hdiutil create -ov -fs HFS+ -format UDZO -volname 'Shizhen Preview' -srcfolder "$stage" dist/Shizhen-0.1.1-preview-arm64.dmg
hdiutil verify dist/Shizhen-0.1.1-preview-arm64.dmg
