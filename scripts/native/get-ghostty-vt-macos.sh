#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-1.0.2}"
ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
TARGET_DIR="$ROOT_DIR/src/Gui.macOS/Vendor"
BASE_URL="https://release.files.ghostty.org/libghostty-vt/$VERSION"
ZIP_NAME="ghostty-vt-$VERSION.xcframework.zip"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo ">> fetching SHA256SUMS for libghostty-vt $VERSION"
curl -fsSL "$BASE_URL/SHA256SUMS" -o "$TMP_DIR/SHA256SUMS"

EXPECTED_SHA="$(awk -v name="$ZIP_NAME" '{ f=$2; sub(/^\*/, "", f); if (tolower(f) == tolower(name)) print tolower($1) }' "$TMP_DIR/SHA256SUMS")"
if [[ -z "$EXPECTED_SHA" ]]; then
  echo "error: $ZIP_NAME not found in SHA256SUMS for $VERSION" >&2
  exit 1
fi

echo ">> fetching $ZIP_NAME"
curl -fL "$BASE_URL/$ZIP_NAME" -o "$TMP_DIR/$ZIP_NAME"

ACTUAL_SHA="$(shasum -a 256 "$TMP_DIR/$ZIP_NAME" | awk '{ print tolower($1) }')"
if [[ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]]; then
  echo "error: sha256 mismatch for $ZIP_NAME: expected $EXPECTED_SHA, got $ACTUAL_SHA" >&2
  exit 1
fi
echo "   sha256 ok $ACTUAL_SHA"

mkdir -p "$TARGET_DIR"
rm -rf "$TARGET_DIR/ghostty-vt.xcframework"
unzip -q "$TMP_DIR/$ZIP_NAME" -d "$TMP_DIR/unpacked"
mv "$TMP_DIR/unpacked/ghostty-vt.xcframework" "$TARGET_DIR/ghostty-vt.xcframework"

echo ">> installed $TARGET_DIR/ghostty-vt.xcframework"
