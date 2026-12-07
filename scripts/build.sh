#!/bin/zsh
# Compila RaxIsland y la empaqueta como build/RaxIsland.app
set -e
cd "$(dirname "$0")/.."
swift build -c release 2>&1 | grep -v "search path" || true
APP=build/RaxIsland.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/RaxIsland "$APP/Contents/MacOS/RaxIsland"

# Icono: se regenera si falta o si cambió el script que lo dibuja
if [[ ! -f Resources/AppIcon.icns || scripts/make_icon.swift -nt Resources/AppIcon.icns ]]; then
  mkdir -p Resources
  swift scripts/make_icon.swift Resources/icon-1024.png >/dev/null
  SET=$(mktemp -d)/AppIcon.iconset; mkdir -p "$SET"
  for s in 16 32 128 256 512; do
    sips -z $s $s Resources/icon-1024.png --out "$SET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) Resources/icon-1024.png --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$SET" -o Resources/AppIcon.icns
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp scripts/raxisland.zsh "$APP/Contents/Resources/raxisland.zsh"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>RaxIsland</string>
  <key>CFBundleIdentifier</key><string>com.raxorin.raxisland</string>
  <key>CFBundleExecutable</key><string>RaxIsland</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Listo: $PWD/$APP"
