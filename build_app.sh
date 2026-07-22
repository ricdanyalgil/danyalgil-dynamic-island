#!/bin/bash
# Builds Danyalgil Dynamic Island and assembles the "Danyalgil Dynamic Island.app" bundle
set -e
cd "$(dirname "$0")"

NAME="DanyalgilIsland"
APP="Danyalgil Dynamic Island.app"
BIN=".build/release/$NAME"
ENTITLEMENTS="DanyalgilIsland.entitlements"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"

# Prefer the company's Developer ID certificate. CI or release machines can
# override this with SIGNING_IDENTITY. Local development still has an ad-hoc
# fallback when no Developer ID Application identity is installed.
SIGNING_IDENTITY="${SIGNING_IDENTITY:-}"
if [ -z "$SIGNING_IDENTITY" ]; then
  SIGNING_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F '"' '/Developer ID Application:/ { print $2; exit }')
fi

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

echo "▸ Removing quarantine and signing…"
xattr -cr "$APP" 2>/dev/null || true
if [ -n "$SIGNING_IDENTITY" ]; then
  echo "  Developer ID: $SIGNING_IDENTITY"
  if [ -d "$APP/Contents/Frameworks/MediaRemoteAdapter.framework" ]; then
    codesign --force --options runtime --timestamp \
      --sign "$SIGNING_IDENTITY" \
      "$APP/Contents/Frameworks/MediaRemoteAdapter.framework"
  fi
  codesign --force --options runtime --timestamp \
    --entitlements "$ENTITLEMENTS" \
    --sign "$SIGNING_IDENTITY" "$APP"
else
  echo "  ⚠️  Developer ID Application not found; using ad-hoc signature."
  codesign --force --deep --sign - "$APP"
fi
codesign --verify --deep --strict --verbose=2 "$APP"

echo "▸ Generating zip for sharing…"
ditto -c -k --keepParent --norsrc --noextattr "$APP" "DanyalgilDynamicIsland-instalador.zip"
if [ -n "$NOTARY_PROFILE" ]; then
  echo "▸ Submitting app to Apple Notary Service…"
  xcrun notarytool submit "DanyalgilDynamicIsland-instalador.zip" \
    --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$APP"
  xcrun stapler validate "$APP"
  codesign --verify --deep --strict --verbose=2 "$APP"
  # Recreate the public ZIP so it contains the stapled application.
  ditto -c -k --keepParent --norsrc --noextattr "$APP" "DanyalgilDynamicIsland-instalador.zip"
fi

echo "▸ Creating DMG installer (drag & drop)…"
rm -f "DanyalgilDynamicIsland.dmg"
DMGDIR=$(mktemp -d)
cp -R "$APP" "$DMGDIR/"
ln -s /Applications "$DMGDIR/Applications"
hdiutil create -volname "Danyalgil Dynamic Island" -srcfolder "$DMGDIR" -ov -format UDZO "DanyalgilDynamicIsland.dmg" >/dev/null
rm -rf "$DMGDIR"
if [ -n "$SIGNING_IDENTITY" ]; then
  echo "▸ Signing DMG with Developer ID…"
  codesign --force --timestamp --sign "$SIGNING_IDENTITY" "DanyalgilDynamicIsland.dmg"
  codesign --verify --verbose=2 "DanyalgilDynamicIsland.dmg"
fi
if [ -n "$NOTARY_PROFILE" ]; then
  echo "▸ Submitting DMG to Apple Notary Service…"
  xcrun notarytool submit "DanyalgilDynamicIsland.dmg" \
    --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "DanyalgilDynamicIsland.dmg"
  xcrun stapler validate "DanyalgilDynamicIsland.dmg"
  codesign --verify --verbose=2 "DanyalgilDynamicIsland.dmg"
fi

# --- Update feed + release checksums ---
# Keep these generated from the exact ZIP/DMG that will be published. The app
# refuses automatic installation when the feed checksum does not match.
APP_VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)
ZIP_SHA=$(shasum -a 256 "DanyalgilDynamicIsland-instalador.zip" | awk '{print $1}')
DMG_SHA=$(shasum -a 256 "DanyalgilDynamicIsland.dmg" | awk '{print $1}')
printf '%s  %s\n%s  %s\n' \
  "$DMG_SHA" "DanyalgilDynamicIsland.dmg" \
  "$ZIP_SHA" "DanyalgilDynamicIsland-instalador.zip" \
  > CHECKSUMS.txt
VSIX=$(find . -maxdepth 1 -name 'Danyalgil-Dynamic-Island-Terminal-Bridge-*.vsix' -print | sort -V | tail -n 1)
if [ -n "$VSIX" ]; then
  VSIX_SHA=$(shasum -a 256 "$VSIX" | awk '{print $1}')
  printf '%s  %s\n' "$VSIX_SHA" "${VSIX#./}" >> CHECKSUMS.txt
fi
printf '{\n  "version": "%s",\n  "url": "https://github.com/ricdanyalgil/danyalgil-dynamic-island/releases/download/v%s/DanyalgilDynamicIsland-instalador.zip",\n  "sha256": "%s"\n}\n' \
  "$APP_VERSION" "$APP_VERSION" "$ZIP_SHA" \
  > version.json

echo ""
echo "✅ Done! To install:"
echo "   rm -rf \"/Applications/Danyalgil Dynamic Island.app\" && mv \"Danyalgil Dynamic Island.app\" /Applications/"
echo "   open \"/Applications/Danyalgil Dynamic Island.app\""
echo ""
echo "To share with someone else: send DanyalgilDynamicIsland-instalador.zip (see the README)."
if [ -n "$SIGNING_IDENTITY" ]; then
  echo "Developer ID signature: $SIGNING_IDENTITY"
  if [ -n "$NOTARY_PROFILE" ]; then
    echo "Apple notarization: accepted and stapled with profile $NOTARY_PROFILE"
  else
    echo "Notarization: set NOTARY_PROFILE to a notarytool Keychain profile."
  fi
fi
echo ""
echo "⚠️  IMPORTANT: after rebuilding, macOS 'forgets' the permissions."
echo "   Remove and re-add the app under Full Disk Access."
