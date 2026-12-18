#!/bin/sh
set -e
cd /var/tmp/ytn_build
SDK="/var/mobile/iPhoneOS9.3.sdk"

# Undefined symbols, deduplicated
nm -u YTNinePlaybackFix.armv7.o YTNinePlaybackFix.armv7s.o | sed 's/^ *//' | cut -d' ' -f2 | sort -u > /tmp/undefs.txt

# Generate stubs
: > all_stubs.c
while IFS= read -r sym; do
    [ -z "$sym" ] && continue
    case "$sym" in
        _OBJC_CLASS_$_*|_OBJC_METACLASS_$_*)
            cname="${sym#_}"; echo "void *$cname = 0;" >> all_stubs.c ;;
        _NSDefaultRunLoopMode|_kCMTimeZero)
            cname="${sym#_}"; echo "void *$cname = 0;" >> all_stubs.c ;;
        ___*)
            cname="${sym#_}"; echo "void $cname(void) __asm__(\"$sym\"); void $cname(void) {}" >> all_stubs.c ;;
        __*)
            cname="${sym#_}"; echo "void $cname(void) __asm__(\"$sym\"); void $cname(void) {}" >> all_stubs.c ;;
        _*)
            cname="${sym#_}"; echo "void $cname(void) {}" >> all_stubs.c ;;
    esac
done < /tmp/undefs.txt

# dyld_stub_binder
cat >> all_stubs.c << 'ENDBINDER'
void ytn_stub_binder(void) __asm__("dyld_stub_binder");
void ytn_stub_binder(void) {}
ENDBINDER

# Compile stubs both arches
clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -isysroot "$SDK" -c all_stubs.c -o all_stubs.armv7.o
clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -isysroot "$SDK" -c all_stubs.c -o all_stubs.armv7s.o

# libSystem.B stub dylibs
clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib -nostdlib -install_name /usr/lib/libSystem.B.dylib -o libSystem.B.armv7.dylib all_stubs.armv7.o
clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib -nostdlib -install_name /usr/lib/libSystem.B.dylib -o libSystem.B.armv7s.dylib all_stubs.armv7s.o
lipo -create libSystem.B.armv7.dylib libSystem.B.armv7s.dylib -output libSystem.B.dylib
ln -sf libSystem.B.dylib libSystem.dylib

# Link final dylibs
clang -target armv7-apple-ios6.0 -arch armv7 -miphoneos-version-min=6.0 -dynamiclib -L. -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7.o /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate libSystem.B.dylib
clang -target armv7s-apple-ios6.0 -arch armv7s -miphoneos-version-min=6.0 -dynamiclib -L. -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib -o YTNinePlaybackFix.armv7s.dylib YTNinePlaybackFix.armv7s.o /Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate libSystem.B.dylib

# Universal + sign
lipo -create YTNinePlaybackFix.armv7.dylib YTNinePlaybackFix.armv7s.dylib -output YTNinePlaybackFix.dylib
ldid -S YTNinePlaybackFix.dylib

# Copy to persistent location
cp YTNinePlaybackFix.dylib /var/tmp/YTNinePlaybackFix_v14.dylib
cp YTNinePlaybackFix.dylib /tmp/YTNinePlaybackFix_v14.dylib

echo "BUILD_COMPLETE"
