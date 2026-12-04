<#
.SYNOPSIS
    Safe, verifiable downloader & launcher for Windows Hardware Inspection Utility.
.DESCRIPTION
    Downloads a versioned release archive from GitHub and verifies its SHA-256 checksum
    against SHA256SUMS.txt (or -ExpectedSha256). If no release tag is published yet,
    falls back to the main branch archive with a clear notice. Supports -InspectOnly
    to review files before execution and never silently modifies Windows settings.
.EXAMPLE
    .\install.ps1 -InspectOnly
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

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zipName = "DeviceInspector-$Version.zip"
$baseUrl = "https://github.com/$Repo/releases/download/$Version"
$zipUrl = "$baseUrl/$zipName"
$sumsUrl = "$baseUrl/SHA256SUMS.txt"
$branchUrl = "https://github.com/$Repo/archive/refs/heads/main.zip"

$stageDir = Join-Path $env:TEMP ("devinsp_dl_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

try {
    $zipPath = Join-Path $stageDir $zipName
    $usedBranchFallback = $false

    Write-Host "Downloading $zipUrl ..." -ForegroundColor Yellow
    try {
        Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
    }
    catch {
        if ($ExpectedSha256) {
            throw "Release download failed and -ExpectedSha256 was explicitly requested: $($_.Exception.Message)"
        }
        Write-Warning "Release '$Version' not found yet. Falling back to main branch archive ($branchUrl)..."
        $usedBranchFallback = $true
        $zipPath = Join-Path $stageDir 'main.zip'
        Invoke-WebRequest -Uri $branchUrl -OutFile $zipPath -UseBasicParsing
    }

    $actualHash = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if (-not $usedBranchFallback -and -not $ExpectedSha256) {
        try {
            $sumsPath = Join-Path $stageDir 'SHA256SUMS.txt'
            Invoke-WebRequest -Uri $sumsUrl -OutFile $sumsPath -UseBasicParsing
            $line = Get-Content $sumsPath | Where-Object { $_ -match [regex]::Escape($zipName) } | Select-Object -First 1
            if ($line -and $line -match '^([0-9a-fA-F]{64})') {
                $ExpectedSha256 = $Matches[1].ToLowerInvariant()
            }
        }
        catch {
            Write-Warning "Could not fetch SHA256SUMS.txt. Archive SHA-256: $actualHash"
        }
    }

    if ($ExpectedSha256) {
        if ($actualHash -ne $ExpectedSha256.ToLowerInvariant()) {
            throw "SHA-256 MISMATCH! Expected=$ExpectedSha256, Actual=$actualHash. Aborting!"
        }
        Write-Host "SHA-256 Verified: $actualHash" -ForegroundColor Green
    }
    elseif ($usedBranchFallback) {
        Write-Host "Branch archive SHA-256: $actualHash (unpinned main branch)" -ForegroundColor Yellow
    }

    if (Test-Path $InstallDir) {
        Remove-Item -Path $InstallDir -Recurse -Force
    }
    Expand-Archive -Path $zipPath -DestinationPath $InstallDir -Force

    # GitHub branch archives extract into a nested '<Repo>-main' folder; flatten if needed
    $entry = Join-Path $InstallDir 'Inspect-Device.ps1'
    if (-not (Test-Path $entry)) {
        $nested = Get-ChildItem -Path $InstallDir -Filter 'Inspect-Device.ps1' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($nested) {
            $nestedRoot = Split-Path -Parent $nested.FullName
            Get-ChildItem -Path $nestedRoot -Force | Move-Item -Destination $InstallDir -Force
            Remove-Item -Path $nestedRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    if (-not (Test-Path $entry)) {
        throw "Inspect-Device.ps1 not found inside extracted archive at $InstallDir"
    }
    Write-Host "Extracted to: $InstallDir" -ForegroundColor Green

    if ($InspectOnly) {
        Write-Host "`n-InspectOnly enabled. Review the scripts in '$InstallDir' before running:" -ForegroundColor Cyan
        Write-Host "  powershell -NoProfile -ExecutionPolicy Bypass -File `"$entry`" -Interactive"
        exit 0
    }

    & $entry -StressMode $StressMode -ServeDashboard:$ServeDashboard
}
finally {
    if (Test-Path $stageDir) {
        Remove-Item -Path $stageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
