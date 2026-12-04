Set-StrictMode -Version Latest

function Resolve-JedecManufacturer {
    param([string]$Raw)
    if ([string]::IsNullOrWhiteSpace($Raw)) { return $null }
    $clean = $Raw.Trim().ToUpperInvariant() -replace '^0X', ''
    $prefix = if ($clean.Length -ge 4) { $clean.Substring(0, 4) } else { $clean }
    $map = @{
        '80AD' = 'SK Hynix'
        'AD00' = 'SK Hynix'
        '80CE' = 'Samsung'
        'CE00' = 'Samsung'
        '802C' = 'Micron'
        '2C00' = 'Micron'
        '029E' = 'Corsair'
        '9E02' = 'Corsair'
        '04CD' = 'G.Skill'
        'CD04' = 'G.Skill'
        '0198' = 'Kingston'
        '9801' = 'Kingston'
        '859B' = 'Crucial'
        '059B' = 'Crucial'
        '04CB' = 'ADATA'
        '014F' = 'Transcend'
        '830B' = 'Nanya'
        '02FE' = 'Elpida'
        '0710' = 'Team Group'
    }
    if ($map.ContainsKey($prefix)) {
        return "$($map[$prefix]) ($($Raw.Trim()))"
    }
    return $Raw.Trim()
}

function Resolve-DdrTypeName {
    param([int]$Code)
    $map = @{
        0x12 = 'DDR'
        0x13 = 'DDR2'
        0x14 = 'DDR2 FB-DIMM'
        0x18 = 'DDR3'
        0x1A = 'DDR4'
        0x1B = 'LPDDR'
        0x1C = 'LPDDR2'
        0x1D = 'LPDDR3'
        0x1E = 'LPDDR4'
        0x20 = 'HBM'
        0x21 = 'HBM2'
        0x22 = 'DDR5'
        0x23 = 'LPDDR5'
        0x24 = 'LPDDR5X'
    }
    if ($map.ContainsKey($Code)) { return $map[$Code] }
    return "Other/Unknown ($Code)"
}

function Resolve-RamFormFactor {
    param([int]$Code)
    $map = @{
        0x08 = 'SIMM'
        0x09 = 'DIMM'
        0x0A = 'TSOP'
        0x0B = 'Row of chips (Soldered)'
        0x0C = 'RIMM'
        0x0D = 'SODIMM'
        0x0E = 'SRIMM'
        0x0F = 'FB-DIMM'
        0x10 = 'Die'
        0x02 = 'Unknown'
        0x03 = 'Other'
    }
    if ($map.ContainsKey($Code)) { return $map[$Code] }
    return "FormFactor($Code)"
}

