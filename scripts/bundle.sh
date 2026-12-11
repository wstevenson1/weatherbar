#!/bin/bash
# Build release binary and wrap it into WeatherBar.app (menu-bar only, ad-hoc signed).
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP=WeatherBar.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
cp .build/release/WeatherBar "$APP/Contents/MacOS/WeatherBar"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.local.WeatherBar</string>
<key>CFBundleName</key><string>WeatherBar</string>
<key>CFBundleExecutable</key><string>WeatherBar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP — run: open $APP   (or: cp -R $APP /Applications)"
