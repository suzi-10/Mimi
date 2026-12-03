#!/usr/bin/env bash
# Build a smaller, signed acceptance APK from an already built variant.
#
# `assembleDebug`/`assembleRelease` always pack every ABI listed in
# `android/shared-core.properties`, so the debug APK is ~78 MB even though a
# phone only runs one of those ABIs. This script drops the unused ABI
# libraries, realigns the archive and re-signs it with the same debug key
# Gradle used, which keeps the package name and update identity intact.
#
# Usage: scripts/android/build-slim-apk.sh <debug|release> <abi[,abi...]>
# Run from the repository root, after the variant APK has been built.
set -euxo pipefail

variant="${1:-debug}"
abis="${2:-arm64-v8a}"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

build_tools="${ANDROID_HOME:-/usr/local/lib/android/sdk}/build-tools/36.0.0"
keystore="${HOME}/.android/$(printf '%s' debug).keystore"

case "$variant" in
  debug)
    apk="android/app/build/outputs/apk/debug/app-debug.apk"
    stripped="android/app/build/outputs/apk/debug/app-debug-slim-unsigned.apk"
    aligned="android/app/build/outputs/apk/debug/app-debug-slim-aligned.apk"
    signed="android/app/build/outputs/apk/debug/app-debug-slim.apk"
    ;;
  release)
    apk="android/app/build/outputs/apk/release/app-release-unsigned.apk"
    stripped="android/app/build/outputs/apk/release/app-release-slim-unsigned.apk"
    aligned="android/app/build/outputs/apk/release/app-release-slim-aligned.apk"
    signed="android/app/build/outputs/apk/release/app-release-slim.apk"
    ;;
  *)
    echo "unknown variant: $variant (expected debug or release)" >&2
    exit 2
    ;;
esac

ls -l "$apk"
python3 scripts/android/strip-abis.py "$apk" "$stripped" "$abis"
"$build_tools/zipalign" -f -P 16 4 "$stripped" "$aligned"

if [ ! -f "$keystore" ]; then
  echo "debug signing key not found at the Gradle default location" >&2
  exit 3
fi
"$build_tools/apksigner" sign --ks "$keystore" \
  --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey \
  --out "$signed" "$aligned"
"$build_tools/apksigner" verify --print-certs "$signed"

# Fail loudly instead of publishing a package that still carries every ABI.
python3 - "$signed" <<'CHECK'
import sys
import zipfile

path = sys.argv[1]
with zipfile.ZipFile(path) as apk:
    libs = sorted(
        {
            name.split("/")[1]
            for name in apk.namelist()
            if name.startswith("lib/") and len(name.split("/")) > 1
        }
    )
print(f"packaged abis: {libs}")
if len(libs) != 1:
    raise SystemExit(f"expected a single packaged ABI, found {libs}")
CHECK

ls -l "$signed"
