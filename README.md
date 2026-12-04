# Windows Hardware Inspection, Verification & Stress Testing Utility (MVP)

A native Windows 10/11 diagnostic, anti-spoofing, and controlled stress-testing utility built specifically for **second-hand laptop and desktop buyers**.

> **Core Philosophy:** Never blindly trust a single OS display string, and never automatically declare a device "genuine" or "fake." Collect factual measurements across independent hardware, firmware, and OS layers, surface contradictions transparently, and give the buyer clear evidence to decide.

---

## The 5 Buyer Questions Answered

1. **What hardware is actually installed?** — Reads silicon `CPUID` + cache topology, raw `SMBIOS` tables (`RSMB`), 64-bit `DXGI` adapters, storage `PNPDeviceID`/IOCTL SMART, EDID monitor panels, and `powercfg` battery XML.
2. **Does it match what the seller claims?** — Cross-checks Windows Registry `ProcessorNameString` against hardware `CPUID`, checks microarchitecture generation vs. model name (Intel Gen 2–15 + AMD Zen 1–5 including Ryzen 7020/7030 naming), flags hacked/legacy PCI GPU donor IDs and Code 43 errors, and detects corporate **Autopilot / Intune MDM / Domain locks**.
3. **What is the health of each component?** — Decodes SATA/NVMe SMART health (even unprivileged behind Intel RST/VMD!), checks battery wear & historical capacity cliffs, audits Windows Device Manager error codes, and inspects 30-day `WHEA-Logger`, GPU `TDR 4101`, and `Kernel-Power 41` logs.
4. **Does it perform reliably under controlled load?** — Opt-in, cancellable, thermally guarded stress modes (`Quick`, `CPU`, `RAM`, `GPU` via native Direct3D 11 compute shader, **zero-write** `FILE_FLAG_NO_BUFFERING` physical `Storage` read benchmark, `Battery` drain observation, and `Combined` stability) with 1Hz time-series graphs.
5. **Are there warning signs to investigate?** — Ranks Critical, Warning, and Info findings with exact evidence and plain-English buyer guidance.

---

## Quick Start (Zero External Runtime Required)

Works natively on **Windows 10 and Windows 11** using built-in Windows PowerShell 5.1+ (no Python, Node.js, or internet connection required at runtime).

### One-Line Launch (PowerShell)
```powershell
irm https://raw.githubusercontent.com/DakshVerma11/ComputerInfoUtility/main/install.ps1 | iex
```

### Safer Download-and-Inspect Launch (Recommended)
```powershell
Invoke-WebRequest https://raw.githubusercontent.com/DakshVerma11/ComputerInfoUtility/main/install.ps1 -OutFile install.ps1
.\install.ps1 -InspectOnly
```

### Running from a Local / USB Copy
```powershell
# 1. Read-Only Hardware & Anti-Spoofing Inspection (Recommended First Step)
powershell -NoProfile -ExecutionPolicy Bypass -File .\Inspect-Device.ps1

# 2. Interactive Menu (choose Read-Only, Quick ~3m Stress, or Individual Component Tests)
powershell -NoProfile -ExecutionPolicy Bypass -File .\Inspect-Device.ps1 -Interactive

# 3. Quick Inspection + Controlled Stress Test (default 3 min; override with -DurationSeconds)
powershell -NoProfile -ExecutionPolicy Bypass -File .\Inspect-Device.ps1 -StressMode Quick

# 4. Serve Dashboard over 127.0.0.1 (required by browsers for WebRTC Camera & Microphone live preview)
powershell -NoProfile -ExecutionPolicy Bypass -File .\Inspect-Device.ps1 -ServeDashboard
```

### CLI Options (`Inspect-Device.ps1`)
- `-StressMode`: `None` (default, read-only), `Quick`, `CPU`, `RAM`, `GPU`, `Storage`, `Battery`, `Combined`
- `-DurationSeconds <int>`: Override default test duration (Quick defaults to `180s`, Combined `240s`, individual `60s`–`180s`)
- `-OutputDir <path>`: Output folder for `.json` and standalone `.html` reports (defaults to `.\reports`)
- `-ServeDashboard`: Starts a local `127.0.0.1` loopback HTTP server so Camera/Microphone WebRTC checks work cleanly
- `-NoBrowser`: Suppresses auto-opening the HTML report

---

## Architecture & Provenance Model

Every reported metric uses a structured provenance envelope:
```json
{
  "value": "...",
  "unit": "...",
  "source": "CPUID (0x80000002..4) + Registry + WMI + SMBIOS",
  "method": "NativeBridge CPUID + CrossCheck",
  "classification": "verified | measured | reported | estimated | unavailable",
  "confidence": "high | medium | low | none",
  "status": "normal | warning | error | unavailable",
  "crossChecks": []
}
```

- **`src/Native/NativeBridge.cs`**: Compiled in-memory C# bridge (`CPUID`, `GetLogicalProcessorInformationEx`, `GetSystemFirmwareTable('RSMB')`, `DXGI`, `NtQuerySystemInformation(103)`, `EnumDisplaySettingsEx`, Win32 SMART IOCTLs, zero-write disk reads, CPU/RAM/D3D11 GPU workloads).
- **`src/Modules/`**: Modular collectors (`Core`, `CpuInspector`, `RamInspector`, `GpuInspector`, `StorageInspector`, `BatteryInspector`, `SystemSecurity`, `PeripheralsInspector`, `SensorEngine`, `StressEngine`, `ReportGenerator`).
- **`dashboard/`**: Self-contained offline HTML5/CSS/JS dashboard with pure-JS SHA-256 verification, hoverable SVG charts, and interactive Display Dead-Pixel, Keyboard Chatter, Speaker Stereo, and Camera/Mic tests.

See [docs/architecture.md](docs/architecture.md), [docs/hardware-trust-and-spoofing.md](docs/hardware-trust-and-spoofing.md), and [docs/installation-and-deployment.md](docs/installation-and-deployment.md).

---

## Privilege Disclosure & Known Limitations

- **Standard User Mode (Default):** Works without Administrator privileges for CPUID spoofing checks, RAM/SMBIOS, DXGI GPUs, unprivileged SMART (ATA/RST and NVMe Log Page `0x02` where permitted), `powercfg` battery reports, `dsregcmd` MDM checks, `tpmtool`, `NtQuerySystemInformation` test-signing checks, and native CPU/RAM/D3D11/Storage-Read stress tests.
- **Administrator Privileges:** Required for `Get-BitLockerVolume`, `Confirm-SecureBootUEFI`, `Get-Tpm`, `Get-StorageReliabilityCounter`, and optional `tools\LibreHardwareMonitorLib.dll` (CPU temperature / Fan RPM sensors).
- **Sensor Availability:** If CPU/GPU temperature or Fan RPM sensors are unavailable (non-Admin or no kernel sensor driver), the utility **explicitly reports `Unavailable`** and **never fabricates readings**.
- **Trust Boundary:** Local SHA-256 digests detect post-generation edits to the JSON/HTML report. They cannot prove that the seller's OS kernel or UEFI firmware was uncompromised prior to running the tool—always cross-check serial numbers in BIOS setup and physically on the chassis, and run from a trusted USB drive when possible.

---

## Running Automated Tests

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-AllTests.ps1
```
Runs `SpoofingDetection.Tests.ps1`, `Regression.Tests.ps1`, and `EndToEnd.Tests.ps1` (including a live Quick Stress run and embedded HTML SHA-256 verification).
