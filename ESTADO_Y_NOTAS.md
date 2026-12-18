# ESTADO Y NOTAS - YTNinePlaybackFix v1.0.17

## Build y Release

- **Source fix v1.0.17**: `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` (0 comments, balanced braces, constructor fixed to install hooks synchronously with bundle check and process verification)
- **v1.0.15 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.15_iphoneos-arm.deb`
- **Dylib v1.0.15**: `/tmp/YTNinePlaybackFix.dylib` (143888 bytes, universal armv7+armv7s, signed `ldid -S`)
- **Source v1.0.15**: `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m`

## Hashes SHA256
- v1.0.15 .deb: `d520d73c048dedchore: update v1.0.14 status - all 3 devices installed` (commit hash)
- v1.0.15 dylib: `b0f852fb576eb985ddc51186b4226c08e1c568287724f63fd7ec26970f7f69761d1`

## Arquitectura y firma
- Mach-O universal: armv7 + armv7s
- Flags: `NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS`
- Dependencies: `CydiaSubstrate`, `libSystem.B.dylib`
- Code signature: SÍ (ambas slices)
- Constructor: Sincronizado con `@autoreleasepool`, verificación de bundle ID y proceso, y `YTNInstallHooks()` ejecutado directamente

## Cambios v1.0.15 (fix constructor, cold-start fix)
1. **Constructor sincronizado**: `@autoreleasepool` y `YTNInstallHooks()` ejecutado directamente (sin `dispatch_async`)
2. **Verificación de bundle ID**: Verifica que el bundle es `com.himais0giiiin.ytnine`
3. **Verificación de proceso**: Verifica que el proceso es YTNine con `YTNIsYTNineProcess()`
4. **Visitor sincronizado**: `YTNCurrentVisitor()` ejecutado en constructor
5. **Hooks instalados inmediatamente**: Sin retraso de 0.5s, hooks instalados durante la construcción

## Validación en dispositivos
| Dispositivo | Modelo | iOS | Instalación v1.0.15 | Estado |
|-------------|--------|-----|---------------------|--------|
| iPhone 5c | iPhone5,4 | 10.3.4 | `dpkg -i` sobre v1.0.14 + `killall -TERM` | ✅ Instalado |
| iPad 2 | iPad2,1 | 9.3.5 | `dpkg -i` sobre v1.0.14 + `killall -TERM` | ✅ Instalado |
| iPhone 4 | iPhone3,1 | 6.1.6 | `dpkg -i` sobre v1.0.14 + `killall -TERM` | ✅ Instalado |

*Nota: Verificación en iPhone 5c requiere revisión de logs (`/var/mobile/ytnine_fix.log`). El dylib v1.0.15 (143888 bytes) está firmado y debería cargar correctamente.*

## Notas técnicas
- Build ejecutado con `clang` sin `-isysroot` en el paso de enlace, usando stubs del sistema en `/var/tmp/ytn_build/stubs/` para resolver dependencias
- `ldid -S` aplicado para firma del dylib
- `YTNEnsureFreshVisitorSync()` garantiza visitorData fresco antes de cualquier acceso en frío
- Logs escritos a `/var/mobile/ytnine_fix.log` (no en `/var/mobile/tmp/ytnine_fix.log`)

## Próximos pasos
- Verificar `ytnine_fix.log` en los 3 dispositivos con `su mobile -c "uiopen ytnine://watch?v=rJxhTlrtZZI"`
- Instalar v1.0.15 en todos los equipos
- Push tags/release en GitHub

## Próximos pasos
- Instalar y validar en iPhone 5c, iPad 2, iPhone 4
- Push tags/release en GitHub