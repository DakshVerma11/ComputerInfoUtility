Set-StrictMode -Version Latest

function Get-CpuMicroarchLookup {
    # Key: "<Vendor>:<DisplayFamilyHex>_<DisplayModelHex>"
    return @{
        # Intel Family 6
        'GenuineIntel:06_2A' = @{ Arch = 'Sandy Bridge (Client)'; IntelGens = @(2); Notes = '2nd Gen Core (2011)' }
        'GenuineIntel:06_2D' = @{ Arch = 'Sandy Bridge-E/EP'; IntelGens = @(2); Notes = '2nd Gen HEDT/Xeon' }
        'GenuineIntel:06_3A' = @{ Arch = 'Ivy Bridge (Client)'; IntelGens = @(3); Notes = '3rd Gen Core (2012)' }
        'GenuineIntel:06_3E' = @{ Arch = 'Ivy Bridge-E/EP'; IntelGens = @(3); Notes = '3rd Gen HEDT/Xeon' }
        'GenuineIntel:06_3C' = @{ Arch = 'Haswell (Client)'; IntelGens = @(4); Notes = '4th Gen Core (2013)' }
        'GenuineIntel:06_45' = @{ Arch = 'Haswell-ULT'; IntelGens = @(4); Notes = '4th Gen Core U/Y (2013)' }
        'GenuineIntel:06_46' = @{ Arch = 'Haswell-GT3e'; IntelGens = @(4); Notes = '4th Gen Core Iris Pro' }
        'GenuineIntel:06_3F' = @{ Arch = 'Haswell-E/EP'; IntelGens = @(4); Notes = '4th Gen HEDT/Xeon' }
        'GenuineIntel:06_3D' = @{ Arch = 'Broadwell-U/Y'; IntelGens = @(5); Notes = '5th Gen Core (2015)' }
        'GenuineIntel:06_47' = @{ Arch = 'Broadwell-H'; IntelGens = @(5); Notes = '5th Gen Core H' }
        'GenuineIntel:06_4E' = @{ Arch = 'Skylake-U/Y'; IntelGens = @(6); Notes = '6th Gen Core (2015)' }
        'GenuineIntel:06_5E' = @{ Arch = 'Skylake-S/H'; IntelGens = @(6); Notes = '6th Gen Core Desktop/H' }
        'GenuineIntel:06_55' = @{ Arch = 'Skylake/Cascade/Cooper Lake SP'; IntelGens = @(6, 7, 9, 10); Notes = 'Xeon Scalable / Core-X' }
        'GenuineIntel:06_8E' = @{ Arch = 'Kaby/Whiskey/Amber/Comet Lake-U'; IntelGens = @(7, 8, 10); Notes = 'Intel reused 06_8Eh across 7th, 8th, and 10th Gen U-series' }
        'GenuineIntel:06_9E' = @{ Arch = 'Kaby/Coffee Lake-S/H'; IntelGens = @(7, 8, 9); Notes = 'Intel reused 06_9Eh across 7th, 8th, and 9th Gen Desktop/H' }
        'GenuineIntel:06_A5' = @{ Arch = 'Comet Lake-S/H'; IntelGens = @(10); Notes = '10th Gen Core Desktop/H (2020)' }
        'GenuineIntel:06_A6' = @{ Arch = 'Comet Lake-U'; IntelGens = @(10); Notes = '10th Gen Core U (2019)' }
        'GenuineIntel:06_7E' = @{ Arch = 'Ice Lake-U/Y'; IntelGens = @(10); Notes = '10th Gen Core 10nm (2019)' }
        'GenuineIntel:06_8C' = @{ Arch = 'Tiger Lake-U'; IntelGens = @(11); Notes = '11th Gen Core Mobile (2020)' }
        'GenuineIntel:06_8D' = @{ Arch = 'Tiger Lake-H'; IntelGens = @(11); Notes = '11th Gen Core High-Power Mobile (2021)' }
        'GenuineIntel:06_A7' = @{ Arch = 'Rocket Lake-S'; IntelGens = @(11); Notes = '11th Gen Core Desktop (2021)' }
        'GenuineIntel:06_97' = @{ Arch = 'Alder Lake-S/HX'; IntelGens = @(12); Notes = '12th Gen Core (2021)' }
        'GenuineIntel:06_9A' = @{ Arch = 'Alder Lake-P/U/H'; IntelGens = @(12); Notes = '12th Gen Core Mobile (2022)' }
        'GenuineIntel:06_BE' = @{ Arch = 'Alder Lake-N'; IntelGens = @(12); Notes = 'N-series / i3-N305' }
        'GenuineIntel:06_B7' = @{ Arch = 'Raptor Lake-S/HX'; IntelGens = @(13, 14); Notes = '13th/14th Gen Core Desktop/HX' }
        'GenuineIntel:06_BA' = @{ Arch = 'Raptor Lake-P/H'; IntelGens = @(13); Notes = '13th Gen Core Mobile (2023)' }
        'GenuineIntel:06_BF' = @{ Arch = 'Raptor Lake-S Refresh'; IntelGens = @(13, 14); Notes = '13th/14th Gen Core' }
        'GenuineIntel:06_AA' = @{ Arch = 'Meteor Lake-H/U'; IntelGens = @(14); Notes = 'Core Ultra Series 1 (2023)' }
        'GenuineIntel:06_AC' = @{ Arch = 'Meteor Lake-S/PS'; IntelGens = @(14); Notes = 'Core Ultra Series 1' }
        'GenuineIntel:06_BD' = @{ Arch = 'Lunar Lake'; IntelGens = @(15); Notes = 'Core Ultra Series 2 (200V)' }
        'GenuineIntel:06_C5' = @{ Arch = 'Arrow Lake-H'; IntelGens = @(15); Notes = 'Core Ultra Series 2 (200H)' }
        'GenuineIntel:06_C6' = @{ Arch = 'Arrow Lake-S'; IntelGens = @(15); Notes = 'Core Ultra Series 2 (200S)' }

        # AMD Families (DisplayFamily hex: 15=Bulldozer, 17=Zen/Zen+/Zen2, 19=Zen3/Zen3+/Zen4, 1A=Zen5)
        'AuthenticAMD:15_01' = @{ Arch = 'Bulldozer'; ZenGen = 'Pre-Zen'; Notes = 'FX Zambezi (2011)' }
        'AuthenticAMD:15_02' = @{ Arch = 'Piledriver'; ZenGen = 'Pre-Zen'; Notes = 'FX Vishera (2012)' }
        'AuthenticAMD:15_30' = @{ Arch = 'Steamroller'; ZenGen = 'Pre-Zen'; Notes = 'A-Series Kaveri' }
        'AuthenticAMD:15_60' = @{ Arch = 'Excavator'; ZenGen = 'Pre-Zen'; Notes = 'Carrizo / Bristol Ridge' }
        'AuthenticAMD:17_01' = @{ Arch = 'Zen (Summit Ridge/Naples)'; ZenGen = 'Zen 1'; Notes = 'Ryzen 1000 Desktop' }
        'AuthenticAMD:17_11' = @{ Arch = 'Zen (Raven Ridge)'; ZenGen = 'Zen 1'; Notes = 'Ryzen 2000U/G APU' }
        'AuthenticAMD:17_08' = @{ Arch = 'Zen+ (Pinnacle Ridge)'; ZenGen = 'Zen+'; Notes = 'Ryzen 2000 Desktop' }
        'AuthenticAMD:17_18' = @{ Arch = 'Zen+ (Picasso)'; ZenGen = 'Zen+'; Notes = 'Ryzen 3000U/G APU' }
        'AuthenticAMD:17_31' = @{ Arch = 'Zen 2 (Castle Peak / Rome)'; ZenGen = 'Zen 2'; Notes = 'Threadripper/EPYC 3000/7002' }
        'AuthenticAMD:17_60' = @{ Arch = 'Zen 2 (Renoir)'; ZenGen = 'Zen 2'; Notes = 'Ryzen 4000U/H Mobile' }
        'AuthenticAMD:17_68' = @{ Arch = 'Zen 2 (Lucienne)'; ZenGen = 'Zen 2'; Notes = 'Ryzen 5x00U Refresh (5300U/5500U/5700U)' }
        'AuthenticAMD:17_71' = @{ Arch = 'Zen 2 (Matisse)'; ZenGen = 'Zen 2'; Notes = 'Ryzen 3000 Desktop' }
        'AuthenticAMD:17_A0' = @{ Arch = 'Zen 2 (Mendocino)'; ZenGen = 'Zen 2'; Notes = 'Ryzen 7x20 Mobile (e.g. 7320U/7520U)' }
        'AuthenticAMD:19_21' = @{ Arch = 'Zen 3 (Vermeer)'; ZenGen = 'Zen 3'; Notes = 'Ryzen 5000 Desktop' }
        'AuthenticAMD:19_50' = @{ Arch = 'Zen 3 (Cezanne / Barcelo)'; ZenGen = 'Zen 3'; Notes = 'Ryzen 5000U/H / 7x30U Mobile' }
        'AuthenticAMD:19_44' = @{ Arch = 'Zen 3+ (Rembrandt)'; ZenGen = 'Zen 3+'; Notes = 'Ryzen 6000 / 7x35 Mobile' }
        'AuthenticAMD:19_61' = @{ Arch = 'Zen 4 (Raphael)'; ZenGen = 'Zen 4'; Notes = 'Ryzen 7000 Desktop / 7x45HX' }
        'AuthenticAMD:19_74' = @{ Arch = 'Zen 4 (Phoenix)'; ZenGen = 'Zen 4'; Notes = 'Ryzen 7x40 / 8x40 Mobile' }
        'AuthenticAMD:19_75' = @{ Arch = 'Zen 4 (Hawk Point)'; ZenGen = 'Zen 4'; Notes = 'Ryzen 8040 Mobile' }
        'AuthenticAMD:19_78' = @{ Arch = 'Zen 4 / Zen 4c (Phoenix 2)'; ZenGen = 'Zen 4'; Notes = 'Ryzen 7x40U / 8x40U' }
        'AuthenticAMD:19_7C' = @{ Arch = 'Zen 4 (Phoenix 2)'; ZenGen = 'Zen 4'; Notes = 'Ryzen 7040/8040 Mobile' }
        'AuthenticAMD:1A_24' = @{ Arch = 'Zen 5 (Strix Point)'; ZenGen = 'Zen 5'; Notes = 'Ryzen AI 300 Mobile' }
        'AuthenticAMD:1A_44' = @{ Arch = 'Zen 5 (Granite Ridge)'; ZenGen = 'Zen 5'; Notes = 'Ryzen 9000 Desktop' }
        'AuthenticAMD:1A_60' = @{ Arch = 'Zen 5 (Krackan Point)'; ZenGen = 'Zen 5'; Notes = 'Ryzen AI 300 Mobile' }
        'AuthenticAMD:1A_70' = @{ Arch = 'Zen 5 (Strix Halo)'; ZenGen = 'Zen 5'; Notes = 'Ryzen AI Max 300' }
    }
}

