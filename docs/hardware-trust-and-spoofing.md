# Hardware Trust, Spoofing Techniques & Threat Model

## What Second-Hand Sellers & Scammers Manipulate — and How This Utility Detects It

| Manipulation Technique | How It Tricks Basic Tools | How This Utility Detects / Surfaces It |
| :--- | :--- | :--- |
| **Registry `ProcessorNameString` Spoof** | Windows *About*, *Task Manager*, and `dxdiag` read `HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0..N`, showing e.g. `Core i9-13900H` on an old CPU. | `CpuInspector.psm1` executes raw `CPUID` (`0x80000002..4` & `0x1`) via `NativeBridge.cs` and flags `CPU-SPOOF-BRAND-MISMATCH`, `CPU-REG-CORE-MISMATCH`, and `CPU-GEN-CPUID-MISMATCH`. |
| **Persistent Spoof Scripts** | Scheduled Task, `Run` key, WMI `CommandLineEventConsumer`, Service, or Startup script re-applies fake Registry strings after reboot (often Base64 `-enc`). | `Find-SuspiciousCpuSpoofPersistence` inspects all of these locations and decodes `-e`/`-enc` Base64 payloads (`CPU-SPOOF-PERSISTENCE`). |
| **Counterfeit / Flashed GPUs** | Older Fermi/Kepler chips (`DEV_0F02`, etc.) flashed with fake VBIOS strings and forced via modded/test-signed drivers. | `GpuInspector.psm1` + `SystemSecurity.psm1` cross-check PCI `VEN_xxxx`/`DEV_xxxx`/`SUBSYS_00000000`, flag `ErrorCode 43`, check `DXGI` vs `qwMemorySize`, and detect Test-Signing mode via `NtQuerySystemInformation(103)` without Admin. |
| **Virtual Machine Presentation** | Running Windows inside a VM with customized CPU/disk/model strings. | `NativeBridge.cs` inspects `CPUID 0x1 ECX[31]`, `0x40000000`, and `0x40000003` (`IsHyperVRootPartition`) plus system model (`CPU-VM-GUEST`), separating Hyper-V guests from benign Win 11 VBS hosts. |
| **Corporate MDM / Autopilot Lock** | Stolen or un-decommissioned company laptops re-enroll into Intune/Entra ID after wipe. | `dsregcmd /status` reveals active `AzureAdJoined`, `DomainJoined`, `EnterpriseJoined`, and `MDMUrl` (`SEC-MDM-ENROLLED`). |
| **Failing / Swapped Storage & Battery** | Bad sectors hidden by quick OS format, or swapped worn batteries/drives. | Decodes SMART `0x05`, `0xC5`, `0xC6`, `0xBF`, `0x09` POH divergence across drives, and `powercfg` XML `<HistoryEntry>` battery capacity cliffs. |

---

## Honest Limitations (What Software Alone Cannot Guarantee)

1. **Freshly Wiped Autopilot OOBE:** If a laptop was wiped offline and hasn't connected to Wi-Fi yet, `dsregcmd /status` can report `NO` even though its hardware hash is enrolled in Microsoft Autopilot. Always complete Windows setup on Wi-Fi before finalizing purchase.
2. **Kernel Rootkits / Compromised OS:** If the seller controls the booted Windows OS and installs a kernel driver or hypervisor hooking `CPUID` or `GetSystemFirmwareTable`, any user-mode Windows utility can be deceived. **Best Practice:** Run the utility from your own verified USB drive (or inspect on a freshly installed Windows / BIOS setup screen).
3. **Fake-Capacity USB/SSD Wrap-Around:** A 100% read-only utility cannot detect a counterfeit SSD whose controller wraps writes at 64 GB without writing across the full drive capacity (use a dedicated tool like `ValiDrive` or `H2testw` on spare non-OS drives if counterfeit capacity is suspected).
4. **Physical Inspection Still Mandatory:** Software cannot inspect screen hinges, liquid-spill corrosion, cracked ports, keyboard feel, or swollen batteries—use the Interactive Buyer Tests tab and physical inspection checklist together.
