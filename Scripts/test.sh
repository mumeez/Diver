#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"

# CLT-only builds need the macOS 26 SDK; see Scripts/build-app.sh.
if [[ -z "${SDKROOT:-}" ]]; then
  setopt local_options null_glob
  for candidate in /Library/Developer/CommandLineTools/SDKs/MacOSX26*.sdk; do
    [[ -d "$candidate" ]] || continue
    export SDKROOT="$candidate"
    echo "==> Pinning SDK to ${candidate:t}"
    break
  done
fi

args=()
plugin="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [[ -f "$plugin" ]]; then
  args+=( -Xswiftc -load-resolved-plugin -Xswiftc "$plugin##TestingMacros" )
fi

swift test "${args[@]}"
