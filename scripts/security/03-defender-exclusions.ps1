<#
=====================================================================
 03-defender-exclusions.ps1
 ---------------------------------------------------------------------
 Plataforma: Developer Workstation
 Objetivo  : Acelerar el desarrollo agregando EXCLUSIONES de carpetas y
             procesos a Microsoft Defender, para que no escanee miles de
             archivos pequenos en cada npm/pnpm install, build o git.

 QUE HACE Y QUE NO HACE:
   - SI: agrega exclusiones de rutas y procesos (Add-MpPreference).
   - NO: NO desactiva Defender.
   - NO: NO toca la proteccion en tiempo real.
   - NO: NO aplica nada por defecto (dry-run). Solo con -Apply.
   - SI: respalda el estado previo y es reversible con  dw restore.
   - SI: registra todo en logs/.

 Lee la configuracion de: config/workstation.config.json
   defenderExclusions.paths        -> rutas a excluir
   defenderExclusions.buildFolders -> node_modules, .next, dist, ...
   defenderExclusions.processes    -> git.exe, node.exe, ...

 Uso:
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 defender          (preview)
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 defender -Apply   (aplica; requiere Administrador)
=====================================================================
#>

[CmdletBinding()]
param(
    [switch]$Apply,
    [switch]$Quiet,
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

# --- Cargar la libreria compartida ---
$LibDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'lib'
Import-Module (Join-Path $LibDir 'DW.Common.psm1') -Force
Import-Module (Join-Path $LibDir 'DW.Backup.psm1') -Force

Assert-DWWindows
Write-DWBanner 'dw defender  -  Exclusiones de Microsoft Defender'

# Recordatorio explicito de lo que NUNCA hacemos aqui.
Write-DWLog "Defender permanece ACTIVO. No se toca la proteccion en tiempo real." -Level INFO -Quiet:$Quiet

# ---------------------------------------------------------------------
# 1. Configuracion
# ---------------------------------------------------------------------
$cfg = if ($ConfigPath) { Get-DWConfig -ConfigPath $ConfigPath } else { Get-DWConfig }
$def = $cfg.defenderExclusions
if (-not $def) {
    Write-DWLog "La configuracion no tiene la seccion 'defenderExclusions'." -Level ERROR
    exit 1
}

$wantPaths     = @($def.paths)        | Where-Object { $_ } | ForEach-Object { (Expand-DWVars $_) }
$wantProcesses = @($def.processes)    | Where-Object { $_ }
$buildFolders  = @($def.buildFolders) | Where-Object { $_ }
$devFolders    = @($cfg.devFolders)   | Where-Object { $_ } | ForEach-Object { (Expand-DWVars $_) }

# ---------------------------------------------------------------------
# 2. Disponibilidad de Defender y lectura del estado actual
# ---------------------------------------------------------------------
$hasDefender = [bool](Get-Command Get-MpPreference -ErrorAction SilentlyContinue) -and `
               [bool](Get-Command Add-MpPreference -ErrorAction SilentlyContinue)

$curPaths      = @()
$curProcesses  = @()
$couldReadState = $false

if ($hasDefender) {
    try {
        $mp = Get-MpPreference
        $curPaths     = @($mp.ExclusionPath)    | Where-Object { $_ }
        $curProcesses = @($mp.ExclusionProcess) | Where-Object { $_ }
        $couldReadState = $true
    } catch {
        Write-DWLog "No se pudo leer el estado actual de Defender (suele requerir Administrador)." -Level WARN -Quiet:$Quiet
    }
} else {
    Write-DWLog "Los comandos de Defender no estan disponibles en esta sesion." -Level WARN -Quiet:$Quiet
}

# Helper: comparacion sin distinguir mayusculas/minusculas.
function Test-InList {
    param([string]$Value, [string[]]$List)
    foreach ($x in $List) {
        if ($x -and ($x.TrimEnd('\') -ieq $Value.TrimEnd('\'))) { return $true }
    }
    return $false
}

# ---------------------------------------------------------------------
# 3. Calcular que se agregaria
# ---------------------------------------------------------------------
$pathsToAdd     = New-Object System.Collections.Generic.List[object]
$processesToAdd = New-Object System.Collections.Generic.List[object]

Write-DWBanner 'Rutas a excluir'
foreach ($p in $wantPaths) {
    $already = $couldReadState -and (Test-InList -Value $p -List $curPaths)
    $onDisk  = Test-Path $p
    $noteDisk = if ($onDisk) { '' } else { '  (aun no existe en disco; se excluye igual)' }
    if ($already) {
        Write-DWLog "ya existe (omitir):  $p" -Level INFO -Quiet:$Quiet
    } else {
        Write-DWLog "AGREGAR:             $p$noteDisk" -Level DRY -Quiet:$Quiet
        $pathsToAdd.Add([PSCustomObject]@{ value = $p; preexisted = $false }) | Out-Null
    }
}

Write-DWBanner 'Carpetas de compilacion (node_modules, .next, dist, build, coverage)'
foreach ($f in $buildFolders) {
    # Buscar una raiz de desarrollo EXCLUIDA que las cubra recursivamente.
    $coveredBy = $null
    foreach ($root in $devFolders) {
        if (Test-InList -Value $root -List $wantPaths) { $coveredBy = $root; break }
    }
    if ($coveredBy) {
        Write-DWLog "$f -> cubierto por '$coveredBy' (exclusion recursiva; no necesita entrada propia)" -Level OK -Quiet:$Quiet
    } else {
        Write-DWLog "$f -> NO cubierto: no hay una raiz de dev excluida que lo contenga." -Level WARN -Quiet:$Quiet
    }
}

Write-DWBanner 'Procesos a excluir'
foreach ($proc in $wantProcesses) {
    $already = $couldReadState -and (Test-InList -Value $proc -List $curProcesses)
    if ($already) {
        Write-DWLog "ya existe (omitir):  $proc" -Level INFO -Quiet:$Quiet
    } else {
        Write-DWLog "AGREGAR:             $proc" -Level DRY -Quiet:$Quiet
        $processesToAdd.Add([PSCustomObject]@{ value = $proc; preexisted = $false }) | Out-Null
    }
}

# ---------------------------------------------------------------------
# 4. Resumen
# ---------------------------------------------------------------------
Write-DWBanner 'Resumen'
Write-DWLog ("Rutas nuevas a agregar:     {0}" -f $pathsToAdd.Count)     -Level INFO -Quiet:$Quiet
Write-DWLog ("Procesos nuevos a agregar:  {0}" -f $processesToAdd.Count) -Level INFO -Quiet:$Quiet
if (-not $couldReadState) {
    Write-DWLog "Nota: no se pudo leer el estado actual, asi que algunos 'AGREGAR' podrian ya existir." -Level WARN -Quiet:$Quiet
}

# ---------------------------------------------------------------------
# 5. Aplicar (SOLO con -Apply)
# ---------------------------------------------------------------------
if (-not $Apply) {
    Write-DWBanner 'Modo simulacion (dry-run)'
    Write-DWLog "No se modifico NADA. Defender intacto." -Level OK
    Write-DWLog "Para aplicar de verdad (requiere PowerShell como Administrador):" -Level INFO
    Write-DWLog "    powershell -ExecutionPolicy Bypass -File .\dw.ps1 defender -Apply" -Level INFO
    exit 0
}

# --- A partir de aqui SE APLICA ---

if (-not $hasDefender) {
    Write-DWLog "No se puede aplicar: los comandos de Defender no estan disponibles." -Level ERROR
    exit 1
}
if (-not (Test-DWAdmin)) {
    Write-DWLog "Se requiere PowerShell como Administrador para cambiar las exclusiones de Defender." -Level ERROR
    Write-DWLog "Abre PowerShell con 'Ejecutar como administrador' y vuelve a intentarlo con -Apply." -Level INFO
    exit 1
}

if ($pathsToAdd.Count -eq 0 -and $processesToAdd.Count -eq 0) {
    Write-DWLog "No hay nada que agregar: todas las exclusiones ya existen." -Level OK
    exit 0
}

# Respaldo del estado previo (para poder revertir).
$session = New-DWBackupSession -Name 'defender-exclusions'
$session.Entries.Add([PSCustomObject]@{
    kind      = 'defenderSnapshot'
    paths     = $curPaths
    processes = $curProcesses
}) | Out-Null

Write-DWLog "Aplicando exclusiones (Defender sigue activo)..." -Level STEP

foreach ($p in $pathsToAdd) {
    try {
        Add-MpPreference -ExclusionPath $p.value -ErrorAction Stop
        $session.Entries.Add([PSCustomObject]@{ kind='defenderPath'; value=$p.value; preexisted=$false }) | Out-Null
        Write-DWLog "Excluida ruta:   $($p.value)" -Level OK
    } catch {
        Write-DWLog "No se pudo excluir la ruta $($p.value): $($_.Exception.Message)" -Level ERROR
    }
}

foreach ($proc in $processesToAdd) {
    try {
        Add-MpPreference -ExclusionProcess $proc.value -ErrorAction Stop
        $session.Entries.Add([PSCustomObject]@{ kind='defenderProcess'; value=$proc.value; preexisted=$false }) | Out-Null
        Write-DWLog "Excluido proceso: $($proc.value)" -Level OK
    } catch {
        Write-DWLog "No se pudo excluir el proceso $($proc.value): $($_.Exception.Message)" -Level ERROR
    }
}

$manifest = Save-DWBackupManifest -Session $session

Write-DWBanner 'Aplicado'
Write-DWLog "Exclusiones aplicadas. Defender NO fue desactivado." -Level OK
Write-DWLog "Punto de respaldo: $($session.Path)" -Level INFO
Write-DWLog "Para revertir:" -Level INFO
Write-DWLog "    powershell -ExecutionPolicy Bypass -File .\dw.ps1 restore -Id $(Split-Path -Leaf $session.Path) -Apply" -Level INFO
exit 0
