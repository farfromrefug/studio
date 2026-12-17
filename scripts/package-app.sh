#!/usr/bin/env bash
# Wrap the built dist zip into a self-contained app (bundled JRE) with jpackage.
# Usage: scripts/package-app.sh <dist.zip> <output-dir>
# Output: Studio app-image (Studio.app on macOS, Studio/ elsewhere), zipped into <output-dir>.
set -euo pipefail

DIST_ZIP="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
OUT_DIR="$(mkdir -p "$2" && cd "$2" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if command -v unzip >/dev/null; then unzip -q "$DIST_ZIP" -d "$WORK/dist"; else 7z x -y -bso0 "-o$WORK/dist" "$DIST_ZIP"; fi # Git Bash on Windows has no unzip
DIST="$(echo "$WORK"/dist/*/)"

# jpackage puts every jar of --input on the classpath: flatten dist + lib/
mkdir "$WORK/input"
cp "$DIST"/*.jar "$DIST"/lib/*.jar "$WORK/input/"
MAIN_JAR="$(basename "$(ls "$DIST"/studio-web-ui-*.jar)")"
VERSION="${MAIN_JAR#studio-web-ui-}"; VERSION="${VERSION%.jar}"

OS="$(uname -s)"
APP_VERSION="${VERSION%%-*}"
case "$OS" in
  Darwin) PLATFORM="macos-$(uname -m)"; APP_VERSION="${APP_VERSION/#0./1.}" ;; # macOS needs major >= 1
  Linux)  PLATFORM="linux-$(uname -m)" ;;
  *)      PLATFORM="windows-$(uname -m)" ;;
esac

jpackage --type app-image --name Studio --app-version "$APP_VERSION" \
  --input "$WORK/input" --main-jar "$MAIN_JAR" --main-class io.vertx.core.Launcher \
  --arguments "run studio.webui.MainVerticle" \
  --java-options "-Dfile.encoding=UTF-8" --java-options "-Dvertx.disableDnsResolver=true" \
  --dest "$WORK/out"

ARCHIVE="$OUT_DIR/studio-$VERSION-$PLATFORM.zip"
rm -f "$ARCHIVE"
if [ "$OS" = Darwin ]; then
  ditto -c -k --sequesterRsrc --keepParent "$WORK/out/Studio.app" "$ARCHIVE"
else
  (cd "$WORK/out" && if command -v zip >/dev/null; then zip -qr "$ARCHIVE" Studio; else 7z a -tzip -bso0 "$ARCHIVE" Studio; fi)
fi
echo "$ARCHIVE"
