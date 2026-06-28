<#
=====================================================================
 dw.ps1  -  Punto de entrada de la plataforma Developer Workstation
 ---------------------------------------------------------------------
 Uso:
   .\dw.ps1 <comando> [opciones]

 Comandos de SOLO LECTURA (no modifican nada):
   help        Muestra esta ayuda
   audit       Genera el reporte del sistema (docs/AUDIT_REPORT.md)
   status      Resumen rapido: disco, bateria, Docker, herramientas
   doctor      Diagnostico del entorno de desarrollo (node, git, etc.)
   backup      Lista los puntos de respaldo guardados

 Comandos que CAMBIAN el sistema (preview por defecto, requieren -Apply):
   optimize    Optimizaciones seguras            [pendiente: script 02]
   defender    Exclusiones de Microsoft Defender [pendiente: script 03]
   clean       Limpieza de caches de desarrollo  [pendiente: script 06]
   launch      Abre el entorno de Negocio Control[pendiente: script 05]
   restore     Revierte un punto de respaldo

 Opciones:
   -Apply      Aplica los cambios de verdad (sin esto, solo se simula)
   -Id <id>    Identificador del punto de respaldo (para restore)
   -Quiet      Menos mensajes en pantalla

 Ejemplos:
   .\dw.ps1 help
   .\dw.ps1 audit
   .\dw.ps1 status
=====================================================================
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Command = 'help',

    [switch]$Apply,
    [string]$Id,
    [switch]$Quiet,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = 'Stop'

# --- Cargar la libreria compartida ---
$Root = $PSScriptRoot
Import-Module (Join-Path $Root 'lib/DW.Common.psm1') -Force
Import-Module (Join-Path $Root 'lib/DW.Backup.psm1') -Force

Assert-DWWindows

# Lee la version de una herramienta de forma segura (sin colgarse nunca).
# Siempre pasa argumentos explicitos para no abrir consolas interactivas.
function Get-DWToolInfo {
    param([string]$Exe, [string[]]$VersionArgs = @('--version'))
    $cmd = Get-Command $Exe -ErrorAction SilentlyContinue
    if (-not $cmd) {
        return [PSCustomObject]@{ Name = $Exe; Installed = $false; Version = '-'; Path = '-' }
    }
    $ver = '-'
    try {
        $out = & $Exe @VersionArgs 2>$null
        if ($out) { $ver = (($out | Out-String).Trim() -replace "\r?\n", ' ') }
    } catch { }
    return [PSCustomObject]@{ Name = $Exe; Installed = $true; Version = $ver; Path = $cmd.Source }
}

# Mensaje estandar para comandos que aun no se han implementado.
function Show-DWPending {
    param([string]$Name, [string]$Script)
    Write-DWBanner "dw $Name"
    Write-DWLog "Este comando todavia no esta implementado." -Level WARN
    Write-DWLog "Se implementara en: $Script" -Level INFO
    Write-DWLog "No se ha modificado absolutamente nada del sistema." -Level OK
}

# =====================================================================
# Comandos
# =====================================================================

function Invoke-DWHelp {
    Write-DWBanner 'Developer Workstation  -  dw'
    Get-Help $PSCommandPath -ErrorAction SilentlyContinue | Out-Null
    Write-Host @"
Uso:  .\dw.ps1 <comando> [opciones]

  SOLO LECTURA (seguros):
    help        Muestra esta ayuda
    audit       Genera docs/AUDIT_REPORT.md
    status      Resumen rapido del equipo
    doctor      Diagnostico del entorno de desarrollo
    backup      Lista puntos de respaldo

  CAMBIAN EL SISTEMA (preview por defecto; usa -Apply para aplicar):
    optimize    Optimizaciones seguras             [pendiente]
    defender    Exclusiones de Defender            [pendiente]
    clean       Limpieza de cachas de desarrollo   [pendiente]
    launch      Abre el entorno Negocio Control    [pendiente]
    restore     Revierte un punto de respaldo

  Opciones:  -Apply   -Id <id>   -Quiet

Ejemplos:
    .\dw.ps1 audit
    .\dw.ps1 status
    .\dw.ps1 doctor
"@ -ForegroundColor Gray
}

function Invoke-DWAudit {
    Write-DWBanner 'dw audit'
    $script = Get-DWPath 'scripts/audit/01-audit-system.ps1'
    if (-not (Test-Path $script)) {
        Write-DWLog "No se encontro el script de auditoria: $script" -Level ERROR
        return
    }
    Write-DWLog "Ejecutando auditoria (solo lectura)..." -Level STEP
    & $script
    Write-DWLog "Auditoria terminada. Reporte en docs/AUDIT_REPORT.md" -Level OK
}

