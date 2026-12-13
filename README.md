# YTNinePlaybackFix

MobileSubstrate tweak for YTNine (`com.himais0giiiin.ytnine`) that restores
reliable video playback on legacy iOS versions.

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
- A strict bundle-id gate in the constructor plus a filter plist limit
  injection to YTNine only.

## Requirements

- YTNine (`com.himais0giiiin.ytnine`) with MobileSubstrate on an
  armv7/armv7s device, iOS 6.0 or later (tested on iPhone 4 / iOS 7.1.2).
- To build: Xcode (or a legacy toolchain) with an iOS SDK that still
  supports armv7, plus `ldid` and `dpkg-deb`.

## Build

```sh
./build.sh
```

Produces `build/YTNinePlaybackFix.dylib` (universal armv7+armv7s, signed
with `ldid -S`) and `build/com.nir.ytnineplaybackfix_1.0.10_iphoneos-arm.deb`.

## Install

Install the `.deb` from Zebra/Cydia or with `dpkg -i` on the device, or copy
`YTNinePlaybackFix.dylib` and `YTNinePlaybackFix.plist` to
`/Library/MobileSubstrate/DynamicLibraries/` and restart YTNine.

Diagnostics are written to `/var/mobile/ytnine_fix.log` on the device.