function Get-RamInspection {
    param(
        $MockData = $null,
        $SmbiosDump = $null,
        $CpuInspection = $null
    )

    $findings = New-Object System.Collections.ArrayList
    $crossChecks = New-Object System.Collections.ArrayList

    if ($null -ne $MockData) {
        $wmiMem = @($MockData.WmiPhysicalMemory)
        $wmiArrays = @($MockData.WmiMemoryArrays)
        $smbiosModules = @($MockData.SmbiosModules)
        $smbiosSlotsTotal = $MockData.SmbiosTotalSlots
        $memStatus = $MockData.MemoryStatus
        $csTotalPhys = $MockData.ComputerSystemTotalPhysical
    }
    else {
        $wmiMem = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                DeviceLocator        = $_.DeviceLocator
                BankLabel            = $_.BankLabel
                Manufacturer         = $_.Manufacturer
                PartNumber           = $(if ($_.PartNumber) { $_.PartNumber.Trim() } else { '' })
                SerialNumber         = $(if ($_.SerialNumber) { $_.SerialNumber.Trim() } else { '' })
                CapacityBytes        = [uint64]$_.Capacity
                SpeedMHz             = $_.Speed
                ConfiguredClockMHz   = $_.ConfiguredClockSpeed
                SmbiosMemoryType     = $_.SMBIOSMemoryType
                FormFactor           = $_.FormFactor
                DataWidth            = $_.DataWidth
                TotalWidth           = $_.TotalWidth
                ConfiguredVoltageMV  = $_.ConfiguredVoltage
            }
        })
        $wmiArrays = @(Get-CimInstance -ClassName Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                MemoryDevices       = $_.MemoryDevices
                MaxCapacityKB       = $_.MaxCapacity
                MemoryErrorCorrect  = $_.MemoryErrorCorrection
            }
        })
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
        $csTotalPhys = if ($cs) { [uint64]$cs.TotalPhysicalMemory } else { 0 }
        $memStatus = [DeviceInspector.NativeBridge]::GetMemoryStatus()

        if ($null -eq $SmbiosDump) {
            $SmbiosDump = [DeviceInspector.NativeBridge]::GetRawSmbios()
        }
        $smbiosModulesList = New-Object System.Collections.ArrayList
        $smbiosSlotsTotal = 0
        if ($null -ne $SmbiosDump -and $SmbiosDump.Success) {
            foreach ($rec in $SmbiosDump.Records) {
                if ($rec.Type -eq 16 -and $rec.RawData.Length -ge 0x0F) {
                    $smbiosSlotsTotal += [int][BitConverter]::ToUInt16($rec.RawData, 0x0D)
                }
                elseif ($rec.Type -eq 17 -and $rec.RawData.Length -ge 0x15) {
                    $raw = $rec.RawData
                    $sizeField = [BitConverter]::ToUInt16($raw, 0x0C)
                    $sizeMB = [uint64]0
                    if ($sizeField -eq 0x7FFF -and $raw.Length -ge 0x20) {
                        $sizeMB = [uint64]([BitConverter]::ToUInt32($raw, 0x1C) -band 0x7FFFFFFF)
                    }
                    elseif ($sizeField -ne 0 -and $sizeField -ne 0xFFFF) {
                        if (($sizeField -band 0x8000) -ne 0) {
                            $sizeMB = [uint64][math]::Round(($sizeField -band 0x7FFF) / 1024.0, 0)
                        }
                        else {
                            $sizeMB = [uint64]$sizeField
                        }
                    }
                    $loc = Get-SmbiosString -Record $rec -OneBasedIndex $raw[0x10]
                    $bank = Get-SmbiosString -Record $rec -OneBasedIndex $raw[0x11]
                    $mfg = if ($raw.Length -ge 0x18) { Get-SmbiosString -Record $rec -OneBasedIndex $raw[0x17] } else { $null }
                    $ser = if ($raw.Length -ge 0x19) { Get-SmbiosString -Record $rec -OneBasedIndex $raw[0x18] } else { $null }
                    $part = if ($raw.Length -ge 0x1B) { Get-SmbiosString -Record $rec -OneBasedIndex $raw[0x1A] } else { $null }
                    $speed = if ($raw.Length -ge 0x17) { [int][BitConverter]::ToUInt16($raw, 0x15) } else { 0 }
                    if ($speed -eq 0xFFFF -or $speed -le 0) { $speed = $null }
                    $cfgSpeed = if ($raw.Length -ge 0x22) { [int][BitConverter]::ToUInt16($raw, 0x20) } else { 0 }
                    if ($cfgSpeed -eq 0xFFFF -or $cfgSpeed -le 0) { $cfgSpeed = $null }
                    $cfgVolt = if ($raw.Length -ge 0x28) { [int][BitConverter]::ToUInt16($raw, 0x26) } else { 0 }
                    if ($cfgVolt -eq 0xFFFF -or $cfgVolt -le 0) { $cfgVolt = $null }
                    $memType = [int]$raw[0x12]
                    $form = [int]$raw[0x0E]
                    $totalWidth = [int][BitConverter]::ToUInt16($raw, 0x08)
                    $dataWidth = [int][BitConverter]::ToUInt16($raw, 0x0A)
                    [void]$smbiosModulesList.Add([PSCustomObject]@{
                        locator            = $loc
                        bankLabel          = $bank
                        populated          = ($sizeMB -gt 0)
                        capacityMB         = $sizeMB
                        capacityGB         = [math]::Round($sizeMB / 1024.0, 2)
                        ddrType            = $(if ($sizeMB -gt 0) { Resolve-DdrTypeName $memType } else { 'Empty' })
                        ddrTypeCode        = $memType
                        formFactor         = Resolve-RamFormFactor $form
                        manufacturer       = Resolve-JedecManufacturer $mfg
                        serialNumber       = $ser
                        partNumber         = $part
                        ratedSpeedMHz      = $speed
                        configuredSpeedMHz = $cfgSpeed
                        configuredVoltMV   = $cfgVolt
                        eccDetected        = ($totalWidth -gt 0 -and $dataWidth -gt 0 -and $totalWidth -gt $dataWidth)
                    })
                }
            }
        }
        $smbiosModules = $smbiosModulesList.ToArray()
    }

    $populatedSmbios = @($smbiosModules | Where-Object { $_.populated })
    $smbiosTotalMB = [uint64]0
    foreach ($m in $populatedSmbios) { $smbiosTotalMB += [uint64]$m.capacityMB }
    $wmiTotalBytes = [uint64]0
    foreach ($w in $wmiMem) { $wmiTotalBytes += [uint64]$w.CapacityBytes }

    $wmiTotalGB = [math]::Round($wmiTotalBytes / 1GB, 2)
    $smbiosTotalGB = [math]::Round($smbiosTotalMB / 1024.0, 2)
    $usableGB = if ($memStatus) { [math]::Round($memStatus.TotalPhysBytes / 1GB, 2) } else { [math]::Round($csTotalPhys / 1GB, 2) }
    $availGB = if ($memStatus) { [math]::Round($memStatus.AvailPhysBytes / 1GB, 2) } else { $null }

    $type17Count = @($smbiosModules).Count
    $arrayMaxSlots = if ($smbiosSlotsTotal -gt 0) { $smbiosSlotsTotal } elseif ($wmiArrays.Count -gt 0) { ($wmiArrays | Measure-Object -Property MemoryDevices -Sum).Sum } else { $wmiMem.Count }
    $totalSlots = if ($type17Count -gt 0) { $type17Count } else { $arrayMaxSlots }
    if ($arrayMaxSlots -gt 0 -and $arrayMaxSlots -le 32 -and $arrayMaxSlots -gt $totalSlots) {
        $totalSlots = $arrayMaxSlots
    }
    $occupiedSlots = if ($populatedSmbios.Count -gt 0) { $populatedSmbios.Count } else { $wmiMem.Count }

    # Cross-check 1: SMBIOS installed capacity vs WMI vs Windows Usable
    $capMatch = $true
    if ($smbiosTotalGB -gt 0 -and $wmiTotalGB -gt 0 -and [math]::Abs($smbiosTotalGB - $wmiTotalGB) -gt 0.5) {
        $capMatch = $false
        [void]$findings.Add((New-Finding -Id 'RAM-SMBIOS-WMI-MISMATCH' -Severity 'warning' -Category 'RAM' `
            -Title 'Installed RAM Mismatch Between SMBIOS and WMI' `
            -Summary "Raw SMBIOS Type 17 reports ${smbiosTotalGB} GB while Win32_PhysicalMemory reports ${wmiTotalGB} GB." `
            -Evidence @("SMBIOS Total: ${smbiosTotalGB} GB", "WMI Total: ${wmiTotalGB} GB") `
            -BuyerGuidance 'Check installed DIMMs in BIOS setup to confirm actual physical capacity.'))
    }
    [void]$crossChecks.Add([PSCustomObject]@{ check = 'SMBIOS vs WMI Capacity'; passed = $capMatch; details = "SMBIOS=${smbiosTotalGB}GB, WMI=${wmiTotalGB}GB, OS Usable=${usableGB}GB" })

    # Check 2: Hardware Reserved Memory anomaly
    $installedRefGB = if ($wmiTotalGB -gt 0) { $wmiTotalGB } else { $smbiosTotalGB }
    $reservedGB = if ($installedRefGB -gt 0 -and $usableGB -gt 0) { [math]::Round($installedRefGB - $usableGB, 2) } else { 0 }
    if ($installedRefGB -gt 0 -and ($reservedGB / $installedRefGB) -gt 0.25) {
        [void]$findings.Add((New-Finding -Id 'RAM-HIGH-RESERVED' -Severity 'warning' -Category 'RAM' `
            -Title "High Hardware-Reserved RAM (${reservedGB} GB of ${installedRefGB} GB)" `
            -Summary "${reservedGB} GB is unavailable to Windows. While integrated GPUs reserve 0.5-2 GB, >25% reserved can indicate a bad DIMM channel, bent CPU socket pin, or 32-bit Windows limitation." `
            -Evidence @("Installed: ${installedRefGB} GB", "Usable by Windows: ${usableGB} GB") `
            -BuyerGuidance 'Check Resource Monitor Memory tab and test with one RAM stick at a time if desktop.'))
    }

    # Check 3: Single-channel warning on multi-slot system
    if ($totalSlots -ge 2 -and $occupiedSlots -eq 1) {
        [void]$findings.Add((New-Finding -Id 'RAM-SINGLE-CHANNEL' -Severity 'info' -Category 'RAM' `
            -Title "Single-Channel RAM Configuration (1 of $totalSlots slots populated)" `
            -Summary "Only 1 memory slot is occupied out of $totalSlots available slots. Integrated graphics and memory-heavy apps run noticeably slower in single-channel mode." `
            -Evidence @("Occupied Slots: $occupiedSlots / $totalSlots") `
            -BuyerGuidance 'Not a defect; adding a matching second module can improve performance (and confirms an open upgrade slot).'))
    }

    # Check 4: Downclocked RAM check
    $downclocked = $false
    foreach ($m in $populatedSmbios) {
        if ($m.ratedSpeedMHz -gt 0 -and $m.configuredSpeedMHz -gt 0 -and $m.configuredSpeedMHz -lt ($m.ratedSpeedMHz * 0.85)) {
            $downclocked = $true
        }
    }
    if ($downclocked) {
        [void]$findings.Add((New-Finding -Id 'RAM-DOWNCLOCKED' -Severity 'info' -Category 'RAM' `
            -Title 'Memory Running Below Module Rated Speed' `
            -Summary 'At least one memory module is configured below 85% of its rated SPD speed (XMP/EXPO disabled or CPU/board limit).' `
            -Evidence @($populatedSmbios | ForEach-Object { "$($_.locator): Rated $($_.ratedSpeedMHz) MT/s, Configured $($_.configuredSpeedMHz) MT/s" }) `
            -BuyerGuidance 'Normal on JEDEC fallback or mixed-speed sticks; check BIOS if advertised as high-speed XMP memory.'))
    }

    # Check 5: ECC & DDR generation vs CPU sanity
    $eccPresent = (@($populatedSmbios | Where-Object { $_.eccDetected }).Count -gt 0)
    $primaryDdr = if ($populatedSmbios.Count -gt 0) { ($populatedSmbios | Select-Object -ExpandProperty ddrType -Unique) -join ', ' } elseif ($wmiMem.Count -gt 0) { Resolve-DdrTypeName ([int]$wmiMem[0].SmbiosMemoryType) } else { $null }
    $primarySpeed = if ($populatedSmbios.Count -gt 0 -and $null -ne $populatedSmbios[0].configuredSpeedMHz -and $populatedSmbios[0].configuredSpeedMHz -gt 0) { $populatedSmbios[0].configuredSpeedMHz } elseif ($wmiMem.Count -gt 0) { $wmiMem[0].ConfiguredClockMHz } else { $null }

    if ($CpuInspection -and $CpuInspection.summary -and $CpuInspection.summary.architecture -and $primaryDdr) {
        $archStr = [string]$CpuInspection.summary.architecture.value
        if ($archStr -match 'Zen 4|Zen 5|Arrow Lake|Lunar Lake' -and $primaryDdr -match '\bDDR3\b') {
            [void]$findings.Add((New-Finding -Id 'RAM-CPU-DDR-MISMATCH' -Severity 'critical' -Category 'RAM' `
                -Title "Impossible Memory Generation ($primaryDdr) for CPU Architecture ($archStr)" `
                -Summary "Detected $primaryDdr memory on a $archStr CPU, which physically cannot support DDR3." `
                -Evidence @("CPU Arch: $archStr", "RAM Type: $primaryDdr") `
                -BuyerGuidance 'Strong indicator of tampered SMBIOS or mismatched hardware strings.'))
        }
        elseif ($archStr -match 'Sandy Bridge|Ivy Bridge|Haswell|Broadwell' -and $primaryDdr -match '\bDDR5\b') {
            [void]$findings.Add((New-Finding -Id 'RAM-CPU-DDR-MISMATCH' -Severity 'critical' -Category 'RAM' `
                -Title "Impossible Memory Generation ($primaryDdr) for CPU Architecture ($archStr)" `
                -Summary "Detected $primaryDdr memory on a $archStr CPU, which does not support DDR5." `
                -Evidence @("CPU Arch: $archStr", "RAM Type: $primaryDdr") `
                -BuyerGuidance 'Strong indicator of tampered SMBIOS or mismatched hardware strings.'))
        }
    }

    $modulesOut = if ($populatedSmbios.Count -gt 0) { $smbiosModules } else {
        @($wmiMem | ForEach-Object {
            [PSCustomObject]@{
                locator            = $_.DeviceLocator
                bankLabel          = $_.BankLabel
                populated          = ($_.CapacityBytes -gt 0)
                capacityMB         = [math]::Round($_.CapacityBytes / 1MB, 0)
                capacityGB         = [math]::Round($_.CapacityBytes / 1GB, 2)
                ddrType            = Resolve-DdrTypeName ([int]$_.SmbiosMemoryType)
                formFactor         = Resolve-RamFormFactor ([int]$_.FormFactor)
                manufacturer       = $_.Manufacturer
                serialNumber       = $_.SerialNumber
                partNumber         = $_.PartNumber
                ratedSpeedMHz      = $_.SpeedMHz
                configuredSpeedMHz = $_.ConfiguredClockMHz
                configuredVoltMV   = $_.ConfiguredVoltageMV
                eccDetected        = ($_.TotalWidth -gt $_.DataWidth -and $_.DataWidth -gt 0)
            }
        })
    }

    return [PSCustomObject]@{
        summary = [PSCustomObject]@{
            installedTotalGB   = New-MetricEnvelope -Value $installedRefGB -Unit 'GB' -Source 'SMBIOS Type 17 + Win32_PhysicalMemory' -Method 'GetSystemFirmwareTable + CIM' -Classification 'verified' -Confidence 'high' -CrossChecks ($crossChecks.ToArray())
            usableByWindowsGB  = New-MetricEnvelope -Value $usableGB -Unit 'GB' -Source 'GlobalMemoryStatusEx' -Method 'Win32 API' -Classification 'measured' -Confidence 'high'
            availableNowGB     = New-MetricEnvelope -Value $availGB -Unit 'GB' -Source 'GlobalMemoryStatusEx' -Method 'Win32 API' -Classification 'measured' -Confidence 'high'
            hardwareReservedGB = New-MetricEnvelope -Value $reservedGB -Unit 'GB' -Source 'Installed - OS Usable' -Method 'Derived' -Classification 'estimated' -Confidence 'high'
            ddrGeneration      = New-MetricEnvelope -Value $primaryDdr -Source 'SMBIOS Type 17' -Method 'GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            operatingSpeedMTs  = New-MetricEnvelope -Value $primarySpeed -Unit 'MT/s' -Source 'SMBIOS Type 17 / Win32_PhysicalMemory' -Method 'GetSystemFirmwareTable' -Classification 'reported' -Confidence 'high'
            slotsSummary       = New-MetricEnvelope -Value "$occupiedSlots of $totalSlots occupied" -Source 'SMBIOS Type 16 & 17' -Method 'GetSystemFirmwareTable' -Classification 'verified' -Confidence 'high'
            channelEstimate    = New-MetricEnvelope -Value $(if ($occupiedSlots -ge 2) { "Multi-channel ($occupiedSlots modules)" } elseif ($occupiedSlots -eq 1 -and $totalSlots -ge 2) { 'Single-channel (1 module in multi-slot board)' } else { 'Single module / soldered' }) -Source 'Populated SMBIOS Slot Count' -Method 'Heuristic' -Classification 'estimated' -Confidence 'medium' -Notes 'Exact controller channel interleaving requires IMC register read; inferred from populated DIMM count.'
            eccSupport         = New-MetricEnvelope -Value $(if ($eccPresent) { 'ECC Active' } else { 'Non-ECC' }) -Source 'SMBIOS Type 17 Widths' -Method 'TotalWidth vs DataWidth' -Classification 'reported' -Confidence 'high'
        }
        modules  = @($modulesOut)
        findings = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-RamInspection', 'Resolve-JedecManufacturer', 'Resolve-DdrTypeName')
