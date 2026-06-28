<#
=====================================================================
 04-dev-environment-check.ps1   ("Developer Doctor")
 ---------------------------------------------------------------------
 Plataforma: Developer Workstation
 Objetivo  : Validar que la estacion esta lista para desarrollar
             Negocio Control. Calcula un Developer Score (0-100).

 ES 100% SOLO LECTURA:
   - No modifica nada. No instala nada.
   - No pide permisos de Administrador (los chequeos que requeririan
     admin se degradan a "no legible" sin fallar ni elevar).
   - Registra en logs/ y genera docs/DEV_ENVIRONMENT_REPORT.md

 Uso:
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 doctor
=====================================================================
#>

[CmdletBinding()]
param(
    [switch]$Quiet,
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

$LibDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'lib'
Import-Module (Join-Path $LibDir 'DW.Common.psm1') -Force
Import-Module (Join-Path $LibDir 'DW.Backup.psm1') -Force

Assert-DWWindows
Write-DWBanner 'dw doctor  -  Developer Doctor (solo lectura)'
$cfg = if ($ConfigPath) { Get-DWConfig -ConfigPath $ConfigPath } else { Get-DWConfig }

# ---------------------------------------------------------------------
# Infraestructura de chequeos y puntaje
# ---------------------------------------------------------------------
$checks = New-Object System.Collections.Generic.List[object]

# Mapea estado -> color/nivel de log
function Get-DWLevel { param([string]$Status)
    switch ($Status) { 'OK'{'OK'} 'WARN'{'WARN'} 'ERROR'{'ERROR'} default{'INFO'} }
}

# Registra un chequeo. Si no se pasa Fraction, se deduce del estado.
# Weight 0 => el chequeo aparece en la tabla pero NO afecta el puntaje.
function Add-Check {
    param(
        [string]$Id, [string]$Category, [string]$Name, [string]$Status,
        [string]$Detail = '', [double]$Weight = 0, [double]$Fraction = -1,
        [string]$Reco = ''
    )
    if ($Fraction -lt 0) {
        $Fraction = switch ($Status) { 'OK'{1} 'WARN'{0.5} 'ERROR'{0} default{0} }
    }
    $checks.Add([PSCustomObject]@{
        Id=$Id; Category=$Category; Name=$Name; Status=$Status; Detail=$Detail
        Weight=$Weight; Points=([math]::Round($Weight*$Fraction,2)); Reco=$Reco
    }) | Out-Null
    Write-DWLog ("{0}: {1}" -f $Name, $Detail) -Level (Get-DWLevel $Status) -Quiet:$Quiet
}

# Busca una herramienta y lee su version sin colgarse (args explicitos).
function Get-Tool {
    param([string]$Exe, [string[]]$VerArgs = @('--version'))
    $c = Get-Command $Exe -ErrorAction SilentlyContinue
    if (-not $c) { return [PSCustomObject]@{ Found=$false; Version=''; Path='' } }
    $v = ''
    try {
        $o = & $Exe @VerArgs 2>$null
        if ($o) { $v = (($o | Out-String).Trim() -replace "\r?\n", ' ') }
    } catch { }
    return [PSCustomObject]@{ Found=$true; Version=$v; Path=$c.Source }
}

# =====================================================================
# 1. Node / npm / pnpm
# =====================================================================
Write-DWBanner '1. Node / npm / pnpm'
$node = Get-Tool node
if ($node.Found) { Add-Check '1a' 'Runtime' 'Node.js' 'OK' $node.Version 10 }
else { Add-Check '1a' 'Runtime' 'Node.js' 'ERROR' 'no instalado' 10 -Reco 'Instala Node.js LTS.' }

$npm = Get-Tool npm
if ($npm.Found) { Add-Check '1b' 'Runtime' 'npm' 'OK' $npm.Version 5 }
else { Add-Check '1b' 'Runtime' 'npm' 'ERROR' 'no instalado' 5 -Reco 'npm viene con Node.js.' }

$pnpm = Get-Tool pnpm
if ($pnpm.Found) { Add-Check '1c' 'Runtime' 'pnpm' 'OK' $pnpm.Version 5 }
else { Add-Check '1c' 'Runtime' 'pnpm' 'WARN' 'no encontrado' 5 -Reco 'Recomendado: corepack enable  (o npm i -g pnpm).' }

# =====================================================================
# 2. Git / GitHub CLI
# =====================================================================
Write-DWBanner '2. Git / GitHub CLI'
$git = Get-Tool git
if ($git.Found) { Add-Check '2a' 'Control de versiones' 'Git' 'OK' $git.Version 10 }
else { Add-Check '2a' 'Control de versiones' 'Git' 'ERROR' 'no instalado' 10 -Reco 'Instala Git para Windows.' }

$gh = Get-Tool gh
if ($gh.Found) { Add-Check '2b' 'Control de versiones' 'GitHub CLI' 'OK' $gh.Version 3 }
else { Add-Check '2b' 'Control de versiones' 'GitHub CLI' 'WARN' 'no encontrado' 3 -Reco 'Opcional: util para PRs/issues desde la terminal.' }

# =====================================================================
# 3. VS Code + extensiones recomendadas
# =====================================================================
Write-DWBanner '3. VS Code + extensiones'
$code = Get-Tool code @('--version')
if ($code.Found) {
    $verLine = ($code.Version -split ' ')[0]
    Add-Check '3a' 'Editor' 'VS Code' 'OK' $verLine 8
    # Extensiones
    $installed = @()
    try { $installed = @(code --list-extensions 2>$null) | ForEach-Object { $_.ToLower() } } catch { }
    $recommended = @()
    if ($cfg.vscode -and $cfg.vscode.recommendedExtensions) {
        $recommended = @($cfg.vscode.recommendedExtensions) | ForEach-Object { $_.ToLower() }
    }
    if ($recommended.Count -gt 0) {
        $missing = @($recommended | Where-Object { $installed -notcontains $_ })
        $have = $recommended.Count - $missing.Count
        $frac = if ($recommended.Count) { $have / $recommended.Count } else { 1 }
        if ($missing.Count -eq 0) {
            Add-Check '3b' 'Editor' 'Extensiones recomendadas' 'OK' "$have/$($recommended.Count) instaladas" 4
        } else {
            Add-Check '3b' 'Editor' 'Extensiones recomendadas' 'WARN' "$have/$($recommended.Count); faltan: $($missing -join ', ')" 4 -Fraction $frac -Reco 'Instalalas desde VS Code (opcional).'
        }
    }
} else {
    Add-Check '3a' 'Editor' 'VS Code' 'WARN' 'no esta en el PATH' 8 -Reco 'Abre VS Code y activa "code" en PATH.'
}

# =====================================================================
# 4. Claude Code
# =====================================================================
Write-DWBanner '4. Claude Code'
$claude = Get-Tool claude @('--version')
if ($claude.Found) { Add-Check '4' 'IA' 'Claude Code' 'OK' $claude.Version 8 }
else { Add-Check '4' 'IA' 'Claude Code' 'WARN' 'no encontrado' 8 -Reco 'Instala Claude Code si lo usaras.' }

# =====================================================================
# 5. MCP configurados (Claude Code)
# =====================================================================
Write-DWBanner '5. Servidores MCP'
if ($claude.Found) {
    $mcpOut = ''
    try { $mcpOut = (claude mcp list 2>$null | Out-String) } catch { }
    $mcpOut = $mcpOut.Trim()
    if (-not $mcpOut -or $mcpOut -match 'No MCP servers') {
        Add-Check '5' 'IA' 'Servidores MCP' 'WARN' 'ninguno configurado' 3 -Reco 'Configura MCP si Negocio Control los usara (claude mcp add ...).'
    } else {
        $lines = @($mcpOut -split "\r?\n" | Where-Object { $_ -match '\S' -and $_ -match ':' })
        Add-Check '5' 'IA' 'Servidores MCP' 'OK' ("{0} configurado(s)" -f $lines.Count) 3
    }
} else {
    Add-Check '5' 'IA' 'Servidores MCP' 'INFO' 'no verificable (sin Claude Code)' 0
}

# =====================================================================
# 6. Docker (sin cambiar nada)
# =====================================================================
Write-DWBanner '6. Docker (solo lectura)'
$docker = Get-Tool docker
if ($docker.Found) {
    $svcTxt = 'desconocido'
    try {
        $svc = Get-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
        if ($svc) { $svcTxt = $svc.Status }
    } catch { }
    Add-Check '6' 'Contenedores' 'Docker' 'OK' "$($docker.Version); servicio: $svcTxt" 4
} else {
    Add-Check '6' 'Contenedores' 'Docker' 'WARN' 'no instalado' 4 -Reco 'Opcional segun tu stack.'
}

# =====================================================================
# 7. WSL (sin cambiar nada)
# =====================================================================
Write-DWBanner '7. WSL (solo lectura)'
$wsl = Get-Command wsl -ErrorAction SilentlyContinue
if ($wsl) {
    $distros = ''
    $prevEnc = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::Unicode
        $distros = ((wsl --list --quiet 2>$null | Out-String).Trim() -replace "\r?\n", ', ')
    } catch { } finally { [Console]::OutputEncoding = $prevEnc }
    if (-not $distros) { $distros = '(sin distros listadas)' }
    Add-Check '7' 'Linux' 'WSL' 'OK' "instalado; distros: $distros" 3
} else {
    Add-Check '7' 'Linux' 'WSL' 'WARN' 'no instalado' 3 -Reco 'Opcional segun tu stack.'
}

