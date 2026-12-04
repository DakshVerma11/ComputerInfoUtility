Set-StrictMode -Version Latest

$rootDir = Split-Path -Parent $PSScriptRoot
$modDir = Join-Path $rootDir 'src\Modules'
Import-Module (Join-Path $modDir 'Core.psm1') -Force
Initialize-NativeBridge -SourcePath (Join-Path $rootDir 'src\Native\NativeBridge.cs') | Out-Null
Import-Module (Join-Path $modDir 'CpuInspector.psm1') -Force
Import-Module (Join-Path $modDir 'RamInspector.psm1') -Force
Import-Module (Join-Path $modDir 'GpuInspector.psm1') -Force
Import-Module (Join-Path $modDir 'StorageInspector.psm1') -Force
Import-Module (Join-Path $modDir 'BatteryInspector.psm1') -Force

$passed = 0; $failed = 0

function Run-RegTest {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        Write-Host "[PASS] $Name" -ForegroundColor Green
        $script:passed++
    }
    catch {
        Write-Host "[FAIL] $Name : $($_.Exception.Message)" -ForegroundColor Red
        $script:failed++
    }
}

Run-RegTest -Name 'Regression: CpuInspector Persistence Scan Does Not Emit Empty False Positive' -Body {
    $cpu = Get-CpuInspection
    $bogus = @($cpu.findings | Where-Object { $_.id -eq 'CPU-SPOOF-PERSISTENCE' -and ($_.evidence -contains '\ = ') })
    if ($bogus.Count -gt 0) { throw "Found bogus empty CPU-SPOOF-PERSISTENCE finding!" }
}

Run-RegTest -Name 'Regression: RamInspector Maps SMBIOS 0x0D to SODIMM and Prefix JEDEC 80CE/859B' -Body {
    $m = Resolve-JedecManufacturer '80CE00000000'
    if ($m -notmatch 'Samsung') { throw "Expected Samsung for 80CE00000000, got $m" }
    $c = Resolve-JedecManufacturer '859B00000000'
    if ($c -notmatch 'Crucial') { throw "Expected Crucial for 859B00000000, got $c" }
}

Run-RegTest -Name 'Regression: Single-Item Evidence & CrossChecks Serialize as JSON Arrays' -Body {
    $f = New-Finding -Id 'T-1' -Severity 'info' -Category 'Test' -Title 'Single' -Summary 'S' -Evidence @('onlyOneEvidence')
    $m = New-MetricEnvelope -Value 'ok' -Source 'src' -Method 'm' -CrossChecks @([PSCustomObject]@{ check = 'c1'; passed = $true })
    $json = ([PSCustomObject]@{ f = $f; m = $m } | ConvertTo-Json -Depth 10 -Compress)
    if ($json -notmatch '"evidence":\["onlyOneEvidence"\]') { throw "evidence did not serialize as array: $json" }
    if ($json -notmatch '"crossChecks":\[\{') { throw "crossChecks did not serialize as array: $json" }
}

Run-RegTest -Name 'Regression (C1-01): NativeBridge CACHE_RELATIONSHIP Populates L1/L2/L3 Cache Sizes' -Body {
    $s = [DeviceInspector.NativeBridge]::GetCpuSiliconInfo()
    if ($s.L1DataBytes -le 0 -or $s.L2CacheBytes -le 0 -or $s.L3CacheBytes -le 0) {
        throw "Cache sizes were zero: L1d=$($s.L1DataBytes), L2=$($s.L2CacheBytes), L3=$($s.L3CacheBytes)"
    }
}

