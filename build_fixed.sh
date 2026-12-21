#!/bin/sh
set -eu

# On-device build (iPhone 4, iOS 9.3 SDK at /var/mobile/iPhoneOS9.3.sdk).
# KEY LINK RULE: the final dylib must NOT contain the stub definitions.
# all_stubs.o exists only to fake libSystem.B.dylib at link time; the real
# binding happens at runtime (dyld) against the real system libraries.
# Hence: link only the object + CydiaSubstrate + framework tbds, and let
# every remaining symbol stay undefined via -undefined dynamic_lookup
# (classic theos behavior; this is what made v1.0.17 work).

SDK="/var/mobile/iPhoneOS9.3.sdk"
BUILD_DIR="/var/tmp/ytn_build"
DYLIB="$BUILD_DIR/YTNinePlaybackFix.dylib"

mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

cp /var/tmp/YTNinePlaybackFix.m .

# 1) Compile .m -> .o for each arch (headers only via -isysroot)
clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -isysroot "$SDK" -O2 -fblocks -Wno-deprecated-declarations -Wno-objc-method-access -c YTNinePlaybackFix.m -o YTNinePlaybackFix.armv7.o
clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -isysroot "$SDK" -O2 -fblocks -Wno-deprecated-declarations -Wno-objc-method-access -c YTNinePlaybackFix.m -o YTNinePlaybackFix.armv7s.o

# 2) Link each arch: object + CydiaSubstrate + framework stubs, all remaining
#    symbols undefined (bound at runtime to the real libraries)
FRAMEWORKS="-framework Foundation -framework CoreFoundation -framework CFNetwork -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration -framework Security -liconv -lxml2 -lz -lobjc"

clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib -nostdlib -isysroot "$SDK" -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7.o /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate $FRAMEWORKS -Wl,-undefined,dynamic_lookup
clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib -nostdlib -isysroot "$SDK" -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7s.dylib YTNinePlaybackFix.armv7s.o /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate $FRAMEWORKS -Wl,-undefined,dynamic_lookup

# 3) Universal + sign
lipo -create YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7s.dylib -output YTNinePlaybackFix.dylib
ldid -S YTNinePlaybackFix.dylib

echo "BUILD_COMPLETE: $DYLIB"