# =====================================================================
# 8-11. CLIs opcionales del stack (peso 0: informativos)
# =====================================================================
Write-DWBanner '8-11. CLIs del stack (opcionales)'
$optClis = @(
    @{ Id='8';  Name='Railway CLI';  Exe='railway' },
    @{ Id='9';  Name='Vercel CLI';   Exe='vercel' },
    @{ Id='10'; Name='Supabase CLI'; Exe='supabase' },
    @{ Id='11'; Name='Prisma CLI';   Exe='prisma' }
)
foreach ($o in $optClis) {
    $t = Get-Tool $o.Exe
    if ($t.Found) {
        Add-Check $o.Id 'Stack (opcional)' $o.Name 'OK' $t.Version 0
    } else {
        $reco = if ($o.Exe -eq 'prisma') { 'Normal: suele usarse via "npx prisma".' } else { 'Opcional: instala solo si tu stack lo usa.' }
        Add-Check $o.Id 'Stack (opcional)' $o.Name 'INFO' 'no instalado (global)' 0 -Reco $reco
    }
}

# =====================================================================
# 12. Internet y DNS
# =====================================================================
Write-DWBanner '12. Internet y DNS'
$pingOk = $false
try { $pingOk = Test-Connection -ComputerName '1.1.1.1' -Count 1 -Quiet -ErrorAction SilentlyContinue } catch { }
$dnsOk = $false
try { Resolve-DnsName -Name 'github.com' -ErrorAction Stop | Out-Null; $dnsOk = $true } catch { }
if ($pingOk -and $dnsOk) {
    Add-Check '12' 'Red' 'Internet y DNS' 'OK' 'ping OK + DNS OK' 10
} elseif ($pingOk -or $dnsOk) {
    Add-Check '12' 'Red' 'Internet y DNS' 'WARN' "ping=$pingOk, dns=$dnsOk" 10 -Reco 'Conexion parcial; revisa red/DNS.'
} else {
    Add-Check '12' 'Red' 'Internet y DNS' 'ERROR' 'sin conexion' 10 -Reco 'Revisa tu conexion a internet.'
}

