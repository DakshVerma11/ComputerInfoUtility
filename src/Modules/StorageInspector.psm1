Set-StrictMode -Version Latest

function Resolve-BusTypeName {
    param($BusTypeVal)
    if ($null -eq $BusTypeVal) { return 'Unknown' }
    if ($BusTypeVal -is [string] -and $BusTypeVal -notmatch '^\d+$') {
        return $BusTypeVal
    }
    $BusTypeCode = [int]$BusTypeVal
    $map = @{
        0 = 'Unknown'; 1 = 'SCSI'; 2 = 'ATAPI'; 3 = 'ATA'; 4 = 'IEEE 1394'; 5 = 'SSA'
        6 = 'Fibre Channel'; 7 = 'USB'; 8 = 'RAID'; 9 = 'iSCSI'; 10 = 'SAS'; 11 = 'SATA'
        12 = 'SD'; 13 = 'MMC'; 14 = 'Virtual'; 15 = 'File Backed Virtual'; 16 = 'Storage Spaces'; 17 = 'NVMe'
    }
    if ($map.ContainsKey($BusTypeCode)) { return $map[$BusTypeCode] }
    return "Bus($BusTypeCode)"
}

function Resolve-MediaTypeName {
    param($Code)
    if ($Code -eq 3 -or $Code -eq 'HDD') { return 'HDD' }
    if ($Code -eq 4 -or $Code -eq 'SSD') { return 'SSD' }
    if ($Code -eq 5 -or $Code -eq 'SCM') { return 'SCM' }
    return 'Unspecified'
}

function Resolve-SmartAttributeName {
    param([int]$Id)
    $map = @{
        0x01 = 'Read Error Rate'
        0x03 = 'Spin-Up Time'
        0x05 = 'Reallocated Sectors / Spare Block'
        0x09 = 'Power-On Hours'
        0x0A = 'Spin Retry Count'
        0x0C = 'Power Cycle Count'
        0xAA = 'Available Reserved Space'
        0xAB = 'Program Fail Count'
        0xAC = 'Erase Fail Count'
        0xAD = 'Wear Leveling Count'
        0xAE = 'Unexpected Power Loss Count'
        0xB7 = 'SATA Downshift Count'
        0xBB = 'Reported Uncorrectable Errors'
        0xBC = 'Command Timeout'
        0xBE = 'Airflow Temperature'
        0xBF = 'G-Sense Shock Error Rate'
        0xC0 = 'Power-Off Retract Count'
        0xC1 = 'Load/Unload Cycle Count'
        0xC2 = 'Device Temperature'
        0xC4 = 'Reallocation Event Count'
        0xC5 = 'Current Pending Sector Count'
        0xC6 = 'Offline Uncorrectable Sector Count'
        0xC7 = 'UltraDMA CRC Error Count'
        0xE7 = 'SSD Life Left'
        0xE8 = 'Available Reserved Space'
        0xE9 = 'Media Wearout Indicator'
        0xF0 = 'Head Flying Hours'
        0xF1 = 'Total Host Writes (Vendor Unit)'
        0xF2 = 'Total Host Reads (Vendor Unit)'
        0xFE = 'Free Fall Protection'
    }
    if ($map.ContainsKey($Id)) { return $map[$Id] }
    return ("Vendor Attribute 0x{0:X2}" -f $Id)
}

