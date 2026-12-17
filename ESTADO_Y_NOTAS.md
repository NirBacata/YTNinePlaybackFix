# ESTADO Y NOTAS - YTNinePlaybackFix v1.0.13

## Build y Release
- **Source fix**: Commit `5b3e5e6` (idempotent swizzling fix) → merged to `origin/main`
- **v1.0.12 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.12_iphoneos-arm.deb`
- **v1.0.13 .deb**: `/home/nir/Descargas/YTNinePlaybackFix-release/com.nir.ytnineplaybackfix_1.0.13_iphoneos-arm.deb`
- **Dylib v1.0.13**: `/tmp/YTNinePlaybackFix.dylib` (277792 bytes, universal armv7+armv7s, signed `ldid -S`)

## Hashes SHA256
- v1.0.13 .deb: `f0cd6206bd4d83ba164be6c3b869b8dce5e24d781649fc7c421d5c1547c95172`
- v1.0.13 dylib: `9898b664b12350c07b3428ec2273eaf5ec257dd6a1d427672325bdc4e404020b`

## Arquitectura y firma
- Mach-O universal: armv7 + armv7s
- Flags: `NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS`
- Dependencies: `CydiaSubstrate`, `libSystem.B.dylib`
- Code signature: SÍ (ambas slices)

## Validación en dispositivos
| Dispositivo | Modelo | iOS | Instalación | Estado |
|-------------|--------|-----|-------------|--------|
| iPhone 5c | iPhone5,4 | 10.3.4 | `dpkg -i v1.0.13` sobre v1.0.12 | ✅ OK |
| iPad 2 | iPad2,1 | 9.3.5 | `dpkg -i v1.0.13` sobre v1.0.12 | ✅ OK |
| iPhone 4 | iPhone3,1 | 6.1.6 | Pendiente (WiFi inestable) | ⏳ |

## Notas técnicas
- Build ejecutado en iPhone 4 (toolchain completo: clang, lipo, ldid, SDK 9.3)
- Stub `libSystem.B.dylib` generado desde `nm -u` de `.o` existentes
- `dyld_stub_binder` stubbado para lazy binding
- Paquete: `Version: 1.0.13`, owner `0:0`, dylib `0755`, plist `0644`
- Instalación: `dpkg -i` desde `/var/tmp/` → borrado inmediato `.deb` y temporales
- Recarga: `killall -TERM YTNine` (sin `-9`, sin cold reboot)

## Próximos pasos
- Validar en iPhone 4 cuando WiFi sea estable
- Push tags/release en GitHub