# =====================================================================
# 13. Repo de Negocio Control
# =====================================================================
Write-DWBanner '13. Repo de Negocio Control'
$repo = Expand-DWVars $cfg.project.repoPath
if (Test-Path $repo) {
    $isGit = Test-Path (Join-Path $repo '.git')
    $detail = if ($isGit) { "$repo (repo git)" } else { "$repo (carpeta, sin .git)" }
    Add-Check '13' 'Proyecto' "Repo '$($cfg.project.name)'" 'OK' $detail 6
} else {
    Add-Check '13' 'Proyecto' "Repo '$($cfg.project.name)'" 'WARN' "no existe: $repo" 6 -Reco 'Crea el repo o ajusta project.repoPath en la config.'
}

# =====================================================================
# 14. Espacio en disco
# =====================================================================
Write-DWBanner '14. Espacio en disco'
$minGB = [double]$cfg.thresholds.minFreeDiskGB
try {
    $sys = ($env:SystemDrive).TrimEnd(':')
    $vol = Get-Volume -DriveLetter $sys -ErrorAction Stop
    $freeGB = [math]::Round($vol.SizeRemaining/1GB, 1)
    if ($freeGB -lt $minGB) {
        Add-Check '14' 'Sistema' 'Espacio libre' 'ERROR' "$freeGB GB (< $minGB GB)" 8 -Reco 'Libera espacio (dw clean) o mueve datos.'
    } elseif ($freeGB -lt ($minGB*1.5)) {
        Add-Check '14' 'Sistema' 'Espacio libre' 'WARN' "$freeGB GB (cerca del minimo $minGB GB)" 8 -Reco 'Vigila el espacio; considera dw clean.'
    } else {
        Add-Check '14' 'Sistema' 'Espacio libre' 'OK' "$freeGB GB libres" 8
    }
} catch {
    Add-Check '14' 'Sistema' 'Espacio libre' 'INFO' 'no legible' 0
}