function Resolve-ClaimedCpuGeneration {
    param(
        [string]$CpuName
    )
    if ([string]::IsNullOrWhiteSpace($CpuName)) { return $null }

    # Intel Core Ultra Series 1 (1xx) / Series 2 (2xx)
    if ($CpuName -match 'Core\(TM\)\s*Ultra\s+\d+\s+(\d{3})') {
        $num = [int]$Matches[1]
        if ($num -ge 200 -and $num -lt 300) { return @{ Vendor = 'GenuineIntel'; ClaimedGen = 15; Label = 'Intel Core Ultra Series 2' } }
        if ($num -ge 100 -and $num -lt 200) { return @{ Vendor = 'GenuineIntel'; ClaimedGen = 14; Label = 'Intel Core Ultra Series 1' } }
    }
    # Intel Core 1xxU / 2xxH/U (Raptor Lake / Arrow Lake non-Ultra)
    if ($CpuName -match 'Intel\(R\)\s+Core\(TM\)\s+[357]\s+(1\d{2})[UH]?') {
        return @{ Vendor = 'GenuineIntel'; ClaimedGen = 13; Label = 'Intel Core Series 1 (Raptor Lake)' }
    }
    if ($CpuName -match 'Intel\(R\)\s+Core\(TM\)\s+[3579]\s+(2\d{2})[UH]?') {
        return @{ Vendor = 'GenuineIntel'; ClaimedGen = 15; Label = 'Intel Core Series 2' }
    }
    # Intel N-series (N100, N200, i3-N305)
    if ($CpuName -match '\b(?:i3-)?N\d{3}\b') {
        return @{ Vendor = 'GenuineIntel'; ClaimedGen = 12; Label = 'Intel Alder Lake-N' }
    }
    # Intel explicit "11th Gen", "12th Gen", etc.
    if ($CpuName -match '(\d{1,2})(?:st|nd|rd|th)\s+Gen\s+Intel') {
        return @{ Vendor = 'GenuineIntel'; ClaimedGen = [int]$Matches[1]; Label = "$($Matches[1])th Gen Intel Core" }
    }
    # Intel Core i3/i5/i7/i9-XXXXX or -XXXX
    if ($CpuName -match 'i[3579]-(\d{4,5})') {
        $modelNum = $Matches[1]
        if ($modelNum.Length -eq 5) {
            $gen = [int]$modelNum.Substring(0, 2)
            return @{ Vendor = 'GenuineIntel'; ClaimedGen = $gen; Label = "Intel Core ${gen}th Gen (model $modelNum)" }
        }
        elseif ($modelNum.Length -eq 4) {
            $gen = [int]$modelNum.Substring(0, 1)
            return @{ Vendor = 'GenuineIntel'; ClaimedGen = $gen; Label = "Intel Core ${gen}th Gen (model $modelNum)" }
        }
    }

    # AMD Ryzen 7000/8000/9000/AI 300 nuance
    if ($CpuName -match 'Ryzen\s+AI\s+.*\s+3\d{2}') {
        return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 5'); Label = 'AMD Ryzen AI 300' }
    }
    if ($CpuName -match 'Ryzen\s+\d\s+(\d{4})') {
        $code = $Matches[1]
        $series = [int]$code.Substring(0, 1)
        $archDigit = [int]$code.Substring(2, 1)
        if ($series -eq 7) {
            $zenMap = @{ 2 = @('Zen 2'); 3 = @('Zen 3', 'Zen 3+'); 4 = @('Zen 4') }
            if ($zenMap.ContainsKey($archDigit)) {
                return @{ Vendor = 'AuthenticAMD'; ExpectedZen = $zenMap[$archDigit]; Label = "AMD Ryzen $code (3rd digit=$archDigit)" }
            }
            if ($code -match '^7\d{3}X?3?D?$') {
                return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 4'); Label = "AMD Ryzen $code Desktop" }
            }
        }
        elseif ($series -eq 8) {
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 4'); Label = "AMD Ryzen $code" }
        }
        elseif ($series -eq 9) {
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 5'); Label = "AMD Ryzen $code" }
        }
        elseif ($series -eq 5) {
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 2', 'Zen 3'); Label = "AMD Ryzen $code" }
        }
        elseif ($series -eq 4) {
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 2'); Label = "AMD Ryzen $code" }
        }
        elseif ($series -eq 3) {
            if ($code -match '^3[24]00G|^3\d{3}U') {
                return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 1', 'Zen+'); Label = "AMD Ryzen $code APU" }
            }
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 1', 'Zen+', 'Zen 2'); Label = "AMD Ryzen $code" }
        }
        elseif ($series -eq 2) {
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 1', 'Zen+'); Label = "AMD Ryzen $code" }
        }
        elseif ($series -eq 1) {
            return @{ Vendor = 'AuthenticAMD'; ExpectedZen = @('Zen 1'); Label = "AMD Ryzen $code" }
        }
    }
    return $null
}

