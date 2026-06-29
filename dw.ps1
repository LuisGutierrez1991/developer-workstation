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
   optimize    Optimizaciones seguras (rutas largas, plan de energia)
   defender    Exclusiones de Microsoft Defender para velocidad de dev
   clean       Maintenance Center: limpia caches/temporales regenerables
   restore     Revierte un punto de respaldo

 Comando que ABRE herramientas:
   launch      Abre el entorno del proyecto (editor + terminal + URLs)

 Opciones:
   -Apply      Aplica los cambios de verdad (sin esto, solo se simula)
   -Project    (clean) limpia solo .next/dist/coverage del repo
   -ShowOnly   (launch) muestra el plan sin abrir nada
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

    # Flags para 'launch'
    [switch]$ShowOnly,
    [switch]$NoEditor,
    [switch]$NoTerminal,
    [switch]$NoBrowser,

    # Flag para 'clean'
    [switch]$Project,

    # Flag para 'status' (salida JSON aditiva)
    [switch]$Json,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = 'Stop'

# --- Cargar la libreria compartida ---
$Root = $PSScriptRoot
Import-Module (Join-Path $Root 'lib/DW.Common.psm1') -Force
Import-Module (Join-Path $Root 'lib/DW.Backup.psm1') -Force

Assert-DWWindows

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
    audit       Auditoria del sistema -> docs/AUDIT_REPORT.md
    doctor      Developer Doctor: 17 chequeos + Developer Score
    status      Resumen rapido: disco, bateria, Docker, repo
    backup      Lista los puntos de respaldo

  CAMBIAN EL SISTEMA (preview por defecto; usa -Apply para aplicar):
    optimize    Optimizaciones seguras (rutas largas, plan de energia)
    defender    Exclusiones de Microsoft Defender para velocidad de dev
    clean       Maintenance Center: limpia caches/temporales regenerables
    restore     Revierte un punto de respaldo

  ABRE HERRAMIENTAS:
    launch      Abre el entorno del proyecto (editor + terminal + URLs)

  Opciones por comando:
    -Apply              Aplica los cambios (sin esto, solo se simula)
    -Project            (clean) limpia solo .next/dist/coverage del repo
    -ShowOnly           (launch) muestra el plan sin abrir nada
    -NoEditor -NoTerminal -NoBrowser   (launch) omite esa parte
    -Id <id>            (restore) punto de respaldo a revertir
    -Quiet              Menos salida en pantalla

