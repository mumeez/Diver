#!/bin/zsh
set -euo pipefail

# Build Diver and assemble a runnable .app bundle without Xcode.
cd "${0:A:h:h}"

# CLT-only builds need the macOS 26 SDK: the 27 SDK turns SwiftUI @State into
# a macro whose plugin ships only with full Xcode. Override by exporting SDKROOT.
if [[ -z "${SDKROOT:-}" ]]; then
  setopt local_options null_glob
  for candidate in /Library/Developer/CommandLineTools/SDKs/MacOSX26*.sdk; do
    [[ -d "$candidate" ]] || continue
    export SDKROOT="$candidate"
    echo "==> Pinning SDK to ${candidate:t}"
    break
  done
fi

# If you previously built against a different SDK, run `rm -rf .build` once.
swift build -c release

APP="$PWD/dist/Diver.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Diver "$APP/Contents/MacOS/Diver"
cp Info.plist "$APP/Contents/Info.plist"
if [[ -f Resources/AppIcon.icns ]]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

for bundle in .build/release/*.bundle; do
  [[ -e "$bundle" ]] || continue
  cp -R "$bundle" "$APP/Contents/Resources/"
done

echo "Built $APP"
