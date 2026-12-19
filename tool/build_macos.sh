#!/usr/bin/env bash
# BOUNDARY: macOS release packaging ONLY. Run on a Mac (or CI macos runner).
# Output: dist/GitExtensions-macOS.zip containing "Git Extensions.app"
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "ERROR: macOS build must run on macOS (Xcode). Current OS: $(uname -s)" >&2
  exit 1
fi

command -v flutter >/dev/null || { echo "flutter not found on PATH" >&2; exit 1; }
command -v xcodebuild >/dev/null || { echo "Xcode / xcodebuild required" >&2; exit 1; }

BUILD_NAME="${BUILD_NAME:-$(grep '^version:' pubspec.yaml | head -1 | awk '{print $2}' | cut -d+ -f1)}"
BUILD_NUMBER="${BUILD_NUMBER:-$(grep '^version:' pubspec.yaml | head -1 | awk '{print $2}' | cut -d+ -f2)}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

echo "==> flutter pub get"
flutter pub get

echo "==> flutter test"
flutter test

echo "==> flutter build macos --release ($BUILD_NAME+$BUILD_NUMBER)"
flutter build macos --release \
  --build-name="$BUILD_NAME" \
  --build-number="$BUILD_NUMBER"

APP_SRC="build/macos/Build/Products/Release/Git Extensions.app"
if [[ ! -d "$APP_SRC" ]]; then
  # Fallback if PRODUCT_NAME still uses package name
  APP_SRC="$(find build/macos/Build/Products/Release -maxdepth 1 -name '*.app' | head -1)"
fi
if [[ -z "${APP_SRC}" || ! -d "$APP_SRC" ]]; then
  echo "ERROR: .app not found under build/macos/Build/Products/Release" >&2
  ls -la build/macos/Build/Products/Release || true
  exit 1
fi

DIST="$ROOT/dist"
mkdir -p "$DIST"
ZIP_NAME="GitExtensions-macOS-v${BUILD_NAME}.zip"
ZIP_PATH="$DIST/$ZIP_NAME"

rm -f "$ZIP_PATH"
echo "==> zip -> $ZIP_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_SRC" "$ZIP_PATH"

# Optional DMG if create-dmg is installed: brew install create-dmg
if command -v create-dmg >/dev/null 2>&1; then
  DMG_PATH="$DIST/GitExtensions-macOS-v${BUILD_NAME}.dmg"
  rm -f "$DMG_PATH"
  echo "==> create-dmg -> $DMG_PATH"
  create-dmg \
    --volname "Git Extensions" \
    --window-pos 200 120 \
    --window-size 600 400 \
    --icon-size 100 \
    --app-drop-link 400 180 \
    "$DMG_PATH" \
    "$APP_SRC" || echo "WARN: create-dmg failed; zip is still available"
fi

echo ""
echo "Done."
echo "  App: $APP_SRC"
echo "  Zip: $ZIP_PATH"
echo "Install: unzip and drag 'Git Extensions.app' into /Applications"
echo "Note: first launch may need right-click → Open (unsigned build)."
