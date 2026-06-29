<#
=====================================================================
 01-audit-system.ps1
 ---------------------------------------------------------------------
 Proyecto : developer-workstation
 Equipo   : Dell Latitude 5430 (Windows)
 Objetivo : Auditar el equipo SIN modificar nada y generar un reporte
            en docs/AUDIT_REPORT.md

 IMPORTANTE:
   - Este script es de SOLO LECTURA.
   - No instala, no desinstala, no cambia configuraciones.
   - No toca Microsoft Defender.
   - Si una seccion falla, la marca como "No disponible" y continua.

 Uso:
   Abrir PowerShell y ejecutar:
     cd C:\Dev\developer-workstation
     .\scripts\01-audit-system.ps1

 (Si Windows bloquea el script, ver el README / instrucciones.)
=====================================================================
#>

# No detener todo el script por un error puntual: cada seccion se protege.
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------
# Libreria comun (logging, rutas robustas, lectura de herramientas).
# ---------------------------------------------------------------------
$LibDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'lib'
Import-Module (Join-Path $LibDir 'DW.Common.psm1') -Force

Assert-DWWindows

# El reporte se guarda SIEMPRE en docs/AUDIT_REPORT.md (ruta correcta via
# libreria, sin importar desde donde se ejecute ni la carpeta del script).
$ReportPath = Get-DWPath 'docs/AUDIT_REPORT.md'
New-DWDirectory (Get-DWPath 'docs') | Out-Null

# Acumulador de lineas del reporte (Markdown).
$Report = New-Object System.Collections.Generic.List[string]

function Add-Line { param([string]$Text = '') $Report.Add($Text) }
function Add-Section { param([string]$Title) Add-Line ''; Add-Line "## $Title"; Add-Line '' }

# Ejecuta un bloque de forma segura: si falla, escribe el motivo y sigue.
function Safe {
    param(
        [string]$Label,
        [scriptblock]$Block
    )
    try {
        & $Block
    } catch {
        Add-Line "- **${Label}:** No disponible ($($_.Exception.Message))"
    }
}

# Nota: la deteccion de herramientas (ruta + version) usa Get-DWToolInfo de la
# libreria comun, en vez de helpers locales duplicados.

Write-DWLog "Auditando el sistema... (esto puede tardar unos segundos)" -Level STEP

# =====================================================================
# Encabezado
# =====================================================================
$Now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
Add-Line '# Reporte de Auditoria del Sistema'
Add-Line ''
Add-Line "**Proyecto:** developer-workstation"
Add-Line "**Generado:** $Now"
Add-Line "**Equipo del usuario:** $env:COMPUTERNAME  /  Usuario: $env:USERNAME"
Add-Line ''
Add-Line '> Este reporte es solo informativo. El script que lo genera no modifica el sistema.'

# =====================================================================
# 1. Modelo del equipo
# =====================================================================
Add-Section '1. Modelo del equipo'
Safe 'Modelo' {
    $cs  = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $enc = Get-CimInstance Win32_SystemEnclosure -ErrorAction SilentlyContinue
    Add-Line "- **Fabricante:** $($cs.Manufacturer)"
    Add-Line "- **Modelo:** $($cs.Model)"
    Add-Line "- **Numero de serie (Service Tag):** $($bios.SerialNumber)"
    if ($enc) { Add-Line "- **Tipo de chasis:** $($enc.ChassisTypes -join ', ')" }
    Add-Line "- **Version de BIOS:** $($bios.SMBIOSBIOSVersion)"
}

# =====================================================================
# 2. Version de Windows
# =====================================================================
Add-Section '2. Version de Windows'
Safe 'Windows' {
    $os = Get-CimInstance Win32_OperatingSystem
    $reg = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $rp  = Get-ItemProperty -Path $reg -ErrorAction SilentlyContinue
    Add-Line "- **Sistema:** $($os.Caption)"
    Add-Line "- **Version / Build:** $($os.Version) (Build $($os.BuildNumber))"
    if ($rp.DisplayVersion) { Add-Line "- **Edicion (DisplayVersion):** $($rp.DisplayVersion)" }
    Add-Line "- **Arquitectura:** $($os.OSArchitecture)"
    Add-Line "- **Instalado el:** $($os.InstallDate)"
    Add-Line "- **Ultimo arranque:** $($os.LastBootUpTime)"
}

# =====================================================================
# 3. CPU
# =====================================================================
Add-Section '3. CPU (Procesador)'
Safe 'CPU' {
    foreach ($cpu in (Get-CimInstance Win32_Processor)) {
        Add-Line "- **Modelo:** $($cpu.Name.Trim())"
        Add-Line "- **Nucleos fisicos:** $($cpu.NumberOfCores)  /  **Hilos logicos:** $($cpu.NumberOfLogicalProcessors)"
        Add-Line "- **Velocidad base:** $([math]::Round($cpu.MaxClockSpeed/1000,2)) GHz"
    }
}

