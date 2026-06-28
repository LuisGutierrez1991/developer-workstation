<#
=====================================================================
 06-clean-dev-cache.ps1   (Maintenance Center)
 ---------------------------------------------------------------------
 Plataforma: Developer Workstation
 Objetivo  : Centro de mantenimiento. Revisa y limpia SOLO elementos
             regenerables, mostrando espacio recuperable y recuperado.

 SEGURIDAD (igual que el resto):
   - Dry-run por defecto. Solo limpia con -Apply.
   - No requiere Internet.
   - Crea un manifiesto de respaldo (auditoria) al aplicar.
   - Nunca elimina nada critico ni archivos del usuario.
   - Nunca toca: .git, node_modules, .env, prisma, uploads, logs del
     proyecto. Solo build outputs regenerables (.next, dist, coverage).

 LIMPIA (regenerables):
   Node      : npm cache, pnpm store prune, yarn cache (si existe)
   Proyecto  : .next, dist, coverage (del repo configurado)
   Temporales: %TEMP% (items > 1 dia), logs temporales de la plataforma
 SOLO INFORMA (no borra):
   Git       : ramas merged, worktrees  (NO gc, NO clean)
   Docker    : uso de imagenes/contenedores/volumenes (sugiere prune)

 Parametros:
   -Apply      Ejecuta la limpieza (sin esto, solo simula).
   -Project    Limpia UNICAMENTE .next/dist/coverage del repo configurado.
   -Quiet      Menos salida.

 Uso:
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean -Apply
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean --Project
=====================================================================
#>

[CmdletBinding()]
param(
    [switch]$Apply,
    [switch]$Project,
    [switch]$Quiet,
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

$LibDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'lib'
Import-Module (Join-Path $LibDir 'DW.Common.psm1') -Force
Import-Module (Join-Path $LibDir 'DW.Backup.psm1') -Force

Assert-DWWindows
$titleMode = if ($Project) { 'Maintenance Center  (modo --Project)' } else { 'Maintenance Center' }
Write-DWBanner "dw clean  -  $titleMode"
if (-not $Apply) { Write-DWLog "MODO SIMULACION (dry-run). No se borrara nada." -Level DRY }
Write-DWLog "No requiere Internet. Nunca toca proyectos salvo build outputs regenerables." -Level INFO -Quiet:$Quiet

$cfg  = if ($ConfigPath) { Get-DWConfig -ConfigPath $ConfigPath } else { Get-DWConfig }
$repo = Expand-DWVars $cfg.project.repoPath

$sw = [System.Diagnostics.Stopwatch]::StartNew()

# Sesion de respaldo (solo manifiesto/auditoria; lo limpiado es regenerable).
$session = $null
if ($Apply) { $session = New-DWBackupSession -Name 'clean-dev-cache' }

# ---------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------
function Get-DirSize {
    param([string]$Path)
    if (-not $Path -or -not (Test-Path $Path)) { return 0 }
    try {
        $s = (Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue |
              Measure-Object -Property Length -Sum).Sum
        if ($null -eq $s) { return 0 } else { return [double]$s }
    } catch { return 0 }
}

function Format-Size {
    param([double]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes/1GB)) }
    elseif ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes/1MB)) }
    elseif ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes/1KB)) }
    else { return ('{0} B' -f [int]$Bytes) }
}

$rows = New-Object System.Collections.Generic.List[object]
function Add-Row {
    param(
        [string]$Category, [string]$Item, [string]$Detail,
        [double]$Before, [double]$After, [string]$Action,
        [string]$Note = '', [bool]$InEstimate = $true
    )
    $rows.Add([PSCustomObject]@{
        Category=$Category; Item=$Item; Detail=$Detail
        Before=$Before; After=$After; Recovered=[math]::Max(0,$Before-$After)
        Action=$Action; Note=$Note; InEstimate=$InEstimate
    }) | Out-Null
    $msg = "$Item : $(Format-Size $Before)"
    if ($Action -eq 'limpiar' -and $Apply) { $msg += " -> recuperado $(Format-Size ([math]::Max(0,$Before-$After)))" }
    $lvl = if ($Action -eq 'limpiar') { 'STEP' } else { 'INFO' }
    Write-DWLog $msg -Level $lvl -Quiet:$Quiet
}

