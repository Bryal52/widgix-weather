#!/bin/zsh
# ./make-dmg.sh: build the app (tests included) and pack it into dist/WidgixWeather-<version>.dmg
# (the app plus a link to /Applications to drag it onto).
set -e
cd "$(dirname "$0")"

./build.sh --no-install
BUILT=".build/xcode/Build/Products/Release/Widgix Weather.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$BUILT/Contents/Info.plist")

STAGE=$(mktemp -d)
cp -R "$BUILT" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir -p dist
DMG="dist/WidgixWeather-$VERSION.dmg"
rm -f "$DMG"
hdiutil create -volname "Widgix Weather" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null
rm -rf "$STAGE"
hdiutil verify "$DMG" >/dev/null
echo "DMG: $DMG"
