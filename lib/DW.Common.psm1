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
# Dry-run / confirmacion (el corazon del modelo de seguridad)
# ---------------------------------------------------------------------
#
# Modelo: los scripts que cambian algo reciben un switch -Apply.
#   - Sin -Apply  => modo PREVIEW: solo se describe lo que se haria.
#   - Con  -Apply => se ejecuta el cambio real (tras respaldo + log).
#
# Esta funcion centraliza ese patron para que todos los scripts se
# comporten igual.
# ---------------------------------------------------------------------

# Decide si se debe aplicar un cambio. Devuelve $true solo si -Apply.
# En modo preview imprime "[DRY] (simulado) <descripcion>" y devuelve $false.
function Invoke-DWChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Description,  # que se va a cambiar
        [Parameter(Mandatory)][bool]$Apply,          # viene del switch -Apply del script
        [scriptblock]$Action                          # codigo que aplica el cambio real
    )

    if (-not $Apply) {
        Write-DWLog "(simulado) $Description" -Level DRY
        return $false
    }

    Write-DWLog "Aplicando: $Description" -Level STEP
    if ($Action) { & $Action }
    Write-DWLog "Hecho: $Description" -Level OK
    return $true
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
    Invoke-DWChange, Write-DWBanner
