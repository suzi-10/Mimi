#!/usr/bin/env bash
# Build a smaller, signed acceptance APK from an already built variant.
#
# `assembleDebug`/`assembleRelease` always pack every ABI listed in
# `android/shared-core.properties`, so the debug APK is ~78 MB even though a
# phone only runs one of those ABIs. This script drops the unused ABI
# libraries, realigns the archive and re-signs it, which keeps the package name
# and (when the same key is reused) the update identity intact.
#
# Usage: scripts/android/build-slim-apk.sh <debug|release> <abi[,abi...]>
# Run from the repository root, after the variant APK has been built.
set -euxo pipefail

variant="${1:-debug}"
abis="${2:-arm64-v8a}"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

build_tools="${ANDROID_HOME:-/usr/local/lib/android/sdk}/build-tools/36.0.0"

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

# Gradle normally creates the debug signing key on the developer machine, but a
# fresh CI home directory does not always carry it, so locate the key the build
# actually used before falling back to a throwaway one.
keystore="${MIMI_SIGNING_KEYSTORE:-}"
if [ -z "$keystore" ]; then
  for candidate in \
    "${ANDROID_USER_HOME:-}/debug.keystore" \
    "${ANDROID_SDK_HOME:-}/.android/debug.keystore" \
    "${HOME}/.android/debug.keystore" \
    "${HOME}/.config/.android/debug.keystore" \
    "${GRADLE_USER_HOME:-}/debug.keystore"; do
    if [ -n "$candidate" ] && [ -f "$candidate" ]; then
      keystore="$candidate"
      break
    fi
  done
fi
if [ -z "$keystore" ]; then
  for root in "${HOME}" "${ANDROID_HOME:-/usr/local/lib/android/sdk}" "${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}" "${RUNNER_TEMP:-/tmp}"; do
    if [ -d "$root" ]; then
      keystore="$(find "$root" -maxdepth 6 -type f -name '*.keystore' -print -quit 2>/dev/null || true)"
      if [ -n "$keystore" ]; then
        break
      fi
    fi
  done
fi
echo "signing key: ${keystore:-<none found>}"

ls -l "$apk"
python3 scripts/android/strip-abis.py "$apk" "$stripped" "$abis"
"$build_tools/zipalign" -f -P 16 4 "$stripped" "$aligned"

if [ -n "$keystore" ] && [ -f "$keystore" ]; then
  # The alias differs between Gradle's generated debug key and a key we made
  # earlier, so read it from the store instead of assuming one.
  alias_name="$(keytool -list -keystore "$keystore" -storepass android 2>/dev/null \
    | awk -F, '/PrivateKeyEntry/ {print $1}' | head -n 1 | tr -d '\r' || true)"
  alias_name="${alias_name:-androiddebugkey}"
  echo "signing alias: $alias_name"
  "$build_tools/apksigner" sign --ks "$keystore" \
    --ks-pass pass:android --key-pass pass:android \
    --ks-key-alias "$alias_name" \
    --out "$signed" "$aligned"
else
  # A generated key keeps the artifact installable; it only means this APK
  # cannot upgrade over a build signed with a different key.
  keystore="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/mimi-slim-signing.jks"
  rm -f "$keystore"
  keytool -genkeypair -keystore "$keystore" -storepass android -keypass android \
    -alias mimi-slim -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Mimi Fork Slim, OU=Local, O=Mimi, C=CN"
  echo "generated a throwaway signing key at $keystore"
  "$build_tools/apksigner" sign --ks "$keystore" \
    --ks-pass pass:android --key-pass pass:android \
    --ks-key-alias mimi-slim \
    --out "$signed" "$aligned"
fi

"$build_tools/apksigner" verify --print-certs "$signed"
# `aapt2` exits non-zero when its output is truncated by a pipe, so collect the
# badging locally instead of piping it under `pipefail`.
"$build_tools/aapt2" dump badging "$signed" > "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/slim-badging.txt"
head -n 3 "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/slim-badging.txt"

# Fail loudly instead of publishing a package that still carries every ABI.
python3 - "$signed" "$abis" <<'CHECK'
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
expected = sorted(abi for abi in (sys.argv[2] if len(sys.argv) > 2 else "arm64-v8a").split(",") if abi)
print(f"packaged abis: {libs} expected: {expected}")
if libs != expected:
    raise SystemExit(f"expected {expected}, found {libs}")
CHECK

ls -l "$signed"