Ejemplos:
    .\dw.ps1 doctor
    .\dw.ps1 optimize           # previsualiza
    .\dw.ps1 optimize -Apply    # aplica (requiere Administrador)
    .\dw.ps1 clean -Project     # solo build outputs del proyecto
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
    param([switch]$Json)
    $cfg = Get-DWConfig

    # =================================================================
    # 1) Recolectar datos UNA sola vez (compartido por ambas salidas)
    # =================================================================

    # Disco
    $disk = [ordered]@{ drive = $null }
    try {
        $sys = ($env:SystemDrive).TrimEnd(':')
        $vol = Get-Volume -DriveLetter $sys -ErrorAction Stop
        $freeGB = [math]::Round($vol.SizeRemaining/1GB, 1)
        $sizeGB = [math]::Round($vol.Size/1GB, 1)
        $minGB  = [double]$cfg.thresholds.minFreeDiskGB
        $disk = [ordered]@{
            drive = $sys; freeGB = $freeGB; sizeGB = $sizeGB; minFreeGB = $minGB
            status = if ($freeGB -lt $minGB) { 'WARN' } else { 'OK' }
        }
    } catch { $disk = [ordered]@{ drive = $null; error = "$($_.Exception.Message)" } }

    # Bateria
    $battery = [ordered]@{ present = $false }
    try {
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
        if ($bat) {
            $pct = [int]$bat.EstimatedChargeRemaining
            $low = [int]$cfg.thresholds.lowBatteryPct
            $battery = [ordered]@{
                present = $true; percent = $pct; pluggedIn = ($bat.BatteryStatus -eq 2)
                status = if ($pct -lt $low) { 'WARN' } else { 'OK' }
            }
        }
    } catch { $battery = [ordered]@{ present = $false } }

    # RAM
    $ram = [ordered]@{ present = $false }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $totalGB = [math]::Round($os.TotalVisibleMemorySize/1MB, 1)   # KB -> GB
        $freeGB  = [math]::Round($os.FreePhysicalMemory/1MB, 1)
        $usedGB  = [math]::Round($totalGB - $freeGB, 1)
        $usedPct = if ($totalGB -gt 0) { [int][math]::Round(($usedGB/$totalGB)*100) } else { 0 }
        $ram = [ordered]@{
            present = $true; totalGB = $totalGB; freeGB = $freeGB; usedGB = $usedGB
            usedPct = $usedPct; status = if ($usedPct -ge 90) { 'WARN' } else { 'OK' }
        }
    } catch { $ram = [ordered]@{ present = $false } }

    # Docker (instalado + estado del servicio; NO lo inicia ni lo toca)
    $docker = [ordered]@{ installed = [bool](Get-Command docker -ErrorAction SilentlyContinue); service = 'not-found' }
    try {
        $svc = Get-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
        if ($svc) { $docker.service = "$($svc.Status)" }
    } catch { }

    # Herramientas clave (presencia)
    $toolNames = 'node','git','pnpm','code'
    $present = @($toolNames | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue })

    # Proyecto
    $repo = Expand-DWVars $cfg.project.repoPath
    $project = [ordered]@{ name = $cfg.project.name; repoPath = $repo; exists = (Test-Path $repo) }

    # Reportes generados (ultima modificacion)
    function Get-DWReportInfo { param([string]$Rel)
        $p = Get-DWPath $Rel
        if (Test-Path $p) { return [ordered]@{ exists = $true; modified = (Get-Item $p).LastWriteTime.ToString('s') } }
        return [ordered]@{ exists = $false; modified = $null }
    }
    $reports = [ordered]@{
        doctor      = Get-DWReportInfo 'docs/DEV_ENVIRONMENT_REPORT.md'
        maintenance = Get-DWReportInfo 'docs/MAINTENANCE_REPORT.md'
        audit       = Get-DWReportInfo 'docs/AUDIT_REPORT.md'
        optimize    = Get-DWReportInfo 'docs/OPTIMIZATION_PLAN.md'
        launcher    = Get-DWReportInfo 'docs/LAUNCHER_GUIDE.md'
    }

    # Developer Score (del ULTIMO reporte de doctor, si existe; status NO re-ejecuta doctor)
    $score = [ordered]@{ available = $false }
    $docRep = Get-DWPath 'docs/DEV_ENVIRONMENT_REPORT.md'
    if (Test-Path $docRep) {
        try {
            $txt = Get-Content $docRep -Raw
            $m = [regex]::Match($txt, 'Developer Score:\s*(\d+)\s*/\s*(\d+)')
            if ($m.Success) {
                $okM   = [regex]::Match($txt, '(?m)^- OK:\s*(\d+)')
                $warnM = [regex]::Match($txt, '(?m)^- WARNING:\s*(\d+)')
                $errM  = [regex]::Match($txt, '(?m)^- ERROR:\s*(\d+)')
                $score = [ordered]@{
                    available      = $true
                    value          = [int]$m.Groups[1].Value
                    max            = [int]$m.Groups[2].Value
                    ok             = if ($okM.Success)   { [int]$okM.Groups[1].Value }   else { $null }
                    warn           = if ($warnM.Success) { [int]$warnM.Groups[1].Value } else { $null }
                    error          = if ($errM.Success)  { [int]$errM.Groups[1].Value }  else { $null }
                    reportModified = (Get-Item $docRep).LastWriteTime.ToString('s')
                }
            }
        } catch { }
    }

    # Estado general (derivado de las senales disponibles)
    $signals = New-Object System.Collections.Generic.List[string]
    if ($disk.drive)      { $signals.Add($disk.status) }
    if ($ram.present)     { $signals.Add($ram.status) }
    if ($battery.present) { $signals.Add($battery.status) }
    if (-not $project.exists) { $signals.Add('WARN') }
    if ($score.available) {
        $sScore = if ($score.value -ge 85) { 'OK' } elseif ($score.value -ge 60) { 'WARN' } else { 'ERROR' }
        $signals.Add($sScore)
    }
    $overallStatus = if ($signals -contains 'ERROR') { 'ERROR' } elseif ($signals -contains 'WARN') { 'WARN' } else { 'OK' }
    $overallLabel  = switch ($overallStatus) { 'OK' { 'Saludable' } 'WARN' { 'Atencion' } 'ERROR' { 'Problemas' } }
    $overall = [ordered]@{ status = $overallStatus; label = $overallLabel }

    # =================================================================
    # 2) Salida JSON (ADITIVA): solo JSON limpio a stdout, sin banner/logs
    # =================================================================
    if ($Json) {
        $obj = [ordered]@{
            schemaVersion = 2
            generatedAt   = (Get-Date).ToString('s')
            computer      = $env:COMPUTERNAME
            user          = $env:USERNAME
            overall       = $overall
            score         = $score
            disk          = $disk
            ram           = $ram
            battery       = $battery
            docker        = $docker
            tools         = $present
            project       = $project
            reports       = $reports
        }
        $obj | ConvertTo-Json -Depth 6
        return
    }

    # =================================================================
    # 3) Salida humana (comportamiento ACTUAL, sin cambios visibles)
    # =================================================================
    Write-DWBanner 'dw status  (solo lectura)'
    if ($disk.drive) {
        Write-DWLog "Disco $($disk.drive): $($disk.freeGB) GB libres de $($disk.sizeGB) GB (minimo deseado: $($disk.minFreeGB) GB)" -Level $disk.status
    } else {
        Write-DWLog "Disco: no disponible" -Level WARN
    }
    if ($battery.present) {
        $plug = if ($battery.pluggedIn) { 'enchufado' } else { 'con bateria' }
        Write-DWLog "Bateria: $($battery.percent)% ($plug)" -Level $battery.status
    } else {
        Write-DWLog "Bateria: no detectada" -Level INFO
    }
    if ($docker.service -ne 'not-found') {
        $lvl = if ($docker.service -eq 'Running') { 'OK' } else { 'INFO' }
        Write-DWLog "Docker Desktop (servicio): $($docker.service)" -Level $lvl
    } else {
        Write-DWLog "Docker Desktop: servicio no encontrado" -Level INFO
    }
    Write-DWLog "Herramientas presentes: $($present -join ', ')" -Level INFO
    if ($project.exists) {
        Write-DWLog "Repo '$($project.name)': encontrado en $($project.repoPath)" -Level OK
    } else {
        Write-DWLog "Repo '$($project.name)': NO encontrado en $($project.repoPath) (revisa config)" -Level WARN
    }
}

