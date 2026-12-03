#!/bin/zsh
# ./build.sh: self-test, build the app with its widget, install to /Applications.
set -e
cd "$(dirname "$0")"

swift build -c release
.build/release/weather-check Resources/MonthBackgrounds

xcodegen generate --quiet
xcodebuild -project WidgixWeather.xcodeproj -scheme WidgixWeather -configuration Release -derivedDataPath .build/xcode -quiet build
BUILT=".build/xcode/Build/Products/Release/Widgix Weather.app"
codesign --verify --deep --strict "$BUILT"

[[ "$1" == "--no-install" ]] && { echo "Built: $BUILT"; exit 0; }
# Never replace the app while it is running.
if pgrep -x "Widgix Weather" >/dev/null; then
  echo "Widgix Weather is running: quit it and run ./build.sh again to install. Built: $BUILT"
  exit 0
fi
rm -rf "/Applications/Widgix Weather.app"
cp -R "$BUILT" /Applications/
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/Widgix Weather.app"
echo "Installed /Applications/Widgix Weather.app"