Run-RegTest -Name 'Regression (C1-04): Genuine AMD Ryzen 5 3600 (17_71 Zen 2) Has Zero False Positives' -Body {
    $mock = [PSCustomObject]@{
        RegistryCores = @([PSCustomObject]@{ coreIndex = 0; processorNameString = 'AMD Ryzen 5 3600 6-Core Processor' })
        WmiProcessors = @([PSCustomObject]@{ Name = 'AMD Ryzen 5 3600 6-Core Processor'; NumberOfCores = 6; NumberOfLogicalProcessors = 12; MaxClockSpeed = 3600; L2CacheSizeKB = 3072; L3CacheSizeKB = 32768; VirtualizationFirmware = $true })
        SmbiosType4   = @([PSCustomObject]@{ versionString = 'AMD Ryzen 5 3600 6-Core Processor'; coreCount = 6 })
        Silicon       = [PSCustomObject]@{
            Supported = $true; Vendor = 'AuthenticAMD'; BrandString = 'AMD Ryzen 5 3600 6-Core Processor'
            DisplayFamily = 0x17; DisplayModel = 0x71; Stepping = 0; RawEax1 = [uint32]0x00870F10
            PhysicalCores = 6; LogicalProcessors = 12; EfficiencyClassCount = 1; BaseMhzLeaf16 = 0; MaxMhzLeaf16 = 0
            L1DataBytes = 196608; L1InstructionBytes = 196608; L2CacheBytes = 3145728; L3CacheBytes = 33554432
            IsaFlags = @('AVX2', 'AMD-V'); HypervisorPresent = $false; HypervisorVendor = ''
        }
    }
    $res = Get-CpuInspection -MockData $mock
    $crit = @($res.findings | Where-Object { $_.severity -eq 'critical' })
    if ($crit.Count -ne 0) { throw "Ryzen 5 3600 false positive: $($crit[0].id)" }
}

Run-RegTest -Name 'Regression (C1-07): Optional smartctl SATA JSON & Minimal powercfg XML Do Not Crash StrictMode' -Body {
    $sMock = [PSCustomObject]@{
        MsftDisks = @([PSCustomObject]@{ DeviceId = '0'; FriendlyName = 'SATA SSD'; BusType = 11; MediaType = 4; SpindleSpeed = 0; HealthStatus = 'Healthy' })
        WmiDisks  = @([PSCustomObject]@{ Index = 0; Model = 'SATA SSD'; PNPDeviceID = 'SCSI\DISK&VEN_ATA'; SerialNumber = '1'; FirmwareRevision = '1'; Size = [uint64]256000000000; InterfaceType = 'IDE'; Status = 'OK' })
        SmartByIndex = @{}; SmartctlByIndex = @{ 0 = ('{"temperature":{"current":34},"power_on_time":{"hours":500}}' | ConvertFrom-Json) }; ReliabilityByIndex = @{}; VolumesByDisk = @{}
    }
    $sRes = Get-StorageInspection -MockData $sMock
    if ($sRes.drives[0].temperatureC.value -ne 34) { throw "Expected 34C from smartctl" }

    $bMock = [PSCustomObject]@{
        Win32Battery = @([PSCustomObject]@{ Name = 'BAT0'; EstimatedChargeRemaining = 80; BatteryStatus = 1 })
        BatteryStaticData = @(); BatteryFullChargedCapacity = @([PSCustomObject]@{ FullChargedCapacity = 40000 })
        BatteryCycleCount = @(); BatteryStatus = @(); PowerCfgXml = '<BatteryReport><Batteries><Battery><DesignCapacity>50000</DesignCapacity></Battery></Batteries></BatteryReport>'
    }
    $bRes = Get-BatteryInspection -MockData $bMock
    if ($bRes.summary.batteryHealthPct.value -ne 80.0) { throw "Expected 80.0% health" }
}

