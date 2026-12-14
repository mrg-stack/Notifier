#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
app="${1:-$PWD/build/Notifier.app}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp Assets/Notifier.icns "$app/Contents/Resources/Notifier.icns"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
cp "$(swift build -c release --show-bin-path)/Notifier" "$app/Contents/MacOS/Notifier"
codesign --force --sign - "$app"
echo "Built $app"
