# YTNinePlaybackFix - estado y notas

## Contexto

- Proyecto: `/home/nir/Descargas/YTNinePlaybackFix`
- Paquete: `com.nir.ytnineplaybackfix`
- Version actual: `1.0.27`
- Target: `com.himais0giiiin.ytnine` 1.4 en iOS 6-10 (armv7/armv7s)
- Artefacto release: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.27_iphoneos-arm.deb`
- Dylib SHA-256: `be682efed9f77ff9e22f999b4110ca6076680329dbef3841e16a393ff59ccf70`
- Deb SHA-256: `fbc41f76b235a176f42091b8204e287cd0c2cf85d000619074f4bb9662a359b2`

## v1.0.27 (2026-12-22)

- **MPEG-TS nativo para iOS 6-9**: Portado el mecanismo de conversion fMP4 -> MPEG-TS del reference `0.4.3-IOS6`. Convierte segmentos fMP4 (itag 134/140) a contenedores MPEG-TS con headers ADTS AAC y NAL units AnnexB H.264, permitiendo reproduccion nativa en AVPlayer iOS 6/7 sin crashes por fMP4.
- **Analisis de implementaciones reference**: Reverse-engineering profundo de `0.4.3` (fMP4 byte-range) y `0.4.3-IOS6` (conversion MPEG-TS) para extraer el mecanismo de reproduccion nativa en iOS 6/7.
- **Generacion MPEG-TS**: Implementa generacion de paquetes PAT/PMT/PES, headers ADTS AAC, conversion NAL AnnexB, y parsing de boxes fMP4 (moof/traf/tfdt/tfhd/trun/mdat).
- **Compatibilidad iOS 10+**: Mantiene HLS byte-range fMP4 (`#EXT-X-VERSION:7` con `BYTERANGE`) para iOS 10+, cae a MPEG-TS para iOS < 10.
- **IOS-first fallback**: Para iOS < 10, intenta cliente IOS (modo 4) primero para capturar el slot HTTP 200 limpio para itag 18 nativo progresivo.
- **Correccion HTTP 400 en cliente IOS**: Config de cliente valida (`iPhone14,2` + iOS 16.6 + clientVersion 20.10.4 + `experimentIds`/`experimentsToken`).
- **Clientes MWEB (modo 5) y WEB (modo 6)** añadidos al fallback.
- **Prevencion de crash**: Salta inyeccion fMP4 split-HLS en iOS < 10 sin itag 18 nativo ni hlsManifestUrl.
- **0 crashes** en validacion iPhone 4 (iOS 7.1.2), build universal `armv7+armv7s`, `-nostdlib -Wl,-undefined,dynamic_lookup`, `ldid -S`.
- **Codigo limpio**: 0 comentarios fuera de strings, llaves balanceadas, build universal `armv7+armv7s`, `-nostdlib -Wl,-undefined,dynamic_lookup`, firmado `ldid -S`.

- **IOS-first fallback** para iOS < 10: en `YTNFetchAdaptiveAndInject` y `dataTask` hook, modo 4 (`IOS`) se intenta primero para quemar la unica peticion limpia en el cliente que devuelve itag 18 nativo; luego VISIONOS, ANDROID, MWEB, WEB.
- Correccion HTTP 400 en modo 4 (`IOS`): client config valida (`iPhone14,2` + iOS 16.6 + clientVersion 20.10.4 + `experimentIds`/`experimentsToken`).
- Clientes MWEB (modo 5) y WEB (modo 6) añadidos a la cadena de fallback.
- Prevencion de crash en iOS < 10: si ningun cliente devuelve itag 18 nativo ni `hlsManifestUrl`, se salta la inyeccion fMP4 split-HLS para evitar `SIGSEGV` de AVPlayer.
- 0 crashes en validacion 100s iPhone 4 (iOS 7.1.2), build universal `armv7+armv7s`, `-nostdlib -Wl,-undefined,dynamic_lookup`, `ldid -S`.

## v1.0.25 (2026-12-21)


## Que hace v1.0.25

- v1.0.24 plus: reemplaza `302 Found` en `/ytn_<id>/video` y `/ytn_<id>/audio` por proxy HTTP/S de streaming directo a googlevideo (socket/TLS propio, sin buffer completo en RAM, `@autoreleasepool` por bloque) para iOS 7.1.2 AVPlayer.
- Reenvía `Range` del cliente y `User-Agent` compatible, fuerza `cver=1.02`; responde `200/206` copiando `Content-Type`/`Content-Length`/`Content-Range`/`Accept-Ranges: bytes`.
- Sigue redirects `301/302/303/307/308` del upstream (observado `302` en validación).
- Persiste URLs de stream en `/tmp/ytn_<id>_v.url`/`_a.url` para que el hilo del servidor local las lea aunque cambie el estado en memoria.
- Mantiene A4-compatible: `video/mp4`+`avc1` (itag 134) y `audio/mp4`+`mp4a` (itag 140), sin `vp9/av01/opus`.

## Que hace v1.0.24

