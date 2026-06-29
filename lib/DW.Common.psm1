<#
=====================================================================
 DW.Common.psm1
 ---------------------------------------------------------------------
 Libreria compartida de la plataforma Developer Workstation.
 Aqui viven las funciones base que usan todos los scripts:
   - Rutas del proyecto
   - Carga de la configuracion central
   - Logging (consola + archivo)
   - Guards de seguridad (Windows, admin)
   - Helpers de dry-run / confirmacion

 IMPORTANTE:
   - Este modulo NO modifica el sistema. Solo define funciones.
   - No toca Defender, no instala, no desinstala.
=====================================================================
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------
# Rutas base del proyecto
# ---------------------------------------------------------------------

# Devuelve la carpeta raiz del proyecto (la que contiene dw.ps1).
# lib/ esta un nivel debajo de la raiz.
function Get-DWRoot {
    return (Split-Path -Parent $PSScriptRoot)
}

function Get-DWPath {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RelativePath)
    return (Join-Path (Get-DWRoot) $RelativePath)
}

# Asegura que una carpeta exista. Devuelve su ruta. (Crear carpetas del
# propio proyecto no se considera "modificar el sistema".)
function New-DWDirectory {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
    return $Path
}

# ---------------------------------------------------------------------
# Configuracion central (config/workstation.config.json)
# ---------------------------------------------------------------------

# Expande variables de entorno tipo %USERPROFILE% dentro de un texto.
function Expand-DWVars {
    [CmdletBinding()]
    param([string]$Text)
    if (-not $Text) { return $Text }
    return [Environment]::ExpandEnvironmentVariables($Text)
}

# Carga la configuracion. Si no existe la real, usa la .example.
# Devuelve un objeto (PSCustomObject).
function Get-DWConfig {
    [CmdletBinding()]
    param([string]$ConfigPath)

    if (-not $ConfigPath) {
        $real    = Get-DWPath 'config/workstation.config.json'
        $example = Get-DWPath 'config/workstation.config.example.json'
        if     (Test-Path $real)    { $ConfigPath = $real }
        elseif (Test-Path $example) { $ConfigPath = $example }
        else { throw "No se encontro ninguna configuracion en config/." }
    }

    try {
        $raw = Get-Content -Path $ConfigPath -Raw -Encoding UTF8
        return ($raw | ConvertFrom-Json)
    } catch {
        throw "No se pudo leer la configuracion '$ConfigPath': $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------

# Colores por nivel para la consola.
$script:DWLevelColor = @{
    INFO  = 'Gray'
    OK    = 'Green'
    WARN  = 'Yellow'
    ERROR = 'Red'
    STEP  = 'Cyan'
    DRY   = 'Magenta'
}

# Escribe una linea de log a consola y al archivo logs/dw-YYYYMMDD.log.
function Write-DWLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)][string]$Message,
        [ValidateSet('INFO','OK','WARN','ERROR','STEP','DRY')]
        [string]$Level = 'INFO',
        [switch]$Quiet      # si se indica, no imprime en consola (pero si al archivo)
    )

    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line  = "[$stamp] [$Level] $Message"

    # --- A consola ---
    if (-not $Quiet) {
        $color = $script:DWLevelColor[$Level]
        if (-not $color) { $color = 'Gray' }
        Write-Host $line -ForegroundColor $color
    }

    # --- A archivo (best-effort; nunca rompe el script) ---
    try {
        $logDir = New-DWDirectory (Get-DWPath 'logs')
        $file   = Join-Path $logDir ("dw-{0}.log" -f (Get-Date -Format 'yyyyMMdd'))
        Add-Content -Path $file -Value $line -Encoding UTF8
    } catch { }
}

# ---------------------------------------------------------------------
# Guards de seguridad
# ---------------------------------------------------------------------

# Verdadero si la sesion actual de PowerShell es Administrador.
function Test-DWAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $pr = New-Object Security.Principal.WindowsPrincipal($id)
        return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

# Detiene el script con un mensaje claro si no estamos en Windows.
function Assert-DWWindows {
    $isWin = $true
    if (Test-Path variable:IsWindows) { $isWin = $IsWindows }
    if (-not $isWin) {
        throw "Esta plataforma esta disenada solo para Windows."
    }
}

# ---------------------------------------------------------------------
# Herramientas de linea de comandos (helper compartido)
# ---------------------------------------------------------------------

# Busca una herramienta y lee su version sin colgarse nunca.
# Siempre pasa argumentos explicitos para no abrir consolas interactivas
# (ej. 'node' sin args abre el REPL).
# Devuelve: Name, Found (bool), Version (string), Path (string).
function Get-DWToolInfo {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Exe,
        [string[]]$VersionArgs = @('--version')
    )
    $cmd = Get-Command $Exe -ErrorAction SilentlyContinue
    if (-not $cmd) {
        return [PSCustomObject]@{ Name = $Exe; Found = $false; Version = ''; Path = '' }
    }
    $ver = ''
    try {
        $out = & $Exe @VersionArgs 2>$null
        if ($out) { $ver = (($out | Out-String).Trim() -replace "\r?\n", ' ') }
    } catch { }
    return [PSCustomObject]@{ Name = $Exe; Found = $true; Version = $ver; Path = $cmd.Source }
}

# ---------------------------------------------------------------------
# Plan de energia: idempotencia (regresion de BUG-001)
# ---------------------------------------------------------------------

# Devuelve $true si el nombre del plan de energia activo corresponde a un plan
# de "alto rendimiento". Se compara por NOMBRE (no por GUID), porque el plan
# puede haberse creado por duplicacion y tener un GUID distinto al canonico.
# Esta es la pieza clave que evita re-aplicar/re-duplicar en cada corrida.
function Get-DWIsHighPerf {
    [CmdletBinding()]
    param([string]$ActivePlanName)
    if (-not $ActivePlanName) { return $false }
    $highPerf = @('Alto rendimiento', 'High performance', 'Maximum performance', 'Mejor rendimiento')
    return ($highPerf -contains $ActivePlanName.Trim())
}

# Banner pequeno para encabezar la salida de un comando.
function Write-DWBanner {
    [CmdletBinding()]
    param([string]$Title)
    $line = ('=' * 60)
    Write-Host ''
    Write-Host $line -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor White
    Write-Host $line -ForegroundColor DarkCyan
}

Export-ModuleMember -Function `
    Get-DWRoot, Get-DWPath, New-DWDirectory, Expand-DWVars, `
    Get-DWConfig, Write-DWLog, Test-DWAdmin, Assert-DWWindows, `
    Get-DWToolInfo, Get-DWIsHighPerf, Write-DWBanner