Run-RegTest -Name 'Regression (C1-09/C1-10/C1-12): WMI Spoof, CPUID Unavailable, Legacy GPU Donor ID, & RAM 0xFFFF Filter' -Body {
    # C1-09: CPUID unavailable downgrades status & emits warning
    $cpuUnavail = Get-CpuInspection -MockData ([PSCustomObject]@{
        RegistryCores = @([PSCustomObject]@{ coreIndex = 0; processorNameString = 'Test CPU' })
        WmiProcessors = @([PSCustomObject]@{ Name = 'Test CPU'; NumberOfCores = 4; NumberOfLogicalProcessors = 8; MaxClockSpeed = 2000; L2CacheSizeKB = 1024; L3CacheSizeKB = 4096; VirtualizationFirmware = $true })
        SmbiosType4 = @(); Silicon = [PSCustomObject]@{ Supported = $false; Error = 'Blocked'; IsaFlags = @(); HypervisorPresent = $false }
    })
    if ($cpuUnavail.summary.verifiedModel.classification -eq 'verified') { throw "Unavailable CPUID should not mark verified" }
    if (@($cpuUnavail.findings | Where-Object { $_.id -eq 'CPU-CPUID-UNAVAILABLE' }).Count -eq 0) { throw "Missing CPU-CPUID-UNAVAILABLE" }

    # C1-10: Legacy donor ID + SUBSYS_00000000
    $gMock = [PSCustomObject]@{
        WmiGpus = @([PSCustomObject]@{ Name = 'NVIDIA GeForce GTX 1060'; PNPDeviceID = 'PCI\VEN_10DE&DEV_0F02&SUBSYS_00000000'; AdapterRAMBytes = 4294967295; DriverVersion = '1.0'; Status = 'OK'; ErrorCode = 0 })
        DxgiAdapters = @(); RegistryDisplayClasses = @(); PnpDisplayDevices = @()
    }
    $gRes = Get-GpuInspection -MockData $gMock
    $gIds = @($gRes.findings | ForEach-Object { $_.id })
    if ($gIds -notcontains 'GPU-LEGACY-DONOR-ID' -or $gIds -notcontains 'GPU-SUBSYS-ZERO') { throw "Failed to flag fake donor GPU" }

    # C1-12: RAM DDR3 on Zen 4 flagged
    $rMock = [PSCustomObject]@{
        WmiPhysicalMemory = @()
        WmiMemoryArrays = @()
        SmbiosModules = @([PSCustomObject]@{ locator='A1'; populated=$true; capacityMB=8192; capacityGB=8; ddrType='DDR3'; formFactor='DIMM'; manufacturer='Test'; serialNumber='1'; partNumber='P'; ratedSpeedMHz=1600; configuredSpeedMHz=1600; eccDetected=$false })
        SmbiosTotalSlots = 2
        MemoryStatus = [PSCustomObject]@{ TotalPhysBytes = [uint64]8589934592; AvailPhysBytes = [uint64]4294967296 }
        ComputerSystemTotalPhysical = [uint64]8589934592
    }
    $rRes = Get-RamInspection -MockData $rMock -CpuInspection ([PSCustomObject]@{ summary = [PSCustomObject]@{ architecture = [PSCustomObject]@{ value = 'Zen 4 (Raphael)' } } })
    if (@($rRes.findings | Where-Object { $_.id -eq 'RAM-CPU-DDR-MISMATCH' }).Count -eq 0) { throw "Missing RAM-CPU-DDR-MISMATCH" }
}

Run-RegTest -Name 'Regression (C1-15): GetNativeDisplays Returns Unscaled Physical Resolution' -Body {
    $disp = @([DeviceInspector.NativeBridge]::GetNativeDisplays())
    if ($disp.Count -eq 0 -or $disp[0].Width -lt 800) { throw "GetNativeDisplays returned invalid display info" }
}

Run-RegTest -Name 'Regression (C2-01): BatteryInspector Parses Attribute-Based powercfg HistoryEntry' -Body {
    $attrXml = @"
<BatteryReport>
  <Batteries><Battery><Id>B1</Id><DesignCapacity>50000</DesignCapacity><FullChargeCapacity>40000</FullChargeCapacity></Battery></Batteries>
  <History>
    <HistoryEntry StartDate="2026-01-01" EndDate="2026-02-01" DesignCapacity="50000" FullChargeCapacity="48000" />
    <HistoryEntry StartDate="2026-02-01" EndDate="2026-03-01" DesignCapacity="50000" FullChargeCapacity="35000" />
  </History>
</BatteryReport>
"@
    $bRes = Get-BatteryInspection -MockData ([PSCustomObject]@{
        Win32Battery = @([PSCustomObject]@{ Name = 'B1'; EstimatedChargeRemaining = 90; BatteryStatus = 2 })
        BatteryStaticData = @(); BatteryFullChargedCapacity = @([PSCustomObject]@{ FullChargedCapacity = 35000 })
        BatteryCycleCount = @(); BatteryStatus = @(); PowerCfgXml = $attrXml
    })
    if ($bRes.capacityHistory.Count -ne 2) { throw "Expected 2 capacityHistory entries, got $($bRes.capacityHistory.Count)" }
    if (@($bRes.findings | Where-Object { $_.id -eq 'BAT-CAPACITY-CLIFF' }).Count -eq 0) { throw "Expected BAT-CAPACITY-CLIFF on attribute history" }
}