# Registra en el manifiesto lo que se elimino (auditoria).
function Record-Cleaned {
    param([string]$PathOrItem, [double]$Bytes)
    if ($session) {
        $session.Entries.Add([PSCustomObject]@{ kind='cleaned'; value=$PathOrItem; bytes=[long]$Bytes }) | Out-Null
    }
}

# Limpia una carpeta (mide antes/despues). Accion real solo con -Apply.
function Clean-Folder {
    param(
        [string]$Category, [string]$Item, [string]$Path,
        [scriptblock]$CustomApply = $null, [string]$Note = '', [bool]$InEstimate = $true
    )
    $before = Get-DirSize $Path
    $after  = $before
    if ($Apply -and $before -gt 0) {
        # OJO: los comandos nativos (npm/pnpm/yarn) escriben avisos en stderr.
        # Con EAP='Stop' eso se escala a error fatal y aborta la limpieza, asi
        # que aqui usamos 'Continue' y medimos antes/despues como verdad real.
        $prevEAP = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            if ($CustomApply) { & $CustomApply } else { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue }
        } catch {
            Write-DWLog "Aviso al limpiar $Item : $($_.Exception.Message)" -Level WARN -Quiet:$Quiet
        } finally {
            $ErrorActionPreference = $prevEAP
        }
        $after = Get-DirSize $Path
        # Manifiesto: registrar lo REALMENTE liberado, no el estimado previo.
        Record-Cleaned $Path ([math]::Max(0, $before - $after))
    }
    Add-Row $Category $Item $Path $before $after 'limpiar' $Note $InEstimate
}

# Busca build outputs regenerables del repo, excluyendo lo protegido.
function Get-ProjectArtifacts {
    param([string]$Repo)
    if (-not (Test-Path $Repo)) { return @() }
    $targets   = '.next','dist','coverage'
    $protected = '\node_modules\','\.git\','\prisma\','\uploads\'
    $found = New-Object System.Collections.Generic.List[string]
    foreach ($t in $targets) {
        $dirs = Get-ChildItem -LiteralPath $Repo -Recurse -Directory -Force -Filter $t -ErrorAction SilentlyContinue
        foreach ($d in $dirs) {
            $p = $d.FullName
            $skip = $false
            foreach ($pr in $protected) { if ($p -like "*$pr*") { $skip = $true; break } }
            if (-not $skip) { $found.Add($p) | Out-Null }
        }
    }
    return $found
}

