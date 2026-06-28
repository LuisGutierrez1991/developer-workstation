# Convenciones — Developer Workstation

Reglas de código y estilo para que toda la plataforma se comporte igual y sea
fácil de revisar.

## 1. Nombres

- **Scripts:** `NN-verbo-objeto.ps1` en `kebab-case`.
  Ej.: `02-optimize-safe.ps1`, `03-defender-exclusions.ps1`.
  El número `NN` da el orden lógico.
- **Funciones:** `Verbo-DWNombre` (Verb-Noun de PowerShell, con prefijo `DW`).
  Ej.: `Write-DWLog`, `Get-DWConfig`, `Backup-DWRegistryValue`.
- **Variables internas de módulo:** prefijo `$script:`. Ej.: `$script:DWLevelColor`.

## 2. Estructura de cada script

Todo script de la plataforma debe:

1. Empezar con un bloque de comentario que explique **qué hace**, **qué cambia**
   (o si es solo lectura) y **cómo se revierte**.
2. Importar la librería:
   ```powershell
   Import-Module "$PSScriptRoot\..\..\lib\DW.Common.psm1" -Force
   ```
3. Usar `[CmdletBinding()]` y declarar un switch `-Apply` si modifica algo.
4. Leer rutas y datos desde `Get-DWConfig` (no escribirlos a mano).
5. Registrar con `Write-DWLog` (nunca solo `Write-Host` para acciones).
6. Terminar con un código de salida claro (`exit 0` si todo bien).

## 3. Parámetros comunes

| Parámetro | Significado |
|---|---|
| `-Apply` | Aplica los cambios de verdad. Sin él, **solo se simula**. |
| `-Quiet` | Menos salida en consola (el log a archivo se mantiene). |
| `-ConfigPath` | Usar otra configuración (para pruebas). |
| `-Id` | Identificador (p. ej. de un punto de respaldo). |

## 4. Modelo de cambios (obligatorio)

Cualquier acción que modifique el sistema sigue este patrón:

```powershell
$session = New-DWBackupSession -Name 'optimize-safe'
# ... respaldar el estado previo ...
Backup-DWRegistryValue -Session $session -Path $ruta -Name $valor

Invoke-DWChange -Apply:$Apply -Description "Activar rutas largas" -Action {
    # cambio real aquí
}

Save-DWBackupManifest -Session $session
```

- Sin `-Apply` → `Invoke-DWChange` solo imprime `(simulado) ...` y no toca nada.
- Con `-Apply` → respalda, aplica y registra.

## 5. Niveles de log

`Write-DWLog -Level <nivel>`:

| Nivel | Uso | Color |
|---|---|---|
| `INFO` | Información normal | gris |
| `OK` | Algo salió bien | verde |
| `WARN` | Aviso, revisar | amarillo |
| `ERROR` | Error | rojo |
| `STEP` | Inicio de un paso | cyan |
| `DRY` | Acción simulada (dry-run) | magenta |

## 6. Estilo

- **Idempotencia:** correr dos veces no debe romper ni duplicar.
- **Sin rutas absolutas escritas a mano** en la lógica: usar `Get-DWPath` y la config.
- **Sin parámetros llamados `$Args`, `$Input`, `$PSItem`** (nombres reservados de PowerShell).
- Comentarios en español, simples y al grano.
- Una función = una responsabilidad.

## 7. Lo que NUNCA hace el código

- No desinstala programas.
- No desactiva Microsoft Defender.
- No instala antivirus ni "optimizadores".
- No cambia configuraciones críticas sin respaldo y sin `-Apply`.
