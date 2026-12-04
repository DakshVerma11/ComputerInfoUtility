Set-StrictMode -Version Latest

function Get-RecentCriticalEventSnapshot {
    $since = (Get-Date).AddMinutes(-30)
    $whea = 0; $tdr = 0
    try { $whea = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = @(1, 2, 3); StartTime = $since } -ErrorAction SilentlyContinue).Count } catch { }
    try { $tdr = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Display'; Id = 4101; StartTime = $since } -ErrorAction SilentlyContinue).Count } catch { }
    return [PSCustomObject]@{ whea = $whea; tdr = $tdr }
}

function Find-SafeReadBenchmarkFile {
    param([string]$DriveLetter = 'C:')
    $candidates = New-Object System.Collections.ArrayList
    $searchDirs = @(
        "$DriveLetter\Windows\System32",
        "$DriveLetter\Program Files (x86)\Microsoft\Edge\Application",
        "$DriveLetter\Program Files",
        "$DriveLetter\"
    )
    foreach ($dir in $searchDirs) {
        if (-not (Test-Path $dir)) { continue }
        try {
            $files = @(Get-ChildItem -Path $dir -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 32MB -and $_.Length -le 2GB } | Select-Object -First 3)
            if ($files.Count -eq 0 -and $dir -ne "$DriveLetter\Windows\System32") {
                # Search up to depth 2 on data volumes (D:, E:) for non-sensitive media/archive/installer >= 16MB
                $subDirs = @(Get-ChildItem -Path $dir -Directory -ErrorAction SilentlyContinue | Select-Object -First 12)
                foreach ($sd in $subDirs) {
                    $subFiles = @(Get-ChildItem -Path $sd.FullName -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 16MB -and $_.Length -le 2GB } | Select-Object -First 2)
                    foreach ($sf in $subFiles) { [void]$candidates.Add($sf) }
                    if ($candidates.Count -ge 3) { break }
                }
            }
            else {
                foreach ($f in $files) { [void]$candidates.Add($f) }
            }
            if ($candidates.Count -gt 0) { break }
        }
        catch { }
    }
    if ($candidates.Count -eq 0 -and $DriveLetter -eq 'C:') {
        try {
            $edge = Get-ChildItem -Path "$DriveLetter\Program Files (x86)\Microsoft\Edge\Application" -Recurse -File -Filter 'msedge.dll' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($edge) { [void]$candidates.Add($edge) }
        }
        catch { }
    }
    if ($candidates.Count -gt 0) {
        return ($candidates | Sort-Object -Property Length -Descending | Select-Object -First 1).FullName
    }
    return $null
}

