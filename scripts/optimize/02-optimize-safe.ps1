<#
=====================================================================
 02-optimize-safe.ps1
 ---------------------------------------------------------------------
 Plataforma: Developer Workstation
 Objetivo  : Aplicar optimizaciones SEGURAS y REVERSIBLES para una
             estacion de desarrollo.

 INCLUYE (solo esto):
   CAMBIOS (reversibles, requieren -Apply):
     1. Soporte de rutas largas en Windows (registro LongPathsEnabled).
     2. Soporte de rutas largas en Git (core.longpaths).
     3. Plan de energia "Alto rendimiento" (mejor rendimiento enchufado).
   SOLO REVISION (no cambia nada nunca):
     4. Verifica pnpm y lo recomienda como gestor principal.
     5. Revisa si Docker arranca con Windows (NO lo cambia).
     6. Verifica BitLocker (solo lectura, NO lo activa).
   SIEMPRE:
     7. Genera docs/OPTIMIZATION_PLAN.md

 NO HACE:
   - No toca Defender. No toca WSL. No desinstala nada.
   - No cambia Docker. No toca BitLocker.
   - No aplica nada por defecto (dry-run). Solo con -Apply.

 Uso:
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 optimize         (preview)
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 optimize -Apply  (aplica; requiere Administrador)
=====================================================================
#>

