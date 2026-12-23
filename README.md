# YTNinePlaybackFix

Substrate tweak for **YTNine 1.4** (`com.himais0giiiin.ytnine`) on legacy iOS.

## What it does

- Refreshes anonymous YouTube `visitorData` for `/youtubei/v1/player` when the stored value is missing/expired (refreshes on first 400 `FAILED_PRECONDITION` / missing visitor, then retries).
- Normalizes `/youtubei/v1/player` requests to a VISIONOS-shaped client (`clientName VISIONOS`, `clientVersion 1.02`, `RealityDevice14,1`, `visionOS 1.0.2.21O209`) and rewrites `youtubei.googleapis.com` to `www.youtube.com` (the 0.4.3 working path).
- Runs a self-fetch (VISIONOS, then ANDROID) and injects a usable response back into YTNine's `dataTask` completion when YouTube returns playable formats, bypassing YTNine's own session/cookie path.
- Builds a local split-track HLS manifest on `127.0.0.1:8888` (legacy `#EXT-X-VERSION:4` for iOS 6/7) and redirects video/audio segment routes to the original googlevideo URLs (adding `cver=1.02`), so AVPlayer can play without mpv/m4v muxing.

## Release (v1.0.27)

- Version: `1.0.27`
- Package: `com.nir.ytnineplaybackfix_1.0.27_iphoneos-arm.deb`
- Dylib SHA-256: `be682efed9f77ff9e22f999b4110ca6076680329dbef3841e16a393ff59ccf70`
- Deb SHA-256: `fbc41f76b235a176f42091b8204e287cd0c2cf85d000619074f4bb9662a359b2`

**Key changes in v1.0.27:**
- **Native MPEG-TS HLS for iOS 6-9**: Ported the MPEG-TS segment conversion mechanism from the reference `0.4.3-IOS6` implementation. Converts fMP4 segments (itag 134/140) to MPEG-TS containers with ADTS audio headers and AnnexB H.264 NAL units, enabling native AVPlayer playback on iOS 6/7 without fMP4 crashes.
- **Reference implementation analysis**: Deep reverse-engineered `YTNinePlaybackFix_0.4.3` (fMP4 byte-range) and `YTNinePlaybackFix_0.4.3-IOS6` (MPEG-TS conversion) to extract the native playback mechanism for iOS 6/7.
- **MPEG-TS generation**: Implements PAT/PMT/PES packet generation, ADTS AAC headers, AnnexB NAL conversion, and fMP4 box parsing (moof/traf/tfdt/tfhd/trun/mdat).
- **iOS 10+ compatibility**: Retains fMP4 byte-range HLS (`#EXT-X-VERSION:7` with `BYTERANGE`) for iOS 10+, falls back to MPEG-TS for iOS < 10.
- **IOS-first fallback**: For iOS < 10, tries IOS client (mode 4) first to catch the clean HTTP 200 slot for native itag 18 progressive MP4.
- **HTTP 400 fix for IOS client**: Valid client config (iPhone14,2 + iOS 16.6 + clientVersion 20.10.4 + experimentIds/experimentsToken).
- **MWEB (mode 5) and WEB (mode 6)** fallback clients added.
- **Crash prevention**: Skips fMP4 split-HLS injection on iOS < 10 when no native itag 18 or hlsManifestUrl.
- **Clean code**: 0 comments outside strings, balanced braces, universal `armv7+armv7s`, `-nostdlib -Wl,-undefined,dynamic_lookup`, `ldid -S` signed.

## Release (v1.0.26)

- Version: `1.0.25`
- Package: `com.nir.ytnineplaybackfix_1.0.25_iphoneos-arm.deb`
- Dylib SHA-256: `4425244cbd537d56f3acf4cc2fe4c323e9c85d00930dd09bf605c007872c3f6d`
- Deb SHA-256: `9f0b553692788624a7b5f2f96542f8ad606e569ee554b0a083d427e36150516b`

## v1.0.25

Objetivo: corregir en iPhone 4 (iOS 7.1.2) el fallo de reproducción de v1.0.24 donde aparecía "No se ha podido completar la operación" sin crash.

Cambios implementados:
- Reemplaza la respuesta `302 Found` de `/ytn_<id>/video` y `/ytn_<id>/audio` por un proxy HTTP/S de streaming directo hacia `googlevideo` (socket/TLS propio, sin buffer completo en RAM, `@autoreleasepool` por bloque).
- Reenvía `Range` del cliente y `User-Agent` compatible, fuerza `cver=1.02`, y responde al cliente con `206/200` copiando `Content-Type`/`Content-Length`/`Content-Range`/`Accept-Ranges: bytes`.
- Sigue redirects `301/302/303/307/308` de googlevideo (observado un `302` intermedio del upstream durante validación).
- Mantiene selección A4-compatible: `video/mp4` + `avc1` y `audio/mp4` + `mp4a` (itag 140), sin `vp9/av01/opus`.
- Persiste las URLs de stream en `/tmp/ytn_<id>_v.url`/`_a.url` para que el hilo del servidor local las lea aunque cambie el estado en memoria; logging de proxy (`connect/tls/resp/redirect/progress/done/bytes`).

