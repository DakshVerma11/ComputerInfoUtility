<#
.SYNOPSIS
    Safe, verifiable downloader & launcher for Windows Hardware Inspection Utility.
.DESCRIPTION
    Downloads a versioned release archive from GitHub, optionally verifies its SHA-256
    checksum against SHA256SUMS.txt (or -ExpectedSha256), lets you inspect the extracted
    files before execution (-InspectOnly), and runs Inspect-Device.ps1 in Read-Only mode
    by default. Never silently modifies Windows settings or installs background software.
.EXAMPLE
    .\install.ps1 -Repo "DakshVerma11/ComputerInfoUtility" -Version "v0.1.0" -InspectOnly
#>
[CmdletBinding()]
param(
    [string]$Repo = 'DakshVerma11/ComputerInfoUtility',
    [string]$Version = 'v0.1.0',
    [string]$ExpectedSha256 = '',
    [string]$InstallDir = '',
    [ValidateSet('None', 'Quick', 'CPU', 'RAM', 'GPU', 'Storage', 'Battery', 'Combined')]
    [string]$StressMode = 'None',
    [switch]$InspectOnly,
    [switch]$ServeDashboard
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $InstallDir) {
    $InstallDir = Join-Path $env:LOCALAPPDATA 'DeviceInspector'
}

Write-Host "=== Windows Hardware Inspection Utility — Safe Installer ===" -ForegroundColor Cyan
Write-Host "Privileges Note : Read-only inspection works as a Standard User."
Write-Host "                  Optional BitLocker, Get-Tpm, SecureBoot API, and LibreHardwareMonitor"
Write-Host "                  temperature/fan sensors require running PowerShell as Administrator."
Write-Host "Privacy Note    : No hardware serials or reports are ever uploaded externally."
Write-Host ""

if ($Repo -eq 'YOUR-ORG/ComputerInfoUtility') {
    Write-Warning "Default placeholder -Repo '$Repo' is configured. Pass -Repo '<your-github-user>/ComputerInfoUtility' for remote download, or run .\Inspect-Device.ps1 directly from a local/USB copy."
    if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'Inspect-Device.ps1'))) {
        Write-Host "Local copy detected at '$PSScriptRoot'. Launching local Inspect-Device.ps1..." -ForegroundColor Green
        & (Join-Path $PSScriptRoot 'Inspect-Device.ps1') -StressMode $StressMode -ServeDashboard:$ServeDashboard
        exit $LASTEXITCODE
    }
    exit 1
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zipName = "DeviceInspector-$Version.zip"
$baseUrl = "https://github.com/$Repo/releases/download/$Version"
$zipUrl = "$baseUrl/$zipName"
$sumsUrl = "$baseUrl/SHA256SUMS.txt"

$stageDir = Join-Path $env:TEMP ("devinsp_dl_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

try {
    $zipPath = Join-Path $stageDir $zipName
    Write-Host "Downloading $zipUrl ..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing

    $actualHash = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if (-not $ExpectedSha256) {
        try {
            $sumsPath = Join-Path $stageDir 'SHA256SUMS.txt'
            Invoke-WebRequest -Uri $sumsUrl -OutFile $sumsPath -UseBasicParsing
            $line = Get-Content $sumsPath | Where-Object { $_ -match [regex]::Escape($zipName) } | Select-Object -First 1
            if ($line -and $line -match '^([0-9a-fA-F]{64})') {
                $ExpectedSha256 = $Matches[1].ToLowerInvariant()
            }
        }
        catch {
            Write-Warning "Could not fetch SHA256SUMS.txt. Verify the archive hash manually: $actualHash"
        }
    }

    if ($ExpectedSha256) {
        if ($actualHash -ne $ExpectedSha256.ToLowerInvariant()) {
            throw "SHA-256 MISMATCH! Expected=$ExpectedSha256, Actual=$actualHash. Aborting!"
        }
        Write-Host "SHA-256 Verified: $actualHash" -ForegroundColor Green
    }

    if (Test-Path $InstallDir) {
        Remove-Item -Path $InstallDir -Recurse -Force
    }
    Expand-Archive -Path $zipPath -DestinationPath $InstallDir -Force
    Write-Host "Extracted to: $InstallDir" -ForegroundColor Green

    if ($InspectOnly) {
        Write-Host "`n-InspectOnly enabled. Review the scripts in '$InstallDir' before running:" -ForegroundColor Cyan
        Write-Host "  powershell -ExecutionPolicy Bypass -File `"$InstallDir\Inspect-Device.ps1`" -Interactive"
        exit 0
    }

    $entry = Join-Path $InstallDir 'Inspect-Device.ps1'
    if (-not (Test-Path $entry)) {
        throw "Inspect-Device.ps1 not found inside extracted archive at $InstallDir"
    }
    & $entry -StressMode $StressMode -ServeDashboard:$ServeDashboard
}
finally {
    if (Test-Path $stageDir) {
        Remove-Item -Path $stageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
