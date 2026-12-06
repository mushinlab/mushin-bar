#!/bin/sh
set -e
cd "$(dirname "$0")"

swift build -c release
APP="build/Mushin Bar.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/MushinBar" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign "Mushin Bar Dev" "$APP"
echo "Built $APP"

if [ "$1" = "--install" ]; then
  pkill -x MushinBar || true
  rm -rf "/Applications/Mushin Bar.app"
  cp -R "$APP" "/Applications/"
  open "/Applications/Mushin Bar.app"
  echo "Installed to /Applications/Mushin Bar.app"
fi
