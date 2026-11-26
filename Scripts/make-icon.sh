#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"

SOURCE="${1:-Resources/AppIcon-source.png}"
if [[ ! -f "$SOURCE" ]]; then
  echo "Source icon not found: $SOURCE" >&2
  exit 1
fi

mkdir -p Resources

TMP="$(mktemp -d "${TMPDIR:-/tmp}/diver-icon.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

ICONSET="$TMP/Diver.iconset"
PREPARED="$TMP/prepared-icon.png"
mkdir -p "$ICONSET"

swift Scripts/prepare-icon.swift "$SOURCE" "$PREPARED" >/dev/null

sips -s format png -z 1024 1024 "$PREPARED" --out "$ICONSET/icon_512x512@2x.png" >/dev/null
for pair in \
  16:icon_16x16.png \
  32:icon_16x16@2x.png \
  32:icon_32x32.png \
  64:icon_32x32@2x.png \
  128:icon_128x128.png \
  256:icon_128x128@2x.png \
  256:icon_256x256.png \
  512:icon_256x256@2x.png \
  512:icon_512x512.png; do
  size=${pair%%:*}
  name=${pair#*:}
  sips -s format png -z "$size" "$size" "$PREPARED" --out "$ICONSET/$name" >/dev/null
done

iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
sips -s format png -z 256 256 "$PREPARED" --out Resources/AppIcon-preview.png >/dev/null

echo "Wrote Resources/AppIcon.icns and Resources/AppIcon-preview.png from $SOURCE"