# =====================================================================
# 4. RAM
# =====================================================================
Add-Section '4. RAM (Memoria)'
Safe 'RAM' {
    $cs = Get-CimInstance Win32_ComputerSystem
    $totalGB = [math]::Round($cs.TotalPhysicalMemory/1GB, 2)
    Add-Line "- **Total instalada:** $totalGB GB"
    $mods = Get-CimInstance Win32_PhysicalMemory
    Add-Line "- **Modulos instalados:** $($mods.Count)"
    foreach ($m in $mods) {
        $capGB = [math]::Round($m.Capacity/1GB, 0)
        Add-Line "  - Ranura $($m.DeviceLocator): $capGB GB a $($m.Speed) MHz ($($m.Manufacturer))"
    }
    $os = Get-CimInstance Win32_OperatingSystem
    $freeGB = [math]::Round($os.FreePhysicalMemory/1MB, 2)
    Add-Line "- **Memoria libre ahora:** $freeGB GB"
}

# =====================================================================
# 5. Disco
# =====================================================================
Add-Section '5. Discos y almacenamiento'
Safe 'Discos fisicos' {
    Add-Line '**Discos fisicos:**'
    Add-Line ''
    foreach ($d in (Get-PhysicalDisk -ErrorAction SilentlyContinue | Sort-Object DeviceId)) {
        $sizeGB = [math]::Round($d.Size/1GB, 0)
        Add-Line "- $($d.FriendlyName) - $($d.MediaType) - $sizeGB GB - Salud: $($d.HealthStatus)"
    }
}
Safe 'Volumenes' {
    Add-Line ''
    Add-Line '**Volumenes (unidades):**'
    Add-Line ''
    Add-Line '| Unidad | Etiqueta | Sistema archivos | Tamano (GB) | Libre (GB) | % Libre |'
    Add-Line '|--------|----------|------------------|-------------|-----------|---------|'
    foreach ($v in (Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })) {
        $sizeGB = [math]::Round($v.Size/1GB, 1)
        $freeGB = [math]::Round($v.SizeRemaining/1GB, 1)
        $pct = if ($v.Size -gt 0) { [math]::Round(($v.SizeRemaining/$v.Size)*100, 0) } else { 0 }
        Add-Line "| $($v.DriveLetter): | $($v.FileSystemLabel) | $($v.FileSystem) | $sizeGB | $freeGB | $pct% |"
    }
}

# =====================================================================
# 6. Bateria
# =====================================================================
Add-Section '6. Bateria'
Safe 'Bateria' {
    $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    if (-not $bat) {
        Add-Line '- No se detecto bateria (puede ser equipo de escritorio o sin sensor).'
    } else {
        foreach ($b in $bat) {
            Add-Line "- **Estado de carga:** $($b.EstimatedChargeRemaining)%"
            Add-Line "- **Conectado a corriente:** $(if ($b.BatteryStatus -eq 2) {'Si'} else {'Funcionando con bateria'})"
            if ($b.DesignCapacity -and $b.FullChargeCapacity) {
                $health = [math]::Round(($b.FullChargeCapacity/$b.DesignCapacity)*100, 0)
                Add-Line "- **Salud aproximada de la bateria:** $health% (capacidad actual vs original)"
            }
        }
        Add-Line ''
        Add-Line '> Para un informe completo de bateria puedes ejecutar aparte (genera HTML, no lo hace este script):'
        Add-Line '> `powercfg /batteryreport`'
    }
}

# =====================================================================
# 7. Adaptadores de red
# =====================================================================
Add-Section '7. Adaptadores de red'
Safe 'Adaptadores' {
    Add-Line '| Nombre | Estado | Tipo | Velocidad (link) | MAC |'
    Add-Line '|--------|--------|------|------------------|-----|'
    foreach ($a in (Get-NetAdapter -ErrorAction SilentlyContinue | Sort-Object Status)) {
        $speed = if ($a.LinkSpeed) { $a.LinkSpeed } else { '-' }
        Add-Line "| $($a.Name) | $($a.Status) | $($a.MediaType) | $speed | $($a.MacAddress) |"
    }
}
Safe 'Direcciones IP activas' {
    Add-Line ''
    Add-Line '**Direcciones IPv4 activas:**'
    Add-Line ''
    foreach ($ip in (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                     Where-Object { $_.IPAddress -notlike '169.*' -and $_.IPAddress -ne '127.0.0.1' })) {
        Add-Line "- $($ip.InterfaceAlias): $($ip.IPAddress)"
    }
}

