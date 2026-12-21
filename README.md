# YTNinePlaybackFix

Substrate tweak for **YTNine 1.4** (`com.himais0giiiin.ytnine`) on legacy iOS.

## What it does

- Refreshes anonymous YouTube `visitorData` for `/youtubei/v1/player` when the stored value is missing/expired (refreshes on first 400 `FAILED_PRECONDITION` / missing visitor, then retries).
- Normalizes `/youtubei/v1/player` requests to a VISIONOS-shaped client (`clientName VISIONOS`, `clientVersion 1.02`, `RealityDevice14,1`, `visionOS 1.0.2.21O209`) and rewrites `youtubei.googleapis.com` to `www.youtube.com` (the 0.4.3 working path).
- Runs a self-fetch (VISIONOS, then ANDROID) and injects a usable response back into YTNine's `dataTask` completion when YouTube returns playable formats, bypassing YTNine's own session/cookie path.
- Builds a local split-track HLS manifest on `127.0.0.1:8888` (legacy `#EXT-X-VERSION:4` for iOS 6/7) and redirects video/audio segment routes to the original googlevideo URLs (adding `cver=1.02`), so AVPlayer can play without mpv/m4v muxing.

## Release (v1.0.22)

- Version: `1.0.22`
- Package: `com.nir.ytnineplaybackfix_1.0.22_iphoneos-arm.deb`
- Dylib SHA-256: `8b2bdd0e1da5f6b49ccc6c4ced76b90c18196f909818c8ebdd89f4c5e009d388`
- Deb SHA-256: `cc43591ac2a43ff13e83be2d8617fb10dbaf4ab3fea2a0f4fc48f39687d0eec4`

## Build

On-device (iPhone 4 / iOS 9.3 SDK, the validated path):

```sh
# on the device (see build_fixed.sh / build.sh ondevice)
./build.sh ondevice
```

macOS cross-compile (toolchain-dependent):

```sh
./build.sh macos
```

## Install

```sh
dpkg -i com.nir.ytnineplaybackfix_1.0.22_iphoneos-arm.deb
killall -TERM YTNine
```

On low-storage devices (iPhone 4/5c, ~42 MB free on `/`): copy the `.deb` to `/var/tmp/`, install with `dpkg -i /var/tmp/<name>.deb`, then delete the `.deb` immediately.

## Validation (2026-12-20)

- iPhone 4 (iOS 7.1.2, `iphone4-wifi`, VISIONOS self-fetch): `YTNinePlaybackFix 1.0.22 loaded`, VISIONOS `playability=OK` (self-fetch), `ready: tracks=2`, local master/video/audio playlists served, process stayed alive (no crash, `killall -TERM` after ~55s). Confirmed with screen unlocked / "Never" auto-lock.
- iPad 2 (iOS 9.3.5, WiFi): tweak loads, VISIONOS/ANDROID self-fetch executes, but YouTube returns `LOGIN_REQUIRED` ("Sign in to confirm you're not a bot") even with a signed-in YTNine session on this iOS 9 TLS stack. The reference 0.4.3 fails the same way on iOS 9 in 2026; this is a YouTube/TLS-fingerprint gate, not a request-body issue. iOS 7.1.2 (tlsfix) passes the same VISIONOS path.
- iPhone 5c (iOS 10.3.4): USB not enumerated during this validation pass; no new install/log captured.

## Compatibility notes

- **Conflict (iOS 7, confirmed):** `TubeReplacerGoogle` and `UserAgentChanger` injecting into YTNine caused a reproducible SIGSEGV in YTNine's main runloop during playback start. Fix: exclude `com.himais0giiiin.ytnine` from their MobileSubstrate filters (e.g. restrict `UserAgentChanger` to `com.apple.mobilesafari` bundles only). `TubeReplacerGoogle` targets `com.google.ios.youtube*` bundles and does not target YTNine.
- iOS 9/10 anonymous VISIONOS bypass is currently blocked by YouTube bot-wall on those TLS stacks; iOS 7.1.2 works.

## Notes

- No hardcoded credentials in source.
- Real log: `/var/mobile/ytnine_fix.log` (unified). Temp debug log may also appear under `NSTemporaryDirectory()`.
- Do not print tokens/cookies/visitorData from logs when sharing diagnostics.
