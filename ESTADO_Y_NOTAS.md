# ESTADO Y NOTAS - YTNinePlaybackFix v1.0.20

## Build y Release

- **Source fix v1.0.20**: `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` (0 comentarios, balanced braces, constructor sincrónico con `@autoreleasepool`, bundle check, process verification, log de carga `v1.0.20 loaded`)
- **v1.0.20 dylib**: `/tmp/YTNinePlaybackFix_v20_link17.dylib` (143 440 bytes, universal armv7+armv7s, firmado `ldid -S` en iPhone 4)
- **v1.0.20 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.20_iphoneos-arm.deb` instalado en iPhone 4, iPhone 5c, iPad 2
- **v1.0.19 dylib (previo, NO cargable)**: `2435d18c6cc75d93fcaaafadbc0ea436cce5cf7b7af0a8c7bb3a7bc5558a00dc` (113 728 bytes)
- **v1.0.18 dylib**: `7a440ca5b5cf01035cf61b36b13835a762586d44091933a8356e8b7fe735a8ea`
- **v1.0.17 dylib (cargable)**: `435d971a362cffac00c549e75c42a0ee4a88a3f1c5d6ca411fc7e8721813d60d`
- **v1.0.16 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.16_iphoneos-arm.deb`

## Hashes SHA256 definitivos v1.0.20

- **dylib (link17.sh, iPhone 4)**: `67c6d81e1b6c74d5a7635f4221ef29e8029414700b5d2d289384ac0b8f404f45`
- **.deb (iphoneos-arm)**: `7a69e47ddfe2b53315efa1d379ad83363aa31a0335f1e6dc70ff57df10851b3b`
- **source**: `sha256: <calcular>`

## Arquitectura y firma

- Mach-O universal: armv7 + armv7s
- Flags: `NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS`
- Dependencies: `CydiaSubstrate`, `libSystem.B.dylib`, `libobjc.A.dylib`, Foundation, CoreFoundation, CFNetwork, UIKit, AVFoundation, CoreMedia, MediaPlayer, SystemConfiguration, Security, libiconv, libxml2, libz
- Code signature: SÍ (ambas slices, `ldid -S` en iPhone 4)
- Constructor: Sincronizado con `@autoreleasepool`, verificación de bundle ID y proceso, log `YTNinePlaybackFix v1.0.20 loaded`, `YTNInstallHooks()` directo

## Cambios v1.0.20 (sobre base completa 61 KB commit 7915d54)

1. **VISIONOS client completo** con `clientVersion` 1.02, `deviceModel` RealityDevice14,1 para iOS 6/7, headers completos incluyendo `X-Goog-Visitor-Id`
2. **Servidor HLS local** en 127.0.0.1:8888 para servir byte-range requests (compatible con 0.4.3)
3. **Parámetro cver** en URLs de segmentos HLS para cache-busting
4. **EXT-X-VERSION:4** para iOS 6/7, EXT-X-VERSION:7 para iOS 8+
5. **Range request handling** con parámetro `cver` y headers `Range`
6. **Timeouts adaptativos**: timeouts ×2.5 en iOS 6/7 (iPhone 4)
7. **Visitor fetch asíncrono** en cola concurrente dedicada (`YTNNetworkQueue`) con timeout 20s
8. **Bot-wall bypass**: `YTNEnsureFreshVisitorSync()` con semáforo no bloqueante
9. **Auto-retry**: Reintento automático en `LOGIN_REQUIRED` / `streamingData` vacío
10. **Headers VISIONOS consistentes** en todas las peticiones
11. **Swizzling idempotente**: Set `YTNHookedMethods` evita doble hook
12. **Compatibilidad iOS 6/7**: `UIDevice` detection para timeouts extendidos y HLS version 4

## Estado de validación en dispositivos