# =====================================================================
# 8. Velocidad de red (latencia, no ancho de banda)
# =====================================================================
Add-Section '8. Velocidad / conectividad de red'
Add-Line '> Nota: aqui medimos LATENCIA (ping) a servidores conocidos, no la velocidad de descarga.'
Add-Line '> Una prueba de velocidad de internet real requiere herramientas externas y no se ejecuta aqui.'
Add-Line ''
Safe 'Latencia' {
    Add-Line '| Destino | Resultado |'
    Add-Line '|---------|-----------|'
    foreach ($target in @('1.1.1.1','8.8.8.8','google.com')) {
        try {
            $p = Test-Connection -ComputerName $target -Count 2 -ErrorAction Stop
            $avg = [math]::Round((($p | Measure-Object -Property ResponseTime -Average).Average), 0)
            Add-Line "| $target | OK, ~$avg ms promedio |"
        } catch {
            Add-Line "| $target | Sin respuesta |"
        }
    }
}

# =====================================================================
# 9. Programas instalados
# =====================================================================
Add-Section '9. Programas instalados'
Safe 'Programas' {
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $apps = foreach ($k in $keys) {
        Get-ItemProperty $k -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName } |
            Select-Object DisplayName, DisplayVersion, Publisher
    }
    $apps = $apps | Sort-Object DisplayName -Unique
    Add-Line "**Total de programas detectados:** $($apps.Count)"
    Add-Line ''
    Add-Line '| Programa | Version | Editor |'
    Add-Line '|----------|---------|--------|'
    foreach ($app in $apps) {
        $name = ($app.DisplayName -replace '\|',' ')
        $ver  = ($app.DisplayVersion -replace '\|',' ')
        $pub  = ($app.Publisher -replace '\|',' ')
        Add-Line "| $name | $ver | $pub |"
    }
}

# =====================================================================
# 10. Procesos de inicio (arranque de Windows)
# =====================================================================
Add-Section '10. Programas que arrancan con Windows'
Safe 'Inicio' {
    $startup = Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue
    if (-not $startup) {
        Add-Line '- No se detectaron entradas de inicio (o no hay acceso).'
    } else {
        Add-Line '| Nombre | Origen | Comando |'
        Add-Line '|--------|--------|---------|'
        foreach ($s in ($startup | Sort-Object Name)) {
            $cmd = ($s.Command -replace '\|',' ')
            Add-Line "| $($s.Name) | $($s.Location) | $cmd |"
        }
    }
    Add-Line ''
    Add-Line '> Sugerencia: el Administrador de tareas (pestana "Inicio") tambien muestra el "Impacto de inicio".'
}

# =====================================================================
# 11. Entorno de desarrollo: Node, npm, pnpm, Git, etc.
# =====================================================================
Add-Section '11. Herramientas de desarrollo'

$tools = @(
    @{ Name='Node.js'; Exe='node';  Args=@('--version') },
    @{ Name='npm';     Exe='npm';   Args=@('--version') },
    @{ Name='pnpm';    Exe='pnpm';  Args=@('--version') },
    @{ Name='yarn';    Exe='yarn';  Args=@('--version') },
    @{ Name='Git';     Exe='git';   Args=@('--version') }
)

Add-Line '| Herramienta | Instalado | Version | Ruta |'
Add-Line '|-------------|-----------|---------|------|'
foreach ($t in $tools) {
    $info = Get-DWToolInfo $t.Exe $t.Args
    if ($info.Found) {
        $ver = if ($info.Version) { $info.Version } else { '(no se pudo leer)' }
        Add-Line "| $($t.Name) | Si | $ver | $($info.Path) |"
    } else {
        Add-Line "| $($t.Name) | No | - | - |"
    }
}

# =====================================================================
# 12. VS Code
# =====================================================================
Add-Section '12. Visual Studio Code'
Safe 'VS Code' {
    $codeInfo = Get-DWToolInfo 'code' @('--version')
    if ($codeInfo.Found) {
        Add-Line "- **Instalado (en PATH):** Si"
        Add-Line "- **Ruta:** $($codeInfo.Path)"
        Add-Line "- **Version:** $($codeInfo.Version)"
        $ext = (Get-DWToolInfo 'code' @('--list-extensions','--show-versions')).Version
        if ($ext) {
            $count = ($ext -split ' ').Count
            Add-Line "- **Extensiones instaladas:** aprox. $count"
        }
    } else {
        # Buscar instalacion aunque no este en PATH
        $candidates = @(
            "$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe",
            "$env:ProgramFiles\Microsoft VS Code\Code.exe"
        )
        $found = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($found) {
            Add-Line "- **Instalado:** Si (no esta en el PATH)"
            Add-Line "- **Ruta:** $found"
        } else {
            Add-Line '- **Instalado:** No detectado.'
        }
    }
}

