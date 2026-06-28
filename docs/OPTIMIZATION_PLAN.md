# Plan de Optimizacion - Developer Workstation

**Generado:** 2026-06-28 07:13:11
**Modo de esta ejecucion:** PREVIEW (dry-run)

> Generado por `scripts/optimize/02-optimize-safe.ps1`. Dry-run por defecto; aplica solo con `-Apply`.

## Cambios (reversibles)

| # | Optimizacion | Estado actual | Accion | Reversible |
|---|--------------|---------------|--------|------------|
| 1 | Rutas largas en Windows | Actual: 0 | Poner = 1 | Si (respaldo de registro) |
| 2 | Rutas largas en Git | Actual: no definido | Poner = true | Si (gitconfig) |
| 3 | Plan de energia | Activo: Equilibrado | Activar Alto rendimiento | Si (vuelve al plan anterior) |

## Revisiones (solo lectura, sin cambios)

| # | Item | Estado | Accion |
|---|------|--------|--------|
| 4 | pnpm disponible | v11.9.0 | Solo recomendacion |
| 5 | Docker en inicio | Arranca con Windows | NO se cambia (solo aviso) |
| 6 | BitLocker | Proteccion=Off; Estado=FullyDecrypted; Cifrado=0% | Solo lectura |

## Notas por item

- **1. Rutas largas en Windows:** Permite rutas > 260 caracteres (node_modules profundos).
- **2. Rutas largas en Git:** Evita errores de Git con rutas largas en Windows.
- **3. Plan de energia:** Mejor rendimiento enchufado. En bateria consume mas (reversible).
- **4. pnpm disponible:** Recomendado como gestor principal (ahorra disco, instala rapido).
- **5. Docker en inicio:** Se podria poner bajo demanda mas adelante (paso aparte).
- **6. BitLocker:** Este script NUNCA activa BitLocker.

## Como aplicar

```powershell
# Requiere PowerShell como Administrador
powershell -ExecutionPolicy Bypass -File .\dw.ps1 optimize -Apply
```

## Lo que este script NUNCA hace
- No toca Microsoft Defender.
- No toca WSL.
- No cambia Docker.
- No activa ni toca BitLocker.
- No desinstala nada.
