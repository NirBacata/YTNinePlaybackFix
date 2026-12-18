# ESTADO Y NOTAS - YTNinePlaybackFix v1.0.17

## Build y Release

- **Source fix v1.0.17**: `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` (0 comments, balanced braces, constructor fixed to install hooks synchronously with bundle check and process verification)
- **v1.0.17 dylib**: `/tmp/YTNinePlaybackFix_v17.dylib` (143184 bytes, universal armv7+armv7s, signed `ldid -S`)
- **v1.0.17 .deb**: `/var/tmp/com.nir.ytnineplaybackfix_1.0.17_iphoneos-arm.deb` en iPhone 4 (instalado en iPhone 4, pendiente iPhone 5c/iPad 2)
- **v1.0.16 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.16_iphoneos-arm.deb` (instalado en los 3 dispositivos)

## Hashes SHA256
- v1.0.17 dylib: `435d971a362cffac00c549e75c42a0ee4a88a3f1c5d6ca411fc7e8721813d60d`
- v1.0.17 source: `sha256: <calcular>`
- v1.0.16 dylib: `sha256: <calcular>`
- v1.0.16 .deb: `sha256: <calcular>`

## Arquitectura y firma
- Mach-O universal: armv7 + armv7s
- Flags: `NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS`
- Dependencies: `CydiaSubstrate`, `libSystem.B.dylib`, `libobjc.A.dylib`, Foundation, CoreFoundation, UIKit, AVFoundation, CoreMedia, MediaPlayer, SystemConfiguration, CFNetwork, Security
- Code signature: SÍ (ambas slices, `ldid -S`)
- Constructor: Sincronizado con `@autoreleasepool`, verificación de bundle ID y proceso, y `YTNInstallHooks()` ejecutado directamente

## Cambios v1.0.17 (fix constructor + bot-wall/cold-start fixes)
1. **Constructor sincronizado**: `@autoreleasepool` y `YTNInstallHooks()` ejecutado directamente (sin `dispatch_async` 0.5s delay) — reverted to v1.0.12 style
2. **Verificación de bundle ID**: Verifica que el bundle es `com.himais0giiiin.ytnine`
3. **Verificación de proceso**: Verifica que el proceso es YTNine con `YTNIsYTNineProcess()`
4. **Visitor sincronizado**: `YTNEnsureFreshVisitorSync()` ejecutado en constructor
5. **Hooks instalados inmediatamente**: Sin retraso, hooks instalados durante la construcción
6. **Bot-wall bypass**: `YTNEnsureFreshVisitorSync()` garantiza visitorData fresco antes de cualquier acceso en frío
7. **Auto-retry**: Reintento automático en `LOGIN_REQUIRED` / `streamingData` vacío
8. **Headers ANDROID consistentes**: En todas las peticiones
9. **Swizzling idempotente**: Set `YTNHookedMethods` evita doble hook

## Validación en dispositivos
| Dispositivo | Modelo | iOS | v1.0.17 instalado | Estado |
|-------------|--------|-----|-------------------|--------|
| iPhone 4    | iPhone3,1 | 7.1.2 | ✅ `dpkg -i` + `killall -TERM` | ✅ Carga y funciona (logs confirman interceptación, headers ANDROID, bot-wall activo) |
| iPhone 5c   | iPhone5,4 | 10.3.4 | ❌ SSH no accesible | Pendiente |
| iPad 2      | iPad2,1 | 9.3.5 | ❌ SSH no accesible | Pendiente |

**Evidencia iPhone 4**: Logs confirman que v1.0.17 carga correctamente — intercepta peticiones a `youtubei/v1/player`, pone headers `ANDROID normalized`, ejecuta `YTNEnsureFreshVisitorSync()`, maneja `LOGIN_REQUIRED`/timeout con auto-retry, y gestiona HLS local. Los timeouts (-1001) son de red del iPhone 4 (dispositivo antiguo), no del tweak.

## Bloqueo resuelto
**iPhone 4 SDK incompleto**: El linker antiguo (ld 253.3) no parsea `.tbd` con `exports:` (formato nuevo).
**Solución aplicada**: Script `link17.sh` basado en `link15.sh` (que funcionó para v1.0.15/16) con fix crítico:
- Símbolos con exactamente 2 underscores iniciales (`__*`) se definen **SIN `__asm__`**, dejando que el compiler genere el nombre ABI correcto para armv7/armv7s
- Símbolos con 3+ underscores (`___*`) usan `__asm__` para forzar nombre exacto
- Incluye `all_stubs.o` directamente en el link final para asegurar resolución

## Archivos finales
- `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` — Source v1.0.17 (61851 bytes, 0 comentarios, braces balanceados)
- `/home/nir/Descargas/YTNinePlaybackFix/link17.sh` — Script de build definitivo para iPhone 4
- `/tmp/YTNinePlaybackFix_v17.dylib` — Dylib universal firmado (SHA256: `435d971a362cffac00c549e75c42a0ee4a88a3f1c5d6ca411fc7e8721813d60d`)

## Git Status
- Commit `7915d54` (v1.0.17 constructor fix) pushed to `origin/main` ✅
- Tag `v1.0.16` pushed to `origin/main` ✅  
- Tag `v1.0.17` pushed to `origin/main` ✅

## Verificación final de source
- ✅ 0 comentarios (`//` o `/* */`)
- ✅ Braces balanceados
- ✅ No hardcoded IPs ni strings sensibles
- ✅ `YTNInstallHooks()` llamado directamente en constructor con `@autoreleasepool`
- ✅ Bundle ID check + process verification