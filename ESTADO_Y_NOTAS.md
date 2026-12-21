# YTNinePlaybackFix - estado y notas

## Contexto

- Proyecto: `/home/nir/Descargas/YTNinePlaybackFix`
- Paquete: `com.nir.ytnineplaybackfix`
- Version actual: `1.0.22`
- Target: `com.himais0giiiin.ytnine` 1.4 en iOS 7-10 (armv7/armv7s)
- Artefacto release: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.22_iphoneos-arm.deb`
- Dylib SHA-256: `8b2bdd0e1da5f6b49ccc6c4ced76b90c18196f909818c8ebdd89f4c5e009d388`
- Deb SHA-256: `cc43591ac2a43ff13e83be2d8617fb10dbaf4ab3fea2a0f4fc48f39687d0eec4`

## Que hace v1.0.22

- Normaliza `/youtubei/v1/player` al shape VISIONOS que funciona en 0.4.3 (`clientName VISIONOS`, `clientVersion 1.02`, `deviceMake Apple`, `deviceModel RealityDevice14,1`, `osName visionOS`, `osVersion 1.0.2.21O209`, `hl es`, `gl CO`, `html5Preference HTML5_PREF_WANTS`) y reescribe `youtubei.googleapis.com` -> `www.youtube.com`.
- Self-fetch propio (VISIONOS y fallback ANDROID) a `https://www.youtube.com/youtubei/v1/player?prettyPrint=false`; si la respuesta trae 134/140, se inyecta directo en el completion de `dataTask` de YTNine (bypass del jar de cookies/sesion de YTNine).
- Servidor HLS local en `127.0.0.1:8888` (multi-hilo, timeouts de socket) que sirve manifests `.m3u8` desde `/tmp` y redirige `/video` y `/audio` con `302` al googlevideo original agregando `cver=1.02` (paridad con 0.4.3). Manifest legacy `#EXT-X-VERSION:4` para iOS 6/7.
- Refresco de `visitorData` anonimo cuando falta/queda corto (y ante 400/FAILED_PRECONDITION).
- Log unificado en `/var/mobile/ytnine_fix.log` (tambien puede existir log temporal en `NSTemporaryDirectory()`); no imprime tokens/cookies/visitorData.

## Build (validado)

- Compilacion on-device en iPhone 4 (iOS 7.1.2, clang + iPhoneOS9.3.sdk). Fix critico de link: `-nostdlib -Wl,-undefined,dynamic_lookup` (NO enlazar un objeto de stubs dentro del dylib; eso hacia que `fopen`/`NSBundle`/etc. resolvieran a stubs vacios y el tweak "no cargaba"). Constructor: `__attribute__((constructor)) static void YTNConstructor(void)` con `__mod_init_func` presente.
- Empaquetado: `ar` (debian-binary/control.tar.gz/data.tar.gz), owner 0:0, dylib 0755, plist 0644.

## Validacion 2026-12-20

### iPhone 4 (iOS 7.1.2, `192.168.2.7`, armv7, `iphone4-wifi`)
- Instalado dylib final (`df139795...`) y validado con `uiopen ytnine://watch?v=rJxhTlrtZZI`, pantalla desbloqueada / auto-lock "Nunca".
- Log: `YTNinePlaybackFix 1.0.22 loaded`, VISIONOS self-fetch `http=200 playability=OK` (~77-78 KB), `ready: tracks=2`, `injected local HLS as itag 18`, server `GET ..._master/video/audio.m3u8` servido. Proceso vivo tras ~55 s (sin crash). `killall -TERM YTNine` aplicado para cierre.
- Hallazgo de conflicto (causa del SIGSEGV previo en main runloop): `TubeReplacerGoogle` y `UserAgentChanger` inyectaban en YTNine. Se restauraron pero se excluyo `com.himais0giiiin.ytnine`: `UserAgentChanger.plist` limitado a `Bundles=[com.apple.mobilesafari]` (antes `Classes=[UIApplication]`, inyectaba en todo). `TubeReplacerGoogle.plist` solo apunta a bundles `com.google.ios.youtube*` (no toca YTNine). Con la exclusion, el crash desaparece.

### iPad 2 (iOS 9.3.5, `192.168.2.4`, WiFi)
- `.deb` final instalado (`dpkg -i` desde `/var/tmp/`, .deb borrado). Dylib en disco verificado (`df139795...`).
- Log: tweak carga y hooks activos, pero self-fetch VISIONOS y ANDROID devuelven `http=200 playability=LOGIN_REQUIRED reason=Sign in to confirm you're not a bot` (respuesta chica ~741 B / 5.4 KB) y el flujo cae a `inject skip: status=LOGIN_REQUIRED`. Ocurre incluso con sesion iniciada en YTNine en el dispositivo y con warm-up de cookies.
- Prueba de control: se instalo el 0.4.3 de referencia (bredmc) en el mismo iPad -> mismo resultado (no genera visitor util / no reproduce). Conclusion: el bypass anonimo VISIONOS esta bloqueado por el gate anti-bot de YouTube para la huella TLS de iOS 9 en 2026 (iOS 7.1.2 con tlsfix si pasa). No es un fallo del body/headers del tweak.

### iPhone 5c (iOS 10.3.4)
- `idevice_id -l` no lo enumero en esta pasada; `iproxy 2223` aceptaba conexion TCP pero SSH fallo (`kex_exchange_identification: Connection reset`). Sin instalacion/validacion nueva en este cierre.

## Estado de cierre

- iPhone 4: VALIDADO (carga + VISIONOS playability=OK + ready: tracks=2 + estable, con exclusion de tweaks conflictivos).
- iPad 2: BLOQUEADO por bot-wall LOGIN_REQUIRED de YouTube sobre TLS iOS 9 (reproducido tambien con 0.4.3). Requiere estrategia adicional (p. ej. flujo autenticado/SAPISIDHASH equivalente a sesion web real compatible con iOS 9, o ruta de reproduccion alternativa) — fuera del alcance seguro de este parche minimo.
- iPhone 5c: PENDIENTE (sin acceso USB estable en esta pasada).

## Notas operativas

- No imprimir tokens/cookies/visitorData ni `/home/nir/.github_token`.
- No `killall -9` / no reinicios en frio; usar `killall -TERM YTNine`.
- iPhone 4/5c: instalar con `dpkg -i` desde `/var/tmp/` y borrar el `.deb` al terminar (espacio en `/` limitado).