[CmdletBinding()]
param(
    [switch]$Apply,
    [switch]$Quiet,
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

# --- Libreria compartida ---
$LibDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'lib'
Import-Module (Join-Path $LibDir 'DW.Common.psm1') -Force
Import-Module (Join-Path $LibDir 'DW.Backup.psm1') -Force

Assert-DWWindows
Write-DWBanner 'dw optimize  -  Optimizaciones seguras y reversibles'
Write-DWLog "No se toca Defender, ni WSL, ni Docker, ni BitLocker." -Level INFO -Quiet:$Quiet

$cfg = if ($ConfigPath) { Get-DWConfig -ConfigPath $ConfigPath } else { Get-DWConfig }

# Recolectaremos resultados para el reporte final.
$results = New-Object System.Collections.Generic.List[object]
function Add-Result {
    param([string]$Id,[string]$Title,[string]$Type,[string]$State,[string]$Action,[string]$Reversible,[string]$Notes)
    $results.Add([PSCustomObject]@{
        Id=$Id; Title=$Title; Type=$Type; State=$State; Action=$Action; Reversible=$Reversible; Notes=$Notes
    }) | Out-Null
}

# Lista de cambios pendientes (se aplican solo con -Apply).
$changes = New-Object System.Collections.Generic.List[object]

# =====================================================================
# CAMBIO 1: Rutas largas en Windows
# =====================================================================
Write-DWBanner '1. Rutas largas en Windows'
$winLPPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'
$winLPName = 'LongPathsEnabled'
$winLPCur  = $null
try { $winLPCur = (Get-ItemProperty -Path $winLPPath -Name $winLPName -ErrorAction Stop).$winLPName } catch { $winLPCur = $null }

if ($winLPCur -eq 1) {
    Write-DWLog "Ya esta activado (LongPathsEnabled = 1). Nada que hacer." -Level OK -Quiet:$Quiet
    Add-Result '1' 'Rutas largas en Windows' 'cambio' 'Activado (=1)' 'Ninguna' 'Si' 'Ya estaba activo.'
} else {
    $curTxt = if ($null -eq $winLPCur) { 'no definido' } else { "$winLPCur" }
    Write-DWLog "Estado actual: $curTxt  ->  se propondria poner LongPathsEnabled = 1" -Level DRY -Quiet:$Quiet
    Add-Result '1' 'Rutas largas en Windows' 'cambio' "Actual: $curTxt" 'Poner = 1' 'Si (respaldo de registro)' 'Permite rutas > 260 caracteres (node_modules profundos).'
    $changes.Add([PSCustomObject]@{ key='win-longpaths'; needsAdmin=$true }) | Out-Null
}

# =====================================================================
# CAMBIO 2: Rutas largas en Git
# =====================================================================
Write-DWBanner '2. Rutas largas en Git'
$gitLPCur = $null
try { $gitLPCur = (git config --global --get core.longpaths 2>$null) } catch { }
$gitLPCur = if ($gitLPCur) { "$gitLPCur".Trim() } else { $null }

if ($gitLPCur -eq 'true') {
    Write-DWLog "Ya esta activado (core.longpaths = true). Nada que hacer." -Level OK -Quiet:$Quiet
    Add-Result '2' 'Rutas largas en Git' 'cambio' 'true' 'Ninguna' 'Si' 'Ya estaba activo.'
} else {
    $curTxt = if ($null -eq $gitLPCur) { 'no definido' } else { $gitLPCur }
    Write-DWLog "Estado actual: $curTxt  ->  se propondria  git config --global core.longpaths true" -Level DRY -Quiet:$Quiet
    Add-Result '2' 'Rutas largas en Git' 'cambio' "Actual: $curTxt" 'Poner = true' 'Si (gitconfig)' 'Evita errores de Git con rutas largas en Windows.'
    $changes.Add([PSCustomObject]@{ key='git-longpaths'; needsAdmin=$false }) | Out-Null
}

# =====================================================================
# CAMBIO 3: Plan de energia (Alto rendimiento)
# =====================================================================
Write-DWBanner '3. Plan de energia para mejor rendimiento (enchufado)'
$HIGHPERF = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'

# Deteccion robusta via CIM (no parsea texto localizado de powercfg).
function Get-PlanGuid { param([string]$InstanceId) ([regex]::Match($InstanceId, '([0-9a-fA-F-]{36})')).Value }
$plans = @()
try { $plans = @(Get-CimInstance -Namespace 'root\cimv2\power' -ClassName Win32_PowerPlan -ErrorAction Stop) } catch { }

$activePlan = $plans | Where-Object { $_.IsActive } | Select-Object -First 1
$activeName = if ($activePlan) { $activePlan.ElementName } else { '' }
$activeGuid = if ($activePlan) { Get-PlanGuid $activePlan.InstanceID } else { '' }

# Busca un plan de alto rendimiento YA existente para REUTILIZAR
# (el canonico por GUID, o cualquiera cuyo nombre sea de alto rendimiento).
$existingHP = $plans | Where-Object { ((Get-PlanGuid $_.InstanceID) -ieq $HIGHPERF) -or (Get-DWIsHighPerf $_.ElementName) } | Select-Object -First 1
$reuseGuid  = if ($existingHP) { Get-PlanGuid $existingHP.InstanceID } else { $null }

# IDEMPOTENCIA (fix BUG-001): se decide por NOMBRE del plan activo, no por GUID.
if (Get-DWIsHighPerf $activeName) {
    Write-DWLog "Ya estas en un plan de alto rendimiento ('$activeName'). Nada que hacer." -Level OK -Quiet:$Quiet
    Add-Result '3' 'Plan de energia' 'cambio' "Activo: $activeName" 'Ninguna' 'Si' 'Ya estaba en alto rendimiento (idempotente).'
} else {
    $reuseTxt = if ($reuseGuid) { 'se reutilizara el plan existente (sin duplicar)' } else { 'se creara una sola vez (duplicando el integrado)' }
    Write-DWLog "Plan activo: '$activeName'" -Level INFO -Quiet:$Quiet
    Write-DWLog "Se propondria activar 'Alto rendimiento' ($reuseTxt)." -Level DRY -Quiet:$Quiet
    Write-DWLog "Nota: en bateria puede consumir mas; es reversible al instante." -Level INFO -Quiet:$Quiet
    Add-Result '3' 'Plan de energia' 'cambio' "Activo: $activeName" 'Activar Alto rendimiento' 'Si (vuelve al plan anterior)' 'Mejor rendimiento enchufado. En bateria consume mas (reversible).'
    $changes.Add([PSCustomObject]@{ key='power-highperf'; needsAdmin=$true; oldGuid=$activeGuid; reuseGuid=$reuseGuid }) | Out-Null
}

# =====================================================================
# REVISION 4: pnpm (solo recomendar, no cambiar)
# =====================================================================
Write-DWBanner '4. Gestor de paquetes pnpm (revision)'
$pnpmCmd = Get-Command pnpm -ErrorAction SilentlyContinue
if ($pnpmCmd) {
    $pnpmVer = ''
    try { $pnpmVer = (pnpm --version 2>$null | Out-String).Trim() } catch { }
    Write-DWLog "pnpm disponible (v$pnpmVer). Recomendado como gestor principal." -Level OK -Quiet:$Quiet
    Write-DWLog "Motivo: almacen compartido -> menos disco y instalaciones mas rapidas." -Level INFO -Quiet:$Quiet
    Add-Result '4' 'pnpm disponible' 'revision' "v$pnpmVer" 'Solo recomendacion' 'N/A' 'Recomendado como gestor principal (ahorra disco, instala rapido).'
} else {
    Write-DWLog "pnpm NO esta disponible en el PATH." -Level WARN -Quiet:$Quiet
    Add-Result '4' 'pnpm disponible' 'revision' 'no encontrado' 'Solo aviso' 'N/A' 'Considera instalarlo (corepack enable / npm i -g pnpm). Este script NO instala.'
}

# =====================================================================
# REVISION 5: Docker en inicio (NO cambiar)
# =====================================================================
Write-DWBanner '5. Docker en el arranque (solo revision, NO se cambia)'
$dockerRun = $null
try {
    $runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $dockerRun = (Get-ItemProperty -Path $runKey -Name 'Docker Desktop' -ErrorAction SilentlyContinue).'Docker Desktop'
} catch { }
if ($dockerRun) {
    Write-DWLog "Docker Desktop SI arranca con Windows." -Level INFO -Quiet:$Quiet
    Write-DWLog "Sugerencia (NO aplicada): abrirlo solo cuando lo necesites ahorra RAM/bateria." -Level INFO -Quiet:$Quiet
    Add-Result '5' 'Docker en inicio' 'revision' 'Arranca con Windows' 'NO se cambia (solo aviso)' 'N/A' 'Se podria poner bajo demanda mas adelante (paso aparte).'
} else {
    Write-DWLog "Docker Desktop NO arranca con Windows (o no se detecto en HKCU Run)." -Level OK -Quiet:$Quiet
    Add-Result '5' 'Docker en inicio' 'revision' 'No arranca con Windows' 'NO se cambia' 'N/A' 'Sin accion.'
}

# =====================================================================
# REVISION 6: BitLocker (solo lectura, NO activar)
# =====================================================================
Write-DWBanner '6. BitLocker / cifrado de disco (solo lectura, NO se activa)'
$sysDrive = $env:SystemDrive
$blState = 'desconocido'
try {
    if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
        $bl = Get-BitLockerVolume -MountPoint $sysDrive -ErrorAction Stop
        $blState = "Proteccion=$($bl.ProtectionStatus); Estado=$($bl.VolumeStatus); Cifrado=$($bl.EncryptionPercentage)%"
        $lvl = if ($bl.ProtectionStatus -eq 'On') { 'OK' } else { 'WARN' }
        Write-DWLog "BitLocker en $sysDrive -> $blState" -Level $lvl -Quiet:$Quiet
        if ($bl.ProtectionStatus -ne 'On') {
            Write-DWLog "Recomendacion (NO aplicada): considera activar BitLocker en un portatil." -Level INFO -Quiet:$Quiet
        }
    } else {
        $blState = 'cmdlet no disponible'
        Write-DWLog "No se pudo consultar BitLocker (cmdlet no disponible)." -Level WARN -Quiet:$Quiet
    }
} catch {
    $blState = "no legible ($($_.Exception.Message))"
    Write-DWLog "No se pudo leer BitLocker (suele requerir Administrador)." -Level WARN -Quiet:$Quiet
}
Add-Result '6' 'BitLocker' 'revision' $blState 'Solo lectura' 'N/A' 'Este script NUNCA activa BitLocker.'

