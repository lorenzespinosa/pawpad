#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lorenz Leslie Espinosa

# Builds Pawpad with the Command Line Tools alone.
#
#   ./build.sh         build/Pawpad.app
#   ./build.sh test    the tests for the gestures and middle click
#   ./build.sh dmg     build/Pawpad.app and build/Pawpad-<version>.dmg
#
# PAWPAD_SIGN_IDENTITY names the certificate to sign with. Without one the app
# is signed ad hoc: it runs, but macOS asks for the permission again after
# every new build.
set -euo pipefail
cd "$(dirname "$0")"

APP=build/Pawpad.app

run_tests() {
    swift run PawpadTests
}

build_app() {
    swift build -c release --product Pawpad
    local binary="$(swift build -c release --show-bin-path)/Pawpad"

    rm -rf "$APP"
    mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
    cp "$binary" "$APP/Contents/MacOS/Pawpad"
    cp Support/Info.plist "$APP/Contents/Info.plist"
    cp LICENSE "$APP/Contents/Resources/LICENSE"
    # Every copy of the app carries the notices of the code it reuses.
    cp Support/CREDITS.txt "$APP/Contents/Resources/CREDITS.txt"
    if [[ -n "${PAWPAD_BUILD_NUMBER:-}" ]]; then
        /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $PAWPAD_BUILD_NUMBER" "$APP/Contents/Info.plist"
    fi

    local icons=build/AppIcon.iconset
    rm -rf "$icons"
    mkdir -p "$icons"
    for size in 16 32 128 256 512; do
        sips -z $size $size brand/icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
        sips -z $((size * 2)) $((size * 2)) brand/icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$icons" -o "$APP/Contents/Resources/AppIcon.icns"

    xattr -cr "$APP"
    codesign --force --sign "${PAWPAD_SIGN_IDENTITY:--}" "$APP"
    codesign --verify --strict "$APP"
    echo "Built $APP, signed with ${PAWPAD_SIGN_IDENTITY:-no certificate (ad hoc)}"
}

build_dmg() {
    local version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
    local image="build/Pawpad-$version.dmg"
    local stage="$(mktemp -d)"
    ditto "$APP" "$stage/Pawpad.app"
    ln -s /Applications "$stage/Applications"
    rm -f "$image"
    # hdiutil is sometimes busy on a fresh runner; that passes on its own.
    for attempt in 1 2 3; do
        hdiutil create -volname Pawpad -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$image" && break
        [[ $attempt == 3 ]] && { echo "Could not create $image" >&2; exit 1; }
        sleep 3
    done
    rm -rf "$stage"
    echo "Built $image ($(du -h "$image" | cut -f1 | tr -d ' '))"
}

case "${1:-app}" in
    app) build_app ;;
    test) run_tests ;;
    dmg) build_app; build_dmg ;;
    *) echo "Usage: ./build.sh [app|test|dmg]" >&2; exit 2 ;;
esac
