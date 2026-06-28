<#
=====================================================================
 05-negocio-control-launcher.ps1
 ---------------------------------------------------------------------
 Plataforma: Developer Workstation
 Objetivo  : Abrir rapidamente el entorno de desarrollo de
             Negocio Control (editor + terminal + URLs).

 ES SEGURO Y MINIMO:
   - No modifica Windows. No instala nada. No toca Defender.
   - NO abre Docker. NO hace git pull. NO arranca servidores.
   - Solo ABRE herramientas (VS Code, terminal, navegador).
   - Lee todo de config/workstation.config.json
   - Registra en logs/ y genera docs/LAUNCHER_GUIDE.md

 Parametros:
   -ShowOnly     No abre nada; solo muestra lo que haria.
   -NoEditor     No abre VS Code.
   -NoTerminal   No abre la terminal.
   -NoBrowser    No abre las URLs.

 Uso:
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 launch
   powershell -ExecutionPolicy Bypass -File .\dw.ps1 launch -ShowOnly
=====================================================================
#>

[CmdletBinding()]
param(
    [switch]$ShowOnly,
    [switch]$NoEditor,
    [switch]$NoTerminal,
    [switch]$NoBrowser,
    [switch]$Quiet,
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'

$LibDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'lib'
Import-Module (Join-Path $LibDir 'DW.Common.psm1') -Force

Assert-DWWindows
Write-DWBanner 'dw launch  -  Negocio Control Launcher'
if ($ShowOnly) { Write-DWLog "MODO -ShowOnly: no se abrira NADA, solo se muestra el plan." -Level DRY }
Write-DWLog "Seguro: no toca Docker, no hace git pull, no arranca servidores." -Level INFO -Quiet:$Quiet

$cfg  = if ($ConfigPath) { Get-DWConfig -ConfigPath $ConfigPath } else { Get-DWConfig }
$proj = $cfg.project
$repo = Expand-DWVars $proj.repoPath
$name = $proj.name

# Acumulador para el reporte/guia.
$planLines = New-Object System.Collections.Generic.List[string]
function Note { param([string]$t) $planLines.Add($t) | Out-Null }

# Ejecuta o solo muestra una accion de "abrir algo".
function Invoke-LaunchStep {
    param(
        [string]$Label,
        [string]$ShowCommand,   # texto del comando, para mostrar
        [bool]$Enabled,         # si los flags permiten ejecutarlo
        [scriptblock]$Action    # accion real (Start-Process ...)
    )
    Note "- $Label : $ShowCommand"
    if ($ShowOnly) {
        Write-DWLog "(show-only) $Label -> $ShowCommand" -Level DRY -Quiet:$Quiet
        return
    }
    if (-not $Enabled) {
        Write-DWLog "${Label}: omitido (por flag)" -Level INFO -Quiet:$Quiet
        return
    }
    Write-DWLog "${Label}: abriendo -> $ShowCommand" -Level STEP -Quiet:$Quiet
    try { & $Action; Write-DWLog "${Label}: OK" -Level OK -Quiet:$Quiet }
    catch { Write-DWLog "${Label}: error ($($_.Exception.Message))" -Level ERROR -Quiet:$Quiet }
}

# ---------------------------------------------------------------------
# 1-2. Leer y validar el repo
# ---------------------------------------------------------------------
Write-DWBanner "Proyecto: $name"
Write-DWLog "repoPath (config): $repo" -Level INFO -Quiet:$Quiet
$repoExists = Test-Path $repo

if (-not $repoExists) {
    # =================================================================
    # 4. Repo NO existe: warning + instrucciones (no abre editor/terminal)
    # =================================================================
    Write-DWBanner 'Repositorio no encontrado'
    Write-DWLog "El repo de '$name' NO existe en: $repo" -Level WARN
    Write-DWLog "No se abrira el editor ni la terminal (no hay carpeta del proyecto)." -Level INFO

    $repoUrl = if ($proj.PSObject.Properties['repoUrl']) { $proj.repoUrl } else { '' }
    Write-DWLog "Como prepararlo:" -Level INFO
    if ($repoUrl) {
        Write-DWLog "  Clonar:  git clone $repoUrl `"$repo`"" -Level INFO
        Note "Clonar: git clone $repoUrl `"$repo`""
    } else {
        Write-DWLog "  1) Define la URL del repo en config (project.repoUrl) y luego:" -Level INFO
        Write-DWLog "       git clone <URL-del-repo> `"$repo`"" -Level INFO
        Note "Clonar: git clone <URL-del-repo> `"$repo`""
    }
    Write-DWLog "  O mover una copia existente a: $repo" -Level INFO
    Write-DWLog "  O ajustar la ruta en config/workstation.config.json (project.repoPath)." -Level INFO
    Note "Ajustar ruta: editar project.repoPath en config/workstation.config.json"
} else {
    # =================================================================
    # 3. Repo existe: abrir editor + terminal, mostrar git status y comandos
    # =================================================================
    Write-DWLog "Repo encontrado." -Level OK -Quiet:$Quiet

    # --- 3.d Estado Git corto (solo lectura) ---
    Write-DWBanner 'Estado Git (corto)'
    if (Test-Path (Join-Path $repo '.git')) {
        try {
            $branch = (git -C $repo rev-parse --abbrev-ref HEAD 2>$null)
            $stat   = @(git -C $repo status -s 2>$null)
            Write-DWLog "Rama: $branch  |  Cambios sin confirmar: $($stat.Count)" -Level INFO -Quiet:$Quiet
            Note "Git -> rama: $branch, cambios sin confirmar: $($stat.Count)"
        } catch {
            Write-DWLog "No se pudo leer el estado de Git." -Level WARN -Quiet:$Quiet
        }
    } else {
        Write-DWLog "La carpeta existe pero no es un repo git (sin .git)." -Level WARN -Quiet:$Quiet
        Note "Aviso: la carpeta no tiene .git"
    }

    # --- 3.a Editor ---
    Write-DWBanner 'Abrir herramientas'
    $editorExe = if ($proj.editor) { $proj.editor } else { 'code' }
    Invoke-LaunchStep -Label 'VS Code' -ShowCommand "$editorExe `"$repo`"" `
        -Enabled (-not $NoEditor) -Action {
            Start-Process $editorExe -ArgumentList "`"$repo`""
        }

    # --- 3.b Terminal (Windows Terminal si existe; si no, PowerShell) ---
    $hasWT = [bool](Get-Command wt -ErrorAction SilentlyContinue)
    if ($hasWT) {
        Invoke-LaunchStep -Label 'Terminal' -ShowCommand "wt -d `"$repo`"" `
            -Enabled (-not $NoTerminal) -Action {
                Start-Process wt -ArgumentList '-d', "$repo"
            }
    } else {
        Invoke-LaunchStep -Label 'Terminal' -ShowCommand "powershell (en $repo)" `
            -Enabled (-not $NoTerminal) -Action {
                Start-Process powershell -ArgumentList '-NoExit' -WorkingDirectory $repo
            }
    }

    # --- 3.c Comandos sugeridos (solo se muestran, NO se ejecutan) ---
    Write-DWBanner 'Comandos sugeridos (no se ejecutan)'
    $sc = $proj.suggestedCommands
    $pm = if ($proj.packageManager) { $proj.packageManager } else { 'pnpm' }
    $cmdInstall  = if ($sc -and $sc.install)  { $sc.install }  else { "$pm install" }
    $cmdFrontend = if ($sc -and $sc.frontend) { $sc.frontend } else { "$pm dev" }
    $cmdBackend  = if ($sc -and $sc.backend)  { $sc.backend }  else { "$pm dev:api" }
    Write-DWLog "Instalar dependencias:  $cmdInstall" -Level INFO -Quiet:$Quiet
    Write-DWLog "Iniciar frontend:       $cmdFrontend" -Level INFO -Quiet:$Quiet
    Write-DWLog "Iniciar backend:        $cmdBackend" -Level INFO -Quiet:$Quiet
    Note "Sugerido instalar:  $cmdInstall"
    Note "Sugerido frontend:  $cmdFrontend"
    Note "Sugerido backend:   $cmdBackend"
}

# ---------------------------------------------------------------------
# 5. URLs (solo si existen en config)
# ---------------------------------------------------------------------
Write-DWBanner 'URLs del proyecto'
$urls = @()
if ($proj.PSObject.Properties['openUrls'] -and $proj.openUrls) { $urls = @($proj.openUrls) | Where-Object { $_ } }
if ($urls.Count -eq 0) {
    Write-DWLog "No hay URLs configuradas (project.openUrls vacio). Nada que abrir." -Level INFO -Quiet:$Quiet
} else {
    foreach ($u in $urls) {
        Invoke-LaunchStep -Label 'Navegador' -ShowCommand "abrir $u" `
            -Enabled (-not $NoBrowser) -Action {
                Start-Process $u
            }
    }
}

# ---------------------------------------------------------------------
# 6/7. Reporte docs/LAUNCHER_GUIDE.md
# ---------------------------------------------------------------------
$reportPath = Get-DWPath 'docs/LAUNCHER_GUIDE.md'
$now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$md = New-Object System.Collections.Generic.List[string]
$md.Add("# Launcher Guide - $name")
$md.Add('')
$md.Add("**Generado:** $now")
$md.Add("**Repo (config):** $repo")
$md.Add("**Repo existe:** $repoExists")
$md.Add('')
$md.Add('> `dw launch` solo ABRE herramientas. No toca Docker, no hace git pull, no arranca servidores.')
$md.Add('')
$md.Add('## Que hace `dw launch`')
$md.Add('')
foreach ($l in $planLines) { $md.Add($l) }
$md.Add('')
$md.Add('## Parametros')
$md.Add('')
$md.Add('| Comando | Efecto |')
$md.Add('|---------|--------|')
$md.Add('| `dw launch` | Abre editor + terminal + URLs |')
$md.Add('| `dw launch -ShowOnly` | No abre nada; solo muestra el plan |')
$md.Add('| `dw launch -NoEditor` | No abre VS Code |')
$md.Add('| `dw launch -NoTerminal` | No abre la terminal |')
$md.Add('| `dw launch -NoBrowser` | No abre las URLs |')
$md.Add('')
$md.Add('## Configurar la ruta real del repo')
$md.Add('')
$md.Add('Edita `config/workstation.config.json`:')
$md.Add('```json')
$md.Add('"project": {')
$md.Add('  "repoPath": "C:\\\\Dev\\\\negocio-control",   // <- tu ruta real')
$md.Add('  "repoUrl":  "https://github.com/tu-org/negocio-control.git",')
$md.Add('  "openUrls": ["http://localhost:3000"]')
$md.Add('}')
$md.Add('```')
$md.Add('')
$md.Add('Si el repo aun no existe, clonalo:')
$md.Add('```powershell')
$md.Add('git clone <URL-del-repo> "' + $repo + '"')
$md.Add('```')

New-DWDirectory (Get-DWPath 'docs') | Out-Null
$md -join "`r`n" | Out-File -FilePath $reportPath -Encoding utf8 -Force
Write-DWLog "Guia generada: $reportPath" -Level OK -Quiet:$Quiet

Write-DWBanner 'Listo'
if ($ShowOnly) { Write-DWLog "No se abrio nada (modo -ShowOnly)." -Level OK }
exit 0