function Invoke-CpuStressTest {
    param(
        [int]$DurationSeconds = 45,
        [int]$MaxThreads = 0,
        $MonitorHandle = $null,
        [int]$BaseCpuMhz = 2000
    )
    $startTime = Get-Date
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'CPU Stress Start' -Kind 'start'
    $preEvents = Get-RecentCriticalEventSnapshot

    $abortDel = [Func[bool]]{
        if ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered) { return $true }
        return $false
    }
    $res = [DeviceInspector.NativeBridge]::RunCpuStress($DurationSeconds, $MaxThreads, $abortDel)
    $postEvents = Get-RecentCriticalEventSnapshot
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'CPU Stress End' -Kind 'end'

    $newWhea = [math]::Max(0, $postEvents.whea - $preEvents.whea)
    $samples = @()
    if ($MonitorHandle) {
        $samples = @($MonitorHandle.Shared.Samples.ToArray() | Where-Object { ([datetime]$_.timestamp) -ge $startTime })
    }
    $clocks = @($samples | Where-Object { $null -ne $_.cpuClockMHz } | ForEach-Object { [double]$_.cpuClockMHz })
    $temps = @($samples | Where-Object { $null -ne $_.cpuTempC } | ForEach-Object { [double]$_.cpuTempC })
    $utils = @($samples | Where-Object { $null -ne $_.cpuUtilPct } | ForEach-Object { [double]$_.cpuUtilPct })

    $avgClk = if ($clocks.Count -gt 0) { [math]::Round(($clocks | Measure-Object -Average).Average, 0) } else { $null }
    $maxClk = if ($clocks.Count -gt 0) { [math]::Round(($clocks | Measure-Object -Maximum).Maximum, 0) } else { $null }
    $minClk = if ($clocks.Count -gt 0) { [math]::Round(($clocks | Measure-Object -Minimum).Minimum, 0) } else { $null }
    $throttled = ($null -ne $avgClk -and $BaseCpuMhz -gt 0 -and $avgClk -lt ($BaseCpuMhz * 0.78))

    $status = 'Passed'
    $notes = New-Object System.Collections.ArrayList
    if ($res.Error -or $res.ChecksumErrors -gt 0 -or $newWhea -gt 0) {
        $status = 'Failed'
        if ($res.Error) { [void]$notes.Add("Workload error: $($res.Error)") }
        if ($res.ChecksumErrors -gt 0) { [void]$notes.Add("Arithmetic errors: $($res.ChecksumErrors)") }
        if ($newWhea -gt 0) { [void]$notes.Add("New WHEA hardware error(s) detected during workload: $newWhea") }
    }
    elseif ($res.Cancelled) {
        $thermalHit = ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered)
        $status = if ($thermalHit) { 'Failed' } else { 'Inconclusive' }
        $reason = if ($thermalHit) { $MonitorHandle.Shared.ThermalCutoffReason } else { 'User cancelled' }
        [void]$notes.Add("Aborted: $reason")
    }
    elseif ($throttled) {
        $status = 'Completed with Warnings'
        [void]$notes.Add("Average effective clock (${avgClk} MHz) fell below 78% of base clock (${BaseCpuMhz} MHz), indicating power or thermal throttling.")
    }
    if ($temps.Count -eq 0) {
        if ($status -eq 'Passed') { $status = 'Completed with Warnings' }
        [void]$notes.Add('CPU temperature sensor unavailable (non-Admin or no sensor driver); stability verified via clock speed, utilization, and WHEA logs.')
    }

    return [PSCustomObject]@{
        component         = 'CPU'
        status            = $status
        durationSeconds   = $res.ElapsedSeconds
        threadsUsed       = $res.ThreadsUsed
        totalOperations   = $res.TotalOperations
        opsPerSecond      = $res.OpsPerSecond
        checksumErrors    = $res.ChecksumErrors
        newWheaErrors     = $newWhea
        throttlingSuspect = $throttled
        avgUtilPct        = $(if ($utils.Count -gt 0) { [math]::Round(($utils | Measure-Object -Average).Average, 1) } else { $null })
        peakUtilPct       = $(if ($utils.Count -gt 0) { [math]::Round(($utils | Measure-Object -Maximum).Maximum, 1) } else { $null })
        minClockMHz       = $minClk
        avgClockMHz       = $avgClk
        maxClockMHz       = $maxClk
        minTempC          = $(if ($temps.Count -gt 0) { [math]::Round(($temps | Measure-Object -Minimum).Minimum, 1) } else { $null })
        avgTempC          = $(if ($temps.Count -gt 0) { [math]::Round(($temps | Measure-Object -Average).Average, 1) } else { $null })
        maxTempC          = $(if ($temps.Count -gt 0) { [math]::Round(($temps | Measure-Object -Maximum).Maximum, 1) } else { $null })
        notes             = ($notes.ToArray() -join ' ')
    }
}