function Invoke-DWStatus {
    Write-DWBanner 'dw status  (solo lectura)'
    $cfg = Get-DWConfig

    # --- Disco del sistema ---
    try {
        $sys = ($env:SystemDrive).TrimEnd(':')
        $vol = Get-Volume -DriveLetter $sys -ErrorAction Stop
        $freeGB = [math]::Round($vol.SizeRemaining/1GB, 1)
        $sizeGB = [math]::Round($vol.Size/1GB, 1)
        $minGB  = $cfg.thresholds.minFreeDiskGB
        $level  = if ($freeGB -lt $minGB) { 'WARN' } else { 'OK' }
        Write-DWLog "Disco $($sys): $freeGB GB libres de $sizeGB GB (minimo deseado: $minGB GB)" -Level $level
    } catch {
        Write-DWLog "Disco: no disponible ($($_.Exception.Message))" -Level WARN
    }

    # --- Bateria ---
    try {
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
        if ($bat) {
            $pct  = $bat.EstimatedChargeRemaining
            $low  = $cfg.thresholds.lowBatteryPct
            $lvl  = if ($pct -lt $low) { 'WARN' } else { 'OK' }
            $plug = if ($bat.BatteryStatus -eq 2) { 'enchufado' } else { 'con bateria' }
            Write-DWLog "Bateria: $pct% ($plug)" -Level $lvl
        } else {
            Write-DWLog "Bateria: no detectada" -Level INFO
        }
    } catch {
        Write-DWLog "Bateria: no disponible" -Level INFO
    }

    # --- Docker Desktop (servicio) ---
    try {
        $svc = Get-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
        if ($svc) {
            $lvl = if ($svc.Status -eq 'Running') { 'OK' } else { 'INFO' }
            Write-DWLog "Docker Desktop (servicio): $($svc.Status)" -Level $lvl
        } else {
            Write-DWLog "Docker Desktop: servicio no encontrado" -Level INFO
        }
    } catch { }

    # --- Herramientas clave (presencia) ---
    $tools = 'node','git','pnpm','code'
    $present = @()
    foreach ($t in $tools) {
        if (Get-Command $t -ErrorAction SilentlyContinue) { $present += $t }
    }
    Write-DWLog "Herramientas presentes: $($present -join ', ')" -Level INFO

    # --- Proyecto ---
    $repo = Expand-DWVars $cfg.project.repoPath
    if (Test-Path $repo) {
        Write-DWLog "Repo '$($cfg.project.name)': encontrado en $repo" -Level OK
    } else {
        Write-DWLog "Repo '$($cfg.project.name)': NO encontrado en $repo (revisa config)" -Level WARN
    }
}

function Invoke-DWDoctor {
    Write-DWBanner 'dw doctor  (solo lectura)'
    Write-DWLog "Revisando herramientas de desarrollo..." -Level STEP

    $checks = @(
        @{ Exe = 'node';   Args = @('--version') },
        @{ Exe = 'npm';    Args = @('--version') },
        @{ Exe = 'pnpm';   Args = @('--version') },
        @{ Exe = 'git';    Args = @('--version') },
        @{ Exe = 'code';   Args = @('--version') },
        @{ Exe = 'claude'; Args = @('--version') },
        @{ Exe = 'docker'; Args = @('--version') }
    )

    foreach ($c in $checks) {
        $info = Get-DWToolInfo $c.Exe $c.Args
        if ($info.Installed) {
            Write-DWLog ("{0,-8} OK   {1}" -f $info.Name, $info.Version) -Level OK
        } else {
            Write-DWLog ("{0,-8} falta (no esta en el PATH)" -f $info.Name) -Level WARN
        }
    }
}

function Invoke-DWBackupList {
    Write-DWBanner 'dw backup  (puntos de respaldo)'
    $points = Get-DWRestorePoints
    if (-not $points -or $points.Count -eq 0) {
        Write-DWLog "No hay puntos de respaldo todavia (se crean cuando aplicas un cambio)." -Level INFO
        return
    }
    foreach ($p in $points) {
        Write-DWLog ("{0}  ({1} cambios)  {2}" -f $p.Id, $p.Entries, $p.Name) -Level INFO
    }
    Write-DWLog "Para revertir uno:  .\dw.ps1 restore -Id <id> -Apply" -Level INFO
}

function Invoke-DWRestore {
    Write-DWBanner 'dw restore'
    if (-not $Id) {
        Write-DWLog "Falta el -Id del punto a revertir. Usa 'dw backup' para verlos." -Level ERROR
        return
    }
    if (-not $Apply) {
        Write-DWLog "Modo simulacion (sin -Apply). Asi se veria la reversion:" -Level DRY
    }
    Restore-DWPoint -Id $Id -Apply:$Apply | Out-Null
}

# =====================================================================
# Despachador
# =====================================================================
switch ($Command.ToLower()) {
    'help'     { Invoke-DWHelp }
    'audit'    { Invoke-DWAudit }
    'status'   { Invoke-DWStatus }
    'doctor'   { Invoke-DWDoctor }
    'backup'   { Invoke-DWBackupList }
    'restore'  { Invoke-DWRestore }

    'optimize' {
        & (Get-DWPath 'scripts/optimize/02-optimize-safe.ps1') -Apply:$Apply -Quiet:$Quiet
    }
    'defender' {
        & (Get-DWPath 'scripts/security/03-defender-exclusions.ps1') -Apply:$Apply -Quiet:$Quiet
    }
    'clean'    { Show-DWPending 'clean'    'scripts/maintenance/06-clean-dev-cache.ps1' }
    'launch'   { Show-DWPending 'launch'   'scripts/launcher/05-negocio-control-launcher.ps1' }

    default {
        Write-DWLog "Comando desconocido: '$Command'" -Level ERROR
        Invoke-DWHelp
    }
}