# =====================================================================
# 15. Exclusiones de Defender (lectura best-effort, sin admin)
# =====================================================================
Write-DWBanner '15. Exclusiones de Defender'
$expPaths = @($cfg.defenderExclusions.paths) | Where-Object { $_ } | ForEach-Object { (Expand-DWVars $_).TrimEnd('\').ToLower() }
$expProcs = @($cfg.defenderExclusions.processes) | Where-Object { $_ } | ForEach-Object { $_.ToLower() }
$expTotal = $expPaths.Count + $expProcs.Count
$mpReadable = $false
try {
    if (Get-Command Get-MpPreference -ErrorAction SilentlyContinue) {
        $mp = Get-MpPreference
        $curP = @($mp.ExclusionPath)    | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\').ToLower() }
        $curX = @($mp.ExclusionProcess) | Where-Object { $_ } | ForEach-Object { $_.ToLower() }
        $mpReadable = $true
    }
} catch { }
if (-not $mpReadable) {
    Add-Check '15' 'Seguridad/Velocidad' 'Exclusiones Defender' 'INFO' 'no legible (suele requerir admin)' 0 -Reco 'Verifica con admin si dudas; no es obligatorio.'
} elseif ($expTotal -eq 0) {
    Add-Check '15' 'Seguridad/Velocidad' 'Exclusiones Defender' 'INFO' 'no hay exclusiones esperadas en config' 0
} else {
    $havePaths = @($expPaths | Where-Object { $curP -contains $_ }).Count
    $haveProcs = @($expProcs | Where-Object { $curX -contains $_ }).Count
    $have = $havePaths + $haveProcs
    $frac = $have / $expTotal
    if ($have -eq $expTotal) {
        Add-Check '15' 'Seguridad/Velocidad' 'Exclusiones Defender' 'OK' "$have/$expTotal aplicadas" 5
    } elseif ($have -eq 0) {
        Add-Check '15' 'Seguridad/Velocidad' 'Exclusiones Defender' 'WARN' '0 aplicadas' 5 -Fraction 0 -Reco 'Ejecuta: dw defender -Apply (como admin).'
    } else {
        Add-Check '15' 'Seguridad/Velocidad' 'Exclusiones Defender' 'WARN' "$have/$expTotal aplicadas" 5 -Fraction $frac -Reco 'Completa con: dw defender -Apply.'
    }
}

# =====================================================================
# 16. Rutas largas Windows / Git
# =====================================================================
Write-DWBanner '16. Rutas largas (Windows / Git)'
$winLP = $null
try { $winLP = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name LongPathsEnabled -ErrorAction Stop).LongPathsEnabled } catch { }
if ($winLP -eq 1) { Add-Check '16a' 'Optimizacion' 'Rutas largas Windows' 'OK' 'activado (=1)' 2.5 }
else { Add-Check '16a' 'Optimizacion' 'Rutas largas Windows' 'WARN' "valor=$winLP" 2.5 -Reco 'Ejecuta: dw optimize -Apply (como admin).' }

$gitLP = $null
try { $gitLP = (git config --global --get core.longpaths 2>$null) } catch { }
$gitLP = if ($gitLP) { "$gitLP".Trim() } else { '' }
if ($gitLP -eq 'true') { Add-Check '16b' 'Optimizacion' 'Rutas largas Git' 'OK' 'true' 2.5 }
else { Add-Check '16b' 'Optimizacion' 'Rutas largas Git' 'WARN' "valor='$gitLP'" 2.5 -Reco 'Ejecuta: dw optimize -Apply.' }

# =====================================================================
# 17. Plan de energia
# =====================================================================
Write-DWBanner '17. Plan de energia'
$activeName = ''
try { $activeName = ([regex]::Match((powercfg /getactivescheme | Out-String), '\(([^)]+)\)')).Groups[1].Value } catch { }
if ($activeName -match 'Alto rendimiento|High performance') {
    Add-Check '17' 'Optimizacion' 'Plan de energia' 'OK' $activeName 3
} else {
    Add-Check '17' 'Optimizacion' 'Plan de energia' 'WARN' "activo: $activeName" 3 -Reco 'Para mas rendimiento enchufado: dw optimize -Apply.'
}

# =====================================================================
# Puntaje y resumen
# =====================================================================
$totalWeight = ($checks | Measure-Object -Property Weight -Sum).Sum
$totalPoints = ($checks | Measure-Object -Property Points -Sum).Sum
$score = if ($totalWeight -gt 0) { [math]::Round(($totalPoints/$totalWeight)*100) } else { 0 }

$nOK    = @($checks | Where-Object { $_.Status -eq 'OK' }).Count
$warns  = @($checks | Where-Object { $_.Status -eq 'WARN' })
$errors = @($checks | Where-Object { $_.Status -eq 'ERROR' })

Write-DWBanner "DEVELOPER SCORE: $score / 100"
$scoreLevel = if ($score -ge 85) { 'OK' } elseif ($score -ge 60) { 'WARN' } else { 'ERROR' }
Write-DWLog "Puntaje: $score/100   |   OK: $nOK   WARN: $($warns.Count)   ERROR: $($errors.Count)" -Level $scoreLevel

if ($errors.Count -gt 0) {
    Write-DWLog "Errores:" -Level ERROR
    foreach ($e in $errors) { Write-DWLog "  - $($e.Name): $($e.Detail)" -Level ERROR }
}
if ($warns.Count -gt 0) {
    Write-DWLog "Advertencias:" -Level WARN
    foreach ($w in $warns) { Write-DWLog "  - $($w.Name): $($w.Detail)" -Level WARN }
}

# =====================================================================
# Reporte docs/DEV_ENVIRONMENT_REPORT.md
# =====================================================================
$reportPath = Get-DWPath 'docs/DEV_ENVIRONMENT_REPORT.md'
$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$md = New-Object System.Collections.Generic.List[string]
$md.Add('# Developer Environment Report')
$md.Add('')
$md.Add("**Generado:** $now")
$md.Add("**Proyecto:** $($cfg.project.name)")
$md.Add('')
$md.Add("## Developer Score: $score / 100")
$md.Add('')
$md.Add("- OK: $nOK")
$md.Add("- WARNING: $($warns.Count)")
$md.Add("- ERROR: $($errors.Count)")
$md.Add('')
$md.Add('> 100% solo lectura. Este reporte no modifica nada del sistema.')
$md.Add('')
$md.Add('## Detalle de chequeos')
$md.Add('')
$md.Add('| # | Categoria | Chequeo | Estado | Detalle |')
$md.Add('|---|-----------|---------|--------|---------|')
foreach ($c in $checks) {
    $md.Add("| $($c.Id) | $($c.Category) | $($c.Name) | $($c.Status) | $($c.Detail) |")
}
$md.Add('')
if ($errors.Count -gt 0) {
    $md.Add('## Errores')
    foreach ($e in $errors) { $md.Add("- **$($e.Name):** $($e.Detail)  ->  $($e.Reco)") }
    $md.Add('')
}
if ($warns.Count -gt 0) {
    $md.Add('## Advertencias')
    foreach ($w in $warns) { $md.Add("- **$($w.Name):** $($w.Detail)  ->  $($w.Reco)") }
    $md.Add('')
}
$recos = @($checks | Where-Object { $_.Reco -and $_.Status -ne 'OK' })
if ($recos.Count -gt 0) {
    $md.Add('## Recomendaciones')
    foreach ($r in $recos) { $md.Add("- $($r.Name): $($r.Reco)") }
    $md.Add('')
}
$md.Add('---')
$md.Add('_Generado por `scripts/environment/04-dev-environment-check.ps1` (solo lectura)._')

New-DWDirectory (Get-DWPath 'docs') | Out-Null
$md -join "`r`n" | Out-File -FilePath $reportPath -Encoding utf8 -Force
Write-DWLog "Reporte generado: $reportPath" -Level OK -Quiet:$Quiet

exit 0
