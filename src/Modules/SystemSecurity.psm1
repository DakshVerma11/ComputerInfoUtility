Set-StrictMode -Version Latest

function Get-SystemAndSecurityInspection {
    param(
        $SmbiosDump = $null,
        $MockData = $null
    )

    $findings = New-Object System.Collections.ArrayList
    $isAdmin = Test-IsAdministrator

    if ($null -ne $MockData) {
        $os = $MockData.OsInfo
        $cs = $MockData.ComputerSystem
        $bios = $MockData.Bios
        $board = $MockData.BaseBoard
        $dsregText = $MockData.DsregText
        $activation = $MockData.Activation
        $secureBoot = $MockData.SecureBoot
        $tpmInfo = $MockData.TpmInfo
        $bitlocker = @($MockData.BitLocker)
        $defender = $MockData.Defender
        $wheaCount = $MockData.WheaCount30d
        $kp41Count = $MockData.KernelPower41Count30d
        $tdrCount = $MockData.DisplayTdr4101Count30d
        $smbios0 = $MockData.SmbiosType0
        $smbios1 = $MockData.SmbiosType1
        $smbios2 = $MockData.SmbiosType2
    }
    else {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue | Select-Object -First 1
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
        $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue | Select-Object -First 1
        $board = Get-CimInstance -ClassName Win32_BaseBoard -ErrorAction SilentlyContinue | Select-Object -First 1

        if ($null -eq $SmbiosDump) {
            $SmbiosDump = [DeviceInspector.NativeBridge]::GetRawSmbios()
        }
        $smbios0 = $null; $smbios1 = $null; $smbios2 = $null
        if ($null -ne $SmbiosDump -and $SmbiosDump.Success) {
            foreach ($rec in $SmbiosDump.Records) {
                if ($rec.Type -eq 0 -and $rec.RawData.Length -ge 0x0A -and $null -eq $smbios0) {
                    $smbios0 = [PSCustomObject]@{
                        vendor      = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x04]
                        version     = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x05]
                        releaseDate = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x08]
                    }
                }
                elseif ($rec.Type -eq 1 -and $rec.RawData.Length -ge 0x08 -and $null -eq $smbios1) {
                    $smbios1 = [PSCustomObject]@{
                        manufacturer = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x04]
                        productName  = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x05]
                        serialNumber = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x07]
                    }
                }
                elseif ($rec.Type -eq 2 -and $rec.RawData.Length -ge 0x08 -and $null -eq $smbios2) {
                    $smbios2 = [PSCustomObject]@{
                        manufacturer = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x04]
                        product      = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x05]
                        serialNumber = Get-SmbiosString -Record $rec -OneBasedIndex $rec.RawData[0x07]
                    }
                }
            }
        }

        # dsregcmd /status (works as Standard User; catches corporate Autopilot / MDM / Domain locks)
        $dsregText = ''
        try {
            $dsregLines = & dsregcmd.exe /status 2>$null
            if ($dsregLines) { $dsregText = ($dsregLines -join "`n") }
        }
        catch { }

        # Windows Activation
        $activation = $null
        try {
            $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($lic) {
                $statusMap = @{ 0 = 'Unlicensed'; 1 = 'Licensed'; 2 = 'OOB Grace'; 3 = 'OOT Grace'; 4 = 'Non-Genuine Grace'; 5 = 'Notification'; 6 = 'Extended Grace' }
                $activation = [PSCustomObject]@{
                    statusCode = $lic.LicenseStatus
                    statusText = $(if ($statusMap.ContainsKey([int]$lic.LicenseStatus)) { $statusMap[[int]$lic.LicenseStatus] } else { "Status $($lic.LicenseStatus)" })
                    name       = $lic.Name
                }
            }
        }
        catch { }

        # Secure Boot (Admin cmdlet first, Registry fallback for Standard User)
        $secureBoot = $null
        if ($isAdmin) {
            try {
                $sb = Confirm-SecureBootUEFI -ErrorAction Stop
                $secureBoot = if ($sb) { 'Enabled' } else { 'Disabled' }
            }
            catch { $secureBoot = 'Not Supported / Legacy BIOS' }
        }
        else {
            $sbKey = Get-Registry64Key -SubKeyPath 'SYSTEM\CurrentControlSet\Control\SecureBoot\State'
            if ($sbKey) {
                try {
                    $v = $sbKey.GetValue('UEFISecureBootEnabled', $null)
                    if ($null -ne $v) {
                        $secureBoot = if ([int]$v -eq 1) { 'Enabled (Registry)' } else { 'Disabled (Registry)' }
                    }
                }
                finally { $sbKey.Close() }
            }
        }

        # TPM (Get-Tpm requires Admin; tpmtool.exe + PnP SecurityDevices work as Standard User)
        $tpmInfo = $null
        if ($isAdmin) {
            try {
                $t = Get-Tpm -ErrorAction Stop
                $tpmSpec = Get-CimInstance -Namespace 'root\CIMV2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction SilentlyContinue | Select-Object -First 1
                $tpmInfo = [PSCustomObject]@{
                    present = $t.TpmPresent
                    ready   = $t.TpmReady
                    enabled = $t.TpmEnabled
                    version = $(if ($tpmSpec) { $tpmSpec.SpecVersion } else { 'Unknown' })
                    source  = 'Get-Tpm + Win32_Tpm'
                }
            }
            catch { }
        }
        if ($null -eq $tpmInfo) {
            try {
                $tpmOut = (& tpmtool.exe getdeviceinformation 2>$null) -join "`n"
                if ($tpmOut -match '-TPM Present:\s*(True|False)') {
                    $present = ($Matches[1] -eq 'True')
                    $ver = if ($tpmOut -match '-TPM Version:\s*(.+)') { $Matches[1].Trim() } else { 'Unknown' }
                    $mfg = if ($tpmOut -match '-TPM Manufacturer Full Name:\s*(.+)') { $Matches[1].Trim() } else { '' }
                    $init = if ($tpmOut -match '-Is Initialized:\s*(True|False)') { ($Matches[1] -eq 'True') } else { $null }
                    $vuln = if ($tpmOut -match '-TPM Has Vulnerable Firmware:\s*(True|False)') { ($Matches[1] -eq 'True') } else { $false }
                    $tpmInfo = [PSCustomObject]@{
                        present = $present
                        ready   = $init
                        enabled = $present
                        version = "TPM $ver ($mfg)".Trim()
                        vulnFw  = $vuln
                        source  = 'tpmtool.exe (non-Admin)'
                    }
                    if ($vuln) {
                        [void]$findings.Add((New-Finding -Id 'SEC-TPM-VULN-FW' -Severity 'warning' -Category 'Security' `
                            -Title 'TPM Reports Vulnerable Firmware Flag' `
                            -Summary 'tpmtool reports TPM Has Vulnerable Firmware = True.' `
                            -Evidence @("TPM Version: $ver", "Manufacturer: $mfg") `
                            -BuyerGuidance 'Check OEM BIOS updates to patch TPM firmware.'))
                    }
                }
            }
            catch { }
        }
        if ($null -eq $tpmInfo) {
            $tpmDev = Get-PnpDevice -Class SecurityDevices -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'TPM|Trusted Platform' -or $_.InstanceId -match 'MSFT0101|TPM' } | Select-Object -First 1
            if ($tpmDev) {
                $tpmInfo = [PSCustomObject]@{
                    present = $true
                    ready   = $null
                    enabled = ($tpmDev.Status -eq 'OK')
                    version = $tpmDev.FriendlyName
                    source  = 'PnP SecurityDevices (non-Admin)'
                }
            }
        }

        # BitLocker (Admin only)
        $bitlocker = @()
        if ($isAdmin) {
            try {
                $bitlocker = @(Get-BitLockerVolume -ErrorAction SilentlyContinue | ForEach-Object {
                    [PSCustomObject]@{
                        mountPoint       = $_.MountPoint
                        protectionStatus = [string]$_.ProtectionStatus
                        encryptionPct    = $_.EncryptionPercentage
                        volumeStatus     = [string]$_.VolumeStatus
                    }
                })
            }
            catch { }
        }

        # Defender
        $defender = $null
        try {
            $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
            if ($mp) {
                $defender = [PSCustomObject]@{
                    antivirusEnabled = $mp.AntivirusEnabled
                    realTimeEnabled  = $mp.RealTimeProtectionEnabled
                    tamperProtected  = $mp.IsTamperProtected
                }
            }
        }
        catch { }

        # Event Log Stability Forensics (last 30 days)
        $since = (Get-Date).AddDays(-30)
        $wheaCount = 0; $kp41Count = 0; $tdrCount = 0
        try {
            $wheaCount = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = @(1, 2, 3); StartTime = $since } -ErrorAction SilentlyContinue).Count
        }
        catch { }
        try {
            $kp41Count = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since } -ErrorAction SilentlyContinue).Count
        }
        catch { }
        try {
            $tdrCount = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Display'; Id = 4101; StartTime = $since } -ErrorAction SilentlyContinue).Count
        }
        catch { }

        # Check Windows Test Signing mode via unprivileged NtQuerySystemInformation(103)
        $testSigning = [DeviceInspector.NativeBridge]::IsTestSigningEnabled()
    }
    if ($null -ne $MockData) {
        $testSigning = if ($MockData.PSObject.Properties['TestSigning']) { [bool]$MockData.TestSigning } else { $false }
    }

    # Parse dsregcmd output
    $azureAdJoined = ($dsregText -match 'AzureAdJoined\s*:\s*YES')
    $domainJoined = ($dsregText -match 'DomainJoined\s*:\s*YES')
    $enterpriseJoined = ($dsregText -match 'EnterpriseJoined\s*:\s*YES')
    $mdmUrl = $null
    if ($dsregText -match 'MDMUrl\s*:\s*(\S+)') { $mdmUrl = $Matches[1].Trim() }
    $tenantName = $null
    if ($dsregText -match 'TenantName\s*:\s*(.+)') { $tenantName = $Matches[1].Trim() }

    if ($azureAdJoined -or $domainJoined -or $enterpriseJoined -or $mdmUrl) {
        [void]$findings.Add((New-Finding -Id 'SEC-MDM-ENROLLED' -Severity 'critical' -Category 'Security' `
            -Title 'Corporate Management / MDM / Domain Enrollment Detected' `
            -Summary "Device shows active enterprise management (AzureAD=$azureAdJoined, Domain=$domainJoined, Enterprise=$enterpriseJoined, MDM=$mdmUrl)." `
            -Evidence @("AzureAdJoined: $azureAdJoined", "DomainJoined: $domainJoined", "MDMUrl: $mdmUrl", "Tenant: $tenantName") `
            -BuyerGuidance 'CRITICAL for second-hand buyers: Autopilot/MDM-locked laptops can re-lock to the previous organization upon Windows reset. Confirm full device release before buying.'))
    }

    if ($testSigning) {
        [void]$findings.Add((New-Finding -Id 'SEC-TESTSIGNING-ON' -Severity 'warning' -Category 'Security' `
            -Title 'Windows Driver Test-Signing Mode Is Enabled' `
            -Summary 'bcdedit reports testsigning=Yes, allowing self-signed or modified kernel/display drivers to load.' `
            -Evidence @('bcdedit testsigning: Yes') `
            -BuyerGuidance 'Fake/flashed GPUs and kernel spoofers sometimes require Test Signing mode to load modified drivers.'))
    }

    # Generic / O.E.M. serial check
    $sysSerial = if ($smbios1 -and $smbios1.serialNumber) { $smbios1.serialNumber } elseif ($bios) { $bios.SerialNumber } else { $null }
    $biosSerial = if ($bios) { $bios.SerialNumber } else { $null }
    $genericSerialPattern = 'To be filled|Default string|System Serial Number|0123456789|Not Specified|None'
    if ($biosSerial -and $biosSerial -match $genericSerialPattern) {
        [void]$findings.Add((New-Finding -Id 'MOBO-GENERIC-SERIAL' -Severity 'info' -Category 'Motherboard' `
            -Title "Generic BIOS/System Serial String ('$biosSerial')" `
            -Summary 'Firmware reports a placeholder serial string (common on custom desktop motherboards or after a non-serialized board replacement).' `
            -Evidence @("BIOS Serial: $biosSerial") `
            -BuyerGuidance 'Normal on DIY desktops; on a branded laptop (Dell/HP/Lenovo), this can indicate a replacement motherboard where service tag was not flashed.'))
    }

    # Event Log Forensics Findings
    if ($wheaCount -gt 0) {
        [void]$findings.Add((New-Finding -Id 'STAB-WHEA-ERRORS' -Severity 'critical' -Category 'Stability' `
            -Title "$wheaCount WHEA Hardware Error Event(s) in Last 30 Days" `
            -Summary "Windows recorded $wheaCount WHEA-Logger hardware error(s) (CPU cache, memory bus, or PCIe link errors) in the past 30 days." `
            -Evidence @("Microsoft-Windows-WHEA-Logger count (30d): $wheaCount") `
            -BuyerGuidance 'Run extended CPU/RAM/GPU stress tests and inspect Event Viewer -> System -> WHEA-Logger details.'))
    }
    if ($tdrCount -gt 0) {
        [void]$findings.Add((New-Finding -Id 'STAB-GPU-TDR' -Severity 'warning' -Category 'Stability' `
            -Title "$tdrCount GPU Driver Timeout/Reset (Event 4101) in Last 30 Days" `
            -Summary "Windows Display driver stopped responding and recovered $tdrCount time(s) recently." `
            -Evidence @("Display EventID 4101 count (30d): $tdrCount") `
            -BuyerGuidance 'Can indicate unstable GPU overclock, failing VRAM, or outdated graphics driver.'))
    }
    if ($kp41Count -ge 3) {
        [void]$findings.Add((New-Finding -Id 'STAB-KERNEL-POWER-41' -Severity 'warning' -Category 'Stability' `
            -Title "$kp41Count Unexpected Shutdowns (Kernel-Power 41) in Last 30 Days" `
            -Summary "System lost power or crashed unexpectedly $kp41Count times in the last 30 days." `
            -Evidence @("Kernel-Power EventID 41 count (30d): $kp41Count") `
            -BuyerGuidance 'Could be user force-shutdowns, failing battery/PSU, or thermal/BSOD instability.'))
    }

    # Activation warning
    if ($activation -and $activation.statusCode -ne 1) {
        [void]$findings.Add((New-Finding -Id 'OS-NOT-LICENSED' -Severity 'warning' -Category 'Windows' `
            -Title "Windows Activation Status: $($activation.statusText)" `
            -Summary 'Windows does not currently report an active Licensed status.' `
            -Evidence @("Status: $($activation.statusText)") `
            -BuyerGuidance 'Check whether an OEM digital license is embedded in UEFI or if Windows needs reactivation.'))
    }

    $installDateStr = if ($os -and $os.InstallDate) { ([datetime]$os.InstallDate).ToString('yyyy-MM-dd') } else { $null }
    $biosDateStr = if ($bios -and $bios.ReleaseDate) { ([datetime]$bios.ReleaseDate).ToString('yyyy-MM-dd') } elseif ($smbios0) { $smbios0.releaseDate } else { $null }

    return [PSCustomObject]@{
        motherboard = [PSCustomObject]@{
            systemManufacturer = New-MetricEnvelope -Value $(if ($cs) { $cs.Manufacturer } else { $null }) -Source 'Win32_ComputerSystem + SMBIOS Type 1' -Method 'CIM + GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            systemModel        = New-MetricEnvelope -Value $(if ($cs) { $cs.Model } else { $null }) -Source 'Win32_ComputerSystem + SMBIOS Type 1' -Method 'CIM + GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            boardManufacturer  = New-MetricEnvelope -Value $(if ($board) { $board.Manufacturer } else { $null }) -Source 'Win32_BaseBoard + SMBIOS Type 2' -Method 'CIM + GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            boardModel         = New-MetricEnvelope -Value $(if ($board) { $board.Product } else { $null }) -Source 'Win32_BaseBoard + SMBIOS Type 2' -Method 'CIM + GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            systemSerial       = New-MetricEnvelope -Value $sysSerial -Source 'Win32_BIOS + SMBIOS Type 1' -Method 'CIM + GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high' -Notes 'Compare physically with chassis sticker and BIOS setup screen.'
            boardSerial        = New-MetricEnvelope -Value $(if ($board) { $board.SerialNumber } else { $null }) -Source 'Win32_BaseBoard + SMBIOS Type 2' -Method 'CIM' -Classification 'reported' -Confidence 'medium'
            biosVersion        = New-MetricEnvelope -Value $(if ($bios) { $bios.SMBIOSBIOSVersion } elseif ($smbios0) { $smbios0.version } else { $null }) -Source 'Win32_BIOS + SMBIOS Type 0' -Method 'CIM + GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            biosReleaseDate    = New-MetricEnvelope -Value $biosDateStr -Source 'Win32_BIOS' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            firmwareType       = New-MetricEnvelope -Value $(if ($env:firmware_type) { $env:firmware_type } else { 'UEFI/Unknown' }) -Source 'Environment firmware_type' -Method 'OS Environment' -Classification 'reported' -Confidence 'high'
        }
        windows     = [PSCustomObject]@{
            edition          = New-MetricEnvelope -Value $(if ($os) { $os.Caption } else { $null }) -Source 'Win32_OperatingSystem' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            versionBuild     = New-MetricEnvelope -Value $(if ($os) { "$($os.Version) (Build $($os.BuildNumber))" } else { $null }) -Source 'Win32_OperatingSystem' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            installDate      = New-MetricEnvelope -Value $installDateStr -Source 'Win32_OperatingSystem.InstallDate' -Method 'CIM' -Classification 'reported' -Confidence 'medium' -Notes 'Shows when current Windows OS was installed (useful to spot fresh OS wipes right before sale).'
            activationStatus = New-MetricEnvelope -Value $(if ($activation) { $activation.statusText } else { $null }) -Source 'SoftwareLicensingProduct' -Method 'CIM' -Classification 'reported' -Confidence 'high'
        }
        security    = [PSCustomObject]@{
            secureBoot       = New-MetricEnvelope -Value $secureBoot -Source $(if ($isAdmin) { 'Confirm-SecureBootUEFI' } else { 'Registry SecureBoot\State' }) -Method $(if ($isAdmin) { 'Win32 UEFI API' } else { 'Registry' }) -Classification $(if ($secureBoot) { 'reported' } else { 'unavailable' }) -Confidence $(if ($isAdmin) { 'high' } else { 'medium' })
            tpm              = New-MetricEnvelope -Value $(if ($tpmInfo) { "Present=$($tpmInfo.present), Enabled=$($tpmInfo.enabled), $($tpmInfo.version)" } else { $null }) -Source $(if ($tpmInfo) { $tpmInfo.source } else { 'Get-Tpm / PnP' }) -Method 'TPM API / PnP' -Classification $(if ($tpmInfo) { 'reported' } else { 'unavailable' }) -Confidence $(if ($isAdmin) { 'high' } else { 'medium' })
            bitLocker        = New-MetricEnvelope -Value $(if ($isAdmin -and $bitlocker.Count -gt 0) { ($bitlocker | ForEach-Object { "$($_.mountPoint): $($_.protectionStatus) ($($_.encryptionPct)%)" }) -join '; ' } else { $null }) -Source 'Get-BitLockerVolume' -Method 'BitLocker WMI' -Classification $(if ($isAdmin) { 'reported' } else { 'unavailable' }) -Confidence $(if ($isAdmin) { 'high' } else { 'none' }) -Notes $(if (-not $isAdmin) { 'Requires Administrator privileges to query BitLocker volume status.' } else { '' })
            defenderStatus   = New-MetricEnvelope -Value $(if ($defender) { "AV=$($defender.antivirusEnabled), RealTime=$($defender.realTimeEnabled), Tamper=$($defender.tamperProtected)" } else { $null }) -Source 'Get-MpComputerStatus' -Method 'Defender CIM' -Classification 'reported' -Confidence 'high'
            mdmCorporateLock = New-MetricEnvelope -Value "AzureAD=$azureAdJoined, Domain=$domainJoined, Enterprise=$enterpriseJoined$(if ($mdmUrl) { ", MDM=$mdmUrl" })" -Source 'dsregcmd /status' -Method 'OS Identity CLI' -Classification 'verified' -Confidence 'high' -Status $(if ($azureAdJoined -or $domainJoined -or $enterpriseJoined -or $mdmUrl) { 'warning' } else { 'normal' }) -Notes 'Note: A freshly wiped PC at OOBE can report NO until connected to the internet during Windows setup (Autopilot cloud lock).'
        }
        eventHistory30d = [PSCustomObject]@{
            wheaHardwareErrors = $wheaCount
            kernelPower41      = $kp41Count
            gpuTdr4101         = $tdrCount
        }
        findings    = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-SystemAndSecurityInspection')
