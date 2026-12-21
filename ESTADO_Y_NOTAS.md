# YTNinePlaybackFix - estado y notas

## Contexto

- Proyecto: `/home/nir/Descargas/YTNinePlaybackFix`
- Paquete: `com.nir.ytnineplaybackfix`
- Version actual: `1.0.23`
- Target: `com.himais0giiiin.ytnine` 1.4 en iOS 7-10 (armv7/armv7s)
- Artefacto release: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.23_iphoneos-arm.deb`
- Dylib SHA-256: `0b8994deadac474e9c3bf4ad3b8b3f3a3643b21e7d846bc387d6726cd6a71480`
- Deb SHA-256: `9ed43feed31331203f44e2bd2d8f916251eb2a6e8911aa57656ed23f1b94b193`

## Que hace v1.0.23

- V1.0.22 plus: reemplaza hardcode `36000`/`3600000000` por duracion real (`lengthSeconds` / `approxDurationMs`) y `contentLength` real en `YTNWriteHLSForVideo` (`#EXT-X-TARGETDURATION:%d`, `#EXTINF:%.3f`, `#EXT-X-BYTERANGE:%lld@0`).
- Inyectado `itag 18` clona un formato real (`f134 mutableCopy`) conservando todos los metadatos del parser de YTNine (`mimeType`, `width`, `height`, `quality`, `qualityLabel`, `audioQuality`, `audioSampleRate`, `audioChannels`, `fps`, `projectionType`, `approxDurationMs`), evitando SIGSEGV por diccionario incompleto.
- Reordenar `/ytn_<id>/video` y `/ytn_<id>/audio` routes antes del chequeo genérico 403 en servidor HLS local.
- iPad 2 fallback autenticado: copia `Authorization`, `Cookie`, `X-Goog-AuthUser`, `X-Goog-PageId` de la request original de YTNine al retry de `www.youtube.com/youtubei/v1/player` (variantes `SESSION` y `SESSION IOS`), no supera el bot-wall de iOS 9 (reproducido con 0.4.3).
- `build_fixed.sh` y `build.sh` on-device: `-nostdlib -Wl,-undefined,dynamic_lookup`, universal `armv7+armv7s`, `ldid -S`.
- Empaquetado: `ar` (debian-binary/control.tar.gz/data.tar.gz), owner 0:0, dylib 0755, plist 0644.

- Normaliza `/youtubei/v1/player` al shape VISIONOS que funciona en 0.4.3 (`clientName VISIONOS`, `clientVersion 1.02`, `deviceMake Apple`, `deviceModel RealityDevice14,1`, `osName visionOS`, `osVersion 1.0.2.21O209`, `hl es`, `gl CO`, `html5Preference HTML5_PREF_WANTS`) y reescribe `youtubei.googleapis.com` -> `www.youtube.com`.
- Self-fetch propio (VISIONOS y fallback ANDROID) a `https://www.youtube.com/youtubei/v1/player?prettyPrint=false`; si la respuesta trae 134/140, se inyecta directo en el completion de `dataTask` de YTNine (bypass del jar de cookies/sesion de YTNine).
- Servidor HLS local en `127.0.0.1:8888` (multi-hilo, timeouts de socket) que sirve manifests `.m3u8` desde `/tmp` y redirige `/video` y `/audio` con `302` al googlevideo original agregando `cver=1.02` (paridad con 0.4.3). Manifest legacy `#EXT-X-VERSION:4` para iOS 6/7.
- Refresco de `visitorData` anonimo cuando falta/queda corto (y ante 400/FAILED_PRECONDITION).
- Log unificado en `/var/mobile/ytnine_fix.log` (tambien puede existir log temporal en `NSTemporaryDirectory()`); no imprime tokens/cookies/visitorData.

## Build (validado)

- Compilacion on-device en iPhone 4 (iOS 7.1.2, clang + iPhoneOS9.3.sdk). Fix critico de link: `-nostdlib -Wl,-undefined,dynamic_lookup` (NO enlazar un objeto de stubs dentro del dylib; eso hacia que `fopen`/`NSBundle`/etc. resolvieran a stubs vacios y el tweak "no cargaba"). Constructor: `__attribute__((constructor)) static void YTNConstructor(void)` con `__mod_init_func` presente.
- Empaquetado: `ar` (debian-binary/control.tar.gz/data.tar.gz), owner 0:0, dylib 0755, plist 0644.

## Validacion 2026-12-21

### iPhone 4 (iOS 7.1.2, `192.168.2.7`, armv7)
- Instalado dylib final (`0b8994de...`) y validado con `uiopen ytnine://watch?v=rJxhTlrtZZI`, pantalla desbloqueada / auto-lock "Nunca".
- Log: `YTNinePlaybackFix 1.0.23 loaded`, VISIONOS self-fetch `http=200 playability=OK`, `ready: tracks=2`, `injected local HLS as itag 18`, `wrote local HLS master=... dur=1412.433`, server `GET ytn_rJxhTlrtZZI_master.m3u8 -> 282 bytes`, `GET ...video.m3u8 -> 178 bytes`, `GET ...audio.m3u8 -> 178 bytes`. Proceso vivo tras ~70s (sin crash). `killall -TERM YTNine` aplicado para cierre.
- M3U8 video: `#EXT-X-VERSION:4`, `#EXT-X-TARGETDURATION:1413`, `#EXTINF:1412.433`, `#EXT-X-BYTERANGE:90848231@0`.
- Hallazgo de conflicto (causa del SIGSEGV previo en main runloop): `TubeReplacerGoogle` y `UserAgentChanger` inyectaban en YTNine. Se restauraron pero se excluyo `com.himais0giiiin.ytnine`. Con la exclusion, el crash desaparece.

### iPad 2 (iOS 9.3.5, `192.168.2.4`, WiFi)
- `.deb` instalado (`dpkg -i` desde `/var/tmp/`, .deb borrado). Dylib SHA-256 verificado (`0b8994de...`).
- Log: tweak carga y hooks activos, pero self-fetch VISIONOS/ANDROID/SSESSION/SSESSION IOS devuelven `playability=LOGIN_REQUIRED`. Se loguea `session headers auth=NO cookie=NO authuser=NO pageid=NO` (y headers copiados al retry), fallback autenticado no supera el bot-wall de iOS 9 (reproducido con 0.4.3). Local HLS path se ejecuta en logs (`ready: tracks=2`, server GETs).

### iPhone 5c (iOS 10.3.4)
- No alcanzable por Wi-Fi/USB en esta pasada. Sin instalacion/validacion nueva en este cierre.

## Estado de cierre

- iPhone 4: VALIDADO (carga + VISIONOS playability=OK + ready: tracks=2 + duracion real + estable, sin crash, con exclusion de tweaks conflictivos).
- iPad 2: BLOQUEADO por bot-wall LOGIN_REQUIRED de YouTube sobre TLS iOS 9 (reproducido tambien con 0.4.3). Fuera del alcance seguro de este parche minimo.
- iPhone 5c: PENDIENTE (sin acceso estable en esta pasada).

## Notas operativas

- No imprimir tokens/cookies/visitorData ni `/home/nir/.github_token`.
- No `killall -9` / no reinicios en frio; usar `killall -TERM YTNine`.
- iPhone 4/5c: instalar con `dpkg -i` desde `/var/tmp/` y borrar el `.deb` al terminar (espacio en `/` limitado).
