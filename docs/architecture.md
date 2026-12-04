# Technical Architecture

## Design Goals
1. **Zero Runtime Dependencies:** Runs on stock Windows 10 and Windows 11 via Windows PowerShell 5.1+ and `.NET Framework 4.x`, compiling `src/Native/NativeBridge.cs` in-memory on demand.
2. **Source Independence:** Never rely on a single OS string for critical components. Cross-verify OS Registry/WMI against hardware/firmware primitives (`CPUID`, `RSMB` SMBIOS, `DXGI`, `PNPDeviceID`, Win32 IOCTLs).
3. **Graceful Degradation:** Run cleanly as a Standard User; enrich metrics when elevated or when optional tools (`LibreHardwareMonitorLib.dll`, `smartctl.exe`) are placed in `tools\`.
4. **Controlled Safety:** Stress tests are opt-in, cancellable, zero-write for storage, bounded for RAM, and thermally guarded via a dedicated 1Hz monitoring runspace.

## Data Flow

```text
Inspect-Device.ps1
  ├── NativeBridge.cs (Add-Type in-memory C# Win32 / CPUID / DXGI / D3D11 / IOCTL)
  ├── Hardware & Security Modules (Read-Only)
  │     ├── CpuInspector.psm1       (Registry64 + WMI + SMBIOS Type 4 + CPUID + Persistence Scan)
  │     ├── RamInspector.psm1       (SMBIOS Type 16/17 + WMI + GlobalMemoryStatusEx + CPU-DDR Check)
  │     ├── GpuInspector.psm1       (Win32_VideoController + DXGI + Registry64 + nvidia-smi)
  │     ├── StorageInspector.psm1   (Storage WMI + Win32_DiskDrive + SMART/NVMe IOCTLs + smartctl)
  │     ├── BatteryInspector.psm1   (powercfg /xml + root\WMI + Win32_Battery + History Cliffs)
  │     ├── SystemSecurity.psm1     (SMBIOS 0/1/2 + dsregcmd + tpmtool + NtQuerySystemInfo + Events)
  │     └── PeripheralsInspector.psm1 (EDID + EnumDisplaySettingsEx + netsh + BT LMP + PnP Errors)
  ├── Optional Stress & Sensor Engines
  │     ├── SensorEngine.psm1       (1Hz primary Runspace + non-blocking GPU PDH Runspace)
  │     └── StressEngine.psm1       (CPU, RAM, D3D11 GPU, Zero-Write Storage, Battery, Combined)
  └── ReportGenerator.psm1
        ├── Canonical SHA-256 (excludes integrity block)
        ├── DeviceInspection-<HOST>-<TIMESTAMP>.json
        └── Standalone offline HTML (CSS + JS + JSON + SHA-256 inlined)
```

## Provenance Classification Standard
- `verified`: Confirmed across independent hardware/firmware and OS layers (e.g., `CPUID` matches Registry & WMI).
- `measured`: Sampled dynamically from counters, sensors, or IOCTLs (e.g., clock speed, battery voltage, disk temp).
- `reported`: Read from a single OS/firmware/driver source without independent silicon cross-check (e.g., BIOS version string).
- `estimated`: Calculated or inferred from measurements/heuristics (e.g., battery wear %, single- vs multi-channel).
- `unavailable`: Hardware absent or required privilege/driver unavailable.