- v1.0.23 plus: corrige el `EXC_BAD_ACCESS (SIGSEGV)` de Thread 12 (`YTNLocalHLSClientThread`, `KERN_INVALID_ADDRESS at 0xb000000c`, pozo del allocator nano de iOS 7):
  - `YTNMarkActiveVideo` guardaba `[[videoId copy] autorelease]` en el global `YTNLastVideoID` (puntero colgante al drenar el pool); ahora usa `[[videoId copy] retain]` con release previo.
  - `@autoreleasepool` en `YTNLocalHLSClientThread` y en el cuerpo de `YTNFixLog` (hilos pthread sin pool filtraban cada objeto autoreleased del handler 302).
- Filtro de hardware en `YTNFindFormatForItag`: itag 140 exige `audio/mp4`+`mp4a` (nunca opus), itag 134 exige `video/mp4`+`avc1` (nunca vp9/av01) — paridad con el filtrado de 0.4.3.
- `approxDurationMs` del itag 18 inyectado se calcula via `[[NSNumber numberWithDouble:dur*1000.0] longLongValue]` para no generar el undef `___fixdfdi` (mantenemos el set de undefs identico al build v1.0.23 probado en carga).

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

## Validacion 2026-12-21 (v1.0.25)

### iPhone 4 (iOS 7.1.2, `192.168.2.7`, armv7)
- Instalado dylib final (`4425244c...`) via `dpkg -i` desde `/var/tmp/` (.deb borrado al instante).
- Log: `YTNinePlaybackFix 1.0.25 loaded`; self-fetch VISIONOS `playability=OK`; HLS local escrito (`dur=1412.433`, vlen=90848231, alen=22860439); `injected local HLS as itag 18`; `ready: tracks=2`; playlists servidas.
- AVPlayer pidió `/ytn_<id>/video` y `/ytn_<id>/audio`; el proxy conectó por TLS a googlevideo, respondió `200` con `Content-Type`/`Content-Length` correctos (`video/mp4` ~90.8 MB, `audio/mp4` ~22.9 MB) y transfirió bytes al cliente (`proxy client closed ... bytes=...`); se observó y manejó un `302` intermedio del upstream.
- 0 crash reports nuevos de YTNine en `CrashReporter` tras la corrida.
- Nota: una build intermedia mostró `server file-target bytes=0` por fallo de lectura de URLs persistidas; se corrigió leyendo con `NSData`+NSString/latin1 y se revalidó.

## Validacion 2026-12-21 (v1.0.24)

### iPhone 4 (iOS 7.1.2, `192.168.2.7`, armv7)
- Instalado dylib final (`6200a5b0...`) via `dpkg -i` desde `/var/tmp/` (.deb borrado al instante).
- Log: `YTNinePlaybackFix 1.0.24 loaded`; varias peticiones player seguidas con self-fetch VISIONOS `playability=OK`; `wrote local HLS master dur=1412.433`; `injected local HLS as itag 18`; `ready: tracks=2`; guard activo (`local HLS already prepared, skipping rewrite`); playlists servidas repetidamente (`master -> 282 B`, `video/audio -> 178 B`).
- Proceso vivo los 75 s completos (`killall -TERM` lo encontro al final) y **cero crash reports nuevos** en `CrashReporter`.
- M3U8 video: `#EXT-X-VERSION:4`, `#EXT-X-TARGETDURATION:1413`, `#EXTINF:1412.433`.
- Diagnostico del crash v1.0.23 (`YTNine_2026-12-21-143617_Hola.ips`): `EXC_BAD_ACCESS (SIGSEGV)`, `KERN_INVALID_ADDRESS at 0xb000000c`, Thread 12 = `YTNLocalHLSClientThread` -> `libobjc` (objc_msgSend sobre objeto liberado). Causa: global `YTNLastVideoID` con objeto autoreleased + hilos pthread sin autorelease pool. 0.4.3 tambien usa 302 + VERSION:7 + BYTERANGE en iOS 6/7 y filtra codecs igual, por lo que el 302 no era el problema.

### iPad 2 (iOS 9.3.5, `192.168.2.4`, WiFi)
- Sigue bloqueado por bot-wall `LOGIN_REQUIRED` de YouTube sobre TLS iOS 9 (con o sin fallback autenticado; reproducido tambien con 0.4.3).

### iPhone 5c (iOS 10.3.4)
- No alcanzable por Wi-Fi/USB en esta pasada.

## Estado de cierre

- iPhone 4: VALIDADO sin crashes (carga + VISIONOS playability=OK + ready: tracks=2 + duracion real + 0 crash reports en 75 s).
- iPad 2: BLOQUEADO por bot-wall de YouTube sobre TLS iOS 9 (fuera del alcance de este parche minimo).
- iPhone 5c: PENDIENTE (sin acceso estable en esta pasada).

## Notas operativas

- No imprimir tokens/cookies/visitorData ni `/home/nir/.github_token`.
- No `killall -9` / no reinicios en frio; usar `killall -TERM YTNine`.
- iPhone 4/5c: instalar con `dpkg -i` desde `/var/tmp/` y borrar el `.deb` al terminar (espacio en `/` limitado).
