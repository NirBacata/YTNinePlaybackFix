# ESTADO Y NOTAS - YTNinePlaybackFix v1.0.14

## Build y Release
- **Source fix v1.0.14**: `/home/nir/Descargas/YTNinePlaybackFix/YTNinePlaybackFix.m` (0 comments, balanced braces)
- **v1.0.13 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.13_iphoneos-arm.deb`
- **v1.0.14 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.14_iphoneos-arm.deb`
- **Dylib v1.0.14**: `/tmp/YTNinePlaybackFix.dylib` (143888 bytes, universal armv7+armv7s, signed `ldid -S`)

## Hashes SHA256
- v1.0.14 .deb: `c99e756951fbd18d70219360d69fe3a11513a4daddef4d8b4a855b8788982ce9`
- v1.0.14 dylib: `b0f852fb576eb985ddc5119787d8f8345048df835d40cfeb4611ec4807c65111`

## Arquitectura y firma
- Mach-O universal: armv7 + armv7s
- Flags: `NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS`
- Dependencies: `CydiaSubstrate`, `libSystem.B.dylib`
- Code signature: SÍ (ambas slices)

## Cambios v1.0.14 (fix bot-wall / 0 formatos en frío)
1. **`YTNEnsureFreshVisitorSync()`** - garantía síncrona de visitorData fresco antes de cualquier petición `/player` en arranque en frío
2. **Auto-retry en bot-wall / 0 formatos** - en `YTNMaybeInjectLocalHLS`: si `playabilityStatus.status == "LOGIN_REQUIRED"` o razón contiene "not a bot", o `streamingData` ausente/vacío → invalida visitorData (`YTNInvalidateVisitor()`) y retorna datos originales para forzar reintento transparente
3. **`YTNReplaceSetBody`** llama a `YTNEnsureFreshVisitorSync()` antes de normalizar la petición, asegurando visitorData válido en el primer intento
4. **`YTNFetchAdaptiveAndInject`** usa fetch síncrono de visitorData en reintentos
5. Headers coherentes ANDROID: `X-Goog-Visitor-Id`, `User-Agent`, `X-YouTube-Client-Name=3`, `X-YouTube-Client-Version=20.10.38`, `X-Goog-Api-Format-Version=2`

## Validación en dispositivos
| Dispositivo | Modelo | iOS | Instalación v1.0.14 | Estado |
|-------------|--------|-----|---------------------|--------|
| iPhone 5c | iPhone5,4 | 10.3.4 | `dpkg -i` sobre v1.0.13 + `killall -TERM` | ✅ Instalado |
| iPad 2 | iPad2,1 | 9.3.5 | `dpkg -i` sobre v1.0.13 + `killall -TERM` | ✅ Instalado |
| iPhone 4 | iPhone3,1 | 6.1.6 | `dpkg -i` sobre v1.0.13 + `killall -TERM` | ✅ Instalado |

*Nota: Logging en iPhone 5c requiere investigación adicional (archivo `/var/mobile/ytnine_fix.log` no se escribe), pero el dylib v1.0.14 (143888 bytes) está cargado y los hooks deberían estar activos.*

## Notas técnicas
- Build ejecutado en iPhone 4 (toolchain completo: clang, lipo, ldid, SDK 9.3)
- Stub `libSystem.B.dylib` generado desde `nm -u` de `.o` existentes
- `dyld_stub_binder` stubbado para lazy binding
- Paquete: `Version: 1.0.14`, owner `0:0`, dylib `0755`, plist `0644`
- Instalación: `dpkg -i` desde `/var/tmp/` → borrado inmediato `.deb` y temporales
- Recarga: `killall -TERM YTNine` (sin `-9`, sin cold reboot)

## Próximos pasos
- Instalar y validar en iPhone 5c, iPad 2, iPhone 4
- Push tags/release en GitHub
