Set-StrictMode -Version Latest

$script:InspectorVersion = '0.1.0-mvp'

function Initialize-NativeBridge {
    param(
        [string]$SourcePath
    )
    if ('DeviceInspector.NativeBridge' -as [type]) {
        return $true
    }
    if (-not $SourcePath) {
        $SourcePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Native\NativeBridge.cs'
    }
    if (-not (Test-Path $SourcePath)) {
        throw "NativeBridge.cs not found at $SourcePath"
    }
    $csCode = [System.IO.File]::ReadAllText($SourcePath, [System.Text.Encoding]::UTF8)
    Add-Type -TypeDefinition $csCode -Language CSharp
    return $true
}

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Read-Utf8Text {
    param([Parameter(Mandatory = $true)][string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function New-MetricEnvelope {
    param(
        [AllowNull()]$Value,
        [string]$Unit = '',
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Method,
        [ValidateSet('verified', 'reported', 'measured', 'estimated', 'unavailable')]
        [string]$Classification = 'reported',
        [ValidateSet('high', 'medium', 'low', 'none')]
        [string]$Confidence = 'medium',
        [ValidateSet('normal', 'warning', 'error', 'unavailable')]
        [string]$Status = 'normal',
        [string]$Notes = '',
        [object[]]$CrossChecks = @()
    )
    if ($null -eq $Value -or ($Value -is [string] -and [string]::IsNullOrWhiteSpace($Value))) {
        if ($Classification -ne 'unavailable') {
            $Classification = 'unavailable'
        }
        if ($Confidence -ne 'none') {
            $Confidence = 'none'
        }
        if ($Status -eq 'normal') {
            $Status = 'unavailable'
        }
    }
    if ($null -eq $CrossChecks) { $CrossChecks = @() }
    return [PSCustomObject]@{
        value          = $Value
        unit           = $Unit
        source         = $Source
        method         = $Method
        classification = $Classification
        confidence     = $Confidence
        status         = $Status
        timestamp      = (Get-Date).ToString('o')
        notes          = $Notes
        crossChecks    = [object[]]@($CrossChecks)
    }
}

function New-Finding {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [ValidateSet('critical', 'warning', 'info')]
        [Parameter(Mandatory = $true)][string]$Severity,
        [Parameter(Mandatory = $true)][string]$Category,
        [Parameter(Mandatory = $true)][string]$Title,
        [Parameter(Mandatory = $true)][string]$Summary,
        [string[]]$Evidence = @(),
        [string]$BuyerGuidance = ''
    )
    if ($null -eq $Evidence) { $Evidence = @() }
    return [PSCustomObject]@{
        id            = $Id
        severity      = $Severity
        category      = $Category
        title         = $Title
        summary       = $Summary
        evidence      = [string[]]@($Evidence)
        buyerGuidance = $BuyerGuidance
        timestamp     = (Get-Date).ToString('o')
    }
}

function Test-IsAdministrator {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-Registry64Key {
    param(
        [Parameter(Mandatory = $true)][string]$SubKeyPath
    )
    try {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
            [Microsoft.Win32.RegistryHive]::LocalMachine,
            [Microsoft.Win32.RegistryView]::Registry64
        )
        return $base.OpenSubKey($SubKeyPath, $false)
    }
    catch {
        return $null
    }
}

function Get-SmbiosString {
    param(
        $Record,
        [int]$OneBasedIndex
    )
    if ($null -eq $Record -or $OneBasedIndex -le 0) { return $null }
    $strings = @($Record.Strings)
    if ($OneBasedIndex -le $strings.Count) {
        return $strings[$OneBasedIndex - 1]
    }
    return $null
}

function Get-CanonicalSha256 {
    param(
        [Parameter(Mandatory = $true)][string]$Text
    )
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
        $hash = $sha.ComputeHash($bytes)
        return ([System.BitConverter]::ToString($hash)).Replace('-', '').ToLowerInvariant()
    }
    finally {
        $sha.Dispose()
    }
}

function New-InspectionSession {
    param(
        [string]$ExecutionMode = 'ReadOnly'
    )
    $isAdmin = Test-IsAdministrator
    $is64BitOs = [Environment]::Is64BitOperatingSystem
    $is64BitProc = [Environment]::Is64BitProcess
    return [PSCustomObject]@{
        sessionId          = [guid]::NewGuid().ToString()
        startedAt          = (Get-Date).ToString('o')
        completedAt        = $null
        utilityVersion     = $script:InspectorVersion
        executionMode      = $ExecutionMode
        isAdministrator    = $isAdmin
        powershellVersion  = $PSVersionTable.PSVersion.ToString()
        osArchitecture     = $(if ($is64BitOs) { '64-bit' } else { '32-bit' })
        processArch        = $(if ($is64BitProc) { '64-bit' } else { '32-bit (WOW64)' })
        machineName        = $env:COMPUTERNAME
        limitations        = @(
            $(if (-not $isAdmin) { 'Running as Standard User: TPM details, BitLocker status, Secure Boot state, Get-StorageReliabilityCounter, and optional kernel sensor drivers require Administrator privileges.' } else { 'Running elevated as Administrator.' }),
            'Software-based inspection cannot detect hardware-level interposers, physically tampered firmware/SMBIOS tables flashed prior to OS boot, or compromised OS kernel drivers.'
        )
    }
}

function ConvertTo-CanonicalPayloadJson {
    param(
        [Parameter(Mandatory = $true)]$ReportObject
    )
    # Build canonical clone excluding integrity block so hash verifies payload deterministically
    $clone = [ordered]@{}
    foreach ($prop in $ReportObject.PSObject.Properties) {
        if ($prop.Name -ne 'integrity') {
            $clone[$prop.Name] = $prop.Value
        }
    }
    return ($clone | ConvertTo-Json -Depth 15 -Compress)
}

function Add-ReportIntegrity {
    param(
        [Parameter(Mandatory = $true)]$ReportObject
    )
    $canonicalJson = ConvertTo-CanonicalPayloadJson -ReportObject $ReportObject
    $hash = Get-CanonicalSha256 -Text $canonicalJson
    $ReportObject | Add-Member -NotePropertyName 'integrity' -NotePropertyValue ([PSCustomObject]@{
        algorithm       = 'SHA-256'
        canonicalSha256 = $hash
        generatedAt     = (Get-Date).ToString('o')
        scope           = 'All report sections except integrity block (compressed UTF-8 JSON)'
        trustBoundary   = 'Detects post-generation edits to the JSON/HTML payload; does NOT prove the host OS or firmware was uncompromised at collection time.'
    }) -Force
    return $ReportObject
}

Export-ModuleMember -Function @(
    'Initialize-NativeBridge',
    'Write-Utf8NoBom',
    'Read-Utf8Text',
    'New-MetricEnvelope',
    'New-Finding',
    'Test-IsAdministrator',
    'Get-Registry64Key',
    'Get-SmbiosString',
    'Get-CanonicalSha256',
    'New-InspectionSession',
    'ConvertTo-CanonicalPayloadJson',
    'Add-ReportIntegrity'
)
