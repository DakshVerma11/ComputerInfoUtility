# Installation, Verification & GitHub Deployment Guide

## Recommended Safe Execution (Avoid Blind `irm | iex`)

Piping an unverified remote URL directly into `Invoke-Expression` (`irm ... | iex`) executes whatever code is served at that instant without allowing you to inspect or verify its hash.

Instead, follow one of these safer workflows:

### Option A: USB Portable Folder (Best for Second-Hand Meetups)
1. Download the release ZIP from GitHub Releases on your own trusted PC.
2. Verify its SHA-256 against `SHA256SUMS.txt`:
   ```powershell
   Get-FileHash .\DeviceInspector-v0.1.0.zip -Algorithm SHA256
   ```
3. Extract onto a USB flash drive and plug it into the seller's laptop:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File E:\DeviceInspector\Inspect-Device.ps1 -Interactive
   ```

### Option B: Verified Downloader (`install.ps1`)
Download `install.ps1`, inspect it, and run with `-InspectOnly` (or `-ExpectedSha256` for pinned releases):
```powershell
Invoke-WebRequest https://raw.githubusercontent.com/DakshVerma11/ComputerInfoUtility/main/install.ps1 -OutFile install.ps1
.\install.ps1 -InspectOnly
```

Or launch directly:
```powershell
irm https://raw.githubusercontent.com/DakshVerma11/ComputerInfoUtility/main/install.ps1 | iex
```

---

## Optional Third-Party Tools (`tools\`)
The utility works 100% out of the box with zero third-party binaries. For deeper sensor/SMART coverage when running as **Administrator**, you may optionally place:
- `tools\LibreHardwareMonitorLib.dll` (MPL 2.0) — adds CPU/GPU/motherboard temperatures and Fan RPMs.
- `tools\smartctl.exe` (GPLv2, from smartmontools) — adds full vendor-specific NVMe/SATA SMART decoding.

---

## GitHub Repository, Releases & Pages Setup

1. **Initialize & Push Repository:**
   ```bash
   git init
   git add .
   git commit -m "Initial MVP release"
   git branch -M main
   git remote add origin https://github.com/DakshVerma11/ComputerInfoUtility.git
   git push -u origin main
   ```
2. **Create Versioned Release Archive & Checksums:**
   ```powershell
   Compress-Archive -Path Inspect-Device.ps1,install.ps1,LICENSE,README.md,src,dashboard,docs,tests -DestinationPath DeviceInspector-v0.1.0.zip -Force
   $h = (Get-FileHash DeviceInspector-v0.1.0.zip -Algorithm SHA256).Hash.ToLowerInvariant()
   "$h  DeviceInspector-v0.1.0.zip" | Out-File -Encoding ascii SHA256SUMS.txt
   ```
   Upload `DeviceInspector-v0.1.0.zip` and `SHA256SUMS.txt` to a GitHub Release tagged `v0.1.0`.
3. **GitHub Pages Documentation:**
   In GitHub **Settings -> Pages**, publish from `main` branch (`/docs` folder or root) to serve project documentation cleanly.
