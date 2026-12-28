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
APP_DIR="$ROOT/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

# mlx-swift needs compiled Metal shaders. Prefer a full Xcode install when present.
XCODE_DEVELOPER="/Applications/Xcode.app/Contents/Developer"
if [[ -d "$XCODE_DEVELOPER" ]]; then
  export DEVELOPER_DIR="$XCODE_DEVELOPER"
fi

xcode_is_active() {
  local selected
  selected="$(xcode-select -p 2>/dev/null || true)"
  [[ "$selected" == *"Xcode.app"* ]] && command -v xcodebuild >/dev/null 2>&1
}

copy_runtime_resources() {
  local search_root="$1"
  mkdir -p "$RESOURCES_DIR"

  # MLX looks for mlx-swift_Cmlx.bundle (and default.metallib inside it) via Bundle.
  while IFS= read -r bundle; do
    [[ -z "$bundle" ]] && continue
    local name
    name="$(basename "$bundle")"
    rm -rf "$RESOURCES_DIR/$name"
    cp -R "$bundle" "$RESOURCES_DIR/$name"
    echo "Copied bundle: $name"
  done < <(find "$search_root" -name "*.bundle" -type d 2>/dev/null | awk '!seen[$0]++')

  while IFS= read -r metallib; do
    [[ -z "$metallib" ]] && continue
    local name
    name="$(basename "$metallib")"
    cp "$metallib" "$RESOURCES_DIR/$name"
    # Some MLX builds also probe next to the executable.
    cp "$metallib" "$MACOS_DIR/$name"
    echo "Copied metallib: $name"
  done < <(find "$search_root" \( -name "mlx.metallib" -o -name "default.metallib" \) -type f 2>/dev/null | awk '!seen[$0]++')
}

find_built_binary() {
  local search_root="$1"
  local candidate
  for candidate in \
    "$search_root/Build/Products/Release/$APP_NAME" \
    "$search_root/Release/$APP_NAME" \
    "$ROOT/.build/arm64-apple-macosx/release/$APP_NAME" \
    "$ROOT/.build/release/$APP_NAME"
  do
    if [[ -x "$candidate" ]]; then
      echo "$candidate"
      return 0
    fi
  done
  candidate="$(find "$search_root" "$ROOT/.build" -type f -name "$APP_NAME" -perm -111 2>/dev/null | head -n 1 || true)"
  if [[ -n "$candidate" ]]; then
    echo "$candidate"
    return 0
  fi
  return 1
}

echo "Building ${APP_NAME} (release)…"

BINARY=""
RESOURCE_ROOT=""

if xcode_is_active; then
  DERIVED="$ROOT/.build/xcode"
  echo "Using xcodebuild with $(xcode-select -p)"
  xcodebuild \
    -scheme "$APP_NAME" \
    -configuration Release \
    -destination "platform=macOS,arch=arm64" \
    -derivedDataPath "$DERIVED" \
    -skipPackagePluginValidation \
    -skipMacroValidation \
    CODE_SIGNING_ALLOWED=NO \
    build
  BINARY="$(find_built_binary "$DERIVED")"
  RESOURCE_ROOT="$DERIVED"
else
  echo "Xcode is not active; falling back to swift build. MLX Metal shaders may be missing."
  swift build -c release --product "$APP_NAME"
  BINARY="$(find_built_binary "$ROOT/.build")"
  RESOURCE_ROOT="$ROOT/.build"
fi

if [[ -z "${BINARY}" || ! -x "$BINARY" ]]; then
  echo "Could not find a built ${APP_NAME} binary." >&2
  exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BINARY" "$MACOS_DIR/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
copy_runtime_resources "$RESOURCE_ROOT"
# Also pick up SwiftPM resource bundles that xcodebuild may place beside the binary.
copy_runtime_resources "$(dirname "$BINARY")"

# Prefer a stable identity so Accessibility permission survives rebuilds.
# Order: CODESIGN_IDENTITY, a local "LocalAutocorrect Dev" cert, then ad-hoc "-".
SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
if [[ -z "$SIGN_IDENTITY" ]]; then
  if command -v security >/dev/null 2>&1 \
    && security find-identity -p codesigning 2>/dev/null | grep -F -q "LocalAutocorrect Dev"; then
    SIGN_IDENTITY="LocalAutocorrect Dev"
  else
    SIGN_IDENTITY="-"
  fi
fi

if command -v codesign >/dev/null 2>&1; then
  echo "Signing with identity: ${SIGN_IDENTITY}"
  codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_DIR"
fi

echo
echo "Built: $APP_DIR"
echo "Run with: open \"$APP_DIR\""
echo "Then grant Accessibility permission in System Settings → Privacy & Security → Accessibility."
