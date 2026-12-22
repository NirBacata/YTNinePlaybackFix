#!/bin/sh
set -eu

# Build modes:
#   macos (default): cross-compile from macOS using Xcode toolchain
#   ondevice: build on iPhone 4 (iOS 9.3 SDK) using stub linking (link17.sh pattern)
MODE="${1:-macos}"

if [ "$MODE" = "ondevice" ]; then
    SDK="/var/mobile/iPhoneOS9.3.sdk"
    MIN_VERSION="6.0"
    BUILD_DIR="/var/tmp/ytn_build"
    DYLIB="$BUILD_DIR/YTNinePlaybackFix.dylib"

    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    cp /var/tmp/YTNinePlaybackFix.m .

    clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -isysroot "$SDK" -O2 -fblocks -Wno-deprecated-declarations -Wno-objc-method-access -c YTNinePlaybackFix.m -o YTNinePlaybackFix.armv7.o
    clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -isysroot "$SDK" -O2 -fblocks -Wno-deprecated-declarations -Wno-objc-method-access -c YTNinePlaybackFix.m -o YTNinePlaybackFix.armv7s.o

    FRAMEWORKS="-framework Foundation -framework CoreFoundation -framework CFNetwork -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration -framework Security -liconv -lxml2 -lz -lobjc"
    SUBSTRATE="/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate"

    clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib -nostdlib -isysroot "$SDK" -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7.o $SUBSTRATE $FRAMEWORKS -Wl,-undefined,dynamic_lookup
    clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib -nostdlib -isysroot "$SDK" -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7s.dylib YTNinePlaybackFix.armv7s.o $SUBSTRATE $FRAMEWORKS -Wl,-undefined,dynamic_lookup

    lipo -create YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7s.dylib -output YTNinePlaybackFix.dylib
    ldid -S YTNinePlaybackFix.dylib

    echo "BUILD_COMPLETE: $DYLIB"
    exit 0
fi

# macOS cross-compile (default)
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
MIN_VERSION="6.0"
BUILD_DIR="build"
DYLIB="$BUILD_DIR/YTNinePlaybackFix.dylib"
CS="${CYDIA_SUBSTRATE:-/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate}"
FRAMEWORKS="-framework Foundation -framework CoreFoundation -framework CFNetwork -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration -framework Security -liconv -lxml2 -lz -lobjc"
CFLAGS="-miphoneos-version-min=$MIN_VERSION -isysroot $SDK -O2 -fblocks -Wall -Wextra -Wno-cast-function-type-mismatch"
EXTRA=""
[ -f "$CS" ] && EXTRA="$CS"

mkdir -p "$BUILD_DIR"

for arch in armv7 armv7s; do
    clang -target "$arch-apple-ios$MIN_VERSION" -arch "$arch" $CFLAGS -c YTNinePlaybackFix.m -o "$BUILD_DIR/YTNinePlaybackFix.$arch.o"
    clang -target "$arch-apple-ios$MIN_VERSION" -arch "$arch" -miphoneos-version-min="$MIN_VERSION" -isysroot "$SDK" -dynamiclib \
        -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib \
        -o "$BUILD_DIR/YTNinePlaybackFix.$arch.dylib" \
        "$BUILD_DIR/YTNinePlaybackFix.$arch.o" $FRAMEWORKS $EXTRA
done

lipo -create "$BUILD_DIR/YTNinePlaybackFix.armv7.dylib" "$BUILD_DIR/YTNinePlaybackFix.armv7s.dylib" -output "$DYLIB"
ldid -S "$DYLIB"

ROOT="$BUILD_DIR/root"
DEST="$ROOT/Library/MobileSubstrate/DynamicLibraries"
mkdir -p "$DEST" "$ROOT/DEBIAN"
cp "$DYLIB" "$DEST/YTNinePlaybackFix.dylib"
cp YTNinePlaybackFix.plist "$DEST/YTNinePlaybackFix.plist"
cp control "$ROOT/DEBIAN/control"

VERSION="$(awk '/^Version:/ { print $2 }' control)"
DEB="$BUILD_DIR/com.nir.ytnineplaybackfix_${VERSION}_iphoneos-arm.deb"
dpkg-deb --build "$ROOT" "$DEB"

echo "Built $DYLIB"
echo "Built $DEB"