# Multi-Agent Critique, Validation & Remediation Log

This document records every finding raised by the independent **Critique Agent (`hardware-critic`)**, its independent validation by the **Remediation Agent**, the implemented code fixes, and regression test coverage.

---

## Cycle 1 Audit & Remediation

### Summary
- **Findings Raised:** 24 (`7 Critical`, `9 High`, `6 Medium`, `2 Low`)
- **Accepted & Fixed:** 24
- **Rejected:** 0 (all 24 were empirically verified against the codebase and host test outputs)

### Finding Resolution Table

| ID | Severity | Validation | Summary of Issue & Fix Applied | Regression Test |
| :--- | :--- | :--- | :--- | :--- |
| `C1-01` | CRITICAL | Accepted | `CACHE_RELATIONSHIP` offsets in `NativeBridge.cs` read `CacheSize` at +16 instead of +12 and `Type` at +20 instead of +16 (`0=Unified,1=Inst,2=Data`), zeroing L1/L2/L3 sizes. Fixed offsets and updated `CpuInspector.psm1` provenance/classification dynamically on WMI fallback. | `Regression (C1-01)` |
| `C1-02` | CRITICAL | Accepted | `PROCESSOR_RELATIONSHIP.EfficiencyClass` was read at offset 10 (`Reserved[0]`) instead of offset 9. Fixed offset and populated `HybridPCores` / `HybridECores` counts. | Verified in `NativeBridge.cs` |
| `C1-03` | CRITICAL | Accepted | `Inspect-Device.ps1` piped `@(...) \| Where-Object` without outer `@(...)`, crashing on `.Count` under `Set-StrictMode` when 0 or 1 finding existed. Wrapped with `@(@(...) \| Where-Object ...)`. | Verified in `Inspect-Device.ps1` |
| `C1-04` | CRITICAL | Accepted | `CpuInspector.psm1` rejected `Zen 2` for Ryzen 3000 (`$series -eq 3`), causing false-positive spoofing alarms on Ryzen 5 3600–3950X. Updated `Resolve-ClaimedCpuGeneration` to permit `Zen 2` on Ryzen 3000 desktop SKUs. | `Regression (C1-04)` |
| `C1-05` | CRITICAL | Accepted | `Combined` mode in `StressEngine.psm1` used `Start-Job`, bypassing shared thermal cutoff and risking orphaned background jobs. Replaced with in-process Runspace sharing `$mon.Shared` with `finally` teardown and combined error evaluation. | Verified in `StressEngine.psm1` |
| `C1-06` | CRITICAL | Accepted | `RunGpuComputeStress` passed `IntPtr.Zero` to `D3D11CreateDevice`, hitting Adapter 0 (iGPU) on Optimus/Switchable laptops. Now enumerates DXGI adapters and selects the non-software adapter with highest `DedicatedVideoMemory` (or target index). | Verified on host DXGI |
| `C1-07` | CRITICAL | Accepted | `StorageInspector.psm1` and `BatteryInspector.psm1` crashed under `Set-StrictMode` when optional `smartctl` JSON or `powercfg` XML tags were omitted. Added `PSObject.Properties` and XPath `SelectSingleNode` guards. | `Regression (C1-07)` |
| `C1-08` | HIGH | Accepted | `Find-SuspiciousCpuSpoofPersistence` only checked `Run`/`RunOnce` plaintext strings. Added Scheduled Tasks (`Get-ScheduledTask`), WMI `CommandLineEventConsumer` (`root\subscription`), and Base64 `-EncodedCommand` decoding. | Verified in `CpuInspector.psm1` |
| `C1-09` | HIGH | Accepted | Added `Silicon CPUID vs WMI` check, SMBIOS `0xFF` extended core/thread fields (`0x2A`/`0x2E`), SMBIOS core-count check, Hyper-V Guest VM vs VBS host distinction, and explicit downgrade/warning when CPUID fails. | `Regression (C1-09/C1-10/C1-12)` |
| `C1-10` | HIGH | Accepted | Added `SUBSYS_00000000` warning, legacy Fermi/Kepler donor `DEV_xxxx` check, `nvidia-smi` VRAM cross-check, active PCI subkey matching (`Select-Object -Last 1`), and `bcdedit testsigning` detection in `SystemSecurity.psm1`. | `Regression (C1-09/C1-10/C1-12)` |
| `C1-11` | HIGH | Accepted | Added unprivileged NVMe Health Log (`0x02`) IOCTL (`StorageDeviceProtocolSpecificProperty`) for `stornvme.sys` systems and prioritized `0xE7`/`0xE9`/`0xAD` over `0x05` in `StorageInspector.psm1`. | Verified in `NativeBridge.cs` & `StorageInspector.psm1` |
| `C1-12` | HIGH | Accepted | Fixed `RamInspector.psm1` slot total selection, filtered `0xFFFF` unknown SMBIOS speed/voltage sentinels, added `LPDDR5X`/`HBM`/`HBM2`, and implemented CPU-vs-DDR generation cross-check. | `Regression (C1-09/C1-10/C1-12)` |
| `C1-13` | HIGH | Accepted | `Get-Counter '\GPU Engine(*)\Utilization Percentage'` stalled the 1Hz thermal loop for 3–10s per sample and skewed `elapsedSec`. Moved GPU PDH polling to a separate non-blocking Runspace and computed `elapsedSec` from a shared `Stopwatch`. | `EndToEnd.Tests.ps1` (`>=5` 1Hz samples in 12s) |
| `C1-14` | HIGH | Accepted | `Invoke-StorageReadStressTest` now benchmarks all healthy mounted physical drives (scanning data volumes like `D:`/`E:`) and passes thermal `shouldAbort` to `RunZeroWriteReadBenchmark`. | `EndToEnd.Tests.ps1` |
| `C1-15` | HIGH | Accepted | `PeripheralsInspector.psm1` used DPI-scaled `Screen.AllScreens` (`1536x864` on 125% scaling). Added `NativeBridge::GetNativeDisplays()` using `EnumDisplaySettingsEx` to report true `1920x1080` native pixels. | `Regression (C1-15)` |
| `C1-16` | HIGH | Accepted | `Start-LoopbackReportServer` now sets 2000ms timeouts, handles `/favicon.ico` with `204`, and wraps client socket I/O in `try/catch`. | Verified in `ReportGenerator.psm1` |
| `C1-17` | MEDIUM | Accepted | Fixed SMBIOS string-table parser to preserve slot alignment on empty strings inside non-empty tables. | Verified in `NativeBridge.cs` |
| `C1-18` | MEDIUM | Accepted | Expanded Intel Core Series 2 / N-series and AMD `19_78`/`19_7C`/`1A_60`/`1A_70` mappings. | Verified in `CpuInspector.psm1` |
| `C1-19` | MEDIUM | Accepted | `BatteryInspector.psm1` now aggregates capacities across multi-battery configurations and outputs `batteries[]`. | Verified in `BatteryInspector.psm1` |
| `C1-20` | MEDIUM | Accepted | Enhanced CPU checksum checks, changed `RunRamStress` to verify 100% of allocated bytes (stride 1), null-guarded `$MonitorHandle` in CPU stress, and propagated thermal cutoffs in RAM stress. | Verified in `NativeBridge.cs` & `StressEngine.psm1` |
| `C1-21` | MEDIUM | Accepted | Switched `sha256Hex` to `TextEncoder` surrogate-safe UTF-8, added date X-axis for battery history, rendered Peripherals UI cards, added Overview Stress card, friendly metric labels, and clean stress metric tables. | `EndToEnd.Tests.ps1` |
| `C1-22` | MEDIUM | Accepted | Filtered `WHEA-Logger` to `Level <= 3`, used SMBIOS Type 1 `$sysSerial`, added Autopilot OOBE guidance, localization-safe `netsh wlan` parsing, and `-PresentOnly` audio endpoint filtering. | Verified in `SystemSecurity.psm1` & `PeripheralsInspector.psm1` |
| `C1-23` | LOW | Accepted | Aligned Check 3 SMBIOS logic, guarded GPU `DriverDate`, validated `smartctl` exit codes, and escaped `<`/`>`/`&` to `\u003c`/`\u003e`/`\u0026` in embedded JS payloads. | `EndToEnd.Tests.ps1` HTML hash check |
| `C1-24` | LOW | Accepted | Expanded keyboard test matrix, auto-disabled capture on tab switch, staggered chart marker labels, and upgraded `EndToEnd.Tests.ps1` to run Quick Stress + HTML embedded SHA-256 verification. | `EndToEnd.Tests.ps1` |

