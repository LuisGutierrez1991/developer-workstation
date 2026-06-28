<#
=====================================================================
 DW.Backup.psm1
 ---------------------------------------------------------------------
 Respaldo y reversion para la plataforma Developer Workstation.

 Idea: ANTES de cambiar algo (un valor del registro, un archivo, una
 configuracion), guardamos el estado previo en:

   backups/<fecha-hora>-<nombre>/
       manifest.json     -> que se respaldo y como revertirlo
       <archivos>        -> copias del estado previo

 Asi cualquier cambio se puede deshacer con  dw restore.

 IMPORTANTE:
   - Este modulo NO modifica el sistema por si solo.
   - Solo LEE estado y guarda copias dentro del propio proyecto.
   - La reversion (Restore-DWPoint) solo actua cuando TU la invocas.
=====================================================================
#>

Set-StrictMode -Version Latest

# Necesitamos las rutas/log del modulo comun.
# OJO: sin -Force a proposito. Con -Force, este import anidado expulsaria
# las funciones de DW.Common del ambito de quien nos importo (ej. dw.ps1).
if (-not (Get-Command 'Write-DWLog' -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $PSScriptRoot 'DW.Common.psm1')
}

# Carpeta donde viven todos los puntos de respaldo.
function Get-DWBackupRoot {
    return (New-DWDirectory (Get-DWPath 'backups'))
}

# ---------------------------------------------------------------------
# Crear una "sesion" de respaldo (una carpeta con su manifiesto)
# ---------------------------------------------------------------------
# Se llama una vez por ejecucion de un script que va a cambiar algo.
# Devuelve un objeto con la ruta y un manifiesto en memoria.
function New-DWBackupSession {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Name)

    $stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
    $safe   = ($Name -replace '[^a-zA-Z0-9\-_]', '_')
    $dir    = Join-Path (Get-DWBackupRoot) "$stamp-$safe"
    New-DWDirectory $dir | Out-Null

    $session = [PSCustomObject]@{
        Name      = $Name
        Path      = $dir
        CreatedAt = $stamp
        Entries   = New-Object System.Collections.Generic.List[object]
    }
    Write-DWLog "Punto de respaldo creado: $dir" -Level INFO -Quiet
    return $session
}

# Guarda el manifiesto de la sesion en disco (manifest.json).
function Save-DWBackupManifest {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Session)

    $manifestPath = Join-Path $Session.Path 'manifest.json'
    $obj = [PSCustomObject]@{
        name      = $Session.Name
        createdAt = $Session.CreatedAt
        entries   = $Session.Entries
    }
    $obj | ConvertTo-Json -Depth 6 | Out-File -FilePath $manifestPath -Encoding UTF8 -Force
    return $manifestPath
}

# ---------------------------------------------------------------------
# Respaldar un VALOR del registro antes de cambiarlo
# ---------------------------------------------------------------------
# Guarda el valor actual (o marca que no existia) para poder revertir.
function Backup-DWRegistryValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)][string]$Path,   # ej: HKCU:\Software\...
        [Parameter(Mandatory)][string]$Name     # nombre del valor
    )

    $existed = $false
    $oldValue = $null
    $oldType  = $null
    try {
        $item = Get-ItemProperty -Path $Path -Name $Name -ErrorAction Stop
        $existed  = $true
        $oldValue = $item.$Name
        $oldType  = (Get-Item $Path).GetValueKind($Name).ToString()
    } catch {
        $existed = $false
    }

    $entry = [PSCustomObject]@{
        kind     = 'registry'
        path     = $Path
        name     = $Name
        existed  = $existed
        oldValue = $oldValue
        oldType  = $oldType
    }
    $Session.Entries.Add($entry)
    Write-DWLog "Respaldado (registro): $Path\$Name (existia=$existed)" -Level INFO -Quiet
    return $entry
}

# ---------------------------------------------------------------------
# Respaldar un ARCHIVO antes de cambiarlo/borrarlo
# ---------------------------------------------------------------------
function Backup-DWFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)][string]$FilePath
    )

    $existed = Test-Path $FilePath
    $copyName = $null
    if ($existed) {
        $copyName = ([IO.Path]::GetFileName($FilePath)) + '.' + ([guid]::NewGuid().ToString('N').Substring(0,8)) + '.bak'
        Copy-Item -Path $FilePath -Destination (Join-Path $Session.Path $copyName) -Force
    }

    $entry = [PSCustomObject]@{
        kind     = 'file'
        path     = $FilePath
        existed  = $existed
        backupAs = $copyName
    }
    $Session.Entries.Add($entry)
    Write-DWLog "Respaldado (archivo): $FilePath (existia=$existed)" -Level INFO -Quiet
    return $entry
}

