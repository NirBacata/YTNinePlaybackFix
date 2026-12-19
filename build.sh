#!/bin/sh
set -eu

# Build modes:
#   macos (default): cross-compile from macOS using Xcode toolchain
#   ondevice: build on iPhone 4 (iOS 9.3 SDK) using stub linking (link17.sh pattern)
MODE="${1:-macos}"

if [ "$MODE" = "ondevice" ]; then
    # On-device build (iPhone 4) — requires iOS 9.3 SDK at /var/mobile/iPhoneOS9.3.sdk
    # Run this script ON the iPhone 4 via SSH
    SDK="/var/mobile/iPhoneOS9.3.sdk"
    MIN_VERSION="6.0"
    BUILD_DIR="/var/tmp/ytn_build"
    DYLIB="$BUILD_DIR/YTNinePlaybackFix.dylib"

    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    # 1) Compile .m -> .o for each arch (with -isysroot for headers only)
    clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -isysroot "$SDK" -O2 -fblocks -Wno-deprecated-declarations -Wno-objc-method-access -c ../../YTNinePlaybackFix.m -o YTNinePlaybackFix.armv7.o
    clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -isysroot "$SDK" -O2 -fblocks -Wno-deprecated-declarations -Wno-objc-method-access -c ../../YTNinePlaybackFix.m -o YTNinePlaybackFix.armv7s.o

    # 2) Extract undefined symbols from .o files
    nm -u YTNinePlaybackFix.armv7.o YTNinePlaybackFix.armv7s.o 2>/dev/null | sed 's/^ *//' | cut -d' ' -f2 | sort -u > /tmp/undefs.txt

    # 3) Generate stubs from extracted symbols
    # KEY FIX: For symbols with exactly 2 leading underscores (__*), do NOT use __asm__
    # because the compiler adds its own underscore. For 3+ underscores (__*), use __asm__.
    : > all_stubs.c
    while IFS= read -r sym; do
        [ -z "$sym" ] && continue
        case "$sym" in
            _OBJC_CLASS_$_*|_OBJC_METACLASS_$_*|_OBJC_EHTYPE_$_*)
                cname="${sym#_}"; echo "void *$cname = 0;" >> all_stubs.c ;;
            _NSDefaultRunLoopMode|_kCMTimeZero)
                cname="${sym#_}"; echo "void *$cname = 0;" >> all_stubs.c ;;
            ___*)
                # 3+ underscores: use __asm__ to match exact symbol name
                cname="${sym#_}"; echo "void $cname(void) __asm__(\"$sym\"); void $cname(void) {}" >> all_stubs.c ;;
            __*)
                # Exactly 2 underscores: do NOT use __asm__, let compiler generate correct name
                cname="${sym#_}"; echo "void $cname(void) {}" >> all_stubs.c ;;
            _*)
                cname="${sym#_}"; echo "void $cname(void) {}" >> all_stubs.c ;;
        esac
    done < /tmp/undefs.txt

    # 4) dyld_stub_binder
    cat >> all_stubs.c << 'ENDBINDER'
void ytn_stub_binder(void) __asm__("dyld_stub_binder");
void ytn_stub_binder(void) {}
ENDBINDER

    # 5) Compile stubs both arches
    clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -isysroot "$SDK" -c all_stubs.c -o all_stubs.armv7.o
    clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -isysroot "$SDK" -c all_stubs.c -o all_stubs.armv7s.o

    # 6) libSystem.B stub dylibs
    clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib -nostdlib -install_name /usr/lib/libSystem.B.dylib -o libSystem.B.armv7.dylib all_stubs.armv7.o
    clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib -nostdlib -install_name /usr/lib/libSystem.B.dylib -o libSystem.B.armv7s.dylib all_stubs.armv7s.o
    lipo -create libSystem.B.armv7.dylib libSystem.B.armv7s.dylib -output libSystem.B.dylib
    ln -sf libSystem.B.dylib libSystem.dylib

    # 7) Link final dylibs - INCLUDE all_stubs.o DIRECTLY
    FRAMEWORKS="-framework Foundation -framework CoreFoundation -framework CFNetwork -framework UIKit -framework AVFoundation -framework CoreMedia -framework MediaPlayer -framework SystemConfiguration -framework Security -liconv -lxml2 -lz -lobjc"

    clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib -L. -isysroot "$SDK" -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7.o all_stubs.armv7.o /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate libSystem.B.dylib $FRAMEWORKS
    clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib -L. -isysroot "$SDK" -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7s.dylib YTNinePlaybackFix.armv7s.o all_stubs.armv7s.o /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate libSystem.B.dylib $FRAMEWORKS

    # 8) Universal + sign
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