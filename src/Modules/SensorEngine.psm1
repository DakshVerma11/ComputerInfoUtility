Set-StrictMode -Version Latest

function Start-SensorMonitor {
    param(
        [int]$BaseCpuMhz = 2000,
        [int[]]$DriveIndices = @(0),
        [string]$ToolsDir = '',
        [double]$MaxCpuTempC = 95.0,
        [double]$MaxGpuTempC = 90.0,
        [double]$MaxDiskTempC = 65.0
    )

    $isAdmin = Test-IsAdministrator
    $lhmDll = if ($ToolsDir) { Join-Path $ToolsDir 'LibreHardwareMonitorLib.dll' } else { '' }
    $hasLhm = ($isAdmin -and $lhmDll -and (Test-Path $lhmDll))

    $nvPath = $null
    $cmd = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
    if ($cmd) { $nvPath = $cmd.Source }
    elseif (Test-Path "$env:WINDIR\System32\nvidia-smi.exe") { $nvPath = "$env:WINDIR\System32\nvidia-smi.exe" }

    $shared = [hashtable]::Synchronized(@{
        StopRequested          = $false
        Stopwatch              = [System.Diagnostics.Stopwatch]::StartNew()
        Samples                = (New-Object System.Collections.ArrayList)
        Markers                = (New-Object System.Collections.ArrayList)
        Latest                 = $null
        LatestGpuUtil          = $null
        ThermalCutoffTriggered = $false
        ThermalCutoffReason    = ''
        LhmActive              = $false
        NvidiaSmiActive        = [bool]($null -ne $nvPath)
        DiskTempActive         = $false
        BatteryActive          = $false
        Errors                 = (New-Object System.Collections.ArrayList)
    })

    # Separate non-blocking Runspace for PDH GPU Engine wildcard counter so 1Hz thermal loop never stalls!
    $gpuRs = [runspacefactory]::CreateRunspace()
    $gpuRs.Open()
    $gpuPs = [powershell]::Create()
    $gpuPs.Runspace = $gpuRs
    [void]$gpuPs.AddScript({
        param($Shared)
        while (-not $Shared.StopRequested) {
            try {
                $gc = Get-Counter '\GPU Engine(*)\Utilization Percentage' -ErrorAction SilentlyContinue
                if ($gc -and $gc.CounterSamples) {
                    $sum = ($gc.CounterSamples | Measure-Object -Property CookedValue -Sum).Sum
                    $Shared.LatestGpuUtil = [math]::Round([math]::Min(100.0, [math]::Max(0.0, $sum)), 1)
                }
            }
            catch { }
            Start-Sleep -Milliseconds 1000
        }
    })
    [void]$gpuPs.AddArgument($shared)
    $gpuHandle = $gpuPs.BeginInvoke()

    # Primary 1Hz sensor & thermal cutoff loop
    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs

    $nativeCsPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Native\NativeBridge.cs'

    [void]$ps.AddScript({
        param($Shared, $BaseMhz, $DriveIdxList, $LhmPath, $UseLhm, $NvPath, $NativePath, $MaxCpu, $MaxGpu, $MaxDisk)

        try {
            if (-not ('DeviceInspector.NativeBridge' -as [type]) -and (Test-Path $NativePath)) {
                $code = [System.IO.File]::ReadAllText($NativePath, [System.Text.Encoding]::UTF8)
                Add-Type -TypeDefinition $code -Language CSharp
            }
        }
        catch {
            [void]$Shared.Errors.Add("NativeBridge load in SensorEngine failed: $($_.Exception.Message)")
        }

        $cpuUtilCtr = $null
        $cpuPerfCtr = $null
        try {
            $cpuUtilCtr = New-Object System.Diagnostics.PerformanceCounter('Processor Information', '% Processor Utility', '_Total')
            $cpuPerfCtr = New-Object System.Diagnostics.PerformanceCounter('Processor Information', '% Processor Performance', '_Total')
            [void]$cpuUtilCtr.NextValue()
            [void]$cpuPerfCtr.NextValue()
        }
        catch {
            [void]$Shared.Errors.Add("PerfCounter init failed: $($_.Exception.Message)")
        }

        $lhmComputer = $null
        if ($UseLhm) {
            try {
                Add-Type -Path $LhmPath
                $lhmComputer = New-Object LibreHardwareMonitor.Hardware.Computer
                $lhmComputer.IsCpuEnabled = $true
                $lhmComputer.IsGpuEnabled = $true
                $lhmComputer.IsMotherboardEnabled = $true
                $lhmComputer.IsStorageEnabled = $true
                $lhmComputer.Open()
                $Shared.LhmActive = $true
            }
            catch {
                [void]$Shared.Errors.Add("LibreHardwareMonitor init failed: $($_.Exception.Message)")
                $lhmComputer = $null
            }
        }

        $tick = 0
        $cachedDiskTemps = @{}
        $cachedBat = $null

        while (-not $Shared.StopRequested) {
            $loopStart = Get-Date
            $cpuUtil = $null
            $cpuClock = $null
            try {
                if ($cpuUtilCtr) { $cpuUtil = [math]::Round([math]::Min(100.0, [math]::Max(0.0, $cpuUtilCtr.NextValue())), 1) }
                if ($cpuPerfCtr -and $BaseMhz -gt 0) {
                    $perfPct = $cpuPerfCtr.NextValue()
                    if ($perfPct -gt 0) { $cpuClock = [math]::Round($BaseMhz * ($perfPct / 100.0), 0) }
                }
            }
            catch { }

            $ramUsedMb = $null; $ramLoadPct = $null
            try {
                $ms = [DeviceInspector.NativeBridge]::GetMemoryStatus()
                if ($ms) {
                    $ramLoadPct = [int]$ms.MemoryLoadPct
                    $ramUsedMb = [math]::Round(($ms.TotalPhysBytes - $ms.AvailPhysBytes) / 1MB, 0)
                }
            }
            catch { }

            $gpuUtil = $Shared.LatestGpuUtil

            $cpuTemp = $null; $gpuTemp = $null; $cpuPowerW = $null; $gpuClock = $null; $fanRpm = $null
            if ($lhmComputer) {
                try {
                    foreach ($hw in $lhmComputer.Hardware) {
                        $hw.Update()
                        foreach ($sub in $hw.SubHardware) { $sub.Update() }
                        $hwType = [string]$hw.HardwareType
                        foreach ($s in $hw.Sensors) {
                            $st = [string]$s.SensorType
                            if ($null -eq $s.Value) { continue }
                            if ($hwType -eq 'Cpu') {
                                if ($st -eq 'Temperature' -and $s.Name -match 'Package|Core Average|Tctl|Tdie' -and $null -eq $cpuTemp) {
                                    $cpuTemp = [math]::Round([double]$s.Value, 1)
                                }
                                elseif ($st -eq 'Power' -and $s.Name -match 'Package' -and $null -eq $cpuPowerW) {
                                    $cpuPowerW = [math]::Round([double]$s.Value, 1)
                                }
                            }
                            elseif ($hwType -match 'Gpu') {
                                if ($st -eq 'Temperature') {
                                    $gv = [math]::Round([double]$s.Value, 1)
                                    if ($null -eq $gpuTemp -or $gv -gt $gpuTemp) { $gpuTemp = $gv }
                                }
                                elseif ($st -eq 'Clock' -and $s.Name -match 'Core' -and $null -eq $gpuClock) { $gpuClock = [math]::Round([double]$s.Value, 0) }
                            }
                            elseif ($st -eq 'Fan' -and [double]$s.Value -gt 0 -and $null -eq $fanRpm) {
                                $fanRpm = [math]::Round([double]$s.Value, 0)
                            }
                        }
                    }
                }
                catch { }
            }

            if ($NvPath -and ($null -eq $gpuTemp -or $null -eq $gpuClock)) {
                try {
                    $nvOut = & $NvPath --query-gpu=temperature.gpu,clocks.current.graphics,utilization.gpu --format=csv,noheader,nounits 2>$null | Select-Object -First 1
                    if ($nvOut -and $nvOut -match '(\d+),\s*(\d+),\s*(\d+)') {
                        if ($null -eq $gpuTemp) { $gpuTemp = [double]$Matches[1] }
                        if ($null -eq $gpuClock) { $gpuClock = [double]$Matches[2] }
                        if ($null -eq $gpuUtil) { $gpuUtil = [double]$Matches[3] }
                    }
                }
                catch { }
            }

            if (($tick % 3) -eq 0) {
                foreach ($di in $DriveIdxList) {
                    try {
                        $sm = [DeviceInspector.NativeBridge]::QueryDiskSmartUnprivileged($di)
                        if ($sm) {
                            $tVal = $null
                            if ($sm.TemperatureSupported) { $tVal = $sm.TemperatureCelsius }
                            else {
                                foreach ($a in $sm.Attributes) {
                                    if ($a.Id -eq 0xC2 -or $a.Id -eq 0xBE) {
                                        $lb = [int]($a.RawValue -band 0xFF)
                                        if ($lb -ge -10 -and $lb -le 105 -and $lb -ne 0) { $tVal = $lb; break }
                                    }
                                }
                            }
                            if ($null -ne $tVal) {
                                $cachedDiskTemps[[string]$di] = $tVal
                                $Shared.DiskTempActive = $true
                            }
                        }
                    }
                    catch { }
                }
            }

            if (($tick % 2) -eq 0) {
                try {
                    $wb = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
                    $bs = Get-CimInstance -Namespace 'root\WMI' -ClassName BatteryStatus -ErrorAction SilentlyContinue | Select-Object -First 1
                    if ($wb -or $bs) {
                        $Shared.BatteryActive = $true
                        $dr = if ($bs -and $bs.DischargeRate -gt 0 -and $bs.DischargeRate -lt 500000) { [int]$bs.DischargeRate } else { $null }
                        $volt = if ($bs -and $bs.Voltage -gt 0 -and $bs.Voltage -lt 100000) { [int]$bs.Voltage } else { $null }
                        $rem = if ($bs -and $bs.RemainingCapacity -gt 0 -and $bs.RemainingCapacity -lt 1000000) { [int]$bs.RemainingCapacity } else { $null }
                        $cachedBat = [PSCustomObject]@{
                            pct         = $(if ($wb) { [int]$wb.EstimatedChargeRemaining } else { $null })
                            remainingMw = $rem
                            dischargeMw = $dr
                            voltageMv   = $volt
                            acOnline    = $(if ($bs) { [bool]$bs.PowerOnline } else { $null })
                        }
                    }
                }
                catch { }
            }

            $diskMax = $null
            if ($cachedDiskTemps.Count -gt 0) {
                $diskMax = ($cachedDiskTemps.Values | Measure-Object -Maximum).Maximum
            }

            if ($null -ne $cpuTemp -and $cpuTemp -ge $MaxCpu) {
                $Shared.ThermalCutoffTriggered = $true
                $Shared.ThermalCutoffReason = "CPU temperature reached ${cpuTemp}C (limit ${MaxCpu}C)"
            }
            elseif ($null -ne $gpuTemp -and $gpuTemp -ge $MaxGpu) {
                $Shared.ThermalCutoffTriggered = $true
                $Shared.ThermalCutoffReason = "GPU temperature reached ${gpuTemp}C (limit ${MaxGpu}C)"
            }
            elseif ($null -ne $diskMax -and $diskMax -ge $MaxDisk) {
                $Shared.ThermalCutoffTriggered = $true
                $Shared.ThermalCutoffReason = "Storage temperature reached ${diskMax}C (limit ${MaxDisk}C)"
            }

            $elapsedWall = [math]::Round($Shared.Stopwatch.Elapsed.TotalSeconds, 1)
            $sample = [PSCustomObject]@{
                timestamp       = (Get-Date).ToString('o')
                elapsedSec      = $elapsedWall
                cpuUtilPct      = $cpuUtil
                cpuClockMHz     = $cpuClock
                cpuTempC        = $cpuTemp
                cpuPowerW       = $cpuPowerW
                gpuUtilPct      = $gpuUtil
                gpuTempC        = $gpuTemp
                gpuClockMHz     = $gpuClock
                ramUsedMB       = $ramUsedMb
                ramLoadPct      = $ramLoadPct
                diskMaxTempC    = $diskMax
                fanRpm          = $fanRpm
                batteryPct      = $(if ($cachedBat) { $cachedBat.pct } else { $null })
                batteryRemMWh   = $(if ($cachedBat) { $cachedBat.remainingMw } else { $null })
                batteryDischMW  = $(if ($cachedBat) { $cachedBat.dischargeMw } else { $null })
                batteryAcOnline = $(if ($cachedBat) { $cachedBat.acOnline } else { $null })
            }
            $Shared.Latest = $sample
            [void]$Shared.Samples.Add($sample)
            $tick++

            $spentMs = ((Get-Date) - $loopStart).TotalMilliseconds
            $sleepMs = [int][math]::Max(150, 1000 - $spentMs)
            Start-Sleep -Milliseconds $sleepMs
        }

        if ($cpuUtilCtr) { $cpuUtilCtr.Dispose() }
        if ($cpuPerfCtr) { $cpuPerfCtr.Dispose() }
        if ($lhmComputer) { try { $lhmComputer.Close() } catch { } }
    })

    [void]$ps.AddArgument($shared)
    [void]$ps.AddArgument($BaseCpuMhz)
    [void]$ps.AddArgument($DriveIndices)
    [void]$ps.AddArgument($lhmDll)
    [void]$ps.AddArgument($hasLhm)
    [void]$ps.AddArgument($nvPath)
    [void]$ps.AddArgument($nativeCsPath)
    [void]$ps.AddArgument($MaxCpuTempC)
    [void]$ps.AddArgument($MaxGpuTempC)
    [void]$ps.AddArgument($MaxDiskTempC)

    $asyncHandle = $ps.BeginInvoke()

    return [PSCustomObject]@{
        Shared         = $shared
        PowerShell     = $ps
        Runspace       = $rs
        AsyncHandle    = $asyncHandle
        GpuPowerShell  = $gpuPs
        GpuRunspace    = $gpuRs
        GpuAsyncHandle = $gpuHandle
        HasLhmDll      = $hasLhm
        IsAdmin        = $isAdmin
    }
}

