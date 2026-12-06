#!/bin/sh
set -e
cd "$(dirname "$0")"

swift build -c release
APP=build/Searchbar.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Searchbar" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
echo "Built $APP"

if [ "$1" = "--install" ]; then
  mkdir -p "$HOME/Applications"
  pkill -x Searchbar || true
  rm -rf "$HOME/Applications/Searchbar.app"
  cp -R "$APP" "$HOME/Applications/"
  open "$HOME/Applications/Searchbar.app"
  echo "Installed to ~/Applications/Searchbar.app"
fi
