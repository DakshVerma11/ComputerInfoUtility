Set-StrictMode -Version Latest

function Get-BatteryInspection {
    param(
        $MockData = $null
    )

    $findings = New-Object System.Collections.ArrayList

    if ($null -ne $MockData) {
        $wmiBattery = @($MockData.Win32Battery)
        $batStatic = @($MockData.BatteryStaticData)
        $batFull = @($MockData.BatteryFullChargedCapacity)
        $batCycles = @($MockData.BatteryCycleCount)
        $batStatus = @($MockData.BatteryStatus)
        $xmlContent = $MockData.PowerCfgXml
    }
    else {
        $wmiBattery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
        $batStatic = @(Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryStaticData -ErrorAction SilentlyContinue)
        $batFull = @(Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue)
        $batCycles = @(Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryCycleCount -ErrorAction SilentlyContinue)
        $batStatus = @(Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryStatus -ErrorAction SilentlyContinue)

        $xmlContent = $null
        if ($wmiBattery.Count -gt 0 -or $batFull.Count -gt 0) {
            $tmpXml = Join-Path $env:TEMP ("devinsp_bat_" + [guid]::NewGuid().ToString('N') + '.xml')
            try {
                & powercfg.exe /batteryreport /output $tmpXml /xml 2>$null | Out-Null
                if (Test-Path $tmpXml) {
                    $xmlContent = Read-Utf8Text -Path $tmpXml
                }
            }
            catch { }
            finally {
                if (Test-Path $tmpXml) { Remove-Item -Path $tmpXml -Force -ErrorAction SilentlyContinue }
            }
        }
    }

    if ($wmiBattery.Count -eq 0 -and $batFull.Count -eq 0 -and [string]::IsNullOrWhiteSpace($xmlContent)) {
        return [PSCustomObject]@{
            present         = $false
            summary         = [PSCustomObject]@{
                status = New-MetricEnvelope -Value 'No battery detected (Desktop or battery removed/disconnected)' -Source 'Win32_Battery + root\WMI' -Method 'CIM' -Classification 'unavailable' -Confidence 'high' -Status 'unavailable'
            }
            capacityHistory = @()
            findings        = @()
        }
    }

    function Get-XmlField { param($Node, [string]$Tag)
        if ($null -eq $Node) { return $null }
        if ($Node.HasAttribute -and $Node.HasAttribute($Tag)) { return $Node.GetAttribute($Tag) }
        $n = $Node.SelectSingleNode("*[local-name()='$Tag']")
        if ($n) { return $n.InnerText }
        return $null
    }

    # Parse powercfg XML safely (supports both attributes used by real Windows powercfg & child-element mocks)
    $xmlBatteries = @()
    $capHistory = New-Object System.Collections.ArrayList
    if (-not [string]::IsNullOrWhiteSpace($xmlContent)) {
        try {
            [xml]$doc = $xmlContent
            $batNodes = $doc.SelectNodes('//*[local-name()="Batteries"]/*[local-name()="Battery"]')
            if ($batNodes) { $xmlBatteries = @($batNodes) }
            $histNodes = $doc.SelectNodes('//*[local-name()="History"]/*[local-name()="HistoryEntry"]')
            if ($histNodes) {
                foreach ($h in $histNodes) {
                    $desStr = Get-XmlField $h 'DesignCapacity'
                    $fulStr = Get-XmlField $h 'FullChargeCapacity'
                    $sdStr = Get-XmlField $h 'StartDate'
                    $edStr = Get-XmlField $h 'EndDate'
                    $des = if ($desStr -match '^\d+$') { [int]$desStr } else { 0 }
                    $ful = if ($fulStr -match '^\d+$') { [int]$fulStr } else { 0 }
                    if ($des -gt 0 -and $ful -gt 0) {
                        [void]$capHistory.Add([PSCustomObject]@{
                            startDate         = $(if ($sdStr) { $sdStr } else { '' })
                            endDate           = $(if ($edStr) { $edStr } else { '' })
                            designCapacityMWh = $des
                            fullChargeMWh     = $ful
                            healthPct         = [math]::Round(($ful / $des) * 100.0, 1)
                        })
                    }
                }
            }
        }
        catch { }
    }

    $xb = if ($xmlBatteries.Count -gt 0) { $xmlBatteries[0] } else { $null }
    $wb = if ($wmiBattery.Count -gt 0) { $wmiBattery[0] } else { $null }
    $bs = if ($batStatic.Count -gt 0) { $batStatic[0] } else { $null }
    $bf = if ($batFull.Count -gt 0) { $batFull[0] } else { $null }
    $bc = if ($batCycles.Count -gt 0) { $batCycles[0] } else { $null }
    $st = if ($batStatus.Count -gt 0) { $batStatus[0] } else { $null }

    # Aggregate multi-battery totals when dual batteries exist (e.g. ThinkPad PowerBridge)
    $batCount = [math]::Max($xmlBatteries.Count, [math]::Max($wmiBattery.Count, $batFull.Count))
    $batteriesList = New-Object System.Collections.ArrayList
    for ($bi = 0; $bi -lt $batCount; $bi++) {
        $xbi = if ($bi -lt $xmlBatteries.Count) { $xmlBatteries[$bi] } else { $null }
        $bfi = if ($bi -lt $batFull.Count) { $batFull[$bi] } else { $null }
        $bsi = if ($bi -lt $batStatic.Count) { $batStatic[$bi] } else { $null }
        $bci = if ($bi -lt $batCycles.Count) { $batCycles[$bi] } else { $null }
        $dVal = Get-XmlField $xbi 'DesignCapacity'
        $fVal = Get-XmlField $xbi 'FullChargeCapacity'
        $desM = if ($dVal -match '^\d+$') { [int]$dVal } elseif ($bsi -and $bsi.DesignedCapacity -gt 0) { [int]$bsi.DesignedCapacity } else { $null }
        $fulM = if ($bfi -and $bfi.FullChargedCapacity -gt 0) { [int]$bfi.FullChargedCapacity } elseif ($fVal -match '^\d+$') { [int]$fVal } else { $null }
        $cVal = Get-XmlField $xbi 'CycleCount'
        $cycM = if ($bci -and $null -ne $bci.CycleCount) { [int]$bci.CycleCount } elseif ($cVal -match '^\d+$') { [int]$cVal } else { $null }
        [void]$batteriesList.Add([PSCustomObject]@{
            index             = $bi
            id                = $(if ($xbi) { Get-XmlField $xbi 'Id' } elseif ($bsi) { $bsi.DeviceName } else { "Battery $bi" })
            manufacturer      = $(if ($xbi) { Get-XmlField $xbi 'Manufacturer' } elseif ($bsi) { $bsi.ManufactureName } else { $null })
            designCapacityMWh = $desM
            fullChargeMWh     = $fulM
            healthPct         = $(if ($desM -gt 0 -and $fulM -gt 0) { [math]::Round(($fulM / [double]$desM) * 100.0, 1) } else { $null })
            cycleCount        = $cycM
        })
    }

    $batName = if ($xb) { Get-XmlField $xb 'Id' } elseif ($wb) { [string]$wb.Name } elseif ($bs) { [string]$bs.DeviceName } else { $null }
    $mfg = if ($xb) { Get-XmlField $xb 'Manufacturer' } elseif ($bs) { [string]$bs.ManufactureName } else { $null }
    $serial = if ($xb) { Get-XmlField $xb 'SerialNumber' } elseif ($bs) { [string]$bs.SerialNumber } else { $null }
    $chem = if ($xb) { Get-XmlField $xb 'Chemistry' } else { $null }

    $designMWh = $null
    $sumDesign = ($batteriesList | Where-Object { $null -ne $_.designCapacityMWh } | Measure-Object -Property designCapacityMWh -Sum).Sum
    if ($sumDesign -gt 0) { $designMWh = [int]$sumDesign }
    elseif ($wb -and $wb.PSObject.Properties['DesignCapacity'] -and $wb.DesignCapacity -and [int]$wb.DesignCapacity -gt 0) { $designMWh = [int]$wb.DesignCapacity }

    $fullMWh = $null
    $sumFull = ($batteriesList | Where-Object { $null -ne $_.fullChargeMWh } | Measure-Object -Property fullChargeMWh -Sum).Sum
    if ($sumFull -gt 0) { $fullMWh = [int]$sumFull }
    elseif ($wb -and $wb.PSObject.Properties['FullChargeCapacity'] -and $wb.FullChargeCapacity -and [int]$wb.FullChargeCapacity -gt 0) { $fullMWh = [int]$wb.FullChargeCapacity }

    $healthPct = $null; $wearPct = $null; $healthStatus = 'normal'
    if ($null -ne $designMWh -and $designMWh -gt 0 -and $null -ne $fullMWh -and $fullMWh -gt 0) {
        $healthPct = [math]::Round(($fullMWh / [double]$designMWh) * 100.0, 1)
        $wearPct = [math]::Round(100.0 - $healthPct, 1)
        if ($healthPct -lt 55) {
            $healthStatus = 'error'
            [void]$findings.Add((New-Finding -Id 'BAT-SEVERE-WEAR' -Severity 'critical' -Category 'Battery' `
                -Title "Severe Battery Degradation ($healthPct% Health / $wearPct% Wear)" `
                -Summary "Full charge capacity ($fullMWh mWh) is below 55% of original design capacity ($designMWh mWh)." `
                -Evidence @("Design: $designMWh mWh", "Full Charge: $fullMWh mWh", "Health: $healthPct%") `
                -BuyerGuidance 'Expect short unplugged runtime and potential sudden shutdowns under load; factor battery replacement into price.'))
        }
        elseif ($healthPct -lt 80) {
            $healthStatus = 'warning'
            [void]$findings.Add((New-Finding -Id 'BAT-MODERATE-WEAR' -Severity 'warning' -Category 'Battery' `
                -Title "Moderate Battery Wear ($healthPct% Health / $wearPct% Wear)" `
                -Summary "Full charge capacity ($fullMWh mWh) is $healthPct% of original design capacity ($designMWh mWh)." `
                -Evidence @("Design: $designMWh mWh", "Full Charge: $fullMWh mWh") `
                -BuyerGuidance 'Typical for a used laptop, though runtime is reduced accordingly.'))
        }
        elseif ($healthPct -gt 105) {
            $healthStatus = 'warning'
            [void]$findings.Add((New-Finding -Id 'BAT-OVER-100' -Severity 'warning' -Category 'Battery' `
                -Title "Reported Full Charge Capacity Exceeds Design Capacity ($healthPct%)" `
                -Summary "Full charge ($fullMWh mWh) > Design ($designMWh mWh)." `
                -Evidence @("Design: $designMWh mWh", "Full Charge: $fullMWh mWh") `
                -BuyerGuidance 'Can occur slightly on fresh cells or indicate uncalibrated/aftermarket battery BMS firmware.'))
        }
    }

    # Cycle Count with 0-sentinel handling when wear exists
    $rawCycles = $null
    $xbCycles = Get-XmlField $xb 'CycleCount'
    if ($bc -and $null -ne $bc.CycleCount) { $rawCycles = [int]$bc.CycleCount }
    elseif ($xbCycles -match '^\d+$') { $rawCycles = [int]$xbCycles }

    $cyclesOut = $rawCycles
    $cyclesNotes = ''
    $cyclesClass = 'reported'
    if ($null -eq $rawCycles -or ($rawCycles -eq 0 -and $null -ne $wearPct -and $wearPct -gt 3.0)) {
        $cyclesOut = $null
        $cyclesClass = 'unavailable'
        $cyclesNotes = "Firmware reported CycleCount=$rawCycles alongside $wearPct% wear; OEM ACPI firmware does not expose real cycle count."
    }

    # Filter DischargeRate sentinel (-2147483648 = 0x80000000) & Voltage sentinels
    $acOnline = if ($st) { [bool]$st.PowerOnline } elseif ($wb) { ($wb.BatteryStatus -eq 2) } else { $null }
    $chargePct = if ($wb) { [int]$wb.EstimatedChargeRemaining } else { $null }
    $voltageMv = if ($st -and $st.Voltage -gt 0 -and $st.Voltage -lt 100000) { [int]$st.Voltage } else { $null }
    $dischargeMw = if ($st -and $st.DischargeRate -gt 0 -and $st.DischargeRate -lt 500000) { [int]$st.DischargeRate } else { $null }
    $chargeMw = if ($st -and $st.ChargeRate -gt 0 -and $st.ChargeRate -lt 500000) { [int]$st.ChargeRate } else { $null }

    # Capacity history cliff / replacement detection
    $histArr = $capHistory.ToArray()
    if ($histArr.Count -ge 2) {
        for ($i = 1; $i -lt $histArr.Count; $i++) {
            $prevH = $histArr[$i - 1].healthPct
            $curH = $histArr[$i].healthPct
            if (($prevH - $curH) -ge 15.0) {
                [void]$findings.Add((New-Finding -Id 'BAT-CAPACITY-CLIFF' -Severity 'warning' -Category 'Battery' `
                    -Title "Sudden Battery Capacity Drop Detected ($prevH% -> $curH%)" `
                    -Summary "Windows battery history shows a sharp drop from $prevH% to $curH% between $($histArr[$i-1].startDate) and $($histArr[$i].startDate)." `
                    -Evidence @("$($histArr[$i-1].startDate): $prevH%", "$($histArr[$i].startDate): $curH%") `
                    -BuyerGuidance 'Sudden drops often signal failing battery cells or BMS recalibration issues. Run a short battery drain test.'))
                break
            }
            elseif (($curH - $prevH) -ge 15.0) {
                [void]$findings.Add((New-Finding -Id 'BAT-REPLACED-HISTORY' -Severity 'info' -Category 'Battery' `
                    -Title "Battery Capacity Jumped ($prevH% -> $curH%) in History" `
                    -Summary "Historical battery capacity increased sharply around $($histArr[$i].startDate), suggesting the battery was replaced." `
                    -Evidence @("$($histArr[$i-1].startDate): $prevH%", "$($histArr[$i].startDate): $curH%") `
                    -BuyerGuidance 'Confirm if seller replaced the battery with a genuine OEM or aftermarket pack.'))
                break
            }
        }
    }

    return [PSCustomObject]@{
        present         = $true
        batteries       = $batteriesList.ToArray()
        summary         = [PSCustomObject]@{
            model              = New-MetricEnvelope -Value $batName -Source 'powercfg XML + Win32_Battery' -Method 'Windows Battery Interface' -Classification 'reported' -Confidence 'high'
            manufacturer       = New-MetricEnvelope -Value $mfg -Source 'powercfg XML / BatteryStaticData' -Method 'Windows Battery Interface' -Classification 'reported' -Confidence 'medium'
            serialNumber       = New-MetricEnvelope -Value $serial -Source 'powercfg XML / BatteryStaticData' -Method 'Windows Battery Interface' -Classification 'reported' -Confidence 'medium'
            chemistry          = New-MetricEnvelope -Value $chem -Source 'powercfg XML' -Method 'Windows Battery Interface' -Classification 'reported' -Confidence 'high'
            designCapacityMWh  = New-MetricEnvelope -Value $designMWh -Unit 'mWh' -Source 'powercfg XML + BatteryStaticData' -Method 'ACPI Battery' -Classification 'reported' -Confidence 'high'
            fullChargeMWh      = New-MetricEnvelope -Value $fullMWh -Unit 'mWh' -Source 'BatteryFullChargedCapacity + powercfg XML' -Method 'ACPI Battery' -Classification 'reported' -Confidence 'high'
            batteryHealthPct   = New-MetricEnvelope -Value $healthPct -Unit '%' -Source 'Calculated (FullCharge / Design) * 100' -Method 'Derived' -Classification $(if ($null -ne $healthPct) { 'estimated' } else { 'unavailable' }) -Confidence 'high' -Status $healthStatus -Notes 'Accuracy depends on battery BMS calibration; full charge/discharge cycle updates FullChargeCapacity.'
            wearPct            = New-MetricEnvelope -Value $wearPct -Unit '%' -Source '100 - BatteryHealthPct' -Method 'Derived' -Classification $(if ($null -ne $wearPct) { 'estimated' } else { 'unavailable' }) -Confidence 'high' -Status $healthStatus
            cycleCount         = New-MetricEnvelope -Value $cyclesOut -Unit 'cycles' -Source 'BatteryCycleCount + powercfg XML' -Method 'ACPI Battery' -Classification $cyclesClass -Confidence $(if ($null -ne $cyclesOut) { 'high' } else { 'none' }) -Notes $cyclesNotes
            currentChargePct   = New-MetricEnvelope -Value $chargePct -Unit '%' -Source 'Win32_Battery' -Method 'CIM' -Classification 'measured' -Confidence 'high'
            acConnected        = New-MetricEnvelope -Value $acOnline -Source 'root\WMI:BatteryStatus.PowerOnline' -Method 'CIM' -Classification 'measured' -Confidence 'high'
            voltageMV          = New-MetricEnvelope -Value $voltageMv -Unit 'mV' -Source 'root\WMI:BatteryStatus.Voltage' -Method 'CIM' -Classification $(if ($null -ne $voltageMv) { 'measured' } else { 'unavailable' }) -Confidence 'high'
            dischargeRateMW    = New-MetricEnvelope -Value $dischargeMw -Unit 'mW' -Source 'root\WMI:BatteryStatus.DischargeRate' -Method 'CIM' -Classification $(if ($null -ne $dischargeMw) { 'measured' } else { 'unavailable' }) -Confidence $(if ($null -ne $dischargeMw) { 'high' } else { 'none' }) -Notes $(if ($acOnline -and $null -eq $dischargeMw) { 'On AC power (firmware returns unknown sentinel 0x80000000).' } else { '' })
            chargeRateMW       = New-MetricEnvelope -Value $chargeMw -Unit 'mW' -Source 'root\WMI:BatteryStatus.ChargeRate' -Method 'CIM' -Classification $(if ($null -ne $chargeMw) { 'measured' } else { 'unavailable' }) -Confidence $(if ($null -ne $chargeMw) { 'high' } else { 'none' })
            batteryTempC       = New-MetricEnvelope -Value $null -Unit 'C' -Source 'root\WMI:BatteryTemperature' -Method 'ACPI Thermal' -Classification 'unavailable' -Confidence 'none' -Notes 'Battery temperature is rarely exposed by consumer laptop ACPI firmware.'
        }
        capacityHistory = $histArr
        findings        = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-BatteryInspection')