function Invoke-RamStressTest {
    param(
        [int]$DurationSeconds = 20,
        [int]$MaxMegabytes = 1024,
        $MonitorHandle = $null
    )
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'RAM Test Start' -Kind 'start'
    $preEvents = Get-RecentCriticalEventSnapshot
    $memBefore = [DeviceInspector.NativeBridge]::GetMemoryStatus()

    $abortDel = [Func[bool]]{
        if ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered) { return $true }
        return $false
    }
    $res = [DeviceInspector.NativeBridge]::RunRamStress($DurationSeconds, $MaxMegabytes, $abortDel)
    $postEvents = Get-RecentCriticalEventSnapshot
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'RAM Test End' -Kind 'end'

    $newWhea = [math]::Max(0, $postEvents.whea - $preEvents.whea)
    $status = 'Passed'
    $notes = 'Allocated free physical RAM without paging and verified 100% of allocated bytes with multi-pattern integrity passes. Note: In-OS test cannot cover OS-locked memory; use Windows Memory Diagnostic (mdsched.exe) for exhaustive boot-time testing.'
    if ($res.Error -or $res.ErrorsDetected -gt 0 -or $newWhea -gt 0) {
        $status = 'Failed'
        $notes = "RAM verification failure! ErrorsDetected=$($res.ErrorsDetected), NewWHEA=$newWhea, Error=$($res.Error)"
    }
    elseif ($res.Cancelled) {
        $thermalHit = ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered)
        $status = if ($thermalHit) { 'Failed' } else { 'Inconclusive' }
        $notes = if ($thermalHit) { "Aborted due to thermal safety cutoff: $($MonitorHandle.Shared.ThermalCutoffReason)" } else { 'Test cancelled before completion.' }
    }

    return [PSCustomObject]@{
        component       = 'RAM'
        status          = $status
        durationSeconds = $res.ElapsedSeconds
        availBeforeMB   = $(if ($memBefore) { [math]::Round($memBefore.AvailPhysBytes / 1MB, 0) } else { $null })
        allocatedMB     = [math]::Round($res.BytesAllocated / 1MB, 0)
        verifiedTotalMB = [math]::Round($res.TotalBytesVerified / 1MB, 0)
        iterations      = $res.Iterations
        errorsDetected  = $res.ErrorsDetected
        newWheaErrors   = $newWhea
        notes           = $notes
    }
}