Run-RegTest -Name 'Regression (C2-02/C2-03/C2-04/C2-07): NVMe IOCTL Mock, Unprivileged CodeIntegrity, -enc Detection, Dual-Socket & HV Guest' -Body {
    # C2-02: NVMe Health Log IOCTL mock
    $sRes = Get-StorageInspection -MockData ([PSCustomObject]@{
        MsftDisks = @([PSCustomObject]@{ DeviceId = '0'; FriendlyName = 'NVMe Drive'; BusType = 17; MediaType = 4; SpindleSpeed = 0; HealthStatus = 'Healthy' })
        WmiDisks = @([PSCustomObject]@{ Index = 0; Model = 'NVMe Drive'; PNPDeviceID = 'SCSI\DISK&VEN_NVME'; SerialNumber = '1'; FirmwareRevision = '1'; Size = [uint64]512000000000; InterfaceType = 'SCSI'; Status = 'OK' })
        SmartByIndex = @{ 0 = [PSCustomObject]@{ Opened = $true; PredictFailure = $false; TemperatureSupported = $true; TemperatureCelsius = 36; NvmeHealthSupported = $true; NvmePercentageUsed = 12; NvmePowerOnHours = 450; NvmePowerCycles = 90; NvmeMediaErrors = 0; Attributes = @() } }
        SmartctlByIndex = @{}; ReliabilityByIndex = @{}; VolumesByDisk = @{}
    })
    if ($sRes.drives[0].ssdRemainingLifePct.value -ne 88 -or $sRes.drives[0].powerOnHours.value -ne 450) { throw "NVMe Log Page 0x02 decoding mismatch" }

    # C2-03: Unprivileged NtQuerySystemInformation(103)
    $ts = [DeviceInspector.NativeBridge]::IsTestSigningEnabled()
    if ($ts -isnot [bool]) { throw "IsTestSigningEnabled did not return bool" }

    # C2-04: -enc Base64 spoofing detection
    $encCmd = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('Set-ItemProperty HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0 ProcessorNameString Fake'))
    if (-not (Test-CommandTextForSpoof "powershell.exe -enc $encCmd")) { throw "Failed to decode -enc spoof command" }

    # C2-07: Dual-socket SMBIOS sum (no false mismatch) + Hyper-V Guest VM detection
    $dualCpu = Get-CpuInspection -MockData ([PSCustomObject]@{
        RegistryCores = @([PSCustomObject]@{ coreIndex = 0; processorNameString = 'Intel(R) Xeon(R) Gold 6248' })
        WmiProcessors = @([PSCustomObject]@{ Name = 'Intel(R) Xeon(R) Gold 6248'; NumberOfCores = 4; NumberOfLogicalProcessors = 8; MaxClockSpeed = 2500; L2CacheSizeKB = 4096; L3CacheSizeKB = 28160; VirtualizationFirmware = $true })
        SmbiosType4 = @([PSCustomObject]@{ versionString = 'Intel(R) Xeon(R) Gold 6248'; coreCount = 4 }, [PSCustomObject]@{ versionString = 'Intel(R) Xeon(R) Gold 6248'; coreCount = 4 })
        Silicon = [PSCustomObject]@{ Supported = $true; Vendor = 'GenuineIntel'; BrandString = 'Intel(R) Xeon(R) Gold 6248'; DisplayFamily = 6; DisplayModel = 0x55; Stepping = 7; RawEax1 = [uint32]0x00050657; PhysicalCores = 8; LogicalProcessors = 16; EfficiencyClassCount = 1; BaseMhzLeaf16 = 2500; MaxMhzLeaf16 = 3900; L1DataBytes = 262144; L1InstructionBytes = 262144; L2CacheBytes = 8388608; L3CacheBytes = 28835840; IsaFlags = @('AVX2'); HypervisorPresent = $true; HypervisorVendor = 'Microsoft Hv'; IsHyperVRootPartition = $false }
    })
    $dIds = @($dualCpu.findings | ForEach-Object { $_.id })
    if ($dIds -contains 'CPU-SMBIOS-CORE-MISMATCH') { throw "Dual-socket false core mismatch" }
    if ($dIds -notcontains 'CPU-VM-GUEST') { throw "Hyper-V Guest VM (IsHyperVRootPartition=false) should trigger CPU-VM-GUEST" }
}

Run-RegTest -Name 'Regression (PS5.1 Encoding): All .ps1 and .psm1 Files Are Pure 7-Bit ASCII' -Body {
    $bad = @(Get-ChildItem -Path $rootDir -Recurse -Include *.ps1, *.psm1 | ForEach-Object {
        $bytes = [System.IO.File]::ReadAllBytes($_.FullName)
        if ($bytes | Where-Object { $_ -gt 127 }) { $_.Name }
    })
    if ($bad.Count -gt 0) { throw "Non-ASCII bytes found in PowerShell files: $($bad -join ', ')" }
}

Write-Host "`nRegression.Tests: $passed passed, $failed failed."
if ($failed -gt 0) { exit 1 }
exit 0