# =====================================================================
# Resumen
# =====================================================================
Write-DWBanner 'Resumen'
$nChanges = $changes.Count
Write-DWLog ("Cambios propuestos: {0}" -f $nChanges) -Level INFO -Quiet:$Quiet
Write-DWLog "Revisiones (sin cambios): pnpm, Docker-inicio, BitLocker" -Level INFO -Quiet:$Quiet

# =====================================================================
# APLICAR (solo con -Apply)
# =====================================================================
$appliedSession = $null
if ($Apply) {
    if (-not (Test-DWAdmin)) {
        Write-DWLog "Se requiere PowerShell como Administrador para aplicar (registro y plan de energia)." -Level ERROR
        Write-DWLog "Abre 'PowerShell como administrador' y repite con -Apply." -Level INFO
        # Aun asi generamos el reporte antes de salir.
    } elseif ($nChanges -eq 0) {
        Write-DWLog "No hay cambios pendientes: todo ya estaba optimizado." -Level OK
    } else {
        $session = New-DWBackupSession -Name 'optimize-safe'
        Write-DWLog "Aplicando cambios (con respaldo)..." -Level STEP

        foreach ($c in $changes) {
            switch ($c.key) {
                'win-longpaths' {
                    try {
                        Backup-DWRegistryValue -Session $session -Path $winLPPath -Name $winLPName | Out-Null
                        if (-not (Test-Path $winLPPath)) { New-Item -Path $winLPPath -Force | Out-Null }
                        Set-ItemProperty -Path $winLPPath -Name $winLPName -Value 1 -Type DWord
                        Write-DWLog "Windows: LongPathsEnabled = 1" -Level OK
                    } catch { Write-DWLog "Error en rutas largas Windows: $($_.Exception.Message)" -Level ERROR }
                }
                'git-longpaths' {
                    try {
                        $session.Entries.Add([PSCustomObject]@{
                            kind='gitconfig'; scope='global'; key='core.longpaths'
                            existed=($null -ne $gitLPCur); oldValue=$gitLPCur
                        }) | Out-Null
                        git config --global core.longpaths true 2>$null
                        Write-DWLog "Git: core.longpaths = true" -Level OK
                    } catch { Write-DWLog "Error en rutas largas Git: $($_.Exception.Message)" -Level ERROR }
                }
                'power-highperf' {
                    try {
                        # Reutiliza el plan existente; solo duplica si NO existe ninguno.
                        $targetGuid = $c.reuseGuid
                        if (-not $targetGuid) {
                            $dupRaw = (powercfg -duplicatescheme $HIGHPERF) 2>$null | Out-String
                            $targetGuid = ([regex]::Match($dupRaw, '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})')).Value
                        }
                        if ($targetGuid) {
                            $session.Entries.Add([PSCustomObject]@{ kind='powerplan'; oldGuid=$c.oldGuid }) | Out-Null
                            powercfg /setactive $targetGuid 2>$null | Out-Null
                            $how = if ($c.reuseGuid) { 'reutilizado' } else { 'creado una vez' }
                            Write-DWLog "Plan de energia: alto rendimiento activado ($how)" -Level OK
                        } else {
                            Write-DWLog "No se pudo determinar el plan de alto rendimiento." -Level WARN
                        }
                    } catch { Write-DWLog "Error en plan de energia: $($_.Exception.Message)" -Level ERROR }
                }
            }
        }

        Save-DWBackupManifest -Session $session | Out-Null
        $appliedSession = $session
        Write-DWLog "Cambios aplicados. Respaldo: $($session.Path)" -Level OK
        Write-DWLog "Para revertir:" -Level INFO
        Write-DWLog "    powershell -ExecutionPolicy Bypass -File .\dw.ps1 restore -Id $(Split-Path -Leaf $session.Path) -Apply" -Level INFO
    }
} else {
    Write-DWBanner 'Modo simulacion (dry-run)'
    Write-DWLog "No se modifico NADA de Windows. Esto es solo una vista previa." -Level OK
    Write-DWLog "Para aplicar (requiere Administrador):" -Level INFO
    Write-DWLog "    powershell -ExecutionPolicy Bypass -File .\dw.ps1 optimize -Apply" -Level INFO
}