# =====================================================================
# PROYECTO: .next / dist / coverage  (siempre se hace; en --Project es lo unico)
# =====================================================================
Write-DWBanner 'Proyecto: build outputs regenerables (.next, dist, coverage)'
if (-not (Test-Path $repo)) {
    Write-DWLog "Repo no encontrado: $repo (se omite la limpieza de proyecto)." -Level WARN -Quiet:$Quiet
} else {
    $artifacts = Get-ProjectArtifacts -Repo $repo
    if (-not $artifacts -or $artifacts.Count -eq 0) {
        Write-DWLog "Sin build outputs (.next/dist/coverage) en el repo. Nada que limpiar." -Level OK -Quiet:$Quiet
    } else {
        foreach ($a in $artifacts) {
            $kind = Split-Path -Leaf $a
            $rel  = $a.Substring($repo.Length).TrimStart('\')
            Clean-Folder 'Proyecto' "$kind ($rel)" $a -Note 'build regenerable'
        }
    }
}

if (-not $Project) {
    # =================================================================
    # NODE: npm cache, pnpm store prune, yarn cache
    # =================================================================
    Write-DWBanner 'Node: caches'
    # npm cache
    $npmCache = ''
    try { $npmCache = (npm config get cache 2>$null | Out-String).Trim() } catch { }
    if ($npmCache -and (Test-Path $npmCache)) {
        Clean-Folder 'Node' 'npm cache' $npmCache -CustomApply { npm cache clean --force 2>$null | Out-Null }
    } else {
        Write-DWLog "npm cache: no encontrado." -Level INFO -Quiet:$Quiet
    }
    # pnpm store prune (solo elimina lo NO referenciado -> estimado variable)
    $pnpmStore = ''
    try { $pnpmStore = (pnpm store path 2>$null | Out-String).Trim() } catch { }
    if ($pnpmStore -and (Test-Path $pnpmStore)) {
        Clean-Folder 'Node' 'pnpm store (prune)' $pnpmStore -CustomApply { pnpm store prune 2>$null | Out-Null } `
            -Note 'prune: solo paquetes NO referenciados' -InEstimate $false
    } else {
        Write-DWLog "pnpm store: no encontrado." -Level INFO -Quiet:$Quiet
    }
    # yarn cache (si existe)
    if (Get-Command yarn -ErrorAction SilentlyContinue) {
        $yarnCache = ''
        try { $yarnCache = (yarn cache dir 2>$null | Out-String).Trim() } catch { }
        if ($yarnCache -and (Test-Path $yarnCache)) {
            Clean-Folder 'Node' 'yarn cache' $yarnCache -CustomApply { yarn cache clean 2>$null | Out-Null }
        }
    } else {
        Write-DWLog "yarn: no instalado (se omite)." -Level INFO -Quiet:$Quiet
    }

    # =================================================================
    # TEMPORALES: %TEMP% (items > 1 dia) + logs de la plataforma
    # =================================================================
    Write-DWBanner 'Temporales'
    $cutoff = (Get-Date).AddDays(-1)
    $temp = $env:TEMP
    try {
        $items = @(Get-ChildItem -LiteralPath $temp -Force -ErrorAction SilentlyContinue |
                   Where-Object { $_.LastWriteTime -lt $cutoff })
        $before = 0.0
        foreach ($it in $items) {
            if ($it.PSIsContainer) { $before += Get-DirSize $it.FullName } else { $before += [double]$it.Length }
        }
        $after = $before
        if ($Apply -and $before -gt 0) {
            foreach ($it in $items) {
                Remove-Item -LiteralPath $it.FullName -Recurse -Force -ErrorAction SilentlyContinue
            }
            # recalcular lo que quedo de esos items (los en uso quedan)
            $after = 0.0
            foreach ($it in $items) { if (Test-Path $it.FullName) { if ($it.PSIsContainer) { $after += Get-DirSize $it.FullName } else { $after += [double]$it.Length } } }
            # Manifiesto: lo REALMENTE liberado.
            Record-Cleaned "$temp (items > 1 dia)" ([math]::Max(0, $before - $after))
        }
        Add-Row 'Temporales' '%TEMP% (items > 1 dia)' $temp $before $after 'limpiar' 'omite archivos en uso/recientes'
    } catch {
        Write-DWLog "No se pudo procesar %TEMP%." -Level WARN -Quiet:$Quiet
    }
    # Logs de la plataforma (regenerables), excepto el de hoy
    $logsDir = Get-DWPath 'logs'
    $today = (Get-Date -Format 'yyyyMMdd')
    $oldLogs = @(Get-ChildItem -LiteralPath $logsDir -Filter 'dw-*.log' -File -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -notlike "*$today*" })
    $lb = 0.0; foreach ($l in $oldLogs) { $lb += [double]$l.Length }
    $la = $lb
    if ($Apply -and $lb -gt 0) {
        foreach ($l in $oldLogs) { Remove-Item -LiteralPath $l.FullName -Force -ErrorAction SilentlyContinue }
        $la = 0.0
        foreach ($l in $oldLogs) { if (Test-Path $l.FullName) { $la += [double]$l.Length } }
        Record-Cleaned "$logsDir (logs antiguos)" ([math]::Max(0, $lb - $la))
    }
    Add-Row 'Temporales' 'Logs antiguos de la plataforma' $logsDir $lb $la 'limpiar' 'conserva el log de hoy'

    # =================================================================
    # GIT: solo informar (NO borrar, NO gc, NO clean)
    # =================================================================
    Write-DWBanner 'Git (solo informar, no se borra nada)'
    if ((Test-Path $repo) -and (Test-Path (Join-Path $repo '.git'))) {
        try {
            $merged = @(git -C $repo branch --merged 2>$null | ForEach-Object { $_.TrimStart('* ').Trim() } |
                        Where-Object { $_ -and $_ -notmatch '^\(' -and $_ -notin @('main','master') })
            $mergedTxt = if ($merged.Count) { "$($merged.Count): $($merged -join ', ')" } else { 'ninguna' }
            Write-DWLog "Ramas merged (solo informativo, NO se borran): $mergedTxt" -Level INFO -Quiet:$Quiet
            Add-Row 'Git' 'Ramas merged' $repo 0 0 'informar' $mergedTxt $false

            $wt = @(git -C $repo worktree list 2>$null)
            Write-DWLog "Worktrees: $($wt.Count)" -Level INFO -Quiet:$Quiet
            Add-Row 'Git' 'Worktrees' $repo 0 0 'informar' "$($wt.Count) (no se tocan)" $false
            Write-DWLog "NO se ejecuta git gc ni git clean." -Level INFO -Quiet:$Quiet
        } catch {
            Write-DWLog "No se pudo leer info de Git." -Level WARN -Quiet:$Quiet
        }
    } else {
        Write-DWLog "Repo git no disponible; se omite info de Git." -Level INFO -Quiet:$Quiet
    }

    # =================================================================
    # DOCKER: solo informar (NO borrar, NO iniciar Docker)
    # =================================================================
    Write-DWBanner 'Docker (solo informar, no se borra nada)'
    if (Get-Command docker -ErrorAction SilentlyContinue) {
        $svc = Get-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -eq 'Running') {
            try {
                $df = (docker system df 2>$null | Out-String).Trim()
                Write-DWLog "Uso de disco de Docker:" -Level INFO -Quiet:$Quiet
                foreach ($ln in ($df -split "\r?\n")) { Write-DWLog "  $ln" -Level INFO -Quiet:$Quiet }
                Add-Row 'Docker' 'Uso de disco' 'docker system df' 0 0 'sugerir' 'ver detalle arriba' $false
            } catch {
                Write-DWLog "No se pudo consultar Docker." -Level WARN -Quiet:$Quiet
            }
        } else {
            Write-DWLog "Docker Desktop esta detenido. No se inicia ni se consulta." -Level INFO -Quiet:$Quiet
            Add-Row 'Docker' 'Estado' 'servicio' 0 0 'sugerir' 'detenido (no se toca)' $false
        }
        Write-DWLog "Sugerencia (NO ejecutada): docker system prune  para liberar espacio." -Level INFO -Quiet:$Quiet
    } else {
        Write-DWLog "Docker no instalado (se omite)." -Level INFO -Quiet:$Quiet
    }
}

$sw.Stop()

# =====================================================================
# Totales
# =====================================================================
Write-DWBanner 'Resumen'
$cleanRows = @($rows | Where-Object { $_.Action -eq 'limpiar' })
$estRows   = @($cleanRows | Where-Object { $_.InEstimate })
$estRecoverable = ($estRows | Measure-Object -Property Before -Sum).Sum
$actualRecovered = ($cleanRows | Measure-Object -Property Recovered -Sum).Sum
if ($null -eq $estRecoverable) { $estRecoverable = 0 }
if ($null -eq $actualRecovered) { $actualRecovered = 0 }
$elapsed = '{0:N1}s' -f $sw.Elapsed.TotalSeconds

Write-DWLog ("Espacio recuperable estimado: {0}" -f (Format-Size $estRecoverable)) -Level OK
if ($Apply) {
    Write-DWLog ("Espacio realmente recuperado: {0}" -f (Format-Size $actualRecovered)) -Level OK
} else {
    Write-DWLog "Espacio realmente recuperado: 0 B (dry-run, no se borro nada)" -Level OK
}
Write-DWLog ("Tiempo de ejecucion: {0}" -f $elapsed) -Level INFO

if ($session) {
    Save-DWBackupManifest -Session $session | Out-Null
    Write-DWLog "Manifiesto de limpieza: $($session.Path)" -Level INFO
}

# =====================================================================
# Reporte docs/MAINTENANCE_REPORT.md
# =====================================================================
$reportPath = Get-DWPath 'docs/MAINTENANCE_REPORT.md'
$now  = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$mode = if ($Apply) { 'APLICADO (-Apply)' } else { 'PREVIEW (dry-run)' }
$scope = if ($Project) { 'Solo proyecto (--Project)' } else { 'Completo' }

$md = New-Object System.Collections.Generic.List[string]
$md.Add('# Maintenance Report - Developer Workstation')
$md.Add('')
$md.Add("**Generado:** $now")
$md.Add("**Modo:** $mode   |   **Alcance:** $scope")
$md.Add("**Tiempo de ejecucion:** $elapsed")
$md.Add('')
$md.Add("- **Espacio recuperable estimado:** $(Format-Size $estRecoverable)")
$md.Add("- **Espacio realmente recuperado:** $(if ($Apply) { Format-Size $actualRecovered } else { '0 B (dry-run)' })")
$md.Add('')
$md.Add('## Tabla antes / despues')
$md.Add('')
$md.Add('| Categoria | Elemento | Antes | Despues | Recuperado | Accion |')
$md.Add('|-----------|----------|-------|---------|------------|--------|')
foreach ($r in $rows) {
    $md.Add("| $($r.Category) | $($r.Item) | $(Format-Size $r.Before) | $(Format-Size $r.After) | $(Format-Size $r.Recovered) | $($r.Action) |")
}
$md.Add('')
$md.Add('## Que se limpia (regenerable)')
$md.Add('- Node: npm cache, pnpm store prune, yarn cache (si existe).')
$md.Add('- Proyecto: `.next`, `dist`, `coverage` (build outputs).')
$md.Add('- Temporales: `%TEMP%` (items > 1 dia) y logs antiguos de la plataforma.')
$md.Add('')
$md.Add('## Que NUNCA se toca')
$md.Add('- `.git`, `node_modules`, `.env`, `prisma`, `uploads`, logs del proyecto.')
$md.Add('- Archivos del usuario.')
$md.Add('- Git: no `gc`, no `clean`, no borra ramas/worktrees (solo informa).')
$md.Add('- Docker: no borra nada (solo informa y sugiere `docker system prune`).')
$md.Add('')
$md.Add('## Como aplicar / alcance')
$md.Add('```powershell')
$md.Add('# Limpieza completa (con respaldo de auditoria)')
$md.Add('powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean -Apply')
$md.Add('')
$md.Add('# Solo build outputs del proyecto (.next/dist/coverage)')
$md.Add('powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean --Project -Apply')
$md.Add('```')

New-DWDirectory (Get-DWPath 'docs') | Out-Null
$md -join "`r`n" | Out-File -FilePath $reportPath -Encoding utf8 -Force
Write-DWLog "Reporte generado: $reportPath" -Level OK -Quiet:$Quiet

exit 0
