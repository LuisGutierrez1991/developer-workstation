# Seguridad y reversión — Developer Workstation

Este documento explica **qué toca** la plataforma, **qué nunca toca**, y **cómo
se deshace** cualquier cambio. Es el contrato de confianza del proyecto.

## Reglas inquebrantables

La plataforma **NUNCA**:

1. ❌ Desinstala programas automáticamente.
2. ❌ Desactiva Microsoft Defender (ni su protección en tiempo real).
3. ❌ Instala antivirus, "optimizadores" o software de terceros.
4. ❌ Cambia configuraciones críticas sin avisar, sin respaldo y sin `-Apply`.
5. ❌ Envía datos del equipo a internet.

Microsoft Defender se mantiene **activo siempre**. Lo único relacionado es el
script `03-defender-exclusions.ps1`, que **agrega exclusiones de carpetas de
desarrollo** (para acelerar `npm`/`git`/builds). Eso **no apaga** Defender:
solo le indica que no escanee ciertas rutas de trabajo. Y, como todo, es
reversible.

## Modelo de seguridad en 3 capas

### 1) Dry-run por defecto (previsualización)

Ningún comando que cambie algo actúa por sí solo. Por defecto **simula** y
muestra qué haría:

```powershell
.\dw.ps1 optimize           # PREVIEW: lista de cambios simulados, no toca nada
.\dw.ps1 optimize -Apply    # Aplica de verdad (con respaldo)
```

En la salida, las acciones simuladas aparecen como `(simulado) ...` en color
magenta (nivel `DRY`).

### 2) Respaldo antes de cambiar

Cuando se usa `-Apply`, **antes** de modificar nada se crea un punto de
respaldo en:

```
backups/<fecha-hora>-<nombre>/
   manifest.json     # qué se cambió y cómo revertirlo
   *.bak             # copias del estado previo (si aplica)
```

Se guarda el valor previo del registro (o se marca que no existía) y/o copias
de los archivos afectados.

### 3) Registro (auditoría)

Cada ejecución escribe en `logs/dw-YYYYMMDD.log` con fecha, nivel y resultado.
Así siempre puedes ver qué pasó y cuándo.

## Cómo revertir un cambio

```powershell
# 1) Ver los puntos de respaldo disponibles
.\dw.ps1 backup

# 2) Simular la reversión de uno (sin -Apply no toca nada)
.\dw.ps1 restore -Id 20260628-120000-optimize-safe

# 3) Revertir de verdad
.\dw.ps1 restore -Id 20260628-120000-optimize-safe -Apply
```

La reversión devuelve el registro/archivos al estado que tenían **antes** del
cambio (según el `manifest.json`).

## Permisos (Administrador)

- Los comandos de **solo lectura** (`audit`, `status`, `doctor`, `backup`) **no
  requieren** Administrador.
- Algunos cambios del sistema (p. ej. ciertas claves de registro de máquina o
  exclusiones de Defender) **sí** requerirán una PowerShell como Administrador.
  Cada script lo indicará claramente y lo verificará con `Test-DWAdmin` antes
  de actuar.

## Clasificación de scripts por riesgo

| Script | Tipo | Riesgo |
|---|---|---|
| `01-audit-system.ps1` | Solo lectura | 🟢 Ninguno |
| `04-dev-environment-check.ps1` | Solo lectura | 🟢 Ninguno |
| `05-negocio-control-launcher.ps1` | Lanza apps | 🟢 Bajo (no cambia config) |
| `06-clean-dev-cache.ps1` | Borra cachés regenerables | 🟡 Bajo (preview + confirmación) |
| `02-optimize-safe.ps1` | Ajustes reversibles | 🟡 Medio (respaldo + `-Apply`) |
| `03-defender-exclusions.ps1` | Exclusiones Defender | 🟡 Medio (respaldo + `-Apply`) |

## Verificación

Puedes revisar todo el código antes de ejecutarlo: son scripts de PowerShell
en texto plano dentro de `scripts/` y `lib/`. Nada está compilado ni oculto.