# ---------------------------------------------------------------------
# Listar los puntos de respaldo disponibles
# ---------------------------------------------------------------------
function Get-DWRestorePoints {
    [CmdletBinding()]
    param()
    $root = Get-DWBackupRoot
    $points = Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        ForEach-Object {
            $m = Join-Path $_.FullName 'manifest.json'
            $entries = 0
            $name = $_.Name
            if (Test-Path $m) {
                try {
                    $data = Get-Content $m -Raw | ConvertFrom-Json
                    if ($data.entries) { $entries = @($data.entries).Count }
                    if ($data.name)    { $name = $data.name }
                } catch { }
            }
            [PSCustomObject]@{
                Id      = $_.Name
                Name    = $name
                Path    = $_.FullName
                Entries = $entries
            }
        }
    return $points
}

# ---------------------------------------------------------------------
# Revertir un punto de respaldo (SOLO cuando el usuario lo pide)
# ---------------------------------------------------------------------
# Esta funcion SI escribe en el registro/archivos, pero unicamente para
# DEVOLVER las cosas a como estaban. Se invoca desde "dw restore".
function Restore-DWPoint {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$Id,
        [switch]$Apply
    )

    $point = Get-DWRestorePoints | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $point) {
        Write-DWLog "No existe el punto de respaldo: $Id" -Level ERROR
        return $false
    }

    $manifest = Join-Path $point.Path 'manifest.json'
    if (-not (Test-Path $manifest)) {
        Write-DWLog "El punto '$Id' no tiene manifest.json; no se puede revertir automaticamente." -Level WARN
        return $false
    }

    $data = Get-Content $manifest -Raw | ConvertFrom-Json
    foreach ($e in @($data.entries)) {
        # Cada tipo de entrada guarda su "objetivo" en una propiedad distinta
        # (path / key / value / oldGuid). Lo leemos de forma segura para no
        # romper con Set-StrictMode cuando la propiedad no existe.
        $props = $e.PSObject.Properties
        $target =
            if     ($props['path'])    { $e.path }
            elseif ($props['key'])     { $e.key }
            elseif ($props['value'])   { $e.value }
            elseif ($props['oldGuid']) { $e.oldGuid }
            else                       { '(snapshot)' }
        $desc = "Revertir $($e.kind): $target"
        if (-not $Apply) {
            Write-DWLog "(simulado) $desc" -Level DRY
            continue
        }
        try {
            switch ($e.kind) {
                'registry' {
                    if ($e.existed) {
                        Set-ItemProperty -Path $e.path -Name $e.name -Value $e.oldValue
                    } else {
                        Remove-ItemProperty -Path $e.path -Name $e.name -ErrorAction SilentlyContinue
                    }
                }
                'file' {
                    if ($e.existed -and $e.backupAs) {
                        Copy-Item -Path (Join-Path $point.Path $e.backupAs) -Destination $e.path -Force
                    }
                }
                'defenderPath' {
                    # Solo quitamos lo que NOSOTROS agregamos (no existia antes).
                    if (-not $e.preexisted) {
                        Remove-MpPreference -ExclusionPath $e.value -ErrorAction SilentlyContinue
                    }
                }
                'defenderProcess' {
                    if (-not $e.preexisted) {
                        Remove-MpPreference -ExclusionProcess $e.value -ErrorAction SilentlyContinue
                    }
                }
                'defenderSnapshot' {
                    # Entrada informativa (listado previo). No requiere accion.
                }
                'gitconfig' {
                    # Devuelve una clave de git config --global a su valor previo.
                    if ($e.existed) {
                        git config --global $e.key $e.oldValue 2>$null
                    } else {
                        git config --global --unset $e.key 2>$null
                    }
                }
                'powerplan' {
                    # Reactiva el plan de energia que estaba activo antes.
                    if ($e.oldGuid) {
                        powercfg /setactive $e.oldGuid 2>$null | Out-Null
                    }
                }
                'cleaned' {
                    # Elemento regenerable que se elimino (cache, temporal, build).
                    # No se restaura: se regenera solo al volver a usar la herramienta.
                    Write-DWLog "Limpieza no reversible (regenerable): $($e.value)" -Level INFO -Quiet
                }
            }
            Write-DWLog "Revertido: $desc" -Level OK
        } catch {
            Write-DWLog "Error al revertir $desc : $($_.Exception.Message)" -Level ERROR
        }
    }
    return $true
}

Export-ModuleMember -Function `
    Get-DWBackupRoot, New-DWBackupSession, Save-DWBackupManifest, `
    Backup-DWRegistryValue, Backup-DWFile, `
    Get-DWRestorePoints, Restore-DWPoint