# =====================================================================
# 7. Reporte docs/OPTIMIZATION_PLAN.md
# =====================================================================
$reportPath = Get-DWPath 'docs/OPTIMIZATION_PLAN.md'
$mode = if ($Apply) { 'APLICADO (-Apply)' } else { 'PREVIEW (dry-run)' }
$now  = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'

$md = New-Object System.Collections.Generic.List[string]
$md.Add('# Plan de Optimizacion - Developer Workstation')
$md.Add('')
$md.Add("**Generado:** $now")
$md.Add("**Modo de esta ejecucion:** $mode")
$md.Add('')
$md.Add('> Generado por `scripts/optimize/02-optimize-safe.ps1`. Dry-run por defecto; aplica solo con `-Apply`.')
$md.Add('')
$md.Add('## Cambios (reversibles)')
$md.Add('')
$md.Add('| # | Optimizacion | Estado actual | Accion | Reversible |')
$md.Add('|---|--------------|---------------|--------|------------|')
foreach ($r in ($results | Where-Object { $_.Type -eq 'cambio' })) {
    $md.Add("| $($r.Id) | $($r.Title) | $($r.State) | $($r.Action) | $($r.Reversible) |")
}
$md.Add('')
$md.Add('## Revisiones (solo lectura, sin cambios)')
$md.Add('')
$md.Add('| # | Item | Estado | Accion |')
$md.Add('|---|------|--------|--------|')
foreach ($r in ($results | Where-Object { $_.Type -eq 'revision' })) {
    $md.Add("| $($r.Id) | $($r.Title) | $($r.State) | $($r.Action) |")
}
$md.Add('')
$md.Add('## Notas por item')
$md.Add('')
foreach ($r in $results) {
    $md.Add("- **$($r.Id). $($r.Title):** $($r.Notes)")
}
$md.Add('')
if ($appliedSession) {
    $md.Add('## Como revertir esta ejecucion')
    $md.Add('')
    $md.Add('```powershell')
    $md.Add("powershell -ExecutionPolicy Bypass -File .\dw.ps1 restore -Id $(Split-Path -Leaf $appliedSession.Path) -Apply")
    $md.Add('```')
} else {
    $md.Add('## Como aplicar')
    $md.Add('')
    $md.Add('```powershell')
    $md.Add('# Requiere PowerShell como Administrador')
    $md.Add('powershell -ExecutionPolicy Bypass -File .\dw.ps1 optimize -Apply')
    $md.Add('```')
}
$md.Add('')
$md.Add('## Lo que este script NUNCA hace')
$md.Add('- No toca Microsoft Defender.')
$md.Add('- No toca WSL.')
$md.Add('- No cambia Docker.')
$md.Add('- No activa ni toca BitLocker.')
$md.Add('- No desinstala nada.')

New-DWDirectory (Get-DWPath 'docs') | Out-Null
$md -join "`r`n" | Out-File -FilePath $reportPath -Encoding utf8 -Force
Write-DWLog "Reporte generado: $reportPath" -Level OK -Quiet:$Quiet

exit 0