function Get-StorageInspection {
    param(
        $MockData = $null
    )

    $findings = New-Object System.Collections.ArrayList
    $isAdmin = Test-IsAdministrator

    if ($null -ne $MockData) {
        $msftDisks = @($MockData.MsftDisks)
        $wmiDisks = @($MockData.WmiDisks)
        $smartByIdx = $MockData.SmartByIndex
        $smartctlByIdx = $MockData.SmartctlByIndex
        $reliabilityByIdx = $MockData.ReliabilityByIndex
        $volumesByDisk = $MockData.VolumesByDisk
    }
    else {
        $msftDisks = @(Get-CimInstance -Namespace 'root\Microsoft\Windows\Storage' -ClassName MSFT_PhysicalDisk -ErrorAction SilentlyContinue)
        $wmiDisks = @(Get-CimInstance -ClassName Win32_DiskDrive -ErrorAction SilentlyContinue)
        $smartByIdx = @{}
        $smartctlByIdx = @{}
        $reliabilityByIdx = @{}
        $volumesByDisk = @{}

        # Map partitions & volumes per DiskNumber
        try {
            $parts = @(Get-Partition -ErrorAction SilentlyContinue)
            foreach ($p in $parts) {
                $dNum = [string]$p.DiskNumber
                if (-not $volumesByDisk.ContainsKey($dNum)) {
                    $volumesByDisk[$dNum] = New-Object System.Collections.ArrayList
                }
                $vol = $null
                try { $vol = $p | Get-Volume -ErrorAction SilentlyContinue | Select-Object -First 1 } catch { }
                if ($vol -and $vol.DriveLetter) {
                    [void]$volumesByDisk[$dNum].Add([PSCustomObject]@{
                        driveLetter = "$($vol.DriveLetter):"
                        label       = $vol.FileSystemLabel
                        fileSystem  = $vol.FileSystem
                        sizeGB      = [math]::Round($vol.Size / 1GB, 2)
                        freeGB      = [math]::Round($vol.SizeRemaining / 1GB, 2)
                    })
                }
            }
        }
        catch { }

        # Optional smartctl.exe detection
        $smartctlPath = $null
        $scCmd = Get-Command smartctl.exe -ErrorAction SilentlyContinue
        if ($scCmd) { $smartctlPath = $scCmd.Source }
        elseif (Test-Path (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'tools\smartctl.exe')) {
            $smartctlPath = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'tools\smartctl.exe'
        }

        foreach ($wd in $wmiDisks) {
            $idx = [int]$wd.Index
            $smartByIdx[$idx] = [DeviceInspector.NativeBridge]::QueryDiskSmartUnprivileged($idx)
            if ($isAdmin) {
                try {
                    $pd = $msftDisks | Where-Object { [string]$_.DeviceId -eq [string]$idx } | Select-Object -First 1
                    if ($pd) {
                        $rel = $pd | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue | Select-Object -First 1
                        if ($rel) { $reliabilityByIdx[$idx] = $rel }
                    }
                }
                catch { }
                if ($smartctlPath) {
                    try {
                        $scJson = (& $smartctlPath -a -j "/dev/pd$idx" 2>$null) -join "`n"
                        if (($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 4 -or $LASTEXITCODE -eq 32) -and $scJson) {
                            $smartctlByIdx[$idx] = $scJson | ConvertFrom-Json
                        }
                    }
                    catch { }
                }
            }
        }
    }

    $drivesOut = New-Object System.Collections.ArrayList
    $pohList = New-Object System.Collections.ArrayList

    foreach ($wd in $wmiDisks) {
        $idx = [int]$wd.Index
        $msft = $msftDisks | Where-Object { [string]$_.DeviceId -eq [string]$idx } | Select-Object -First 1
        $smart = if ($smartByIdx.ContainsKey($idx)) { $smartByIdx[$idx] } else { $null }
        $rel = if ($reliabilityByIdx.ContainsKey($idx)) { $reliabilityByIdx[$idx] } else { $null }
        $sc = if ($smartctlByIdx.ContainsKey($idx)) { $smartctlByIdx[$idx] } else { $null }

        $pnp = [string]$wd.PNPDeviceID
        $model = if ($wd.Model) { $wd.Model.Trim() } elseif ($msft) { $msft.FriendlyName.Trim() } else { "PhysicalDrive$idx" }
        $serial = if ($wd.SerialNumber) { $wd.SerialNumber.Trim() } elseif ($msft -and $msft.SerialNumber) { $msft.SerialNumber.Trim() } else { $null }
        $fw = if ($wd.FirmwareRevision) { $wd.FirmwareRevision.Trim() } elseif ($msft) { $msft.FirmwareVersion } else { $null }
        $sizeGB = [math]::Round(([uint64]$wd.Size) / 1GB, 2)

        $reportedBus = if ($msft) { Resolve-BusTypeName $msft.BusType } else { [string]$wd.InterfaceType }
        $trueInterface = $reportedBus
        if ($pnp -match 'VEN_NVME' -or $model -match '\bNVMe\b') { $trueInterface = 'NVMe' }
        elseif ($pnp -match 'VEN_ATA') { $trueInterface = 'SATA' }
        elseif ($pnp -match 'USBSTOR' -or $reportedBus -eq 'USB') { $trueInterface = 'USB' }
        $interfaceNote = if ($reportedBus -eq 'RAID' -and $trueInterface -ne 'RAID') {
            "OS reports BusType=RAID (Intel RST/VMD controller); true drive bus identified as $trueInterface via PNPDeviceID."
        }
        else { '' }

        $mediaType = if ($msft) { Resolve-MediaTypeName $msft.MediaType } else { 'Unspecified' }
        if ($mediaType -eq 'Unspecified' -and $trueInterface -eq 'NVMe') { $mediaType = 'SSD' }

        $spindleRpm = $null
        if ($msft -and $null -ne $msft.SpindleSpeed -and "$($msft.SpindleSpeed)" -match '^\d+$') {
            $rpmVal = [uint64]$msft.SpindleSpeed
            if ($rpmVal -gt 0 -and $rpmVal -lt 100000) {
                $spindleRpm = [int]$rpmVal
            }
        }

        # Decode SMART attributes from IOCTL / Reliability / smartctl
        $attrs = @(@(if ($smart -and $smart.PSObject.Properties['Attributes'] -and $smart.Attributes) { $smart.Attributes }) | Where-Object { $null -ne $_ })
        $decodedAttrs = New-Object System.Collections.ArrayList
        $tempC = $null; $poh = $null; $powerCycles = $null; $reallocatedRaw = $null; $pendingRaw = $null
        $uncorrRaw = $null; $crcRaw = $null; $shockRaw = $null; $ssdLifePct = $null; $hostWritesRaw = $null; $hostReadsRaw = $null

        foreach ($a in $attrs) {
            $id = [int]$a.Id
            $raw = [int64]$a.RawValue
            $cur = [int]$a.Current
            $attrName = Resolve-SmartAttributeName $id
            $decodedVal = $raw

            if ($id -eq 0xC2 -or $id -eq 0xBE) {
                $lowByte = [int]($raw -band 0xFF)
                if ($lowByte -ge -10 -and $lowByte -le 105 -and $lowByte -ne 0) {
                    $decodedVal = $lowByte
                    if ($null -eq $tempC -or $id -eq 0xC2) { $tempC = $lowByte }
                }
            }
            elseif ($id -eq 0x09) {
                $hrs = [int64]($raw -band 0xFFFFFFFF)
                $decodedVal = $hrs
                $poh = $hrs
            }
            elseif ($id -eq 0x0C) {
                $cyc = [int64]($raw -band 0xFFFFFFFF)
                $decodedVal = $cyc
                $powerCycles = $cyc
            }
            elseif ($id -eq 0x05) {
                $reallocatedRaw = $raw
                if ($trueInterface -eq 'NVMe' -and $null -eq $ssdLifePct -and $cur -gt 0 -and $cur -le 100 -and $raw -eq 0) {
                    $ssdLifePct = $cur
                }
            }
            elseif ($id -eq 0xC5) { $pendingRaw = $raw }
            elseif ($id -eq 0xC6 -or $id -eq 0xBB) { $uncorrRaw = if ($null -eq $uncorrRaw) { $raw } else { $uncorrRaw + $raw } }
            elseif ($id -eq 0xC7) { $crcRaw = $raw }
            elseif ($id -eq 0xBF) { $shockRaw = $raw }
            elseif ($id -in @(0xE7, 0xE9, 0xAD)) { if ($cur -gt 0 -and $cur -le 100) { $ssdLifePct = $cur } }
            elseif ($id -eq 0xF1) { $hostWritesRaw = $raw }
            elseif ($id -eq 0xF2) { $hostReadsRaw = $raw }

            [void]$decodedAttrs.Add([PSCustomObject]@{
                idHex        = $a.IdHex
                name         = $attrName
                current      = $cur
                worst        = [int]$a.Worst
                rawValue     = $raw
                decodedValue = $decodedVal
            })
        }

        if ($smart -and $smart.PSObject.Properties['NvmeHealthSupported'] -and $smart.NvmeHealthSupported) {
            if ($null -eq $tempC -and $smart.TemperatureSupported) { $tempC = [int]$smart.TemperatureCelsius }
            if ($null -eq $poh -and $smart.NvmePowerOnHours -gt 0) { $poh = [int64]$smart.NvmePowerOnHours }
            if ($null -eq $powerCycles -and $smart.NvmePowerCycles -gt 0) { $powerCycles = [int64]$smart.NvmePowerCycles }
            if ($null -eq $ssdLifePct) { $ssdLifePct = [math]::Max(0, 100 - [int]$smart.NvmePercentageUsed) }
            if ($null -eq $uncorrRaw -and $smart.NvmeMediaErrors -gt 0) { $uncorrRaw = [int64]$smart.NvmeMediaErrors }
        }
        if ($null -eq $tempC -and $smart -and $smart.TemperatureSupported) {
            $tempC = [int]$smart.TemperatureCelsius
        }
        if ($null -eq $tempC -and $rel -and $rel.Temperature -gt 0 -and $rel.Temperature -lt 110) {
            $tempC = [int]$rel.Temperature
        }
        if ($null -eq $poh -and $rel -and $null -ne $rel.PowerOnHours) {
            $poh = [int64]$rel.PowerOnHours
        }
        if ($null -eq $ssdLifePct -and $rel -and $null -ne $rel.Wear -and $mediaType -eq 'SSD') {
            $ssdLifePct = [math]::Max(0, 100 - [int]$rel.Wear)
        }
        if ($sc) {
            if ($sc.PSObject.Properties['temperature'] -and $null -ne $sc.temperature -and $sc.temperature.PSObject.Properties['current'] -and $null -ne $sc.temperature.current) { $tempC = [int]$sc.temperature.current }
            if ($sc.PSObject.Properties['power_on_time'] -and $null -ne $sc.power_on_time -and $sc.power_on_time.PSObject.Properties['hours'] -and $null -ne $sc.power_on_time.hours) { $poh = [int64]$sc.power_on_time.hours }
            if ($sc.PSObject.Properties['power_cycle_count'] -and $null -ne $sc.power_cycle_count) { $powerCycles = [int64]$sc.power_cycle_count }
            if ($sc.PSObject.Properties['nvme_smart_health_information_log'] -and $null -ne $sc.nvme_smart_health_information_log -and $sc.nvme_smart_health_information_log.PSObject.Properties['percentage_used'] -and $null -ne $sc.nvme_smart_health_information_log.percentage_used) {
                $ssdLifePct = [math]::Max(0, 100 - [int]$sc.nvme_smart_health_information_log.percentage_used)
            }
        }

        if ($null -ne $poh) {
            [void]$pohList.Add([PSCustomObject]@{ drive = $model; poh = $poh })
        }

        # Health & Forensics Checks
        $healthStatus = if ($msft) { [string]$msft.HealthStatus } else { [string]$wd.Status }
        $smartVerdict = 'normal'
        $predictFail = ($smart -and $smart.PredictFailure)
        if ($predictFail -or ($healthStatus -and $healthStatus -notin @('Healthy', 'OK', '0'))) {
            $smartVerdict = 'error'
            [void]$findings.Add((New-Finding -Id "DISK-FAIL-$idx" -Severity 'critical' -Category 'Storage' `
                -Title "Drive #$idx ($model) Reports Failing SMART / Health Status" `
                -Summary "PredictFailure=$predictFail, OS HealthStatus='$healthStatus'." `
                -Evidence @("Model: $model", "Serial: $serial", "PredictFailure: $predictFail", "HealthStatus: $healthStatus") `
                -BuyerGuidance 'Do NOT ignore failing drive health. Factor immediate SSD/HDD replacement into price and avoid stress-writing to this drive.'))
        }
        if ($null -ne $reallocatedRaw -and $reallocatedRaw -gt 0) {
            $smartVerdict = 'warning'
            [void]$findings.Add((New-Finding -Id "DISK-REALLOC-$idx" -Severity 'warning' -Category 'Storage' `
                -Title "Drive #$idx ($model) Has $reallocatedRaw Reallocated Sector(s)" `
                -Summary "Attribute 0x05 raw value is $reallocatedRaw, indicating bad blocks have been remapped." `
                -Evidence @("Drive #$idx ($model)", "Reallocated Raw: $reallocatedRaw") `
                -BuyerGuidance 'Monitor closely; rising reallocated sectors indicate surface/NAND wear.'))
        }
        if ($null -ne $pendingRaw -and $pendingRaw -gt 0) {
            $smartVerdict = 'error'
            [void]$findings.Add((New-Finding -Id "DISK-PENDING-$idx" -Severity 'critical' -Category 'Storage' `
                -Title "Drive #$idx ($model) Has $pendingRaw Pending Sector(s)" `
                -Summary "Attribute 0xC5 reports $pendingRaw unstable sectors waiting to be remapped." `
                -Evidence @("Drive #$idx ($model)", "Pending Raw: $pendingRaw") `
                -BuyerGuidance 'Pending sectors often cause hangs, freezes, and data corruption.'))
        }
        if ($null -ne $uncorrRaw -and $uncorrRaw -gt 0) {
            $smartVerdict = 'error'
            [void]$findings.Add((New-Finding -Id "DISK-UNCORR-$idx" -Severity 'critical' -Category 'Storage' `
                -Title "Drive #$idx ($model) Has $uncorrRaw Uncorrectable Sector Error(s)" `
                -Summary "Uncorrectable media error count is $uncorrRaw." `
                -Evidence @("Drive #$idx ($model)", "Uncorrectable Raw: $uncorrRaw") `
                -BuyerGuidance 'Strong warning of media degradation.'))
        }
        if ($null -ne $shockRaw -and $shockRaw -gt 100 -and $mediaType -eq 'HDD') {
            $pendDisp = if ($null -ne $pendingRaw) { $pendingRaw } else { 'N/A' }
            $realDisp = if ($null -ne $reallocatedRaw) { $reallocatedRaw } else { 'N/A' }
            [void]$findings.Add((New-Finding -Id "DISK-SHOCK-$idx" -Severity 'info' -Category 'Storage' `
                -Title "HDD #$idx ($model) Recorded $shockRaw G-Sense Shock Events" `
                -Summary "Laptop HDD has recorded $shockRaw mechanical shock/bump events (Attribute 0xBF)." `
                -Evidence @("G-Sense Shock Raw: $shockRaw") `
                -BuyerGuidance "Indicates the laptop experienced physical knocks while the HDD was spinning; check pending/reallocated sectors (currently Pending=$pendDisp, Reallocated=$realDisp)."))
        }
        if ($attrs.Count -gt 0 -and $poh -eq 0 -and $powerCycles -eq 0) {
            [void]$findings.Add((New-Finding -Id "DISK-FROZEN-SMART-$idx" -Severity 'warning' -Category 'Storage' `
                -Title "Drive #$idx ($model) Reports 0 Power-On Hours and 0 Power Cycles" `
                -Summary 'SMART table reports zero usage hours and zero power cycles.' `
                -Evidence @("POH: $poh", "PowerCycles: $powerCycles") `
                -BuyerGuidance 'Either the drive is brand new, or a low-grade/counterfeit controller has frozen SMART counters.'))
        }

        $vols = @(@(if ($volumesByDisk.ContainsKey([string]$idx)) { $volumesByDisk[[string]$idx] }) | Where-Object { $null -ne $_ })
        $smartMethod = if ($sc) { 'smartctl -a -j' } elseif ($smart -and $smart.PSObject.Properties['NvmeHealthSupported'] -and $smart.NvmeHealthSupported) { 'Win32 NVMe Health Log IOCTL (Unprivileged)' } elseif ($attrs.Count -gt 0) { 'Win32 IOCTL_STORAGE_PREDICT_FAILURE (Unprivileged)' } elseif ($rel) { 'Get-StorageReliabilityCounter' } else { 'OS Health Only' }

        [void]$drivesOut.Add([PSCustomObject]@{
            driveIndex        = $idx
            model             = New-MetricEnvelope -Value $model -Source 'Win32_DiskDrive + MSFT_PhysicalDisk' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            serialNumber      = New-MetricEnvelope -Value $serial -Source 'Win32_DiskDrive' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            firmwareVersion   = New-MetricEnvelope -Value $fw -Source 'Win32_DiskDrive' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            capacityGB        = New-MetricEnvelope -Value $sizeGB -Unit 'GB' -Source 'Win32_DiskDrive.Size' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            mediaType         = New-MetricEnvelope -Value $mediaType -Source 'MSFT_PhysicalDisk + Model/PNP' -Method 'Storage WMI' -Classification 'reported' -Confidence 'high'
            interface         = New-MetricEnvelope -Value $trueInterface -Source 'PNPDeviceID + MSFT_PhysicalDisk' -Method 'Cross-Checked' -Classification 'verified' -Confidence 'high' -Notes $interfaceNote
            spindleRpm        = $spindleRpm
            healthStatus      = New-MetricEnvelope -Value $(if ($predictFail) { 'PredictFailure=True' } else { $healthStatus }) -Source $smartMethod -Method 'IOCTL / Storage WMI' -Classification 'measured' -Confidence $(if ($attrs.Count -gt 0 -or $sc) { 'high' } else { 'medium' }) -Status $smartVerdict
            temperatureC      = New-MetricEnvelope -Value $tempC -Unit 'C' -Source $smartMethod -Method 'SMART 0xC2/0xBE Low-Byte / IOCTL' -Classification $(if ($null -ne $tempC) { 'measured' } else { 'unavailable' }) -Confidence $(if ($null -ne $tempC) { 'high' } else { 'none' })
            powerOnHours      = New-MetricEnvelope -Value $poh -Unit 'hrs' -Source $smartMethod -Method 'SMART 0x09' -Classification $(if ($null -ne $poh) { 'reported' } else { 'unavailable' }) -Confidence $(if ($null -ne $poh) { 'high' } else { 'none' })
            powerCycleCount   = New-MetricEnvelope -Value $powerCycles -Unit 'cycles' -Source $smartMethod -Method 'SMART 0x0C' -Classification $(if ($null -ne $powerCycles) { 'reported' } else { 'unavailable' }) -Confidence $(if ($null -ne $powerCycles) { 'high' } else { 'none' })
            ssdRemainingLifePct = New-MetricEnvelope -Value $ssdLifePct -Unit '%' -Source $smartMethod -Method 'SMART 0xE7/0x05 / NVMe Log' -Classification $(if ($null -ne $ssdLifePct) { 'reported' } else { 'unavailable' }) -Confidence $(if ($null -ne $ssdLifePct) { 'medium' } else { 'none' }) -Notes $(if ($trueInterface -eq 'NVMe' -and $null -ne $ssdLifePct) { 'Derived from vendor SMART wear/spare indicator.' } else { '' })
            reallocatedSectors = $reallocatedRaw
            pendingSectors    = $pendingRaw
            uncorrectableErrors = $uncorrRaw
            crcErrors         = $crcRaw
            hostWritesRaw     = $hostWritesRaw
            hostReadsRaw      = $hostReadsRaw
            volumes           = @($vols)
            smartAttributes   = $decodedAttrs.ToArray()
        })
    }

    # Multi-drive Power-On Hours divergence check
    if ($pohList.Count -ge 2) {
        $sortedPoh = $pohList.ToArray() | Sort-Object -Property poh
        $minPoh = $sortedPoh[0].poh
        $maxPoh = $sortedPoh[$sortedPoh.Count - 1].poh
        if ($maxPoh - $minPoh -gt 2000 -and ($minPoh -eq 0 -or ($maxPoh / [math]::Max(1, $minPoh)) -ge 2.0)) {
            [void]$findings.Add((New-Finding -Id 'DISK-POH-DIVERGENCE' -Severity 'info' -Category 'Storage' `
                -Title "Large Power-On Hours Difference Across Installed Drives (${minPoh}h vs ${maxPoh}h)" `
                -Summary "One drive has ${minPoh} power-on hours while another has ${maxPoh} hours." `
                -Evidence @($pohList | ForEach-Object { "$($_.drive): $($_.poh) hours" }) `
                -BuyerGuidance 'Suggests one storage drive was replaced or added at a different time than the original factory drive.'))
        }
    }

    return [PSCustomObject]@{
        drives   = $drivesOut.ToArray()
        findings = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-StorageInspection', 'Resolve-SmartAttributeName')
