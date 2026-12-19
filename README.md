# YTNinePlaybackFix

MobileSubstrate tweak for YTNine (`com.himais0giiiin.ytnine`) that restores
reliable video playback on legacy iOS versions.

Maintained by [NirBacata](https://github.com/NirBacata).

## What it fixes

- Switching videos kept playing the previous one: the media cache is isolated
  per `videoId` and stale results are discarded.
- Auto-dubbed audio was selected instead of the original track: the itag 140
  audio format is scored by track metadata and the `acont` URL tag
  (`original`/`dub`/`descriptive`), preferring the original audio.
- Playback on old iOS: media is served from a local loopback HLS server
  (`127.0.0.1`, ephemeral port) fed by VISIONOS client URLs.
  - iOS < 10: itag 134+140 are remuxed to MPEG-TS (H.264 with AUD NALs,
    AAC ADTS).
  - iOS >= 10: HLS v7 byte-range playlists built from `initRange`/`sidx`,
    with the MPEG-TS remuxer as fallback.
- iOS 9.3.5 googlevideo 403/range failures: on 403 the tweak renews the
  `visitorData` and retries the affected range so playback continues.
- A strict bundle-id gate in the constructor plus a filter plist limit
  injection to YTNine only.
- Idempotent swizzling: the direct `YTHTTPTask` hook and the `NSURLConnection`
  delegate hook can no longer overwrite the saved original IMP with the hook
  itself. This avoids the iOS 6.1.4 stack overflow when the same delegate class
  is hooked more than once.

## Compatibility (verified)

- iOS 6.1.4 — iPhone 5 / iPhone5,1 armv7s (idempotent hook fix, no delegate re-swizzle recursion)
- iOS 7.1.2 — iPhone 4 (MPEG-TS local HLS path, VISIONOS client, hardware A4 limit)
- iOS 9.3.5 — iPad 2 (MPEG-TS local HLS path, 403/visitor renewal, bot-wall bypass, VISIONOS client)
- iOS 10.3.4 — iPhone 5c (HLS v7 byte-range local path, VISIONOS client)

## Requirements

- YTNine (`com.himais0giiiin.ytnine`) with MobileSubstrate on an
  armv7/armv7s device, iOS 6.0 or later.
- To build: a legacy iOS toolchain/SDK supporting armv7, plus `ldid` and
  `dpkg-deb`.

## Build

```sh
./build.sh
```

Produces `build/YTNinePlaybackFix.dylib` (universal armv7+armv7s, signed
with `ldid -S`) and `build/com.nir.ytnineplaybackfix_1.0.21_iphoneos-arm.deb`.

## Install

Install the `.deb` from Zebra/Cydia or with `dpkg -i` on the device, or copy
`YTNinePlaybackFix.dylib` and `YTNinePlaybackFix.plist` to
`/Library/MobileSubstrate/DynamicLibraries/` and restart YTNine.

Diagnostics are written to `/var/mobile/ytnine_fix.log` on the device.

## Repository

https://github.com/NirBacata/YTNinePlaybackFix
