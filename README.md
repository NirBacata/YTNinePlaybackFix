# YTNinePlaybackFix

Substrate tweak for **YTNine 1.4** (`com.himais0giiiin.ytnine`) on legacy iOS.

## What it does

- Refreshes anonymous YouTube `visitorData` for `/youtubei/v1/player` when the stored value is missing/expired (refreshes on first 400 `FAILED_PRECONDITION` / missing visitor, then retries).
- Normalizes `/youtubei/v1/player` requests to a VISIONOS-shaped client (`clientName VISIONOS`, `clientVersion 1.02`, `RealityDevice14,1`, `visionOS 1.0.2.21O209`) and rewrites `youtubei.googleapis.com` to `www.youtube.com` (the 0.4.3 working path).
- Runs a self-fetch (VISIONOS, then ANDROID) and injects a usable response back into YTNine's `dataTask` completion when YouTube returns playable formats, bypassing YTNine's own session/cookie path.
- Builds a local split-track HLS manifest on `127.0.0.1:8888` (legacy `#EXT-X-VERSION:4` for iOS 6/7) and redirects video/audio segment routes to the original googlevideo URLs (adding `cver=1.02`), so AVPlayer can play without mpv/m4v muxing.

## Release (v1.0.23)

- Version: `1.0.23`
- Package: `com.nir.ytnineplaybackfix_1.0.23_iphoneos-arm.deb`
- Dylib SHA-256: `0b8994deadac474e9c3bf4ad3b8b3f3a3643b21e7d846bc387d6726cd6a71480`
- Deb SHA-256: `9ed43feed31331203f44e2bd2d8f916251eb2a6e8911aa57656ed23f1b94b193`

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
dpkg -i com.nir.ytnineplaybackfix_1.0.23_iphoneos-arm.deb
killall -TERM YTNine
```

On low-storage devices (iPhone 4/5c, ~42 MB free on `/`): copy the `.deb` to `/var/tmp/`, install with `dpkg -i /var/tmp/<name>.deb`, then delete the `.deb` immediately.

## Validation (2026-12-21)

- iPhone 4 (iOS 7.1.2, `192.168.2.7`, VISIONOS self-fetch): `YTNinePlaybackFix 1.0.23 loaded`, VISIONOS `playability=OK` (self-fetch), `ready: tracks=2`, local master/video/audio playlists served, HLS uses real duration (`TARGETDURATION=1413`, `EXTINF:1412.433`) and real byte-length BYTERANGE for iOS 10+, the injected `itag 18` format now clones a real format (full metadata + audio fields + `approxDurationMs`), process stayed alive (no crash, `killall -TERM` after ~70s). Confirmed with screen unlocked / "Never" auto-lock.
- iPad 2 (iOS 9.3.5, `192.168.2.4`): still blocked by YouTube bot-wall (`LOGIN_REQUIRED`) on the iOS 9 TLS stack; signed-in session-header fallback does not overcome the TLS-fingerprint gate (same as reference 0.4.3). Local HLS injection path still exercised in logs.
- iPhone 5c (iOS 10.3.4): not reachable in this validation pass; no new install/log captured.

## Compatibility notes

- **Conflict (iOS 7, confirmed):** `TubeReplacerGoogle` and `UserAgentChanger` injecting into YTNine caused a reproducible SIGSEGV in YTNine's main runloop during playback start. Fix: exclude `com.himais0giiiin.ytnine` from their MobileSubstrate filters (e.g. restrict `UserAgentChanger` to `com.apple.mobilesafari` bundles only). `TubeReplacerGoogle` targets `com.google.ios.youtube*` bundles and does not target YTNine.
- iOS 9/10 anonymous VISIONOS bypass is currently blocked by YouTube bot-wall on those TLS stacks; iOS 7.1.2 works.

## Notes

- No hardcoded credentials in source.
- Real log: `/var/mobile/ytnine_fix.log` (unified). Temp debug log may also appear under `NSTemporaryDirectory()`.
- Do not print tokens/cookies/visitorData from logs when sharing diagnostics.