function Invoke-GpuStressTest {
    param(
        [int]$DurationSeconds = 25,
        $MonitorHandle = $null
    )
    $startTime = Get-Date
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'GPU Stress Start' -Kind 'start'
    $preEvents = Get-RecentCriticalEventSnapshot

    $abortDel = [Func[bool]]{
        if ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered) { return $true }
        return $false
    }
    # -1 automatically selects the non-software DXGI adapter with highest DedicatedVideoMemory (discrete GPU on Optimus/Switchable!)
    $res = [DeviceInspector.NativeBridge]::RunGpuComputeStress($DurationSeconds, -1, $abortDel)
    $postEvents = Get-RecentCriticalEventSnapshot
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'GPU Stress End' -Kind 'end'

    $newTdr = [math]::Max(0, $postEvents.tdr - $preEvents.tdr)
    $newWhea = [math]::Max(0, $postEvents.whea - $preEvents.whea)

    $samples = @()
    if ($MonitorHandle) {
        $samples = @($MonitorHandle.Shared.Samples.ToArray() | Where-Object { ([datetime]$_.timestamp) -ge $startTime })
    }
    $utils = @($samples | Where-Object { $null -ne $_.gpuUtilPct } | ForEach-Object { [double]$_.gpuUtilPct })
    $temps = @($samples | Where-Object { $null -ne $_.gpuTempC } | ForEach-Object { [double]$_.gpuTempC })

    $status = 'Passed'
    $notes = "Executed controlled Direct3D 11 CS_5_0 compute shader workload on '$($res.AdapterName)' safely within WDDM TDR thresholds."
    if ($res.Error -and $res.Error -match 'D3D11CreateDevice') {
        $status = 'Not Supported'
        $notes = "Hardware D3D11 device unavailable: $($res.Error)"
    }
    elseif ($res.Error -or $newTdr -gt 0 -or $newWhea -gt 0 -or ($res.Cancelled -and $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered)) {
        $status = 'Failed'
        $notes = "GPU stress error on '$($res.AdapterName)': Error=$($res.Error), NewTDR4101=$newTdr, NewWHEA=$newWhea"
    }
    elseif ($res.Cancelled) {
        $status = 'Inconclusive'
        $notes = 'Cancelled before completion.'
    }
    elseif ($temps.Count -eq 0) {
        $status = 'Completed with Warnings'
        $notes += ' GPU temperature sensor unavailable (no NVML/LHM sensor access); monitored GPU utilization and WDDM TDR resets.'
    }

    return [PSCustomObject]@{
        component           = 'GPU'
        adapterName         = $res.AdapterName
        status              = $status
        featureLevel        = $res.FeatureLevel
        durationSeconds     = $res.ElapsedSeconds
        dispatches          = $res.Dispatches
        dispatchesPerSecond = $res.DispatchesPerSecond
        avgUtilPct          = $(if ($utils.Count -gt 0) { [math]::Round(($utils | Measure-Object -Average).Average, 1) } else { $null })
        peakUtilPct         = $(if ($utils.Count -gt 0) { [math]::Round(($utils | Measure-Object -Maximum).Maximum, 1) } else { $null })
        minTempC            = $(if ($temps.Count -gt 0) { [math]::Round(($temps | Measure-Object -Minimum).Minimum, 1) } else { $null })
        avgTempC            = $(if ($temps.Count -gt 0) { [math]::Round(($temps | Measure-Object -Average).Average, 1) } else { $null })
        maxTempC            = $(if ($temps.Count -gt 0) { [math]::Round(($temps | Measure-Object -Maximum).Maximum, 1) } else { $null })
        newTdrResets        = $newTdr
        notes               = $notes
    }
}