function Invoke-DWDoctor {
    # El "Developer Doctor" completo vive en su propio script (solo lectura).
    & (Get-DWPath 'scripts/environment/04-dev-environment-check.ps1') -Quiet:$Quiet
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
    'status'   {
        # Acepta -Json o la forma --json (que cae en $Rest).
        $jsonFlag = $Json -or ($Rest -contains '--json') -or ($Rest -contains '--Json')
        Invoke-DWStatus -Json:$jsonFlag
    }
    'doctor'   { Invoke-DWDoctor }
    'backup'   { Invoke-DWBackupList }
    'restore'  { Invoke-DWRestore }

    'optimize' {
        & (Get-DWPath 'scripts/optimize/02-optimize-safe.ps1') -Apply:$Apply -Quiet:$Quiet
    }
    'defender' {
        & (Get-DWPath 'scripts/security/03-defender-exclusions.ps1') -Apply:$Apply -Quiet:$Quiet
    }
    'clean'    {
        # Acepta tanto -Project como la forma --Project (que cae en $Rest).
        $projFlag = $Project -or ($Rest -contains '--Project') -or ($Rest -contains '--project')
        & (Get-DWPath 'scripts/maintenance/06-clean-dev-cache.ps1') -Apply:$Apply -Project:$projFlag -Quiet:$Quiet
    }
    'launch'   {
        & (Get-DWPath 'scripts/launcher/05-negocio-control-launcher.ps1') `
            -ShowOnly:$ShowOnly -NoEditor:$NoEditor -NoTerminal:$NoTerminal -NoBrowser:$NoBrowser -Quiet:$Quiet
    }

    default {
        Write-DWLog "Comando desconocido: '$Command'" -Level ERROR
        Invoke-DWHelp
        exit 2
    }
}
