<#
.SYNOPSIS
    Windows Hardware Inspection, Verification & Stress Testing Utility (MVP).
.DESCRIPTION
    Collects, cross-verifies, and reports factual hardware provenance, spoofing indicators,
    health diagnostics, and optional controlled stress tests into offline JSON + HTML reports.
#>
[CmdletBinding()]
param(
    [ValidateSet('None', 'Quick', 'CPU', 'RAM', 'GPU', 'Storage', 'Battery', 'Combined')]
    [string]$StressMode = 'None',
    [int]$DurationSeconds = 0,
    [string]$OutputDir = '',
    [switch]$Interactive,
    [switch]$ServeDashboard,
    [switch]$NoBrowser
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$rootDir = $PSScriptRoot
$modDir = Join-Path $rootDir 'src\Modules'
$toolsDir = Join-Path $rootDir 'tools'
if (-not $OutputDir) {
    $OutputDir = Join-Path $rootDir 'reports'
}

Import-Module (Join-Path $modDir 'Core.psm1') -Force
Initialize-NativeBridge -SourcePath (Join-Path $rootDir 'src\Native\NativeBridge.cs') | Out-Null

Import-Module (Join-Path $modDir 'CpuInspector.psm1') -Force
Import-Module (Join-Path $modDir 'RamInspector.psm1') -Force
Import-Module (Join-Path $modDir 'GpuInspector.psm1') -Force
Import-Module (Join-Path $modDir 'StorageInspector.psm1') -Force
Import-Module (Join-Path $modDir 'BatteryInspector.psm1') -Force
Import-Module (Join-Path $modDir 'SystemSecurity.psm1') -Force
Import-Module (Join-Path $modDir 'PeripheralsInspector.psm1') -Force
Import-Module (Join-Path $modDir 'SensorEngine.psm1') -Force
Import-Module (Join-Path $modDir 'StressEngine.psm1') -Force
Import-Module (Join-Path $modDir 'ReportGenerator.psm1') -Force

if ($Interactive) {
    Write-Host "=== Windows Hardware Inspection & Verification Utility ===" -ForegroundColor Cyan
    Write-Host "1) Read-Only Hardware Inspection (Recommended first step)"
    Write-Host "2) Quick Inspection + Controlled Stress Test (~3 minutes)"
    Write-Host "3) CPU Stress Test (3 minutes)"
    Write-Host "4) RAM Verification Test (2 minutes)"
    Write-Host "5) GPU Compute Stress Test (3 minutes)"
    Write-Host "6) Storage Zero-Write Read Benchmark (1 minute)"
    Write-Host "7) Battery Drain Observation (Unplugged, 3 minutes)"
    Write-Host "8) Combined Stability Test (CPU + GPU, 4 minutes - higher heat)"
    $choice = Read-Host "Select mode [1-8] (default 1)"
    switch ($choice) {
        '2' { $StressMode = 'Quick' }
        '3' { $StressMode = 'CPU' }
        '4' { $StressMode = 'RAM' }
        '5' { $StressMode = 'GPU' }
        '6' { $StressMode = 'Storage' }
        '7' { $StressMode = 'Battery' }
        '8' {
            Write-Warning "Combined stress produces higher heat. Ensure vents are unobstructed."
            $confirm = Read-Host "Type YES to confirm Combined stress test"
            if ($confirm -eq 'YES') { $StressMode = 'Combined' } else { $StressMode = 'None' }
        }
        default { $StressMode = 'None' }
    }
}

$execMode = if ($StressMode -eq 'None') { 'ReadOnly' } else { "Inspection+Stress($StressMode)" }
$session = New-InspectionSession -ExecutionMode $execMode

Write-Host "[1/6] Reading Raw SMBIOS & Hardware Provenance..." -ForegroundColor Yellow
$smbios = [DeviceInspector.NativeBridge]::GetRawSmbios()

Write-Host "[2/6] Cross-Verifying CPU (Registry, WMI, SMBIOS, Silicon CPUID)..." -ForegroundColor Yellow
$cpu = Get-CpuInspection -SmbiosDump $smbios

Write-Host "[3/6] Inspecting RAM & GPUs (SMBIOS, DXGI, PCI IDs, Registry)..." -ForegroundColor Yellow
$ram = Get-RamInspection -SmbiosDump $smbios -CpuInspection $cpu
$gpu = Get-GpuInspection

Write-Host "[4/6] Inspecting Storage SMART & Battery Health..." -ForegroundColor Yellow
$storage = Get-StorageInspection
$battery = Get-BatteryInspection

Write-Host "[5/6] Inspecting Motherboard, BIOS, Security, MDM & Peripherals..." -ForegroundColor Yellow
$sysSec = Get-SystemAndSecurityInspection -SmbiosDump $smbios
$peripherals = Get-PeripheralsInspection

$report = [PSCustomObject]@{
    session        = $session
    cpu            = $cpu
    ram            = $ram
    gpu            = $gpu
    storage        = $storage
    battery        = $battery
    systemSecurity = $sysSec
    peripherals    = $peripherals
    stressTest     = $null
}

if ($StressMode -ne 'None') {
    Write-Host "[6/6] Running Controlled Stress Test Mode '$StressMode'..." -ForegroundColor Magenta
    $stressOut = Invoke-StressSuite -Mode $StressMode -DurationSeconds $DurationSeconds -HardwareReport $report -ToolsDir $toolsDir
    $report.stressTest = $stressOut
}
else {
    Write-Host "[6/6] Skipping Stress Tests (Read-Only Inspection Mode)." -ForegroundColor Green
}

$report.session.completedAt = (Get-Date).ToString('o')
$exported = Export-InspectionReports -ReportObject $report -OutputDir $OutputDir -DashboardDir (Join-Path $rootDir 'dashboard')

Write-Host ""
Write-Host "=== Inspection Complete ===" -ForegroundColor Green
Write-Host "JSON Report : $($exported.jsonPath)"
Write-Host "HTML Report : $($exported.htmlPath)"
Write-Host "SHA-256     : $($exported.canonicalSha256)"

$allFindings = @(@(
    @($cpu.findings) + @($ram.findings) + @($gpu.findings) + @($storage.findings) +
    @($battery.findings) + @($sysSec.findings) + @($peripherals.findings)
) | Where-Object { $null -ne $_ })
$critCount = @($allFindings | Where-Object { $_.severity -eq 'critical' }).Count
$warnCount = @($allFindings | Where-Object { $_.severity -eq 'warning' }).Count
Write-Host "Findings    : $critCount Critical, $warnCount Warning, $(($allFindings.Count - $critCount - $warnCount)) Info"

if ($ServeDashboard) {
    Start-LoopbackReportServer -HtmlPath $exported.htmlPath -ReportObject $report -ToolsDir $toolsDir
}
elseif (-not $NoBrowser) {
    Start-Process $exported.htmlPath
}
