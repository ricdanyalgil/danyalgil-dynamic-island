#!/bin/bash
# Compila o Danyalgil Notch e monta o bundle "Danyalgil Notch.app"
set -e
cd "$(dirname "$0")"

NAME="DanyalgilIsland"
APP="Danyalgil Dynamic Island.app"
BIN=".build/release/$NAME"

echo "▸ Compilando (release)…"
swift build -c release

echo "▸ Montando bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN" "$APP/Contents/MacOS/$NAME"
cp Info.plist "$APP/Contents/Info.plist"
[ -f AppIcon.icns ] && cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# --- MediaRemoteAdapter: mídia de navegador/qualquer app ---
DYLIB=".build/release/libMediaRemoteAdapter.dylib"
if [ -f "$DYLIB" ]; then
  echo "▸ Empacotando MediaRemoteAdapter…"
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

  # Recursos do pacote (script perl que lê a mídia)
  for BUNDLE in .build/release/*MediaRemoteAdapter*.bundle; do
    [ -d "$BUNDLE" ] && cp -R "$BUNDLE" "$APP/Contents/Resources/"
  done
else
  echo "⚠️  libMediaRemoteAdapter.dylib não encontrada — mídia de navegador não vai funcionar."
fi

echo "▸ Removendo quarentena e assinando (ad-hoc)…"
xattr -cr "$APP" 2>/dev/null || true
codesign --force --deep --sign - "$APP"

echo "▸ Gerando zip para compartilhar…"
ditto -c -k --keepParent "$APP" "DanyalgilDynamicIsland-instalador.zip"

echo ""
echo "✅ Pronto! Para instalar:"
echo "   rm -rf \"/Applications/Danyalgil Dynamic Island.app\" && mv \"Danyalgil Dynamic Island.app\" /Applications/"
echo "   open \"/Applications/Danyalgil Dynamic Island.app\""
echo ""
echo "Para dar a outra pessoa: envie o DanyalgilDynamicIsland-instalador.zip (veja o README)."
echo ""
echo "⚠️  IMPORTANTE: depois de recompilar, o macOS 'esquece' as permissões."
echo "   Remova e adicione o app de novo em Acesso Total ao Disco."