function Add-SensorMarker {
    param(
        $MonitorHandle,
        [Parameter(Mandatory = $true)][string]$Label,
        [string]$Kind = 'phase'
    )
    if ($null -eq $MonitorHandle) { return }
    $elapsed = [math]::Round($MonitorHandle.Shared.Stopwatch.Elapsed.TotalSeconds, 1)
    [void]$MonitorHandle.Shared.Markers.Add([PSCustomObject]@{
        timestamp  = (Get-Date).ToString('o')
        elapsedSec = $elapsed
        label      = $Label
        kind       = $Kind
    })
}

function Stop-SensorMonitor {
    param(
        $MonitorHandle
    )
    if ($null -eq $MonitorHandle) { return $null }
    $MonitorHandle.Shared.StopRequested = $true
    try {
        $waitSw = [System.Diagnostics.Stopwatch]::StartNew()
        while ((-not $MonitorHandle.AsyncHandle.IsCompleted -or -not $MonitorHandle.GpuAsyncHandle.IsCompleted) -and $waitSw.Elapsed.TotalSeconds -lt 5) {
            Start-Sleep -Milliseconds 100
        }
        if ($MonitorHandle.AsyncHandle.IsCompleted) { [void]$MonitorHandle.PowerShell.EndInvoke($MonitorHandle.AsyncHandle) }
        if ($MonitorHandle.GpuAsyncHandle.IsCompleted) { [void]$MonitorHandle.GpuPowerShell.EndInvoke($MonitorHandle.GpuAsyncHandle) }
    }
    catch { }
    finally {
        try { $MonitorHandle.PowerShell.Dispose() } catch { }
        try { $MonitorHandle.Runspace.Close(); $MonitorHandle.Runspace.Dispose() } catch { }
        try { $MonitorHandle.GpuPowerShell.Dispose() } catch { }
        try { $MonitorHandle.GpuRunspace.Close(); $MonitorHandle.GpuRunspace.Dispose() } catch { }
    }

    $samples = @($MonitorHandle.Shared.Samples.ToArray())
    $markers = @($MonitorHandle.Shared.Markers.ToArray())

    $cpuTempAvail = (@($samples | Where-Object { $null -ne $_.cpuTempC }).Count -gt 0)
    $gpuTempAvail = (@($samples | Where-Object { $null -ne $_.gpuTempC }).Count -gt 0)
    $fanAvail = (@($samples | Where-Object { $null -ne $_.fanRpm }).Count -gt 0)

    return [PSCustomObject]@{
        samples                = $samples
        markers                = $markers
        thermalCutoffTriggered = $MonitorHandle.Shared.ThermalCutoffTriggered
        thermalCutoffReason    = $MonitorHandle.Shared.ThermalCutoffReason
        capabilities           = [PSCustomObject]@{
            cpuUtilization  = $true
            cpuEffectiveMhz = $true
            gpuUtilization  = $true
            ramUtilization  = $true
            diskTemperature = $MonitorHandle.Shared.DiskTempActive
            batteryMetrics  = $MonitorHandle.Shared.BatteryActive
            cpuTemperature  = $cpuTempAvail
            gpuTemperature  = $gpuTempAvail
            fanRpm          = $fanAvail
            limitations     = $(if (-not $cpuTempAvail) { 'CPU temperature and Fan RPM are unavailable because LibreHardwareMonitorLib.dll + Administrator privileges (PawnIO sensor driver) were not active.' } else { 'Hardware sensors active via LibreHardwareMonitor.' })
        }
        errors                 = @($MonitorHandle.Shared.Errors.ToArray())
    }
}

Export-ModuleMember -Function @('Start-SensorMonitor', 'Add-SensorMarker', 'Stop-SensorMonitor')