function Invoke-StorageReadStressTest {
    param(
        [int]$DurationSeconds = 12,
        $StorageInspection = $null,
        $MonitorHandle = $null
    )
    $abortDel = [Func[bool]]{
        if ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered) { return $true }
        return $false
    }

    $resultsList = New-Object System.Collections.ArrayList
    $drives = @(@(if ($StorageInspection -and $StorageInspection.drives) { $StorageInspection.drives }) | Where-Object { $null -ne $_ })

    if ($drives.Count -eq 0) {
        $drives = @([PSCustomObject]@{ driveIndex = 0; model = [PSCustomObject]@{ value = 'Drive 0' }; healthStatus = [PSCustomObject]@{ status = 'normal' }; volumes = @([PSCustomObject]@{ driveLetter = 'C:' }) })
    }

    $perDriveSec = [math]::Max(6, [int][math]::Floor($DurationSeconds / [math]::Max(1, $drives.Count)))
    foreach ($drv in $drives) {
        $dName = $drv.model.value
        if ($drv.healthStatus.status -eq 'error') {
            [void]$resultsList.Add([PSCustomObject]@{
                component = "Storage ($dName)"
                status    = 'Inconclusive'
                notes     = "Skipped drive #$($drv.driveIndex) ($dName) for safety because SMART already reports failing health."
            })
            continue
        }
        $vols = @($drv.volumes)
        $targetFile = $null
        foreach ($v in $vols) {
            if ($v.driveLetter) {
                $targetFile = Find-SafeReadBenchmarkFile -DriveLetter $v.driveLetter
                if ($targetFile) { break }
            }
        }
        if (-not $targetFile) {
            [void]$resultsList.Add([PSCustomObject]@{
                component = "Storage ($dName)"
                status    = 'Inconclusive'
                notes     = "No readable file >=16MB found on mounted volumes of '$dName' for zero-write read benchmark."
            })
            continue
        }

        Add-SensorMarker -MonitorHandle $MonitorHandle -Label "Disk#$($drv.driveIndex) Bench Start" -Kind 'start'
        $seqDur = [math]::Max(3, [int][math]::Floor($perDriveSec / 2))
        $rndDur = [math]::Max(3, $perDriveSec - $seqDur)
        $seq = [DeviceInspector.NativeBridge]::RunZeroWriteReadBenchmark($targetFile, 1048576, $seqDur, $false, $abortDel)
        $rnd = [DeviceInspector.NativeBridge]::RunZeroWriteReadBenchmark($targetFile, 4096, $rndDur, $true, $abortDel)
        Add-SensorMarker -MonitorHandle $MonitorHandle -Label "Disk#$($drv.driveIndex) Bench End" -Kind 'end'

        $redactedTarget = $targetFile
        if ($targetFile -notmatch '^[A-Za-z]:\\Windows\\' -and $targetFile -notmatch '^[A-Za-z]:\\Program Files') {
            $fSizeMB = try { [math]::Round((Get-Item $targetFile -ErrorAction SilentlyContinue).Length / 1MB, 0) } catch { '?' }
            $redactedTarget = "$($targetFile.Substring(0, 3))<unbuffered read target, ${fSizeMB} MB>"
        }

        $status = 'Passed'
        $notes = "Zero-write unbuffered (FILE_FLAG_NO_BUFFERING) physical read test on '$redactedTarget'. Performed 0 bytes of writes."
        if ($seq.Cancelled -or $rnd.Cancelled) {
            $thermalHit = ($null -ne $MonitorHandle -and $MonitorHandle.Shared.ThermalCutoffTriggered)
            $status = if ($thermalHit) { 'Failed' } else { 'Inconclusive' }
            $notes = if ($thermalHit) { "Aborted due to thermal safety cutoff: $($MonitorHandle.Shared.ThermalCutoffReason)" } else { 'Storage benchmark cancelled before completion.' }
        }
        elseif (-not $seq.Completed -or -not $rnd.Completed) {
            $status = 'Completed with Warnings'
            $notes += " SeqErr=$($seq.Error) RndErr=$($rnd.Error)"
        }
        [void]$resultsList.Add([PSCustomObject]@{
            component         = "Storage ($dName)"
            driveIndex        = $drv.driveIndex
            status            = $status
            targetFile        = $redactedTarget
            durationSeconds   = [math]::Round($seq.ElapsedSeconds + $rnd.ElapsedSeconds, 2)
            seqRead1MB_MBps   = $seq.ThroughputMBps
            randomRead4K_MBps = $rnd.ThroughputMBps
            randomRead4K_Iops = $rnd.Iops
            bytesWritten      = 0
            notes             = $notes
        })
    }

    return $resultsList.ToArray()
}