function Normalize-CpuNameForCompare {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
    return (($Text -replace '\s+', ' ').Trim())
}

function Test-CommandTextForSpoof {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
    if ($Text -match 'CentralProcessor|ProcessorNameString') { return $true }
    if ($Text -match '(?i)(?:^|\s)-(?:e[a-z]*|ec)\s+([A-Za-z0-9+/=]{16,})') {
        try {
            $decoded = [System.Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($Matches[1]))
            if ($decoded -match 'CentralProcessor|ProcessorNameString') { return $true }
        }
        catch { }
    }
    return $false
}

function Find-SuspiciousCpuSpoofPersistence {
    $hits = New-Object System.Collections.ArrayList
    $runPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
    )
    foreach ($rp in $runPaths) {
        if (Test-Path $rp) {
            try {
                $props = Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue
                foreach ($p in $props.PSObject.Properties) {
                    if ($p.Name -in @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')) { continue }
                    $val = [string]$p.Value
                    if (Test-CommandTextForSpoof $val) {
                        [void]$hits.Add([PSCustomObject]@{ location = $rp; entry = $p.Name; command = $val })
                    }
                }
            }
            catch { }
        }
    }
    # Audit Scheduled Tasks (non-Microsoft)
    try {
        $tasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskPath -notmatch '^\\Microsoft\\' -and $_.State -ne 'Disabled' })
        foreach ($t in $tasks) {
            foreach ($act in @($t.Actions)) {
                $cmdStr = "$($act.Execute) $($act.Arguments)".Trim()
                if (Test-CommandTextForSpoof $cmdStr) {
                    [void]$hits.Add([PSCustomObject]@{ location = "ScheduledTask:$($t.TaskPath)$($t.TaskName)"; entry = 'Action'; command = $cmdStr })
                }
            }
        }
    }
    catch { }
    # Audit WMI Permanent Event Consumers (root\subscription)
    try {
        $consumers = @(Get-CimInstance -Namespace 'root\subscription' -ClassName CommandLineEventConsumer -ErrorAction SilentlyContinue)
        foreach ($c in $consumers) {
            $cmdStr = "$($c.ExecutablePath) $($c.CommandLineTemplate)".Trim()
            if (Test-CommandTextForSpoof $cmdStr) {
                [void]$hits.Add([PSCustomObject]@{ location = 'WMI:CommandLineEventConsumer'; entry = $c.Name; command = $cmdStr })
            }
        }
    }
    catch { }
    # Audit non-system Windows Services
    try {
        $svcs = @(Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue | Where-Object { $_.PathName -and $_.PathName -notmatch '^"?C:\\Windows\\system32\\' })
        foreach ($sv in $svcs) {
            if (Test-CommandTextForSpoof $sv.PathName) {
                [void]$hits.Add([PSCustomObject]@{ location = "Service:$($sv.Name)"; entry = 'PathName'; command = $sv.PathName })
            }
        }
    }
    catch { }
    # Audit Startup folders for scripts referencing CentralProcessor
    foreach ($sDir in @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup")) {
        if (Test-Path $sDir) {
            foreach ($sf in @(Get-ChildItem -Path $sDir -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.ps1', '.bat', '.cmd', '.vbs') -and $_.Length -lt 256KB })) {
                try {
                    $txt = [System.IO.File]::ReadAllText($sf.FullName)
                    if (Test-CommandTextForSpoof $txt) {
                        [void]$hits.Add([PSCustomObject]@{ location = 'StartupFolder'; entry = $sf.Name; command = $sf.FullName })
                    }
                }
                catch { }
            }
        }
    }
    return $hits.ToArray()
}

