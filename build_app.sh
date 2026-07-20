#!/bin/bash
# Builds Danyalgil Dynamic Island and assembles the "Danyalgil Dynamic Island.app" bundle
set -e
cd "$(dirname "$0")"

NAME="DanyalgilIsland"
APP="Danyalgil Dynamic Island.app"
BIN=".build/release/$NAME"

echo "▸ Building (release)…"
swift build -c release

echo "▸ Assembling bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN" "$APP/Contents/MacOS/$NAME"
cp Info.plist "$APP/Contents/Info.plist"
[ -f AppIcon.icns ] && cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# --- English + Portuguese localization resources ---
LOCALIZATION_BUNDLE=".build/release/DanyalgilIsland_DanyalgilIsland.bundle"
if [ ! -d "$LOCALIZATION_BUNDLE" ]; then
  echo "❌ ERROR: localization resource bundle not found. Aborting."
  exit 1
fi
for LANGUAGE_DIR in "$LOCALIZATION_BUNDLE"/*.lproj; do
  [ -d "$LANGUAGE_DIR" ] && cp -R "$LANGUAGE_DIR" "$APP/Contents/Resources/"
done

# --- MediaRemoteAdapter: media from the browser/any app ---
DYLIB=".build/release/libMediaRemoteAdapter.dylib"
if [ -f "$DYLIB" ]; then
  echo "▸ Packaging MediaRemoteAdapter…"
  FW="$APP/Contents/Frameworks/MediaRemoteAdapter.framework"
  mkdir -p "$FW/Versions/A/Resources"
  cp "$DYLIB" "$FW/Versions/A/MediaRemoteAdapter"

  cat > "$FW/Versions/A/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>MediaRemoteAdapter</string>
    <key>CFBundleIdentifier</key>
    <string>org.ejbills.MediaRemoteAdapter</string>
    <key>CFBundleExecutable</key>
    <string>MediaRemoteAdapter</string>
    <key>CFBundlePackageType</key>
    <string>FMWK</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
</dict>
</plist>
PLIST

  ln -sfn A "$FW/Versions/Current"
  ln -sfn Versions/Current/MediaRemoteAdapter "$FW/MediaRemoteAdapter"
  ln -sfn Versions/Current/Resources "$FW/Resources"

  OLD_INSTALL=$(otool -D "$DYLIB" | tail -n1 | tr -d '[:space:]')
  NEW_INSTALL="@rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter"
  install_name_tool -id "$NEW_INSTALL" "$FW/Versions/A/MediaRemoteAdapter"
  install_name_tool -change "$OLD_INSTALL" "$NEW_INSTALL" "$APP/Contents/MacOS/$NAME" || true
  install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/$NAME" 2>/dev/null || true

  # Package resources (perl script that reads the media).
  # The bundle MUST exist — without it the adapter's Bundle.module would
  # fatalError at launch. Copy it BOTH into Contents/Resources and into the
  # framework's Resources so every Bundle.module lookup candidate succeeds.
  FOUND_BUNDLE=""
  for BUNDLE in .build/release/*MediaRemoteAdapter*.bundle; do
    if [ -d "$BUNDLE" ]; then
      cp -R "$BUNDLE" "$APP/Contents/Resources/"
      cp -R "$BUNDLE" "$FW/Versions/A/Resources/"
      FOUND_BUNDLE="$BUNDLE"
    fi
  done
  if [ -z "$FOUND_BUNDLE" ]; then
    echo "❌ ERROR: MediaRemoteAdapter resource bundle not found in .build/release —"
    echo "   browser media would crash the app. Aborting."
    exit 1
  fi
else
  echo "⚠️  libMediaRemoteAdapter.dylib not found — browser media will not work."
fi

echo "▸ Removing quarantine and signing (ad-hoc)…"
xattr -cr "$APP" 2>/dev/null || true
codesign --force --deep --sign - "$APP"

echo "▸ Generating zip for sharing…"
ditto -c -k --keepParent --norsrc --noextattr "$APP" "DanyalgilDynamicIsland-instalador.zip"

echo "▸ Creating DMG installer (drag & drop)…"
rm -f "DanyalgilDynamicIsland.dmg"
DMGDIR=$(mktemp -d)
cp -R "$APP" "$DMGDIR/"
ln -s /Applications "$DMGDIR/Applications"
hdiutil create -volname "Danyalgil Dynamic Island" -srcfolder "$DMGDIR" -ov -format UDZO "DanyalgilDynamicIsland.dmg" >/dev/null
rm -rf "$DMGDIR"

echo ""
echo "✅ Done! To install:"
echo "   rm -rf \"/Applications/Danyalgil Dynamic Island.app\" && mv \"Danyalgil Dynamic Island.app\" /Applications/"
echo "   open \"/Applications/Danyalgil Dynamic Island.app\""
echo ""
echo "To share with someone else: send DanyalgilDynamicIsland-instalador.zip (see the README)."
echo ""
echo "⚠️  IMPORTANT: after rebuilding, macOS 'forgets' the permissions."
echo "   Remove and re-add the app under Full Disk Access."