function Invoke-BatteryDrainTest {
    param(
        [int]$DurationSeconds = 60,
        $BatteryInspection = $null,
        $MonitorHandle = $null
    )
    if ($BatteryInspection -and -not $BatteryInspection.present) {
        return [PSCustomObject]@{
            component = 'Battery'
            status    = 'Not Supported'
            notes     = 'No battery present on this system.'
        }
    }

    $bsStart = Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
    $wbStart = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($bsStart -and $bsStart.PowerOnline) {
        return [PSCustomObject]@{
            component   = 'Battery'
            status      = 'Inconclusive'
            acConnected = $true
            notes       = 'Laptop is currently connected to AC power. Unplug the charger and run -StressMode Battery to measure live battery drain rate.'
        }
    }

    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'Battery Drain Start' -Kind 'start'
    $brightness = $null
    try {
        $br = Get-CimInstance -Namespace 'root\WMI' -ClassName WmiMonitorBrightness -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($br) { $brightness = [int]$br.CurrentBrightness }
    }
    catch { }

    $initPct = if ($wbStart) { [int]$wbStart.EstimatedChargeRemaining } else { $null }
    $initMWh = if ($bsStart -and $bsStart.RemainingCapacity -gt 0) { [int]$bsStart.RemainingCapacity } else { $null }
    $initVolt = if ($bsStart -and $bsStart.Voltage -gt 0) { [int]$bsStart.Voltage } else { $null }

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $acPluggedMidTest = $false
    while ($sw.Elapsed.TotalSeconds -lt $DurationSeconds) {
        Start-Sleep -Seconds 2
        $bsNow = Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bsNow -and $bsNow.PowerOnline) { $acPluggedMidTest = $true; break }
    }
    $sw.Stop()
    Add-SensorMarker -MonitorHandle $MonitorHandle -Label 'Battery Drain End' -Kind 'end'

    $bsEnd = Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
    $wbEnd = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1

    $finalPct = if ($wbEnd) { [int]$wbEnd.EstimatedChargeRemaining } else { $null }
    $finalMWh = if ($bsEnd -and $bsEnd.RemainingCapacity -gt 0) { [int]$bsEnd.RemainingCapacity } else { $null }
    $finalVolt = if ($bsEnd -and $bsEnd.Voltage -gt 0) { [int]$bsEnd.Voltage } else { $null }

    $hours = $sw.Elapsed.TotalHours
    $drainPct = if ($null -ne $initPct -and $null -ne $finalPct) { $initPct - $finalPct } else { $null }
    $drainPctPerHr = if ($null -ne $drainPct -and $hours -gt 0) { [math]::Round($drainPct / $hours, 1) } else { $null }
    $mWhDelta = if ($null -ne $initMWh -and $null -ne $finalMWh) { $initMWh - $finalMWh } else { $null }
    $avgWatts = if ($null -ne $mWhDelta -and $hours -gt 0 -and $mWhDelta -gt 0) { [math]::Round(($mWhDelta / 1000.0) / $hours, 2) } else { $null }

    $status = if ($acPluggedMidTest) { 'Inconclusive' } elseif ($null -eq $mWhDelta -or $mWhDelta -le 0) { 'Completed with Warnings' } else { 'Passed' }
    $notes = if ($acPluggedMidTest) { 'AC charger was reconnected during observation.' } else { "Observed over $([math]::Round($sw.Elapsed.TotalSeconds, 0))s unplugged at screen brightness=$brightness%. Short observations reflect current background load rather than full-day runtime." }

    return [PSCustomObject]@{
        component           = 'Battery'
        status              = $status
        durationSeconds     = [math]::Round($sw.Elapsed.TotalSeconds, 1)
        screenBrightnessPct = $brightness
        initialPct          = $initPct
        finalPct            = $finalPct
        drainPct            = $drainPct
        drainPctPerHour     = $drainPctPerHr
        initialMWh          = $initMWh
        finalMWh            = $finalMWh
        avgDischargeWatts   = $avgWatts
        initialVoltageMV    = $initVolt
        finalVoltageMV      = $finalVolt
        notes               = $notes
    }
}