function Get-CpuInspection {
    param(
        $MockData = $null,
        $SmbiosDump = $null
    )

    $findings = New-Object System.Collections.ArrayList

    if ($null -ne $MockData) {
        $regCores = @($MockData.RegistryCores | Where-Object { $null -ne $_ })
        $wmiProcs = @($MockData.WmiProcessors | Where-Object { $null -ne $_ })
        $smbiosType4 = @($MockData.SmbiosType4 | Where-Object { $null -ne $_ })
        $silicon = $MockData.Silicon
        $persistenceHits = @()
        if ($MockData.PSObject.Properties['PersistenceHits'] -and $null -ne $MockData.PersistenceHits) {
            $persistenceHits = @($MockData.PersistenceHits | Where-Object { $null -ne $_ })
        }
    }
    else {
        # Layer 1: 64-bit Registry CentralProcessor keys
        $regCoresList = New-Object System.Collections.ArrayList
        $cpRoot = Get-Registry64Key -SubKeyPath 'HARDWARE\DESCRIPTION\System\CentralProcessor'
        if ($null -ne $cpRoot) {
            try {
                foreach ($subName in ($cpRoot.GetSubKeyNames() | Sort-Object { [int]$_ })) {
                    $sub = $cpRoot.OpenSubKey($subName)
                    if ($null -ne $sub) {
                        try {
                            [void]$regCoresList.Add([PSCustomObject]@{
                                coreIndex           = [int]$subName
                                processorNameString = [string]$sub.GetValue('ProcessorNameString', '')
                                identifier          = [string]$sub.GetValue('Identifier', '')
                                vendorIdentifier    = [string]$sub.GetValue('VendorIdentifier', '')
                                mhz                 = $sub.GetValue('~MHz', $null)
                            })
                        }
                        finally { $sub.Close() }
                    }
                }
            }
            finally { $cpRoot.Close() }
        }
        $regCores = $regCoresList.ToArray()
        $persistenceHits = @((Find-SuspiciousCpuSpoofPersistence) | Where-Object { $null -ne $_ })

        # Layer 2: WMI / CIM Win32_Processor
        $wmiProcs = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                Name                      = $_.Name
                Manufacturer              = $_.Manufacturer
                Caption                   = $_.Caption
                ProcessorId               = $_.ProcessorId
                NumberOfCores             = $_.NumberOfCores
                NumberOfLogicalProcessors = $_.NumberOfLogicalProcessors
                MaxClockSpeed             = $_.MaxClockSpeed
                CurrentClockSpeed         = $_.CurrentClockSpeed
                L2CacheSizeKB             = $_.L2CacheSize
                L3CacheSizeKB             = $_.L3CacheSize
                VirtualizationFirmware    = $_.VirtualizationFirmwareEnabled
                SocketDesignation         = $_.SocketDesignation
            }
        })

        # Layer 3: Raw SMBIOS Type 4
        if ($null -eq $SmbiosDump) {
            $SmbiosDump = [DeviceInspector.NativeBridge]::GetRawSmbios()
        }
        $smbiosType4List = New-Object System.Collections.ArrayList
        if ($null -ne $SmbiosDump -and $SmbiosDump.Success) {
            foreach ($rec in $SmbiosDump.Records) {
                if ($rec.Type -eq 4 -and $rec.RawData.Length -ge 0x20) {
                    $raw = $rec.RawData
                    $sockIdx = $raw[0x04]
                    $mfgIdx = $raw[0x07]
                    $verIdx = $raw[0x10]
                    $maxMHz = [BitConverter]::ToUInt16($raw, 0x14)
                    $curMHz = [BitConverter]::ToUInt16($raw, 0x16)
                    $coreCount = if ($raw.Length -ge 0x24) { [int]$raw[0x23] } else { $null }
                    if ($coreCount -eq 0xFF -and $raw.Length -ge 0x2C) { $coreCount = [int][BitConverter]::ToUInt16($raw, 0x2A) }
                    $threadCount = if ($raw.Length -ge 0x26) { [int]$raw[0x25] } else { $null }
                    if ($threadCount -eq 0xFF -and $raw.Length -ge 0x30) { $threadCount = [int][BitConverter]::ToUInt16($raw, 0x2E) }
                    [void]$smbiosType4List.Add([PSCustomObject]@{
                        socket        = Get-SmbiosString -Record $rec -OneBasedIndex $sockIdx
                        manufacturer  = Get-SmbiosString -Record $rec -OneBasedIndex $mfgIdx
                        versionString = Get-SmbiosString -Record $rec -OneBasedIndex $verIdx
                        maxSpeedMHz   = $maxMHz
                        curSpeedMHz   = $curMHz
                        coreCount     = $coreCount
                        threadCount   = $threadCount
                    })
                }
            }
        }
        $smbiosType4 = $smbiosType4List.ToArray()

        # Layer 4: Direct Hardware CPUID + LogicalProcessorInformationEx
        $silicon = [DeviceInspector.NativeBridge]::GetCpuSiliconInfo()
    }

    $regPrimaryName = if ($regCores.Count -gt 0) { Normalize-CpuNameForCompare $regCores[0].processorNameString } else { $null }
    $wmiPrimaryName = if ($wmiProcs.Count -gt 0) { Normalize-CpuNameForCompare $wmiProcs[0].Name } else { $null }
    $smbiosPrimaryName = if ($smbiosType4.Count -gt 0) { Normalize-CpuNameForCompare $smbiosType4[0].versionString } else { $null }
    $siliconBrand = if ($null -ne $silicon -and $silicon.Supported) { Normalize-CpuNameForCompare $silicon.BrandString } else { $null }

    $sigKey = $null
    $archInfo = $null
    if ($null -ne $silicon -and $silicon.Supported) {
        $sigKey = '{0}:{1:X2}_{2:X2}' -f $silicon.Vendor, $silicon.DisplayFamily, $silicon.DisplayModel
        $db = Get-CpuMicroarchLookup
        if ($db.ContainsKey($sigKey)) {
            $archInfo = $db[$sigKey]
        }
    }

    # --- Spoofing & Integrity Cross-Checks ---
    $brandCheckStatus = 'normal'
    $brandCheckNotes = 'Silicon CPUID brand string matches OS Registry, WMI, and SMBIOS.'
    $crossChecks = New-Object System.Collections.ArrayList

    # Check 1: Registry core consistency (some spoofers only patch Core 0)
    $uniqueRegNames = @($regCores | ForEach-Object { Normalize-CpuNameForCompare $_.processorNameString } | Where-Object { $_ -ne '' } | Select-Object -Unique)
    if ($uniqueRegNames.Count -gt 1) {
        $brandCheckStatus = 'error'
        [void]$findings.Add((New-Finding -Id 'CPU-REG-CORE-MISMATCH' -Severity 'critical' -Category 'CPU' `
            -Title 'Inconsistent CPU Names Across Registry Core Entries' `
            -Summary "Registry entries under CentralProcessor report $($uniqueRegNames.Count) distinct names: $($uniqueRegNames -join ' vs ')." `
            -Evidence @($uniqueRegNames) `
            -BuyerGuidance 'Partial Registry tampering detected (e.g., only Core 0 was altered). Cross-check against physical CPUID and BIOS setup screen.'))
    }
    [void]$crossChecks.Add([PSCustomObject]@{ check = 'Registry Core Consistency'; passed = ($uniqueRegNames.Count -le 1); details = ($uniqueRegNames -join ' | ') })

    # Check 2: Silicon CPUID Brand vs Registry & WMI
    if ($null -eq $silicon -or -not $silicon.Supported) {
        $brandCheckStatus = 'warning'
        $brandCheckNotes = 'Direct hardware CPUID execution failed or is unsupported in this environment; falling back to OS-reported strings.'
        [void]$findings.Add((New-Finding -Id 'CPU-CPUID-UNAVAILABLE' -Severity 'warning' -Category 'CPU' `
            -Title 'Direct Silicon CPUID Verification Unavailable' `
            -Summary "NativeBridge CPUID probe could not execute ($($silicon.Error)). OS-reported CPU strings could not be hardware-verified." `
            -Evidence @("Error: $($silicon.Error)") `
            -BuyerGuidance 'Without direct CPUID execution, Registry-based CPU spoofing cannot be ruled out. Check CPU model directly in BIOS/UEFI setup.'))
    }
    elseif (-not [string]::IsNullOrWhiteSpace($siliconBrand) -and -not [string]::IsNullOrWhiteSpace($regPrimaryName)) {
        if ($siliconBrand -ne $regPrimaryName) {
            $brandCheckStatus = 'error'
            $brandCheckNotes = "CRITICAL MISMATCH: Registry reports '$regPrimaryName' while hardware CPUID reports '$siliconBrand'."
            [void]$findings.Add((New-Finding -Id 'CPU-SPOOF-BRAND-MISMATCH' -Severity 'critical' -Category 'CPU' `
                -Title 'CPU Model Mismatch Between Windows Registry and Hardware CPUID' `
                -Summary "Windows Registry ProcessorNameString ('$regPrimaryName') does not match the processor silicon CPUID brand string ('$siliconBrand')." `
                -Evidence @("Registry: $regPrimaryName", "WMI: $wmiPrimaryName", "SMBIOS: $smbiosPrimaryName", "Silicon CPUID: $siliconBrand") `
                -BuyerGuidance 'Strong indicator of CPU model spoofing in Windows. Verify directly in BIOS/UEFI setup before purchasing.'))
        }
        [void]$crossChecks.Add([PSCustomObject]@{ check = 'Silicon CPUID vs Registry'; passed = ($siliconBrand -eq $regPrimaryName); details = "CPUID='$siliconBrand' vs Registry='$regPrimaryName'" })
    }
    if (-not [string]::IsNullOrWhiteSpace($siliconBrand) -and -not [string]::IsNullOrWhiteSpace($wmiPrimaryName)) {
        $wmiMatches = ($siliconBrand -eq $wmiPrimaryName)
        if (-not $wmiMatches) {
            $brandCheckStatus = 'error'
            [void]$findings.Add((New-Finding -Id 'CPU-WMI-CPUID-MISMATCH' -Severity 'critical' -Category 'CPU' `
                -Title 'CPU Model Mismatch Between WMI and Hardware CPUID' `
                -Summary "Win32_Processor reports '$wmiPrimaryName' while silicon CPUID reports '$siliconBrand'." `
                -Evidence @("WMI: $wmiPrimaryName", "Silicon CPUID: $siliconBrand") `
                -BuyerGuidance 'Verify true CPU model directly in BIOS/UEFI setup before purchasing.'))
        }
        [void]$crossChecks.Add([PSCustomObject]@{ check = 'Silicon CPUID vs WMI'; passed = $wmiMatches; details = "WMI='$wmiPrimaryName'" })
    }

    # Check 3: SMBIOS vs Silicon CPUID (including core/thread topology cross-check)
    if (-not [string]::IsNullOrWhiteSpace($siliconBrand) -and -not [string]::IsNullOrWhiteSpace($smbiosPrimaryName)) {
        $smMatches = ($smbiosPrimaryName -eq $siliconBrand) -or ($siliconBrand -match [regex]::Escape($smbiosPrimaryName)) -or ($smbiosPrimaryName -match [regex]::Escape($siliconBrand))
        if (-not $smMatches) {
            if ($brandCheckStatus -eq 'normal') { $brandCheckStatus = 'warning' }
            [void]$findings.Add((New-Finding -Id 'CPU-SMBIOS-MISMATCH' -Severity 'warning' -Category 'CPU' `
                -Title 'SMBIOS Processor String Differs from Silicon CPUID' `
                -Summary "Motherboard SMBIOS Type 4 reports '$smbiosPrimaryName' while CPUID reports '$siliconBrand'." `
                -Evidence @("SMBIOS Type 4: $smbiosPrimaryName", "Silicon CPUID: $siliconBrand") `
                -BuyerGuidance 'Usually indicates an older BIOS string or modified firmware table; check BIOS version and CPUID signature.'))
        }
        [void]$crossChecks.Add([PSCustomObject]@{ check = 'SMBIOS Type 4 vs Silicon CPUID'; passed = $smMatches; details = "SMBIOS='$smbiosPrimaryName'" })
    }
    $smbiosCoreSum = 0
    foreach ($st4 in $smbiosType4) {
        if ($st4.PSObject.Properties['coreCount'] -and $null -ne $st4.coreCount -and $st4.coreCount -gt 0) {
            $smbiosCoreSum += [int]$st4.coreCount
        }
    }
    if ($smbiosCoreSum -gt 0 -and $null -ne $silicon -and $silicon.PhysicalCores -gt 0) {
        if ($smbiosCoreSum -ne $silicon.PhysicalCores) {
            [void]$findings.Add((New-Finding -Id 'CPU-SMBIOS-CORE-MISMATCH' -Severity 'warning' -Category 'CPU' `
                -Title "SMBIOS Core Count ($smbiosCoreSum) Differs from OS/CPUID Core Count ($($silicon.PhysicalCores))" `
                -Summary 'SMBIOS Type 4 core count does not match active physical cores exposed to Windows (could indicate disabled cores in BIOS, VM topology, or firmware table mismatch).' `
                -Evidence @("SMBIOS Cores: $smbiosCoreSum", "Active Physical Cores: $($silicon.PhysicalCores)") `
                -BuyerGuidance 'Check BIOS CPU core configuration or verify system is not running in a VM.'))
        }
    }

    # Check 4: Claimed Generation vs Silicon Family/Model Microarchitecture
    $claimed = Resolve-ClaimedCpuGeneration -CpuName $(if ($siliconBrand) { $siliconBrand } else { $regPrimaryName })
    if ($null -ne $claimed -and $null -ne $archInfo) {
        $genMatch = $true
        if ($claimed.Vendor -eq 'GenuineIntel' -and $archInfo.ContainsKey('IntelGens')) {
            if ($archInfo.IntelGens -notcontains $claimed.ClaimedGen) { $genMatch = $false }
        }
        elseif ($claimed.Vendor -eq 'AuthenticAMD' -and $archInfo.ContainsKey('ZenGen') -and $claimed.ContainsKey('ExpectedZen')) {
            if ($claimed.ExpectedZen -notcontains $archInfo.ZenGen) { $genMatch = $false }
        }
        if (-not $genMatch) {
            $brandCheckStatus = 'error'
            [void]$findings.Add((New-Finding -Id 'CPU-GEN-CPUID-MISMATCH' -Severity 'critical' -Category 'CPU' `
                -Title 'Claimed CPU Generation Contradicts Silicon CPUID Microarchitecture' `
                -Summary "Claimed model '$($claimed.Label)' contradicts silicon signature '$sigKey' ($($archInfo.Arch))." `
                -Evidence @("Claimed: $($claimed.Label)", "Silicon Signature: $sigKey ($($archInfo.Arch))") `
                -BuyerGuidance 'Hardware silicon stepping/model does not match the advertised processor generation.'))
        }
        [void]$crossChecks.Add([PSCustomObject]@{ check = 'Generation vs CPUID Signature'; passed = $genMatch; details = "Signature=$sigKey ($($archInfo.Arch))" })
    }

    # Check 5: Suspicious Run-key persistence targeting CentralProcessor
    if (@($persistenceHits).Count -gt 0) {
        $brandCheckStatus = 'error'
        [void]$findings.Add((New-Finding -Id 'CPU-SPOOF-PERSISTENCE' -Severity 'critical' -Category 'CPU' `
            -Title 'Startup Script Referencing CentralProcessor Registry Key Detected' `
            -Summary 'A Windows startup entry references CentralProcessor / ProcessorNameString, a known technique for persistent CPU spoofing.' `
            -Evidence @($persistenceHits | ForEach-Object { "$($_.location)\$($_.entry) = $($_.command)" }) `
            -BuyerGuidance 'Inspect or remove the startup command and reboot into BIOS to verify true hardware.'))
    }

    # Check 6: Virtualization / Hypervisor check (distinguish Hyper-V Guest VM from VBS/WSL2 root partition!)
    if ($null -ne $silicon -and $silicon.Supported -and $silicon.HypervisorPresent) {
        $hvVendor = [string]$silicon.HypervisorVendor
        $isMsHv = ($hvVendor -eq 'Microsoft Hv')
        $isRootPart = ($silicon.PSObject.Properties['IsHyperVRootPartition'] -and [bool]$silicon.IsHyperVRootPartition)
        $csCheck = if ($null -eq $MockData) { Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1 } else { $null }
        $isVmModel = ($csCheck -and ("$($csCheck.Manufacturer) $($csCheck.Model)" -match 'Virtual Machine|VMware|VirtualBox|QEMU|KVM|Xen|Parallels|Bochs'))
        $isHvGuest = ($isMsHv -and $silicon.PSObject.Properties['IsHyperVRootPartition'] -and (-not $isRootPart))
        if ($isVmModel -or $isHvGuest) {
            $vmDesc = if ($csCheck) { "$($csCheck.Manufacturer) $($csCheck.Model)" } else { $hvVendor }
            [void]$findings.Add((New-Finding -Id 'CPU-VM-GUEST' -Severity 'warning' -Category 'CPU' `
                -Title "Running Inside a Virtual Machine ($vmDesc)" `
                -Summary "System hardware model or Hyper-V partition flags indicate a virtualized guest ('$vmDesc', Hypervisor='$hvVendor'). Hardware strings inside a VM can be customized by the host." `
                -Evidence @("Hypervisor: $hvVendor", "IsHyperVRootPartition: $isRootPart", "System Model: $vmDesc") `
                -BuyerGuidance 'Inspect the physical bare-metal OS, not a virtual machine.'))
        }
        else {
            $sev = if ($isMsHv) { 'info' } else { 'warning' }
            [void]$findings.Add((New-Finding -Id 'CPU-HYPERVISOR-ACTIVE' -Severity $sev -Category 'CPU' `
                -Title "Hypervisor Flag Active ($hvVendor)" `
                -Summary $(if ($isMsHv) { 'CPUID Hypervisor bit is set with Microsoft Hv (normal when Hyper-V, WSL2, or Windows Virtualization-Based Security / Core Isolation is enabled).' } else { "System is running under a third-party hypervisor ('$hvVendor'). Hardware strings could be virtualized." }) `
                -Evidence @("CPUID 0x1 ECX[31]=1", "Hypervisor Vendor: $hvVendor") `
                -BuyerGuidance $(if ($isMsHv) { 'Expected on Windows 11 with Memory Integrity/VBS enabled.' } else { 'Verify you are inspecting bare-metal Windows and not a virtual machine.' })))
        }
    }

    $siliconOk = ($null -ne $silicon -and $silicon.Supported)
    $effectiveCpuName = if ($siliconBrand) { $siliconBrand } elseif ($wmiPrimaryName) { $wmiPrimaryName } else { $regPrimaryName }
    $confidence = if ($siliconOk -and $siliconBrand -and $siliconBrand -eq $regPrimaryName) { 'high' } elseif ($siliconOk -and $siliconBrand) { 'medium' } else { 'low' }

    $l1TotalKB = $null; $l1Src = 'Unavailable'; $l1Class = 'unavailable'
    if ($siliconOk -and ($silicon.L1DataBytes + $silicon.L1InstructionBytes) -gt 0) {
        $l1TotalKB = [math]::Round(($silicon.L1DataBytes + $silicon.L1InstructionBytes) / 1024, 0)
        $l1Src = 'GetLogicalProcessorInformationEx'
        $l1Class = 'verified'
    }

    $l2TotalKB = $null; $l2Src = 'Unavailable'; $l2Class = 'unavailable'
    if ($siliconOk -and $silicon.L2CacheBytes -gt 0) {
        $l2TotalKB = [math]::Round($silicon.L2CacheBytes / 1024, 0)
        $l2Src = 'GetLogicalProcessorInformationEx'
        $l2Class = 'verified'
    }
    elseif ($wmiProcs.Count -gt 0 -and $wmiProcs[0].L2CacheSizeKB) {
        $l2TotalKB = $wmiProcs[0].L2CacheSizeKB
        $l2Src = 'Win32_Processor.L2CacheSize'
        $l2Class = 'reported'
    }

    $l3TotalKB = $null; $l3Src = 'Unavailable'; $l3Class = 'unavailable'
    if ($siliconOk -and $silicon.L3CacheBytes -gt 0) {
        $l3TotalKB = [math]::Round($silicon.L3CacheBytes / 1024, 0)
        $l3Src = 'GetLogicalProcessorInformationEx'
        $l3Class = 'verified'
    }
    elseif ($wmiProcs.Count -gt 0 -and $wmiProcs[0].L3CacheSizeKB) {
        $l3TotalKB = $wmiProcs[0].L3CacheSizeKB
        $l3Src = 'Win32_Processor.L3CacheSize'
        $l3Class = 'reported'
    }

    $physCores = if ($siliconOk -and $silicon.PhysicalCores -gt 0) { $silicon.PhysicalCores } elseif ($wmiProcs.Count -gt 0) { $wmiProcs[0].NumberOfCores } else { $null }
    $logThreads = if ($siliconOk -and $silicon.LogicalProcessors -gt 0) { $silicon.LogicalProcessors } elseif ($wmiProcs.Count -gt 0) { $wmiProcs[0].NumberOfLogicalProcessors } else { $null }
    $baseMHz = if ($siliconOk -and $silicon.BaseMhzLeaf16 -gt 0) { $silicon.BaseMhzLeaf16 } elseif ($wmiProcs.Count -gt 0) { $wmiProcs[0].MaxClockSpeed } else { $null }
    $boostMHz = if ($siliconOk -and $silicon.MaxMhzLeaf16 -gt 0) { $silicon.MaxMhzLeaf16 } else { $null }

    $hybridNote = ''
    if ($siliconOk -and $silicon.EfficiencyClassCount -gt 1) {
        $hybridNote = "Hybrid topology: $($silicon.HybridPCores) P-core(s) + $($silicon.HybridECores) E-core(s)"
    }

    return [PSCustomObject]@{
        summary = [PSCustomObject]@{
            verifiedModel     = New-MetricEnvelope -Value $effectiveCpuName -Source $(if ($siliconOk) { 'CPUID (0x80000002..4) + Registry + WMI + SMBIOS' } else { 'Registry + WMI (CPUID unavailable)' }) -Method $(if ($siliconOk) { 'NativeBridge CPUID + CrossCheck' } else { 'OS Fallback' }) -Classification $(if ($siliconOk -and $siliconBrand) { 'verified' } else { 'reported' }) -Confidence $confidence -Status $brandCheckStatus -Notes $brandCheckNotes -CrossChecks ($crossChecks.ToArray())
            vendor            = New-MetricEnvelope -Value $(if ($siliconOk) { $silicon.Vendor } else { $null }) -Source 'CPUID Leaf 0x0' -Method 'Direct CPUID' -Classification $(if ($siliconOk) { 'verified' } else { 'unavailable' }) -Confidence $(if ($siliconOk) { 'high' } else { 'none' })
            architecture      = New-MetricEnvelope -Value $(if ($archInfo) { $archInfo.Arch } elseif ($sigKey) { "Unknown ($sigKey)" } else { $null }) -Source 'CPUID Leaf 0x1 + Microarch Map' -Method 'Direct CPUID' -Classification $(if ($archInfo) { 'verified' } elseif ($sigKey) { 'estimated' } else { 'unavailable' }) -Confidence $(if ($archInfo) { 'high' } elseif ($sigKey) { 'low' } else { 'none' }) -Notes $(if ($archInfo) { "$sigKey | $($archInfo.Notes)" } elseif ($sigKey) { "Signature $sigKey not in built-in map" } else { '' })
            cpuidSignature    = New-MetricEnvelope -Value $(if ($siliconOk) { "$sigKey Stepping $($silicon.Stepping) (EAX=0x$($silicon.RawEax1.ToString('X8')))" } else { $null }) -Source 'CPUID Leaf 0x1' -Method 'Direct CPUID' -Classification $(if ($siliconOk) { 'verified' } else { 'unavailable' }) -Confidence $(if ($siliconOk) { 'high' } else { 'none' })
            physicalCores     = New-MetricEnvelope -Value $physCores -Unit 'cores' -Source 'GetLogicalProcessorInformationEx' -Method 'Win32 API' -Classification 'verified' -Confidence 'high' -Notes $hybridNote
            logicalThreads    = New-MetricEnvelope -Value $logThreads -Unit 'threads' -Source 'GetLogicalProcessorInformationEx' -Method 'Win32 API' -Classification 'verified' -Confidence 'high'
            baseClockMHz      = New-MetricEnvelope -Value $baseMHz -Unit 'MHz' -Source $(if ($siliconOk -and $silicon.BaseMhzLeaf16 -gt 0) { 'CPUID Leaf 0x16' } else { 'Win32_Processor.MaxClockSpeed' }) -Method 'CPUID / CIM' -Classification 'reported' -Confidence 'medium'
            maxBoostClockMHz  = New-MetricEnvelope -Value $boostMHz -Unit 'MHz' -Source 'CPUID Leaf 0x16' -Method 'Direct CPUID' -Classification $(if ($boostMHz) { 'reported' } else { 'unavailable' }) -Confidence $(if ($boostMHz) { 'medium' } else { 'none' }) -Notes $(if (-not $boostMHz) { 'CPUID Leaf 0x16 returned 0 (common on mobile/AMD SKUs; observe live clock under stress).' } else { '' })
            cacheL1KB         = New-MetricEnvelope -Value $l1TotalKB -Unit 'KB' -Source $l1Src -Method 'Win32 API' -Classification $l1Class -Confidence $(if ($l1TotalKB) { 'high' } else { 'none' })
            cacheL2KB         = New-MetricEnvelope -Value $l2TotalKB -Unit 'KB' -Source $l2Src -Method $(if ($l2Class -eq 'verified') { 'Win32 API' } else { 'CIM' }) -Classification $l2Class -Confidence $(if ($l2Class -eq 'verified') { 'high' } else { 'medium' })
            cacheL3KB         = New-MetricEnvelope -Value $l3TotalKB -Unit 'KB' -Source $l3Src -Method $(if ($l3Class -eq 'verified') { 'Win32 API' } else { 'CIM' }) -Classification $l3Class -Confidence $(if ($l3Class -eq 'verified') { 'high' } else { 'medium' })
            isaExtensions     = New-MetricEnvelope -Value $(if ($siliconOk -and @($silicon.IsaFlags).Count -gt 0) { ($silicon.IsaFlags -join ', ') } else { $null }) -Source 'CPUID Leaves 0x1, 0x7, 0x80000001' -Method 'Direct CPUID' -Classification $(if ($siliconOk) { 'verified' } else { 'unavailable' }) -Confidence $(if ($siliconOk) { 'high' } else { 'none' })
            virtualization    = New-MetricEnvelope -Value $(if ($wmiProcs.Count -gt 0) { $wmiProcs[0].VirtualizationFirmware } else { $null }) -Source 'Win32_Processor.VirtualizationFirmwareEnabled' -Method 'CIM' -Classification 'reported' -Confidence 'medium'
            hypervisorActive  = New-MetricEnvelope -Value $(if ($siliconOk) { "$($silicon.HypervisorPresent) ($($silicon.HypervisorVendor))" } else { $null }) -Source 'CPUID Leaf 0x1 ECX[31] / 0x40000000' -Method 'Direct CPUID' -Classification $(if ($siliconOk) { 'verified' } else { 'unavailable' }) -Confidence $(if ($siliconOk) { 'high' } else { 'none' })
        }
        layers = [PSCustomObject]@{
            registryCores   = @($regCores)
            wmiProcessors   = @($wmiProcs)
            smbiosType4     = @($smbiosType4)
            siliconCpuid    = $silicon
            persistenceHits = @($persistenceHits)
        }
        findings = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-CpuInspection', 'Resolve-ClaimedCpuGeneration', 'Get-CpuMicroarchLookup', 'Test-CommandTextForSpoof')
