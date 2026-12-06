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
codesign --force --sign - "$APP"
echo "Built $APP"

if [ "$1" = "--install" ]; then
  mkdir -p "$HOME/Applications"
  pkill -x MushinBar || true
  rm -rf "$HOME/Applications/Mushin Bar.app"
  cp -R "$APP" "$HOME/Applications/"
  open "$HOME/Applications/Mushin Bar.app"
  echo "Installed to ~/Applications/Mushin Bar.app"
fi
