#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="${APP_NAME:-Symlink App Updater}"
EXECUTABLE_NAME="${EXECUTABLE_NAME:-SymlinkAppUpdater}"
BUNDLE_ID="${BUNDLE_ID:-com.7caifei.SymlinkAppUpdater}"
APP_VERSION="${APP_VERSION:-0.1.0}"
BUILD_VERSION="${BUILD_VERSION:-20260404.1}"
MIN_OS_VERSION="${MIN_OS_VERSION:-14.0}"
BUILD_CONFIGURATION="${BUILD_CONFIGURATION:-release}"
ARCHITECTURE="${ARCHITECTURE:-$(uname -m)}"

DIST_DIR="${DIST_DIR:-$ROOT_DIR/dist}"
APP_BUNDLE_PATH="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE_PATH/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
INFO_PLIST_PATH="$CONTENTS_DIR/Info.plist"
PKGINFO_PATH="$CONTENTS_DIR/PkgInfo"
ZIP_PATH="$DIST_DIR/SymlinkAppUpdater-$APP_VERSION-$BUILD_VERSION-macos-$ARCHITECTURE-local.zip"

rm -rf "$APP_BUNDLE_PATH" "$ZIP_PATH"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

swift build -c "$BUILD_CONFIGURATION" --product "$EXECUTABLE_NAME"

BIN_DIR="$(swift build -c "$BUILD_CONFIGURATION" --show-bin-path)"
BINARY_PATH="$BIN_DIR/$EXECUTABLE_NAME"

if [[ ! -x "$BINARY_PATH" ]]; then
  echo "Missing built executable at $BINARY_PATH" >&2
  exit 1
fi

cp "$BINARY_PATH" "$MACOS_DIR/$EXECUTABLE_NAME"
chmod 755 "$MACOS_DIR/$EXECUTABLE_NAME"

# Copy SPM resources bundle if it exists
RESOURCE_BUNDLE=$(find "$BIN_DIR" -name "*.bundle" -maxdepth 1 | head -n 1)
if [[ -d "$RESOURCE_BUNDLE" ]]; then
  echo "Found resource bundle: $RESOURCE_BUNDLE"
  cp -R "$RESOURCE_BUNDLE/" "$RESOURCES_DIR/"
fi

# Ensure .lproj directories from the source are also directly available if SPM didn't bundle them
cp -R "$ROOT_DIR/Sources/SymlinkAppUpdater/Resources/"* "$RESOURCES_DIR/" 2>/dev/null || true

cat > "$INFO_PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>$EXECUTABLE_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$APP_VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_VERSION</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>$MIN_OS_VERSION</string>
    <key>LSUIElement</key>
    <false/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

printf 'APPL????' > "$PKGINFO_PATH"

plutil -lint "$INFO_PLIST_PATH" >/dev/null
xattr -cr "$APP_BUNDLE_PATH" 2>/dev/null || true
ditto -c -k --keepParent --norsrc --noextattr --noqtn --noacl "$APP_BUNDLE_PATH" "$ZIP_PATH"

echo "Created app bundle: $APP_BUNDLE_PATH"
echo "Created zip archive: $ZIP_PATH"
