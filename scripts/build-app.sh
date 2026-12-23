#!/usr/bin/env bash
# Builds Napkin.app: compiles the Blood binary, wraps it in a bundle with mac/Info.plist and
# the icon from mac/Napkin.icon, embeds Sparkle.framework, and signs everything inside-out.
#
# Usage: scripts/build-app.sh [--version X.Y.Z] [--sign IDENTITY] [--out DIR]
#
#   --version   CFBundleShortVersionString and CFBundleVersion (default: 0.0.0)
#   --sign      codesign identity, such as "Developer ID Application" (default: "-", ad hoc).
#               A real identity also turns on the hardened runtime and secure timestamps, which
#               notarization requires. Ad hoc builds skip the hardened runtime, whose library
#               validation would refuse to load an ad hoc signed Sparkle.framework.
#   --out       output directory (default: build)
#
# Needs `blood` on PATH (the version pinned as `toolchain` in package.blood) and Xcode's
# command line tools. Downloads Sparkle $SPARKLE_VERSION into the output directory once;
# the release workflow uses the same copy's generate_appcast.
set -euo pipefail

SPARKLE_VERSION="2.11.0"
APP_NAME="Napkin"
VERSION="0.0.0"
SIGN_ID="-"
OUT="build"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version) VERSION="$2"; shift 2 ;;
    --sign) SIGN_ID="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    -h|--help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "build-app.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"
APP="$OUT/$APP_NAME.app"
SPARKLE_DIR="$OUT/sparkle-$SPARKLE_VERSION"

if [[ ! -d "$SPARKLE_DIR/Sparkle.framework" ]]; then
  echo "Downloading Sparkle $SPARKLE_VERSION"
  rm -rf "$SPARKLE_DIR" && mkdir -p "$SPARKLE_DIR"
  curl -fsSL "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz" \
    | tar -xJ -C "$SPARKLE_DIR"
fi

echo "Compiling $APP_NAME"
(cd "$ROOT" && MACOSX_DEPLOYMENT_TARGET=15.0 blood build napkin.main -o "$OUT/napkin")

echo "Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
cp "$OUT/napkin" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/mac/Info.plist" "$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$VERSION" "$APP/Contents/Info.plist"
plutil -lint -s "$APP/Contents/Info.plist"
# The icon is an Icon Composer file; actool turns it into Assets.car (macOS 26's layered
# icon) and Napkin.icns (earlier versions), which Info.plist names.
xcrun actool "$ROOT/mac/Napkin.icon" --compile "$APP/Contents/Resources" --app-icon Napkin \
  --platform macosx --target-device mac --minimum-deployment-target 15.0 \
  --output-partial-info-plist "$OUT/icon-info.plist" >/dev/null
ditto "$SPARKLE_DIR/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
# Inflation data (`$100 in 1990`): the latest from the BLS, or the committed copy when the
# BLS can't be reached. The app refetches recent months only once newer ones are due.
cp "$ROOT/mac/CPI.txt" "$APP/Contents/Resources/CPI.txt"
"$ROOT/scripts/fetch-cpi.sh" "$APP/Contents/Resources/CPI.txt" || true

echo "Signing with identity: $SIGN_ID"
SIGN_FLAGS=(--force --sign "$SIGN_ID")
if [[ "$SIGN_ID" != "-" ]]; then
  SIGN_FLAGS+=(--options runtime --timestamp)
fi
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
# Inside-out, never --deep. Sparkle's helpers keep their own entitlements.
codesign "${SIGN_FLAGS[@]}" --preserve-metadata=entitlements \
  "$SPARKLE/Versions/B/XPCServices/Downloader.xpc" \
  "$SPARKLE/Versions/B/XPCServices/Installer.xpc" \
  "$SPARKLE/Versions/B/Autoupdate" \
  "$SPARKLE/Versions/B/Updater.app"
codesign "${SIGN_FLAGS[@]}" "$SPARKLE"
codesign "${SIGN_FLAGS[@]}" "$APP"
codesign --verify --deep --strict "$APP"

echo "Built $APP ($VERSION)"
