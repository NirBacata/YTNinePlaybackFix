#!/bin/sh
set -e

# Paths
SRC="/home/nir/Descargas/YTNinePlaybackFix"
BUILD_DIR="/var/tmp/ytn_build"
SDK="/var/mobile/iPhoneOS9.3.sdk"
CS="/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate"

# Create build directory if not exists
mkdir -p "$BUILD_DIR"

# Compile .m to .o for each arch (use -isysroot for compilation)
clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -isysroot "$SDK" -c "$SRC/YTNinePlaybackFix.m" -o "$BUILD_DIR/YTNinePlaybackFix.armv7.o"
clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -isysroot "$SDK" -c "$SRC/YTNinePlaybackFix.m" -o "$BUILD_DIR/YTNinePlaybackFix.armv7s.o"

# Link with CLANG (no -isysroot), using CydiaSubstrate framework directly
clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib \
    -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib \
    -o "$BUILD_DIR/YTNinePlaybackFix.armv7.dylib" \
    "$BUILD_DIR/YTNinePlaybackFix.armv7.o" \
    -framework Foundation -framework CoreFoundation -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration -framework CFNetwork \
    -lobjc \
    "$CS" \
    -o "$BUILD_DIR/YTNinePlaybackFix.armv7.dylib"

clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib \
    -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib \
    -o "$BUILD_DIR/YTNinePlaybackFix.armv7s.dylib" \
    "$BUILD_DIR/YTNinePlaybackFix.armv7s.o" \
    -framework Foundation -framework CoreFoundation -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration -framework CFNetwork \
    -lobjc \
    "$CS" \
    -o "$BUILD_DIR/YTNinePlaybackFix.armv7s.dylib"

# Create universal dylib
lipo -create "$BUILD_DIR/YTNinePlaybackFix.armv7.dylib" "$BUILD_DIR/YTNinePlaybackFix.armv7s.dylib" -output "$BUILD_DIR/YTNinePlaybackFix.dylib"
ldid -S "$BUILD_DIR/YTNinePlaybackFix.dylib"

# Copy to persistent location
cp "$BUILD_DIR/YTNinePlaybackFix.dylib" "/var/tmp/YTNinePlaybackFix_v17.dylib"
cp "$BUILD_DIR/YTNinePlaybackFix.dylib" "/tmp/YTNinePlaybackFix_v17.dylib"

echo "BUILD_COMPLETE"