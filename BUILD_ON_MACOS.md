# Build YTNinePlaybackFix v1.0.17 on macOS

## Prerequisites
- macOS with Xcode 8.3.3 or 9.x (last versions supporting iOS 9.3 SDK)
- iPhoneOS 9.3 SDK (included in Xcode 8.3.3)
- Command Line Tools

## Source
- `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` — v1.0.17 source with synchronous constructor fix (0 comments, balanced braces)

## Build Commands (run on macOS)

```bash
# Set up paths
export SDKROOT=/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS9.3.sdk
export TARGET=armv7-apple-ios6.0
export TARGET2=armv7s-apple-ios6.0
export MIN_VERSION=6.0
export CS=/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate
export BUILD_DIR=/tmp/ytn_build_v17
export SRC=/path/to/YTNinePlaybackFix.m

mkdir -p "$BUILD_DIR"

# 1) Compile for armv7
xcrun clang -target $TARGET -arch armv7 -miphoneos-version-min=$MIN_VERSION -isysroot "$SDKROOT" \
    -c "$SRC" -o "$BUILD_DIR/YTNinePlaybackFix.armv7.o"

# 2) Compile for armv7s
xcrun clang -target $TARGET2 -arch armv7s -miphoneos-version-min=$MIN_VERSION -isysroot "$SDKROOT" \
    -c "$SRC" -o "$BUILD_DIR/YTNinePlaybackFix.armv7s.o"

# 3) Link armv7 (original build.sh style)
xcrun clang -target $TARGET -arch armv7 -miphoneos-version-min=$MIN_VERSION -isysroot "$SDKROOT" -dynamiclib \
    -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib \
    -o "$BUILD_DIR/YTNinePlaybackFix.armv7.dylib" \
    "$BUILD_DIR/YTNinePlaybackFix.armv7.o" \
    -framework Foundation -framework CoreFoundation -framework UIKit \
    -framework AVFoundation -framework CoreMedia -framework MediaPlayer \
    -framework SystemConfiguration -framework CFNetwork -framework Security \
    -lobjc \
    "$CS"

# 4) Link armv7s
xcrun clang -target $TARGET2 -arch armv7s -miphoneos-version-min=$MIN_VERSION -isysroot "$SDKROOT" -dynamiclib \
    -install_name /Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib \
    -o "$BUILD_DIR/YTNinePlaybackFix.armv7s.dylib" \
    "$BUILD_DIR/YTNinePlaybackFix.armv7s.o" \
    -framework Foundation -framework CoreFoundation -framework UIKit \
    -framework AVFoundation -framework CoreMedia -framework MediaPlayer \
    -framework SystemConfiguration -framework CFNetwork -framework Security \
    -lobjc \
    "$CS"

# 5) Create universal binary
lipo -create "$BUILD_DIR/YTNinePlaybackFix.armv7.dylib" "$BUILD_DIR/YTNinePlaybackFix.armv7s.dylib" \
    -output "$BUILD_DIR/YTNinePlaybackFix.dylib"

# 6) Sign with ldid
ldid -S "$BUILD_DIR/YTNinePlaybackFix.dylib"

# 7) Verify
lipo -info "$BUILD_DIR/YTNinePlaybackFix.dylib"
otool -L "$BUILD_DIR/YTNinePlaybackFix.dylib"
codesign -dv "$BUILD_DIR/YTNinePlaybackFix.dylib"
```

## Package .deb

```bash
# Create package structure
PKG_DIR=/tmp/ytn_pkg
mkdir -p "$PKG_DIR/DEBIAN"
mkdir -p "$PKG_DIR/Library/MobileSubstrate/DynamicLibraries"

# Copy dylib
cp "$BUILD_DIR/YTNinePlaybackFix.dylib" "$PKG_DIR/Library/MobileSubstrate/DynamicLibraries/"
chmod 755 "$PKG_DIR/Library/MobileSubstrate/DynamicLibraries/YTNinePlaybackFix.dylib"

# Create control file
cat > "$PKG_DIR/DEBIAN/control" << 'EOF'
Package: com.nir.ytnineplaybackfix
Name: YTNinePlaybackFix
Version: 1.0.17
Architecture: iphoneos-arm
Maintainer: nir <nir@example.com>
Description: YTNine playback fix with bot-wall/cold-start fixes
Depends: mobilesubstrate, firmware (>= 6.0)
EOF

# Create postinst
cat > "$PKG_DIR/DEBIAN/postinst" << 'EOF'
#!/bin/sh
killall -TERM YTNine 2>/dev/null || true
exit 0
EOF
chmod 755 "$PKG_DIR/DEBIAN/postinst"

# Build .deb
dpkg-deb -b "$PKG_DIR" "/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb"

# Verify
dpkg-deb -I "/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb"
dpkg-deb -c "/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb"
```

## Install on Devices

```bash
# iPhone 4 (USB)
scp /tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb root@192.168.2.7:/var/tmp/
ssh root@192.168.2.7 "dpkg -i /var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb && rm /var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb"

# iPhone 5c (port 2223)
scp -P 2223 /tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb root@192.168.2.7:/var/tmp/
ssh -p 2223 root@192.168.2.7 "dpkg -i /var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb && rm /var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb"

# iPad 2 (port 2222)
scp -P 2222 /tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb root@192.168.2.7:/var/tmp/
ssh -p 2222 root@192.168.2.7 "dpkg -i /var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb && rm /var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb"
```

## Validate

```bash
# On each device:
su mobile -c "uiopen ytnine://watch?v=rJxhTlrtZZI"
sleep 3
cat /var/mobile/ytnine_fix.log
# Should show: "ready: tracks=2"
```

## Git Tag & Push

```bash
cd /home/nir/Descargas/YTNinePlaybackFix
git add YTNinePlaybackFix.m
git commit -m "v1.0.17: synchronous constructor fix + bot-wall/cold-start fixes"
git tag v1.0.17
git push origin main
git push origin v1.0.17
# Use /home/nir/.github_token for auth
```

## Key Source Changes in v1.0.17
- Constructor reverted to synchronous style (matching v1.0.12): `@autoreleasepool`, bundle ID check, process verification, immediate `YTNInstallHooks()`
- `YTNEnsureFreshVisitorSync` for bot-wall bypass
- Auto-retry on `LOGIN_REQUIRED` / empty `streamingData`
- Consistent ANDROID headers across all requests
- Idempotent swizzling with `YTNHookedMethods` set