# =====================================================================
# 13. Claude Code
# =====================================================================
Add-Section '13. Claude Code'
Safe 'Claude Code' {
    $claudeInfo = Get-DWToolInfo 'claude' @('--version')
    if ($claudeInfo.Found) {
        $ver = if ($claudeInfo.Version) { $claudeInfo.Version } else { '(no se pudo leer la version)' }
        Add-Line "- **Instalado (en PATH):** Si"
        Add-Line "- **Ruta:** $($claudeInfo.Path)"
        Add-Line "- **Version:** $ver"
    } else {
        Add-Line '- **Instalado:** No detectado en el PATH.'
        $npmGlobal = (Get-DWToolInfo 'npm' @('root','-g')).Version
        if ($npmGlobal -and (Test-Path (Join-Path $npmGlobal '@anthropic-ai/claude-code'))) {
            Add-Line "- Pero existe el paquete npm global en: $npmGlobal\@anthropic-ai\claude-code"
        }
    }
}

# =====================================================================
# 14. Docker
# =====================================================================
Add-Section '14. Docker'
Safe 'Docker' {
    $dockerInfo = Get-DWToolInfo 'docker'
    if ($dockerInfo.Found) {
        Add-Line "- **Instalado:** Si"
        Add-Line "- **Ruta:** $($dockerInfo.Path)"
        Add-Line "- **Version:** $($dockerInfo.Version)"
        # Estado del servicio sin lanzar nada
        $svc = Get-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
        if ($svc) { Add-Line "- **Servicio Docker Desktop:** $($svc.Status)" }
    } else {
        Add-Line '- **Instalado:** No detectado.'
    }
}

# =====================================================================
# 15. WSL (Windows Subsystem for Linux)
# =====================================================================
Add-Section '15. WSL (Subsistema de Linux)'
Safe 'WSL' {
    $wslCmd = Get-Command wsl -ErrorAction SilentlyContinue
    if (-not $wslCmd) {
        Add-Line '- **Instalado:** No detectado.'
    } else {
        Add-Line "- **Instalado:** Si ($($wslCmd.Source))"
        # wsl.exe escribe en UTF-16; ajustamos la consola para leerlo bien.
        $prevEnc = [Console]::OutputEncoding
        try {
            [Console]::OutputEncoding = [System.Text.Encoding]::Unicode
            $status  = ((wsl --status 2>$null | Out-String).Trim() -replace "\r?\n", '; ')
            $distros = ((wsl --list --verbose 2>$null | Out-String).Trim() -replace "\r?\n", '; ')
        } finally {
            [Console]::OutputEncoding = $prevEnc
        }
        if ($status)  { Add-Line "- **Estado:** $status" }
        if ($distros) { Add-Line "- **Distribuciones:** $distros" }
    }
}

# =====================================================================
# 16. Variables PATH importantes
# =====================================================================
Add-Section '16. Variable PATH'
Safe 'PATH' {
    Add-Line 'Cada linea es una carpeta que Windows usa para buscar programas:'
    Add-Line ''
    Add-Line '```'
    $paths = $env:Path -split ';' | Where-Object { $_ -and $_.Trim() }
    foreach ($p in $paths) { Add-Line $p }
    Add-Line '```'
    Add-Line ''
    Add-Line "**Total de entradas en PATH:** $($paths.Count)"

    # Duplicados (algo comun y que conviene saber)
    $dups = $paths | Group-Object | Where-Object { $_.Count -gt 1 }
    if ($dups) {
        Add-Line ''
        Add-Line '**Entradas duplicadas en PATH (informativo):**'
        foreach ($d in $dups) { Add-Line "- $($d.Name) (x$($d.Count))" }
    }
}

# Variables de entorno utiles para desarrollo
Add-Section '17. Variables de entorno de desarrollo'
Safe 'Env dev' {
    $vars = 'NODE_ENV','NPM_CONFIG_PREFIX','JAVA_HOME','GIT_HOME','DOCKER_HOST','PNPM_HOME'
    $any = $false
    foreach ($v in $vars) {
        $val = [Environment]::GetEnvironmentVariable($v)
        if ($val) { Add-Line "- **${v}:** $val"; $any = $true }
    }
    if (-not $any) { Add-Line '- No hay variables de desarrollo especiales definidas (esto es normal).' }
}

# =====================================================================
# Cierre
# =====================================================================
Add-Line ''
Add-Line '---'
Add-Line ''
Add-Line '_Fin del reporte. Generado automaticamente por `scripts/audit/01-audit-system.ps1` (solo lectura)._'

# =====================================================================
# Guardar el reporte
# =====================================================================
try {
    $Report -join "`r`n" | Out-File -FilePath $ReportPath -Encoding utf8 -Force
    Write-DWLog "Auditoria completada. Reporte: $ReportPath" -Level OK
} catch {
    Write-DWLog "ERROR al guardar el reporte: $($_.Exception.Message)" -Level ERROR
}