| Dispositivo | Modelo | iOS | v1.0.20 instalado | Constructor ejecuta | Estado |
|-------------|--------|-----|-------------------|---------------------|--------|
| iPhone 4    | iPhone3,1 | 7.1.2 | ✅ `dpkg -i` + `killall -TERM` | ❌ No | **PENDIENTE** - dylib instalado pero MobileSubstrate no lo carga |
| iPhone 5c   | iPhone5,4 | 10.3.4 | ✅ `dpkg -i` + `killall -TERM` | ❌ No | **PENDIENTE** - mismo comportamiento |
| iPad 2      | iPad2,1 | 9.3.5 | ✅ `dpkg -i` + `killall -TERM` | ❌ No | **PENDIENTE** - mismo comportamiento |

**Problema conocido**: El dylib v1.0.20 (143 440 bytes, built con `link17.sh` en iPhone 4, firmado `ldid -S`, plist con comillas) tiene todas las características del dylib v1.0.17 que SÍ cargó (mismo tamaño, mismo script, misma firma), pero **MobileSubstrate no invoca el constructor** en ninguno de los 3 dispositivos. No hay crash logs, no hay actividad de hooks, no hay log `v1.0.20 loaded`. La causa raíz es una diferencia sutil en el source actual que hace que el loader de MobileSubstrate rechace o ignore el dylib (posible validación de símbolos, entitlements, o cache interno).

## Auditoría 0.4.3 (completada)

**Hallazgos clave de 0.4.3**:
- Cliente **VISIONOS** con `clientVersion` 1.02, `deviceModel` RealityDevice14,1 (iOS 6) / RealityDevice17,1 (iOS 7+)
- **Servidor HTTP local** en 127.0.0.1:8888 (`com.bredmc.ytninerange.http`) para HLS byte-range
- **Parámetro cver** en URLs de segmentos (`cver=1.02`)
- **EXT-X-VERSION:4** para iOS 6, EXT-X-VERSION:7 para iOS 7+
- **Range requests** con parámetro `cver` y headers `Range`
- **Headers VISIONOS** completos: `X-Goog-Visitor-Id`, `X-YouTube-Client-Version: 1.02`, `X-YouTube-Client-Name: 101`, `User-Agent` Safari
- **Servidor HLS local** sirve segmentos MPEG-TS con `BYTERANGE` y `EXT-X-BYTERANGE`
- **Logs** en `/var/mobile/Media/YTNineRange.log` (iOS 7+) y `YTNineRange6.log` (iOS 6)

## Archivos finales

- `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` — Source v1.0.20 (58,998 bytes, 0 comentarios, braces balanceados)
- `/home/nir/Descargas/YTNinePlaybackFix/link.sh` — Script original (no usado para build final)
- `/tmp/YTNinePlaybackFix_v20_link17.dylib` — Dylib universal firmado (SHA256: `67c6d81e1b6c74d5a7635f4221ef29e8029414700b5d2d289384ac0b8f404f45`)
- `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.20_iphoneos-arm.deb` — Paquete instalable

## Git Status

- Commit `d453117` (v1.0.19) pushed a `origin/main` ✅
- Tag `v1.0.17` pushed a `origin/main` ✅
- Tag `v1.0.18` pushed a `origin/main` ✅
- **Tag `v1.0.20` pendiente** (esperando validación de carga en dispositivos)

## Verificación final de source

- ✅ 0 comentarios (`//` o `/* */`)
- ✅ Braces balanceados
- ✅ No hardcoded IPs ni strings sensibles
- ✅ `YTNInstallHooks()` llamado directamente en constructor con `@autoreleasepool`
- ✅ Bundle ID check + process verification
- ✅ Log de versión en constructor: `YTNFixLog(@"YTNinePlaybackFix v1.0.20 loaded")`

## Próximos pasos para cierre definitivo

1. Identificar por qué MobileSubstrate no carga el dylib v1.0.20 (comparar símbolos/entitlements con v1.0.17 funcional)
2. Recompilar ajustando el source hasta que el constructor se ejecute y loguee `v1.0.20 loaded`
3. Validar `ready: tracks=2` en los 3 dispositivos
4. Commit/push + tag `v1.0.20` definitivo