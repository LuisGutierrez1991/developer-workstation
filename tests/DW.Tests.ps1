<#
=====================================================================
 DW.Tests.ps1  -  Pruebas Pester de Developer Workstation
 ---------------------------------------------------------------------
 Compatibles con Pester 3.4 (el que viene con Windows) para que corran
 sin instalar dependencias.

 Ejecutar:
   Invoke-Pester -Path .\tests\DW.Tests.ps1

 Cubren: exports de la libreria, regresion de BUG-001 (idempotencia del
 plan de energia), lectura de herramientas, carga de config y el
 round-trip real de reversion en el registro.
=====================================================================
#>

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
$lib  = Join-Path $root 'lib'
Import-Module (Join-Path $lib 'DW.Common.psm1') -Force
Import-Module (Join-Path $lib 'DW.Backup.psm1') -Force

Describe 'DW.Common - superficie publica' {
    It 'exporta Get-DWToolInfo' {
        (Get-Command Get-DWToolInfo -ErrorAction SilentlyContinue) | Should Not BeNullOrEmpty
    }
    It 'exporta Get-DWIsHighPerf' {
        (Get-Command Get-DWIsHighPerf -ErrorAction SilentlyContinue) | Should Not BeNullOrEmpty
    }
    It 'NO expone codigo muerto Invoke-DWChange' {
        (Get-Command Invoke-DWChange -ErrorAction SilentlyContinue) | Should BeNullOrEmpty
    }
    It 'NO expone codigo muerto Backup-DWFile' {
        (Get-Command Backup-DWFile -ErrorAction SilentlyContinue) | Should BeNullOrEmpty
    }
}

Describe 'BUG-001 - idempotencia del plan de energia (regresion)' {
    # La idempotencia se decide por NOMBRE del plan, no por GUID. Esto evita
    # que optimize re-duplique el plan en cada corrida.
    It "reconoce 'Alto rendimiento'" {
        (Get-DWIsHighPerf 'Alto rendimiento') | Should Be $true
    }
    It "reconoce 'High performance'" {
        (Get-DWIsHighPerf 'High performance') | Should Be $true
    }
    It "NO confunde 'Equilibrado'" {
        (Get-DWIsHighPerf 'Equilibrado') | Should Be $false
    }
    It "maneja nombre vacio" {
        (Get-DWIsHighPerf '') | Should Be $false
    }
}

Describe 'DW.Common - Get-DWToolInfo' {
    It 'detecta una herramienta instalada (git)' {
        (Get-DWToolInfo 'git').Found | Should Be $true
    }
    It 'reporta no encontrado para un exe inexistente' {
        (Get-DWToolInfo 'dw-no-existe-xyz').Found | Should Be $false
    }
}

Describe 'DW.Common - Get-DWConfig' {
    It 'parsea la configuracion de ejemplo' {
        $example = Join-Path $root 'config\workstation.config.example.json'
        $cfg = Get-DWConfig -ConfigPath $example
        $cfg.project.name | Should Not BeNullOrEmpty
    }
}

Describe 'DW.Backup - reversion de registro (round-trip)' {
    It 'revierte un valor de registro a su estado previo' {
        $k = 'HKCU:\Software\DW-Pester-Test'
        if (Test-Path $k) { Remove-Item $k -Recurse -Force }
        New-Item -Path $k -Force | Out-Null
        Set-ItemProperty -Path $k -Name 'V' -Value 'ORIG'

        $s = New-DWBackupSession -Name 'pester-restore'
        Backup-DWRegistryValue -Session $s -Path $k -Name 'V' | Out-Null
        Set-ItemProperty -Path $k -Name 'V' -Value 'NEW'
        Save-DWBackupManifest -Session $s | Out-Null

        Restore-DWPoint -Id (Split-Path -Leaf $s.Path) -Apply | Out-Null
        $val = (Get-ItemProperty -Path $k -Name 'V').V

        # Limpieza del artefacto de prueba
        Remove-Item $k -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item $s.Path -Recurse -Force -ErrorAction SilentlyContinue

        $val | Should Be 'ORIG'
    }
}
