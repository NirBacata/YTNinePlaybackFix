#!/bin/sh
set -eu

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
MIN_VERSION="6.0"
BUILD_DIR="build"
DYLIB="$BUILD_DIR/YTNinePlaybackFix.dylib"
CS="${CYDIA_SUBSTRATE:-/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate}"
FRAMEWORKS="-framework Foundation -framework CoreFoundation -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration"
CFLAGS="-miphoneos-version-min=$MIN_VERSION -isysroot $SDK -O2 -fblocks -Wall -Wextra -Wno-cast-function-type-mismatch"
EXTRA=""
[ -f "$CS" ] && EXTRA="$CS"

mkdir -p "$BUILD_DIR"

for arch in armv7 armv7s; do
    clang -target "$arch-apple-ios$MIN_VERSION" -arch "$arch" $CFLAGS -c YTNinePlaybackFix.m -o "$BUILD_DIR/YTNinePlaybackFix.$arch.o"
    clang -target "$arch-apple-ios$MIN_VERSION" -arch "$arch" -miphoneos-version-min="$MIN_VERSION" -isysroot "$SDK" -dynamiclib \
        -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib \
        -o "$BUILD_DIR/YTNinePlaybackFix.$arch.dylib" \
        "$BUILD_DIR/YTNinePlaybackFix.$arch.o" $FRAMEWORKS -lobjc $EXTRA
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