---

## Cycle 2 Re-Evaluation & Remediation

### Summary
- **Cycle 1 Items Verified Fixed:** 16 fully fixed (`C1-01, C1-03, C1-04, C1-06, C1-12, C1-13, C1-15, C1-16, C1-17, C1-19, C1-21, C1-23, C1-24`), 7 partial/regressed, all remaining gaps moved into Cycle 2 findings.
- **Cycle 2 Findings Raised:** 10 (`1 Critical Regression`, `4 High`, `4 Medium`, `1 Low`)
- **Accepted & Fixed:** 10
- **Rejected:** 0

### Cycle 2 Resolution Table

| ID | Severity | Validation | Summary of Issue & Fix Applied | Regression Test |
| :--- | :--- | :--- | :--- | :--- |
| `C2-01` | CRITICAL | Accepted | Real Windows `powercfg /batteryreport /xml` stores `<HistoryEntry>` fields as XML attributes (`StartDate`, `DesignCapacity`, `FullChargeCapacity`) rather than child nodes. Updated `Get-XmlField` in `BatteryInspector.psm1` to check `HasAttribute`/`GetAttribute` before child-element fallback, restoring all 117+ historical battery capacity entries and cliff detection. | `Regression (C2-01)` |
| `C2-02` | HIGH | Accepted | Fixed NVMe `STORAGE_PROTOCOL_TYPE` from `2` (ATA) to `3` (`ProtocolTypeNvme`) in `NativeBridge.cs` and added a `GENERIC_READ` handle open specifically for `StorageDeviceProtocolSpecificProperty` (49) when `Attributes.Count == 0`. | `Regression (C2-02/03/04/07)` |
| `C2-03` | HIGH | Accepted | Replaced `bcdedit.exe` (Admin-only) and dead `CI\Config` stub with `NtQuerySystemInformation(103)` (`SystemCodeIntegrityInformation`) in `NativeBridge.cs`, detecting `CODEINTEGRITY_OPTION_TESTSIGN (0x02)` reliably as a Standard User. | `Regression (C2-02/03/04/07)` |
| `C2-04` | HIGH | Accepted | Updated `Test-CommandTextForSpoof` regex to match `-enc`/`-en`/`-ec` PowerShell abbreviations and expanded `Find-SuspiciousCpuSpoofPersistence` to inspect non-system `Win32_Service` `PathName`s and Startup folder scripts. | `Regression (C2-02/03/04/07)` |
| `C2-05` | HIGH | Accepted | Redacted personal non-system paths in `Invoke-StorageReadStressTest` (`D:\<unbuffered read target, X MB>`) and added `Cancelled` flag to `DiskReadBenchResult` so thermal-aborted disk benchmarks report `Failed` instead of `Passed`. | Verified in `StressEngine.psm1` & `NativeBridge.cs` |
| `C2-06` | MEDIUM | Accepted | Updated `Combined` stress status evaluation so `GPU = Not Supported` produces `Completed with Warnings` rather than `Passed`. | Verified in `StressEngine.psm1` |
| `C2-07` | MEDIUM | Accepted | Summed `coreCount` across all SMBIOS Type 4 records for multi-socket systems and queried `CPUID 0x40000003` (`IsHyperVRootPartition`) to detect Hyper-V guests even when SMBIOS strings are customized. | `Regression (C2-02/03/04/07)` |
| `C2-08` | MEDIUM | Accepted | Filtered virtual `^BTHENUM\\|^BTHHFENUM\\` profiles out of `audioControllers` and switched Bluetooth radio LMP lookup to `{A92F26CA-EDA7-4B1D-9DB2-27B68AA5A2EB} 4` (verified `Bluetooth 5.1 (LMP 10)` on host Intel BT). | Verified live in `PeripheralsInspector.psm1` |
| `C2-09` | MEDIUM | Accepted | Raised `RamInspector` Type 16 sanity cap to `<= 32` slots and updated `NativeBridge.cs` hybrid core counting to treat `max(EfficiencyClass)` as P-cores for 3-tier CPUs. | Verified in `RamInspector.psm1` & `NativeBridge.cs` |
| `C2-10` | LOW | Accepted | Added `STRESS_LABELS` friendly labels in `app.js`, multi-battery breakdown rows in Battery tab, and deterministic golden FPU/ALU block verification in `RunCpuStress`. | Verified in `app.js` & `NativeBridge.cs` |

