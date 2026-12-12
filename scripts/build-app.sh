#!/bin/bash
# Creates a local .app without XcodeGen/Homebrew or third-party package dependencies.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script needs macOS and a Swift 6 toolchain (Xcode or Command Line Tools)." >&2
  exit 2
fi
CONFIG=debug
PRODUCT=Transom
PLIST=Resources/Info.plist
for argument in "$@"; do
  case "$argument" in
    --release) CONFIG=release ;;
    --debug) CONFIG=debug ;;
    --lab) PRODUCT=TransomLab; PLIST=Resources/LabInfo.plist ;;
    *) echo "Usage: bash scripts/build-app.sh [--debug|--release] [--lab]" >&2; exit 2 ;;
  esac
done
OUTPUT_DIR="${TRANSOM_OUTPUT_DIR:-$ROOT/dist}"
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
APP="$OUTPUT_DIR/$PRODUCT.app"
LOCK="$OUTPUT_DIR/.${PRODUCT}.build.lock"
BACKUP="$OUTPUT_DIR/.${PRODUCT}.backup.app"
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "Build lock exists or cannot be created: $LOCK. If no build is running, inspect recovery files and remove the stale lock manually." >&2
  exit 1
fi
WORK=""
cleanup() {
  local status=$?
  if [[ -n "$WORK" ]] && ! rm -rf "$WORK"; then
    echo "Could not remove build work directory: $WORK" >&2
  fi
  rmdir "$LOCK" || echo "Could not remove build lock: $LOCK" >&2
  return "$status"
}
trap cleanup EXIT
if [[ -e "$BACKUP" || -L "$BACKUP" ]]; then
  echo "Backup exists: $BACKUP. Inspect and restore it manually before building." >&2
  exit 1
fi
WORK="$(mktemp -d "$OUTPUT_DIR/.${PRODUCT}.build.XXXXXX")"
STAGING="$WORK/$PRODUCT.app"
xcrun --find swift >/dev/null
xcrun swift --version
ARGS=(-c "$CONFIG" --product "$PRODUCT")
if [[ -n "${ARCH:-}" ]]; then ARGS+=(--arch "$ARCH"); fi
xcrun swift build "${ARGS[@]}"
BIN_PATH="$(xcrun swift build "${ARGS[@]}" --show-bin-path)"
mkdir -p "$STAGING/Contents/MacOS"
cp "$BIN_PATH/$PRODUCT" "$STAGING/Contents/MacOS/$PRODUCT"
cp "$PLIST" "$STAGING/Contents/Info.plist"
if [[ "$PRODUCT" == "Transom" ]] && compgen -G "Resources/*.lproj" > /dev/null; then
  mkdir -p "$STAGING/Contents/Resources"
  cp -R Resources/*.lproj "$STAGING/Contents/Resources/"
fi
mkdir -p "$STAGING/Contents/Resources"
cp LICENSE "$STAGING/Contents/Resources/LICENSE"
printf 'APPL????' > "$STAGING/Contents/PkgInfo"
/usr/bin/plutil -lint "$STAGING/Contents/Info.plist"
if [[ -z "${CODESIGN_IDENTITY:-}" ]] && /usr/bin/security find-certificate -c Transom >/dev/null 2>&1; then
  SIGN_IDENTITY=Transom
else
  SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
fi
SIGN_ARGS=(--force --sign "$SIGN_IDENTITY" --options runtime)
if [[ "$SIGN_IDENTITY" != "-" ]]; then SIGN_ARGS+=(--timestamp); fi
/usr/bin/codesign "${SIGN_ARGS[@]}" "$STAGING"
/usr/bin/codesign --verify --strict --verbose=2 "$STAGING"
# Replacing this fixed output is intentional. Quit any running old build first.
if [[ -e "$APP" || -L "$APP" ]]; then mv "$APP" "$BACKUP"; fi
if ! mv "$STAGING" "$APP"; then
  echo "Failed to install $APP." >&2
  if [[ -e "$BACKUP" || -L "$BACKUP" ]]; then
    if ! mv "$BACKUP" "$APP"; then
      echo "Restore failed. The previous bundle remains at $BACKUP; restore it manually." >&2
    fi
  fi
  exit 1
fi
if [[ -e "$BACKUP" || -L "$BACKUP" ]]; then rm -rf "$BACKUP"; fi
echo ""
echo "Built: $APP"
echo "Launch: open \"$APP\""
echo "The ad-hoc signature is for local development, NOT Apple notarization."
