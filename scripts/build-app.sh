#!/usr/bin/env bash
# Build a release LocalAutocorrect.app bundle for local use on macOS.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "scripts/build-app.sh must be run on macOS." >&2
  exit 1
fi

APP_NAME="LocalAutocorrect"
BUILD_DIR="$ROOT/.build/release"
APP_DIR="$ROOT/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"

echo "Building ${APP_NAME} (release)…"
swift build -c release --product "$APP_NAME"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"
cp "$BUILD_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"

# Ad-hoc sign so Accessibility permission can stick to this bundle on a local Mac.
if command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_DIR"
fi

echo
echo "Built: $APP_DIR"
echo "Run with: open \"$APP_DIR\""
echo "Then grant Accessibility permission in System Settings → Privacy & Security → Accessibility."
