#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"
swift build -c release
bin_dir="$(swift build -c release --show-bin-path)"
app_dir="$project_dir/dist/Scratchpad.app"
mkdir -p "$app_dir/Contents/MacOS"
cp "$bin_dir/Scratchpad" "$app_dir/Contents/MacOS/Scratchpad"
cp "$project_dir/Resources/Info.plist" "$app_dir/Contents/Info.plist"
codesign --force --sign - "$app_dir"
printf '已生成：%s\n' "$app_dir"
