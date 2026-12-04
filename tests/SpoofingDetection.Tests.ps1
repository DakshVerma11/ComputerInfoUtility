Set-StrictMode -Version Latest

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "ASSERTION FAILED: $Message" }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Message)
    if ($Expected -ne $Actual) { throw "ASSERTION FAILED: $Message (Expected='$Expected', Actual='$Actual')" }
}

$rootDir = Split-Path -Parent $PSScriptRoot
$modDir = Join-Path $rootDir 'src\Modules'

Import-Module (Join-Path $modDir 'Core.psm1') -Force
Initialize-NativeBridge -SourcePath (Join-Path $rootDir 'src\Native\NativeBridge.cs') | Out-Null
Import-Module (Join-Path $modDir 'CpuInspector.psm1') -Force
Import-Module (Join-Path $modDir 'RamInspector.psm1') -Force
Import-Module (Join-Path $modDir 'GpuInspector.psm1') -Force
Import-Module (Join-Path $modDir 'StorageInspector.psm1') -Force
Import-Module (Join-Path $modDir 'BatteryInspector.psm1') -Force
Import-Module (Join-Path $modDir 'SystemSecurity.psm1') -Force

$tests = @(
    @{
        Name = 'CPU Registry Spoofing (Core i9-13900H in Registry vs Core i5-8250U in Silicon CPUID)'
        Run  = {
            $mock = [PSCustomObject]@{
                RegistryCores   = @(
                    [PSCustomObject]@{ coreIndex = 0; processorNameString = '13th Gen Intel(R) Core(TM) i9-13900H'; identifier = 'Intel64'; vendorIdentifier = 'GenuineIntel'; mhz = 2600 },
                    [PSCustomObject]@{ coreIndex = 1; processorNameString = '13th Gen Intel(R) Core(TM) i9-13900H'; identifier = 'Intel64'; vendorIdentifier = 'GenuineIntel'; mhz = 2600 }
                )
                WmiProcessors   = @([PSCustomObject]@{ Name = '13th Gen Intel(R) Core(TM) i9-13900H'; NumberOfCores = 4; NumberOfLogicalProcessors = 8; MaxClockSpeed = 1800; L2CacheSizeKB = 1024; L3CacheSizeKB = 6144; VirtualizationFirmware = $true })
                SmbiosType4     = @([PSCustomObject]@{ versionString = 'Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz' })
                Silicon         = [PSCustomObject]@{
                    Supported = $true; Vendor = 'GenuineIntel'; BrandString = 'Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz'
                    DisplayFamily = 6; DisplayModel = 0x8E; Stepping = 10; RawEax1 = [uint32]0x000806EA
                    PhysicalCores = 4; LogicalProcessors = 8; EfficiencyClassCount = 1; BaseMhzLeaf16 = 1800; MaxMhzLeaf16 = 3400
                    L1DataBytes = 131072; L1InstructionBytes = 131072; L2CacheBytes = 1048576; L3CacheBytes = 6291456
                    IsaFlags = @('AVX2', 'AES-NI'); HypervisorPresent = $false; HypervisorVendor = ''
                }
                PersistenceHits = @()
            }
            $res = Get-CpuInspection -MockData $mock
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'CPU-SPOOF-BRAND-MISMATCH') 'Should detect Registry vs CPUID brand mismatch'
            Assert-Equal 'error' $res.summary.verifiedModel.status 'Status must be error'
            Assert-Equal 'Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz' $res.summary.verifiedModel.value 'Verified model should trust silicon CPUID'
        }
    },
    @{
        Name = 'CPU Partial Core Registry Tampering (Only Core 0 patched)'
        Run  = {
            $mock = [PSCustomObject]@{
                RegistryCores = @(
                    [PSCustomObject]@{ coreIndex = 0; processorNameString = 'Intel(R) Core(TM) i7-1165G7' },
                    [PSCustomObject]@{ coreIndex = 1; processorNameString = 'Intel(R) Core(TM) i3-1115G4' }
                )
                WmiProcessors = @([PSCustomObject]@{ Name = 'Intel(R) Core(TM) i7-1165G7'; NumberOfCores = 2; NumberOfLogicalProcessors = 4; MaxClockSpeed = 3000; L2CacheSizeKB = 2560; L3CacheSizeKB = 6144; VirtualizationFirmware = $true })
                SmbiosType4   = @()
                Silicon       = [PSCustomObject]@{
                    Supported = $true; Vendor = 'GenuineIntel'; BrandString = 'Intel(R) Core(TM) i3-1115G4'
                    DisplayFamily = 6; DisplayModel = 0x8C; Stepping = 1; RawEax1 = [uint32]0x000806C1
                    PhysicalCores = 2; LogicalProcessors = 4; EfficiencyClassCount = 1; BaseMhzLeaf16 = 3000; MaxMhzLeaf16 = 4100
                    L1DataBytes = 98304; L1InstructionBytes = 65536; L2CacheBytes = 2621440; L3CacheBytes = 6291456
                    IsaFlags = @('AVX2'); HypervisorPresent = $false; HypervisorVendor = ''
                }
            }
            $res = Get-CpuInspection -MockData $mock
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'CPU-REG-CORE-MISMATCH') 'Should detect inconsistent Core 0 vs Core 1 registry names'
        }
    },
    @{
        Name = 'CPU Generation vs CPUID Signature Contradiction (13th Gen string on Kaby Lake 06_8E silicon)'
        Run  = {
            $mock = [PSCustomObject]@{
                RegistryCores = @([PSCustomObject]@{ coreIndex = 0; processorNameString = '13th Gen Intel(R) Core(TM) i7-13700H' })
                WmiProcessors = @([PSCustomObject]@{ Name = '13th Gen Intel(R) Core(TM) i7-13700H'; NumberOfCores = 4; NumberOfLogicalProcessors = 8; MaxClockSpeed = 1800; L2CacheSizeKB = 1024; L3CacheSizeKB = 8192; VirtualizationFirmware = $true })
                SmbiosType4   = @()
                Silicon       = [PSCustomObject]@{
                    Supported = $true; Vendor = 'GenuineIntel'; BrandString = '13th Gen Intel(R) Core(TM) i7-13700H'
                    DisplayFamily = 6; DisplayModel = 0x8E; Stepping = 10; RawEax1 = [uint32]0x000806EA
                    PhysicalCores = 4; LogicalProcessors = 8; EfficiencyClassCount = 1; BaseMhzLeaf16 = 1800; MaxMhzLeaf16 = 4000
                    L1DataBytes = 131072; L1InstructionBytes = 131072; L2CacheBytes = 1048576; L3CacheBytes = 8388608
                    IsaFlags = @('AVX2'); HypervisorPresent = $false; HypervisorVendor = ''
                }
            }
            $res = Get-CpuInspection -MockData $mock
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'CPU-GEN-CPUID-MISMATCH') 'Should catch impossible 13th Gen claim on 06_8Eh silicon'
        }
    },
    @{
        Name = 'AMD Ryzen 7020 / 7030 Naming Nuance Has Zero False Positives'
        Run  = {
            $mock = [PSCustomObject]@{
                RegistryCores = @([PSCustomObject]@{ coreIndex = 0; processorNameString = 'AMD Ryzen 5 7520U with Radeon Graphics' })
                WmiProcessors = @([PSCustomObject]@{ Name = 'AMD Ryzen 5 7520U with Radeon Graphics'; NumberOfCores = 4; NumberOfLogicalProcessors = 8; MaxClockSpeed = 2800; L2CacheSizeKB = 2048; L3CacheSizeKB = 4096; VirtualizationFirmware = $true })
                SmbiosType4   = @([PSCustomObject]@{ versionString = 'AMD Ryzen 5 7520U with Radeon Graphics' })
                Silicon       = [PSCustomObject]@{
                    Supported = $true; Vendor = 'AuthenticAMD'; BrandString = 'AMD Ryzen 5 7520U with Radeon Graphics'
                    DisplayFamily = 0x17; DisplayModel = 0xA0; Stepping = 0; RawEax1 = [uint32]0x008A0F00
                    PhysicalCores = 4; LogicalProcessors = 8; EfficiencyClassCount = 1; BaseMhzLeaf16 = 0; MaxMhzLeaf16 = 0
                    L1DataBytes = 131072; L1InstructionBytes = 131072; L2CacheBytes = 2097152; L3CacheBytes = 4194304
                    IsaFlags = @('AVX2', 'AMD-V'); HypervisorPresent = $false; HypervisorVendor = ''
                }
            }
            $res = Get-CpuInspection -MockData $mock
            $crit = @($res.findings | Where-Object { $_.severity -eq 'critical' })
            Assert-Equal 0 $crit.Count 'Genuine Ryzen 7520U (Zen 2 Mendocino 17_A0) must NOT trigger false positive'
        }
    },
    @{
        Name = 'GPU Code 43 + PCI Vendor Spoof + Virtual Adapter Separation'
        Run  = {
            $mock = [PSCustomObject]@{
                WmiGpus = @(
                    [PSCustomObject]@{ Name = 'Parsec Virtual Display Adapter'; PNPDeviceID = 'ROOT\DISPLAY\0000'; AdapterRAMBytes = $null; DriverVersion = '0.45'; Status = 'OK'; ErrorCode = 0 },
                    [PSCustomObject]@{ Name = 'NVIDIA GeForce GTX 1060 6GB'; PNPDeviceID = 'PCI\VEN_10DE&DEV_0F02&SUBSYS_00000000'; AdapterRAMBytes = 4293918720; DriverVersion = '30.0.14'; Status = 'Error'; ErrorCode = 43 },
                    [PSCustomObject]@{ Name = 'Intel(R) UHD Graphics'; PNPDeviceID = 'PCI\VEN_10DE&DEV_1234'; AdapterRAMBytes = 2147483648; DriverVersion = '1.0'; Status = 'OK'; ErrorCode = 0 }
                )
                DxgiAdapters = @(
                    [PSCustomObject]@{ Description = 'NVIDIA GeForce GTX 1060 6GB'; VendorHex = '10DE'; DeviceHex = '0F02'; DedicatedVideoMemoryBytes = [uint64]2147483648; SharedSystemMemoryBytes = [uint64]4294967296; IsSoftware = $false }
                )
                RegistryDisplayClasses = @(
                    [PSCustomObject]@{ driverDesc = 'NVIDIA GeForce GTX 1060 6GB'; matchingDeviceId = 'PCI\VEN_10DE&DEV_0F02'; qwMemorySize = [uint64]6442450944; chipType = 'GF108'; biosString = 'Fake' }
                )
                PnpDisplayDevices = @()
            }
            $res = Get-GpuInspection -MockData $mock
            Assert-Equal 1 $res.virtualAdapters.Count 'Virtual adapter should be separated'
            Assert-Equal 2 $res.hardwareGpus.Count 'Two PCI GPUs expected'
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'GPU-ERR-43') 'Code 43 must be flagged'
            Assert-True ($ids -contains 'GPU-VENDOR-MISMATCH') 'VEN_10DE claiming Intel must be flagged'
            Assert-True ($ids -contains 'GPU-VRAM-DISCREPANCY') 'DXGI 2GB vs Registry 6GB VRAM mismatch must be flagged'
        }
    },
    @{
        Name = 'Storage Intel RST Interface Resolution + Packed SMART Temp + Pending/PredictFailure'
        Run  = {
            $mock = [PSCustomObject]@{
                MsftDisks = @(
                    [PSCustomObject]@{ DeviceId = '0'; FriendlyName = 'NVMe SK hynix'; BusType = 'RAID'; MediaType = 4; SpindleSpeed = 'Unknown'; HealthStatus = 'Healthy' }
                )
                WmiDisks = @(
                    [PSCustomObject]@{ Index = 0; Model = 'NVMe SK hynix 256GB'; PNPDeviceID = 'SCSI\DISK&VEN_NVME&PROD_SK\4&1'; SerialNumber = 'ABC'; FirmwareRevision = '1.0'; Size = [uint64]256060514304; InterfaceType = 'SCSI'; Status = 'OK' }
                )
                SmartByIndex = @{
                    0 = [PSCustomObject]@{
                        Opened = $true; PredictFailure = $false; TemperatureSupported = $false; TemperatureCelsius = 0
                        Attributes = @(
                            [PSCustomObject]@{ Id = 0xC2; IdHex = '0xC2'; Current = 100; Worst = 100; RawValue = [int64]210454183963 }, # low byte = 0x1B = 27C
                            [PSCustomObject]@{ Id = 0x09; IdHex = '0x09'; Current = 99; Worst = 99; RawValue = [int64]1200 },
                            [PSCustomObject]@{ Id = 0xC5; IdHex = '0xC5'; Current = 100; Worst = 100; RawValue = [int64]3 }
                        )
                    }
                }
                SmartctlByIndex = @{}
                ReliabilityByIndex = @{}
                VolumesByDisk = @{}
            }
            $res = Get-StorageInspection -MockData $mock
            Assert-Equal 'NVMe' $res.drives[0].interface.value 'RAID controller must resolve to NVMe via PNPDeviceID'
            Assert-Equal 27 $res.drives[0].temperatureC.value 'Packed SMART raw 0x0031000F001B must decode to 27C'
            Assert-Equal $null $res.drives[0].spindleRpm 'Unknown spindle sentinel must remain null'
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'DISK-PENDING-0') 'Pending sectors must trigger critical finding'
        }
    },
    @{
        Name = 'Battery Sentinel Filtering (-2147483648, CycleCount=0 with Wear) & Capacity Cliff'
        Run  = {
            $xml = @"
<BatteryReport>
  <Batteries><Battery><Id>TESTBAT</Id><Manufacturer>OEM</Manufacturer><SerialNumber>123</SerialNumber><Chemistry>LION</Chemistry><DesignCapacity>50000</DesignCapacity><FullChargeCapacity>34000</FullChargeCapacity><CycleCount>0</CycleCount></Battery></Batteries>
  <History>
    <HistoryEntry><StartDate>2026-01-01</StartDate><EndDate>2026-02-01</EndDate><DesignCapacity>50000</DesignCapacity><FullChargeCapacity>45000</FullChargeCapacity></HistoryEntry>
    <HistoryEntry><StartDate>2026-02-01</StartDate><EndDate>2026-03-01</EndDate><DesignCapacity>50000</DesignCapacity><FullChargeCapacity>34000</FullChargeCapacity></HistoryEntry>
  </History>
</BatteryReport>
"@
            $mock = [PSCustomObject]@{
                Win32Battery = @([PSCustomObject]@{ Name = 'TESTBAT'; EstimatedChargeRemaining = 100; BatteryStatus = 2; DesignCapacity = $null; FullChargeCapacity = $null })
                BatteryStaticData = @()
                BatteryFullChargedCapacity = @([PSCustomObject]@{ FullChargedCapacity = 34000 })
                BatteryCycleCount = @([PSCustomObject]@{ CycleCount = 0 })
                BatteryStatus = @([PSCustomObject]@{ PowerOnline = $true; Voltage = 12200; DischargeRate = -2147483648; ChargeRate = 0 })
                PowerCfgXml = $xml
            }
            $res = Get-BatteryInspection -MockData $mock
            Assert-Equal 68.0 $res.summary.batteryHealthPct.value 'Health should be 68.0%'
            Assert-Equal $null $res.summary.dischargeRateMW.value '-2147483648 sentinel must be filtered to null'
            Assert-Equal $null $res.summary.cycleCount.value 'CycleCount=0 with 32% wear must be treated as unavailable'
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'BAT-CAPACITY-CLIFF') '22% capacity drop must trigger BAT-CAPACITY-CLIFF'
        }
    },
    @{
        Name = 'System Security MDM/Autopilot Lock & WHEA Error Detection + Canonical SHA-256 Tamper Check'
        Run  = {
            $mock = [PSCustomObject]@{
                OsInfo = [PSCustomObject]@{ Caption = 'Windows 11 Pro'; Version = '10.0.26100'; BuildNumber = '26100'; InstallDate = (Get-Date) }
                ComputerSystem = [PSCustomObject]@{ Manufacturer = 'Lenovo'; Model = 'ThinkPad T14' }
                Bios = [PSCustomObject]@{ SMBIOSBIOSVersion = '1.20'; SerialNumber = 'PF123456'; ReleaseDate = (Get-Date) }
                BaseBoard = [PSCustomObject]@{ Manufacturer = 'LENOVO'; Product = 'T14'; SerialNumber = 'L123' }
                DsregText = "AzureAdJoined : YES`nDomainJoined : NO`nEnterpriseJoined : NO`nMDMUrl : https://enrollment.manage.microsoft.com/enrollmentserver/discovery.svc`nTenantName : ContosoCorp"
                Activation = [PSCustomObject]@{ statusCode = 1; statusText = 'Licensed' }
                SecureBoot = 'Enabled'
                TpmInfo = [PSCustomObject]@{ present = $true; enabled = $true; version = '2.0'; source = 'mock' }
                BitLocker = @()
                Defender = [PSCustomObject]@{ antivirusEnabled = $true; realTimeEnabled = $true; tamperProtected = $true }
                WheaCount30d = 2
                KernelPower41Count30d = 0
                DisplayTdr4101Count30d = 1
                SmbiosType0 = $null; SmbiosType1 = $null; SmbiosType2 = $null
            }
            $res = Get-SystemAndSecurityInspection -MockData $mock
            $ids = @($res.findings | ForEach-Object { $_.id })
            Assert-True ($ids -contains 'SEC-MDM-ENROLLED') 'Active AzureAD/MDM enrollment must be flagged'
            Assert-True ($ids -contains 'STAB-WHEA-ERRORS') 'WHEA hardware errors must be flagged'
            Assert-True ($ids -contains 'STAB-GPU-TDR') 'GPU TDR 4101 must be flagged'

            # Canonical SHA-256 test
            $rep = [PSCustomObject]@{ session = [PSCustomObject]@{ id = 'abc' }; systemSecurity = $res }
            $rep = Add-ReportIntegrity -ReportObject $rep
            $origHash = $rep.integrity.canonicalSha256
            $rep.session.id = 'tampered'
            $newHash = Get-CanonicalSha256 (ConvertTo-CanonicalPayloadJson -ReportObject $rep)
            Assert-True ($origHash -ne $newHash) 'Editing payload must invalidate canonical SHA-256'
        }
    }
)

$passed = 0
$failed = 0
foreach ($t in $tests) {
    try {
        & $t.Run
        Write-Host "[PASS] $($t.Name)" -ForegroundColor Green
        $passed++
    }
    catch {
        Write-Host "[FAIL] $($t.Name): $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}

Write-Host "`nSpoofingDetection.Tests: $passed passed, $failed failed."
if ($failed -gt 0) { exit 1 }
exit 0
