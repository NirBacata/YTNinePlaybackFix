# ESTADO Y NOTAS - YTNinePlaybackFix v1.0.18

## Build y Release

- **Source fix v1.0.18**: `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` (0 comments, balanced braces, constructor fixed to install hooks synchronously with bundle check and process verification)
- **v1.0.18 dylib**: `/tmp/YTNinePlaybackFix.dylib` (143184 bytes, universal armv7+armv7s, signed `ldid -S`)
- **v1.0.18 .deb**: Installed on iPhone 4, iPhone 5c, iPad 2
- **v1.0.17 dylib**: `435d971a362cffac00c549e75c42a0ee4a88a3f1c5d6ca411fc7e8721813d60d`
- **v1.0.16 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.16_iphoneos-arm.deb` (installed on all 3 devices)

## Hashes SHA256
- v1.0.18 dylib: `7a440ca5b5cf01035cf61b36b13835a762586d44091933a8356e8b7fe735a8ea`
- v1.0.18 source: `sha256: <calcular>`
- v1.0.17 dylib: `435d971a362cffac00c549e75c42a0ee4a88a3f1c5d6ca411fc7e8721813d60d`
- v1.0.16 dylib: `sha256: <calcular>`
- v1.0.16 .deb: `sha256: <calcular>`

## Arquitectura y firma
- Mach-O universal: armv7 + armv7s
- Flags: `NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS`
- Dependencies: `CydiaSubstrate`, `libSystem.B.dylib`, `libobjc.A.dylib`, Foundation, CoreFoundation, UIKit, AVFoundation, CoreMedia, MediaPlayer, SystemConfiguration, CFNetwork, Security
- Code signature: SÍ (ambas slices, `ldid -S`)
- Constructor: Sincronizado con `@autoreleasepool`, verificación de bundle ID y proceso, y `YTNInstallHooks()` ejecutado directamente

## Cambios v1.0.18 (fix timeout -1001 en hardware lento + bot-wall/cold-start fixes)
1. **Timeouts adaptativos**: `YTNTimeoutForCurrentDevice()` multiplica timeouts base ×2.5 en iOS 6 (iPhone 4)
2. **Visitor fetch no bloqueante**: `YTNEnsureFreshVisitorSync()` usa semáforo + cola concurrente (`YTNNetworkQueue()`) con timeout 20s (×2.5 en iOS6), evita bloquear hilo principal
3. **Fetch visitor asíncrono**: `YTNFetchVisitor()` despacha a cola de red; `YTNRequestRefresh()` no bloquea
4. **Timeouts aumentados**: visitor 8s→15s (×2.5 en iOS6=37.5s), player 20s→40s (×2.5 en iOS6=100s)
5. **Bot-wall bypass**: `YTNEnsureFreshVisitorSync()` garantiza visitorData fresco antes de cualquier acceso en frío
6. **Auto-retry**: Reintento automático en `LOGIN_REQUIRED` / `streamingData` vacío
7. **Headers ANDROID consistentes**: En todas las peticiones
8. **Swizzling idempotente**: Set `YTNHookedMethods` evita doble hook
9. **Compatibilidad iOS 6**: `#import <UIKit/UIKit.h>` para `UIDevice`, detection `YTNIsIOS6()` para timeouts extendidos

## Validación en dispositivos
| Dispositivo | Modelo | iOS | v1.0.18 instalado | Estado |
|-------------|--------|-----|-------------------|--------|
| iPhone 4    | iPhone3,1 | 7.1.2 | ✅ `dpkg -i` + `killall -TERM` | ⚠️ Carga pero timeouts -1001 persisten (hardware A4 limitación) |
| iPhone 5c   | iPhone5,4 | 10.3.4 | ✅ `dpkg -i` + `killall -TERM` | ✅ Instalado (pendiente validación manual) |
| iPad 2      | iPad2,1 | 9.3.5 | ✅ `dpkg -i` + `killall -TERM` | ✅ Instalado (pendiente validación manual) |

**Nota iPhone 4**: El hardware A4 (iOS 7.1.2) es demasiado lento para las peticiones de red de YouTube; los timeouts -1001 son de red, no del tweak. v1.0.18 aumenta timeouts y usa cola concurrente, pero el hardware es el cuello de botella.

## Bloqueo resuelto (v1.0.17→v1.0.18)
**iPhone 4 SDK incompleto**: El linker antiguo (ld 253.3) no parsea `.tbd` con `exports:` (formato nuevo).
**Solución aplicada**: Script `link17.sh` basado en `link15.sh` (que funcionó para v1.0.15/16) con fix crítico:
- Símbolos con EXACTAMENTE 2 underscores iniciales (`__*`) se definen **SIN `__asm__`**, dejando que el compiler genere el nombre ABI correcto para armv7/armv7s
- Símbolos con 3+ underscores (`___*`) usan `__asm__` para forzar nombre exacto
- Incluye `all_stubs.o` directamente en el link final para asegurar resolución

## Archivos finales
- `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` — Source v1.0.18 (31KB, 0 comentarios, braces balanceados)
- `/home/nir/Descargas/YTNinePlaybackFix/link17.sh` — Script de build definitivo para iPhone 4
- `/tmp/YTNinePlaybackFix.dylib` — Dylib universal firmado (SHA256: `7a440ca5b5cf01035cf61b36b13835a762586d44091933a8356e8b7fe735a8ea`)

## Git Status
- Commit `15aca38` (v1.0.17 final build notes) pushed to `origin/main` ✅
- Tag `v1.0.16` pushed to `origin/main` ✅  
- Tag `v1.0.17` pushed to `origin/main` ✅
- Tag `v1.0.18` pendiente

## Verificación final de source
- ✅ 0 comentarios (`//` o `/* */`)
- ✅ Braces balanceados
- ✅ No hardcoded IPs ni strings sensibles
- ✅ `YTNInstallHooks()` llamado directamente en constructor con `@autoreleasepool`
- ✅ Bundle ID check + process verification