function Invoke-StressSuite {
    param(
        [ValidateSet('None', 'Quick', 'CPU', 'RAM', 'GPU', 'Storage', 'Battery', 'Combined')]
        [string]$Mode = 'None',
        [int]$DurationSeconds = 0,
        $HardwareReport = $null,
        [string]$ToolsDir = ''
    )
    if ($Mode -eq 'None') { return $null }

    $baseMhz = 2000
    if ($HardwareReport -and $HardwareReport.cpu -and $HardwareReport.cpu.summary.baseClockMHz.value) {
        $baseMhz = [int]$HardwareReport.cpu.summary.baseClockMHz.value
    }
    $driveIndices = @(0)
    if ($HardwareReport -and $HardwareReport.storage -and $HardwareReport.storage.drives.Count -gt 0) {
        $driveIndices = @($HardwareReport.storage.drives | ForEach-Object { [int]$_.driveIndex })
    }

    $mon = Start-SensorMonitor -BaseCpuMhz $baseMhz -DriveIndices $driveIndices -ToolsDir $ToolsDir
    Start-Sleep -Seconds 2 # Baseline pre-load readings

    $results = New-Object System.Collections.ArrayList
    try {
        if ($Mode -eq 'Quick') {
            $total = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 180 }
            $cpuDur = [math]::Max(5, [int][math]::Round($total * 0.40))
            $gpuDur = [math]::Max(5, [int][math]::Round($total * 0.30))
            $ramDur = [math]::Max(4, [int][math]::Round($total * 0.15))
            $stoDur = [math]::Max(6, $total - $cpuDur - $gpuDur - $ramDur)

            [void]$results.Add((Invoke-CpuStressTest -DurationSeconds $cpuDur -MonitorHandle $mon -BaseCpuMhz $baseMhz))
            [void]$results.Add((Invoke-RamStressTest -DurationSeconds $ramDur -MaxMegabytes 768 -MonitorHandle $mon))
            [void]$results.Add((Invoke-GpuStressTest -DurationSeconds $gpuDur -MonitorHandle $mon))
            foreach ($sr in @(Invoke-StorageReadStressTest -DurationSeconds $stoDur -StorageInspection $HardwareReport.storage -MonitorHandle $mon)) {
                [void]$results.Add($sr)
            }
            if ($HardwareReport -and $HardwareReport.battery -and $HardwareReport.battery.present -and -not $HardwareReport.battery.summary.acConnected.value) {
                [void]$results.Add((Invoke-BatteryDrainTest -DurationSeconds 15 -BatteryInspection $HardwareReport.battery -MonitorHandle $mon))
            }
        }
        elseif ($Mode -eq 'CPU') {
            $dur = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 180 }
            [void]$results.Add((Invoke-CpuStressTest -DurationSeconds $dur -MonitorHandle $mon -BaseCpuMhz $baseMhz))
        }
        elseif ($Mode -eq 'RAM') {
            $dur = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 120 }
            $mem = [DeviceInspector.NativeBridge]::GetMemoryStatus()
            $maxMb = if ($mem) { [math]::Min(4096, [math]::Max(512, [int](($mem.AvailPhysBytes / 1MB) * 0.6))) } else { 2048 }
            [void]$results.Add((Invoke-RamStressTest -DurationSeconds $dur -MaxMegabytes $maxMb -MonitorHandle $mon))
        }
        elseif ($Mode -eq 'GPU') {
            $dur = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 180 }
            [void]$results.Add((Invoke-GpuStressTest -DurationSeconds $dur -MonitorHandle $mon))
        }
        elseif ($Mode -eq 'Storage') {
            $dur = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 60 }
            foreach ($sr in @(Invoke-StorageReadStressTest -DurationSeconds $dur -StorageInspection $HardwareReport.storage -MonitorHandle $mon)) {
                [void]$results.Add($sr)
            }
        }
        elseif ($Mode -eq 'Battery') {
            $dur = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 180 }
            [void]$results.Add((Invoke-BatteryDrainTest -DurationSeconds $dur -BatteryInspection $HardwareReport.battery -MonitorHandle $mon))
        }
        elseif ($Mode -eq 'Combined') {
            $dur = if ($DurationSeconds -gt 0) { $DurationSeconds } else { 240 }
            Add-SensorMarker -MonitorHandle $mon -Label 'Combined Stability Start' -Kind 'start'
            $preEvents = Get-RecentCriticalEventSnapshot
            $threads = [math]::Max(1, [int][math]::Floor([Environment]::ProcessorCount * 0.75))

            # In-process Runspace shares $mon.Shared for instant thermal cutoff & guaranteed cleanup!
            $cpuRs = [runspacefactory]::CreateRunspace()
            $cpuRs.Open()
            $cpuPs = [powershell]::Create()
            $cpuPs.Runspace = $cpuRs
            $nativePath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Native\NativeBridge.cs'
            [void]$cpuPs.AddScript({
                param($NativeCs, $Sec, $Th, $Shared)
                if (-not ('DeviceInspector.NativeBridge' -as [type]) -and (Test-Path $NativeCs)) {
                    $code = [System.IO.File]::ReadAllText($NativeCs, [System.Text.Encoding]::UTF8)
                    Add-Type -TypeDefinition $code -Language CSharp
                }
                $abort = [Func[bool]]{ return [bool]($Shared.ThermalCutoffTriggered -or $Shared.StopRequested) }
                return [DeviceInspector.NativeBridge]::RunCpuStress($Sec, $Th, $abort)
            })
            [void]$cpuPs.AddArgument($nativePath)
            [void]$cpuPs.AddArgument($dur)
            [void]$cpuPs.AddArgument($threads)
            [void]$cpuPs.AddArgument($mon.Shared)
            $cpuHandle = $cpuPs.BeginInvoke()

            $cpuRes = $null
            $gpuRes = $null
            try {
                $gpuRes = Invoke-GpuStressTest -DurationSeconds $dur -MonitorHandle $mon
                $cpuRes = $cpuPs.EndInvoke($cpuHandle) | Select-Object -First 1
            }
            finally {
                try { $cpuPs.Stop() } catch { }
                try { $cpuPs.Dispose() } catch { }
                try { $cpuRs.Close(); $cpuRs.Dispose() } catch { }
            }
            $postEvents = Get-RecentCriticalEventSnapshot
            Add-SensorMarker -MonitorHandle $mon -Label 'Combined Stability End' -Kind 'end'

            $newWhea = [math]::Max(0, $postEvents.whea - $preEvents.whea)
            $combStatus = 'Passed'
            if ($mon.Shared.ThermalCutoffTriggered -or $newWhea -gt 0 -or ($gpuRes -and $gpuRes.status -eq 'Failed') -or ($cpuRes -and ($cpuRes.Error -or $cpuRes.ChecksumErrors -gt 0))) {
                $combStatus = 'Failed'
            }
            elseif ($gpuRes -and $gpuRes.status -in @('Completed with Warnings', 'Not Supported')) {
                $combStatus = 'Completed with Warnings'
            }

            [void]$results.Add([PSCustomObject]@{
                component       = 'Combined (CPU + GPU)'
                status          = $combStatus
                durationSeconds = $dur
                cpuThreads      = $threads
                cpuOpsPerSec    = $(if ($cpuRes) { $cpuRes.OpsPerSecond } else { $null })
                cpuErrors       = $(if ($cpuRes) { $cpuRes.ChecksumErrors } else { $null })
                gpuAdapter      = $(if ($gpuRes) { $gpuRes.adapterName } else { $null })
                gpuDispatches   = $(if ($gpuRes) { $gpuRes.dispatches } else { $null })
                newWheaErrors   = $newWhea
                notes           = "Simultaneous 75% CPU + D3D11 GPU stability workload with shared thermal cutoff. $(if ($gpuRes) { $gpuRes.notes } else { '' })"
            })
        }
    }
    finally {
        Add-SensorMarker -MonitorHandle $mon -Label 'Cooldown Start' -Kind 'phase'
        Start-Sleep -Seconds 3
        $telemetry = Stop-SensorMonitor -MonitorHandle $mon
    }

    return [PSCustomObject]@{
        mode      = $Mode
        results   = $results.ToArray()
        telemetry = $telemetry
    }
}

Export-ModuleMember -Function @('Invoke-StressSuite', 'Invoke-CpuStressTest', 'Invoke-RamStressTest', 'Invoke-GpuStressTest', 'Invoke-StorageReadStressTest', 'Invoke-BatteryDrainTest')
