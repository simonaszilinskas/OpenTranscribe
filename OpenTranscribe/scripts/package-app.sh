#!/usr/bin/env bash
set -euo pipefail

CONFIGURATION="${1:-release}"
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PRODUCT_NAME="OpenTranscribe"
BUILD_DIR="$PROJECT_ROOT/.build/$CONFIGURATION"
BINARY_PATH="$BUILD_DIR/$PRODUCT_NAME"

if [[ ! -x "$BINARY_PATH" ]]; then
  echo "Building $PRODUCT_NAME ($CONFIGURATION)…"
  swift build -c "$CONFIGURATION"
fi

APP_DIR="$PROJECT_ROOT/build/$PRODUCT_NAME.app"
MACOS_DIR="$APP_DIR/Contents/MacOS"
RESOURCES_DIR="$APP_DIR/Contents/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BINARY_PATH" "$MACOS_DIR/$PRODUCT_NAME"
cp "$PROJECT_ROOT/Resources/AppBundle/Info.plist" "$APP_DIR/Contents/Info.plist"

for resource in "$PROJECT_ROOT"/Resources/AppBundle/*; do
  [[ -e "$resource" ]] || continue
  base="$(basename "$resource")"
  if [[ "$base" == "Info.plist" ]]; then
    continue
  fi
  if [[ -d "$resource" ]]; then
    cp -R "$resource" "$RESOURCES_DIR/"
  else
    cp "$resource" "$RESOURCES_DIR/$base"
  fi
done

chmod +x "$MACOS_DIR/$PRODUCT_NAME"

echo "Created app bundle at $APP_DIR"