Estado de validación (iPhone 4, iOS 7.1.2, `rJxhTlrtZZI`):
- Build on-device OK (universal `armv7+armv7s`, `-nostdlib -Wl,-undefined,dynamic_lookup`, firmado con `ldid -S`).
- Instalado vía `dpkg -i` desde `/var/tmp/` (deb borrado al instante); sin nuevos `.crash` de YTNine en `CrashReporter`.
- Log confirma: AVPlayer pide `/video` y `/audio`; proxy conecta por TLS a googlevideo, recibe `200` con `Content-Type`/`Content-Length` correctos (`video/mp4` ~90.8 MB, `audio/mp4` ~22.9 MB) y transmite bytes al cliente (`proxy client closed ... bytes=...`). Se observó y manejó un `302` intermedio del upstream.

SHA-256 (build v1.0.25 final):
- `YTNinePlaybackFix.dylib`: `4425244cbd537d56f3acf4cc2fe4c323e9c85d00930dd09bf605c007872c3f6d`
- `com.nir.ytnineplaybackfix_1.0.25_iphoneos-arm.deb`: `9f0b553692788624a7b5f2f96542f8ad606e569ee554b0a083d427e36150516b`

### What changed in v1.0.24

- Fixed `EXC_BAD_ACCESS (SIGSEGV)` on Thread 12 (`YTNLocalHLSClientThread`): `YTNMarkActiveVideo` stored an autoreleased copy into the static global `YTNLastVideoID` (dangling pointer after pool drain); it now retains the copy and releases the previous value.
- Added `@autoreleasepool` to the HLS client thread and to `YTNFixLog` (both run on pthreads without a pool; leaked autoreleased objects in iOS 7's nano allocator produced poisoned pointers).
- Hardware-codec safety in `YTNFindFormatForItag`: itag 140 requires `audio/mp4` + `mp4a` (never opus), itag 134 requires `video/mp4` + `avc1` (never vp9/av01).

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
dpkg -i com.nir.ytnineplaybackfix_1.0.24_iphoneos-arm.deb
killall -TERM YTNine
```

On low-storage devices (iPhone 4/5c, ~42 MB free on `/`): copy the `.deb` to `/var/tmp/`, install with `dpkg -i /var/tmp/<name>.deb`, then delete the `.deb` immediately.

## Validation (2026-12-21, v1.0.24)

- iPhone 4 (iOS 7.1.2, `192.168.2.7`): `YTNinePlaybackFix 1.0.24 loaded`, repeated VISIONOS self-fetch `playability=OK`, `wrote local HLS master dur=1412.433`, `injected local HLS as itag 18`, `ready: tracks=2` on every player request, playlists served (`master -> 282 B`, `video/audio -> 178 B`), rewrite-guard active (`local HLS already prepared, skipping rewrite`). Process stayed alive for the full 75 s run (`killall -TERM` found it), **zero new crash reports** in `CrashReporter`.
- iPad 2 (iOS 9.3.5): still blocked by YouTube bot-wall (`LOGIN_REQUIRED`) on the iOS 9 TLS stack; signed-in session-header fallback does not overcome the TLS-fingerprint gate (same as reference 0.4.3).
- iPhone 5c (iOS 10.3.4): not reachable in this validation pass.

## Compatibility notes

- **Conflict (iOS 7, confirmed):** `TubeReplacerGoogle` and `UserAgentChanger` injecting into YTNine caused a reproducible SIGSEGV in YTNine's main runloop during playback start. Fix: exclude `com.himais0giiiin.ytnine` from their MobileSubstrate filters (e.g. restrict `UserAgentChanger` to `com.apple.mobilesafari` bundles only). `TubeReplacerGoogle` targets `com.google.ios.youtube*` bundles and does not target YTNine.
- iOS 9/10 anonymous VISIONOS bypass is currently blocked by YouTube bot-wall on those TLS stacks; iOS 7.1.2 works.

## Notes

- No hardcoded credentials in source.
- Real log: `/var/mobile/ytnine_fix.log` (unified). Temp debug log may also appear under `NSTemporaryDirectory()`.
- Do not print tokens/cookies/visitorData from logs when sharing diagnostics.
