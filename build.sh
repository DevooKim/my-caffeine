#!/bin/bash
# 릴리스 빌드 후 build/MyCaffeine.app 번들을 만든다.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/MyCaffeine.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/MyCaffeine" "$APP/Contents/MacOS/MyCaffeine"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"

echo "완료: $APP"
