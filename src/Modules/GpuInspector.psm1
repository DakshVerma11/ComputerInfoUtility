Set-StrictMode -Version Latest

function Convert-RegBinaryOrString {
    param($Val)
    if ($null -eq $Val) { return $null }
    if ($Val -is [byte[]]) {
        return ([System.Text.Encoding]::Unicode.GetString($Val)).TrimEnd("`0").Trim()
    }
    return ([string]$Val).Trim()
}

function Get-VendorNameFromPciHex {
    param([string]$VenHex)
    if ([string]::IsNullOrWhiteSpace($VenHex)) { return 'Unknown' }
    switch ($VenHex.ToUpperInvariant()) {
        '10DE' { return 'NVIDIA' }
        '1002' { return 'AMD' }
        '8086' { return 'Intel' }
        '1414' { return 'Microsoft' }
        '15AD' { return 'VMware' }
        '1234' { return 'QEMU/Bochs' }
        '80EE' { return 'VirtualBox' }
        default { return "PCI Vendor 0x$VenHex" }
    }
}

function Get-GpuInspection {
    param(
        $MockData = $null
    )

    $findings = New-Object System.Collections.ArrayList

    if ($null -ne $MockData) {
        $wmiGpus = @($MockData.WmiGpus | Where-Object { $null -ne $_ })
        $dxgiList = @($MockData.DxgiAdapters | Where-Object { $null -ne $_ })
        $regClasses = @($MockData.RegistryDisplayClasses | Where-Object { $null -ne $_ })
        $pnpErrors = @($MockData.PnpDisplayDevices | Where-Object { $null -ne $_ })
        $nvidiaSmi = @()
        if ($MockData.PSObject.Properties['NvidiaSmi'] -and $null -ne $MockData.NvidiaSmi) {
            $nvidiaSmi = @($MockData.NvidiaSmi | Where-Object { $null -ne $_ })
        }
    }
    else {
        $wmiGpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                Name              = $_.Name
                PNPDeviceID       = $_.PNPDeviceID
                AdapterRAMBytes   = $_.AdapterRAM
                DriverVersion     = $_.DriverVersion
                DriverDate        = $_.DriverDate
                VideoProcessor    = $_.VideoProcessor
                CurrentResX       = $_.CurrentHorizontalResolution
                CurrentResY       = $_.CurrentVerticalResolution
                CurrentRefreshHz  = $_.CurrentRefreshRate
                Status            = $_.Status
                ErrorCode         = $_.ConfigManagerErrorCode
            }
        })
        $dxgiList = @([DeviceInspector.NativeBridge]::GetDxgiAdapters())

        $regList = New-Object System.Collections.ArrayList
        $dispBase = Get-Registry64Key -SubKeyPath 'SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        if ($null -ne $dispBase) {
            try {
                foreach ($subName in ($dispBase.GetSubKeyNames() | Where-Object { $_ -match '^\d{4}$' })) {
                    $sub = $dispBase.OpenSubKey($subName)
                    if ($null -ne $sub) {
                        try {
                            $desc = Convert-RegBinaryOrString $sub.GetValue('DriverDesc', $null)
                            if ([string]::IsNullOrWhiteSpace($desc)) { continue }
                            [void]$regList.Add([PSCustomObject]@{
                                subKey           = $subName
                                driverDesc       = $desc
                                matchingDeviceId = Convert-RegBinaryOrString $sub.GetValue('MatchingDeviceId', $null)
                                providerName     = Convert-RegBinaryOrString $sub.GetValue('ProviderName', $null)
                                driverVersion    = Convert-RegBinaryOrString $sub.GetValue('DriverVersion', $null)
                                driverDate       = Convert-RegBinaryOrString $sub.GetValue('DriverDate', $null)
                                qwMemorySize     = $sub.GetValue('HardwareInformation.qwMemorySize', $null)
                                chipType         = Convert-RegBinaryOrString $sub.GetValue('HardwareInformation.ChipType', $null)
                                biosString       = Convert-RegBinaryOrString $sub.GetValue('HardwareInformation.BiosString', $null)
                            })
                        }
                        finally { $sub.Close() }
                    }
                }
            }
            finally { $dispBase.Close() }
        }
        $regClasses = $regList.ToArray()

        $pnpErrors = @(Get-PnpDevice -Class Display -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                FriendlyName = $_.FriendlyName
                InstanceId   = $_.InstanceId
                Status       = $_.Status
                ProblemCode  = $_.Problem
            }
        })

        $nvidiaSmi = @()
        $nvPath = $null
        $cmd = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
        if ($cmd) { $nvPath = $cmd.Source }
        elseif (Test-Path "$env:WINDIR\System32\nvidia-smi.exe") { $nvPath = "$env:WINDIR\System32\nvidia-smi.exe" }
        if ($nvPath) {
            try {
                $csv = & $nvPath --query-gpu=name,pci.device_id,vbios_version,memory.total,temperature.gpu,driver_version --format=csv,noheader,nounits 2>$null
                if ($LASTEXITCODE -eq 0 -and $csv) {
                    $nvidiaSmi = @($csv | ForEach-Object {
                        $parts = $_ -split ',\s*'
                        if ($parts.Count -ge 6) {
                            [PSCustomObject]@{
                                name        = $parts[0].Trim()
                                pciDeviceId = $parts[1].Trim()
                                vbios       = $parts[2].Trim()
                                vramMB      = [int]$parts[3]
                                tempC       = [int]$parts[4]
                                driver      = $parts[5].Trim()
                            }
                        }
                    })
                }
            }
            catch { }
        }
    }

    $hardwareGpus = New-Object System.Collections.ArrayList
    $virtualAdapters = New-Object System.Collections.ArrayList

    foreach ($w in $wmiGpus) {
        $pnp = [string]$w.PNPDeviceID
        $isPci = ($pnp -match '^PCI\\')
        $venHex = $null; $devHex = $null; $subSys = $null
        if ($pnp -match 'VEN_([0-9A-Fa-f]{4})&DEV_([0-9A-Fa-f]{4})') {
            $venHex = $Matches[1].ToUpperInvariant()
            $devHex = $Matches[2].ToUpperInvariant()
        }
        if ($pnp -match 'SUBSYS_([0-9A-Fa-f]{8})') {
            $subSys = $Matches[1].ToUpperInvariant()
        }

        if (-not $isPci) {
            [void]$virtualAdapters.Add([PSCustomObject]@{
                name          = $w.Name
                pnpDeviceId   = $pnp
                driverVersion = $w.DriverVersion
                status        = $w.Status
                reason        = 'Non-PCI display device (virtual/remote/software adapter)'
            })
            continue
        }

        # Match DXGI adapter by VendorHex + DeviceHex
        $dxgiMatch = $dxgiList | Where-Object { (-not $_.IsSoftware) -and $_.VendorHex -eq $venHex -and $_.DeviceHex -eq $devHex } | Select-Object -First 1
        # Match Registry class entry (prefer matchingDeviceId over driverDesc to avoid historical inactive keys)
        $regMatch = $regClasses | Where-Object { $_.matchingDeviceId -and $_.matchingDeviceId -match "VEN_$venHex&DEV_$devHex" } | Select-Object -Last 1
        if (-not $regMatch) {
            $regMatch = $regClasses | Where-Object { $_.driverDesc -eq $w.Name } | Select-Object -Last 1
        }

        $dxgiDedMB = if ($dxgiMatch) { [math]::Round($dxgiMatch.DedicatedVideoMemoryBytes / 1MB, 0) } else { $null }
        $dxgiSharedMB = if ($dxgiMatch) { [math]::Round($dxgiMatch.SharedSystemMemoryBytes / 1MB, 0) } else { $null }
        $regQwMB = if ($regMatch -and $null -ne $regMatch.qwMemorySize) { [math]::Round([uint64]$regMatch.qwMemorySize / 1MB, 0) } else { $null }
        $wmiRamMB = if ($null -ne $w.AdapterRAMBytes) { [math]::Round([uint64]$w.AdapterRAMBytes / 1MB, 0) } else { $null }

        $bestVramMB = if ($null -ne $dxgiDedMB -and $dxgiDedMB -gt 0) { $dxgiDedMB } elseif ($null -ne $regQwMB -and $regQwMB -gt 0) { $regQwMB } else { $wmiRamMB }
        $vramSource = if ($null -ne $dxgiDedMB) { 'DXGI DedicatedVideoMemory (64-bit)' } elseif ($null -ne $regQwMB) { 'Registry qwMemorySize (64-bit)' } else { 'Win32_VideoController.AdapterRAM (32-bit capped)' }

        $pciVendorName = Get-VendorNameFromPciHex $venHex
        $gpuChecks = New-Object System.Collections.ArrayList
        $gpuStatus = 'normal'

        # Check 1: Error Code 43 or Device Manager Problem (Classic Fake/Flashed GPU & Failed VRAM symptom)
        if ($w.ErrorCode -and [int]$w.ErrorCode -ne 0) {
            $gpuStatus = 'error'
            $sev = if ([int]$w.ErrorCode -eq 43) { 'critical' } else { 'warning' }
            [void]$findings.Add((New-Finding -Id "GPU-ERR-$($w.ErrorCode)" -Severity $sev -Category 'GPU' `
                -Title "GPU Device Manager Error Code $($w.ErrorCode) on $($w.Name)" `
                -Summary "Windows stopped or flagged '$($w.Name)' with ConfigManagerErrorCode $($w.ErrorCode)." `
                -Evidence @("PNPDeviceID: $pnp", "Status: $($w.Status)", "ErrorCode: $($w.ErrorCode)") `
                -BuyerGuidance $(if ([int]$w.ErrorCode -eq 43) { 'Code 43 is a top warning sign of failing GPU solder/VRAM OR a flashed counterfeit VBIOS rejected by official drivers.' } else { 'Reinstall official GPU drivers and verify GPU passes stress testing.' })))
        }
        [void]$gpuChecks.Add([PSCustomObject]@{ check = 'Device Manager Status'; passed = (-not $w.ErrorCode -or [int]$w.ErrorCode -eq 0); details = "Status=$($w.Status), ErrorCode=$($w.ErrorCode)" })

        # Check 2: Vendor ID vs Name consistency
        $vendorMismatch = $false
        if ($venHex -eq '10DE' -and $w.Name -notmatch 'NVIDIA|GeForce|Quadro|RTX|GTX|GT\s|Tesla|NVS') { $vendorMismatch = $true }
        elseif ($venHex -eq '1002' -and $w.Name -notmatch 'AMD|Radeon|ATI|FirePro') { $vendorMismatch = $true }
        elseif ($venHex -eq '8086' -and $w.Name -notmatch 'Intel|UHD|HD Graphics|Iris|Arc') { $vendorMismatch = $true }
        if ($vendorMismatch) {
            $gpuStatus = 'error'
            [void]$findings.Add((New-Finding -Id 'GPU-VENDOR-MISMATCH' -Severity 'critical' -Category 'GPU' `
                -Title "GPU PCI Vendor ($pciVendorName) Contradicts Display Name ($($w.Name))" `
                -Summary "PCI Vendor ID 0x$venHex belongs to $pciVendorName, which contradicts '$($w.Name)'." `
                -Evidence @("PNPDeviceID: $pnp", "Reported Name: $($w.Name)") `
                -BuyerGuidance 'Strong sign of hacked INF driver or spoofed GPU strings.'))
        }
        [void]$gpuChecks.Add([PSCustomObject]@{ check = 'PCI Vendor vs Display Name'; passed = (-not $vendorMismatch); details = "PCI=0x$venHex ($pciVendorName)" })

        # Check 2b: Fake/Flash GPU heuristics (SUBSYS_00000000 on discrete PCI GPU, legacy Fermi/Kepler donor DEV IDs claiming modern RTX/GTX)
        if ($subSys -eq '00000000' -and $venHex -in @('10DE', '1002')) {
            if ($gpuStatus -eq 'normal') { $gpuStatus = 'warning' }
            [void]$findings.Add((New-Finding -Id 'GPU-SUBSYS-ZERO' -Severity 'warning' -Category 'GPU' `
                -Title "Discrete GPU Reports Blank SubVendor/SubSystem ID (SUBSYS_00000000) on $($w.Name)" `
                -Summary "A genuine OEM/AIB discrete card normally programs a SubVendor ID (ASUS/MSI/Gigabyte/Dell/etc.). SUBSYS_00000000 is common on flashed counterfeit or generic engineering VBIOS." `
                -Evidence @("PNPDeviceID: $pnp") `
                -BuyerGuidance 'Verify GPU die & ROP/Shader specs with GPU-Z Lookup before purchasing.'))
        }
        # Known legacy NVIDIA Fermi/Kepler donor device IDs often flashed as GTX 1050/1060/RTX
        $legacyDonorDevs = @('0DC4', '0F00', '0F02', '1040', '104A', '1245', '1287', '128B')
        if ($venHex -eq '10DE' -and ($legacyDonorDevs -contains $devHex) -and $w.Name -match 'GTX\s*(9|10|16)|RTX') {
            $gpuStatus = 'error'
            [void]$findings.Add((New-Finding -Id 'GPU-LEGACY-DONOR-ID' -Severity 'critical' -Category 'GPU' `
                -Title "Legacy GPU Silicon ID (DEV_$devHex) Disguised as Modern Card ($($w.Name))" `
                -Summary "PCI Device ID 0x$devHex corresponds to an older Fermi/Kepler GPU (e.g. GTS 450 / GT 630 / GT 730) commonly re-flashed as '$($w.Name)'." `
                -Evidence @("PNPDeviceID: $pnp", "Reported Name: $($w.Name)") `
                -BuyerGuidance 'Strong indicator of a counterfeit flashed GPU.'))
        }

        # Check 3: Discrete GPU VRAM consistency (DXGI vs Registry qwMemorySize & nvidia-smi)
        if ($null -ne $dxgiDedMB -and $null -ne $regQwMB -and $dxgiDedMB -gt 256 -and $regQwMB -gt 256) {
            $diffRatio = [math]::Abs($dxgiDedMB - $regQwMB) / [double][math]::Max($dxgiDedMB, $regQwMB)
            if ($diffRatio -gt 0.25) {
                $gpuStatus = 'warning'
                [void]$findings.Add((New-Finding -Id 'GPU-VRAM-DISCREPANCY' -Severity 'warning' -Category 'GPU' `
                    -Title "GPU Dedicated VRAM Discrepancy on $($w.Name)" `
                    -Summary "DXGI reports ${dxgiDedMB} MB dedicated VRAM while Registry qwMemorySize reports ${regQwMB} MB." `
                    -Evidence @("DXGI: ${dxgiDedMB} MB", "Registry qwMemorySize: ${regQwMB} MB") `
                    -BuyerGuidance 'Verify exact GPU model and VRAM via GPU-Z or vendor control panel.'))
            }
        }
        $nvMatch = @($nvidiaSmi | Where-Object { $_.name -match [regex]::Escape($w.Name) -or $w.Name -match [regex]::Escape($_.name) })
        if ($nvMatch.Count -gt 0 -and $null -ne $dxgiDedMB -and $nvMatch[0].vramMB -gt 0) {
            if ([math]::Abs($nvMatch[0].vramMB - $dxgiDedMB) -gt ($dxgiDedMB * 0.25)) {
                $gpuStatus = 'warning'
                [void]$findings.Add((New-Finding -Id 'GPU-NVSMI-VRAM-MISMATCH' -Severity 'warning' -Category 'GPU' `
                    -Title "nvidia-smi VRAM ($($nvMatch[0].vramMB) MB) Differs from DXGI (${dxgiDedMB} MB)" `
                    -Summary 'NVIDIA driver management interface and Windows DXGI disagree on dedicated VRAM.' `
                    -Evidence @("nvidia-smi: $($nvMatch[0].vramMB) MB", "DXGI: ${dxgiDedMB} MB") `
                    -BuyerGuidance 'Verify physical VRAM capacity under load.'))
            }
        }

        $isIntegrated = ($venHex -eq '8086' -and $w.Name -notmatch 'Arc') -or ($null -ne $bestVramMB -and $bestVramMB -le 512 -and $dxgiSharedMB -ge 2048)

        $drvDate = $null
        if ($w.PSObject.Properties['DriverDate'] -and $w.DriverDate) {
            try { $drvDate = ([datetime]$w.DriverDate).ToString('yyyy-MM-dd') } catch { $drvDate = [string]$w.DriverDate }
        }
        $vidProc = if ($w.PSObject.Properties['VideoProcessor']) { $w.VideoProcessor } else { $null }
        [void]$hardwareGpus.Add([PSCustomObject]@{
            name             = New-MetricEnvelope -Value $w.Name -Source 'Win32_VideoController + DXGI + PCI PNPID' -Method 'Cross-Verified' -Classification 'verified' -Confidence $(if (-not $vendorMismatch) { 'high' } else { 'low' }) -Status $gpuStatus -CrossChecks ($gpuChecks.ToArray())
            role             = if ($isIntegrated) { 'Integrated GPU' } else { 'Discrete / Dedicated GPU' }
            pciVendor        = $pciVendorName
            pciIds           = New-MetricEnvelope -Value "VEN_$venHex & DEV_$devHex$(if ($subSys) { " SUBSYS_$subSys" })" -Source 'PNPDeviceID + DXGI' -Method 'PCI Enumeration' -Classification 'verified' -Confidence 'high'
            dedicatedVramMB  = New-MetricEnvelope -Value $bestVramMB -Unit 'MB' -Source $vramSource -Method 'DXGI / Registry64' -Classification 'reported' -Confidence $(if ($dxgiMatch) { 'high' } else { 'medium' }) -Notes $(if ($isIntegrated) { 'Integrated GPUs share system RAM dynamically; dedicated carveout is small.' } else { '' })
            sharedSystemMB   = New-MetricEnvelope -Value $dxgiSharedMB -Unit 'MB' -Source 'DXGI SharedSystemMemory' -Method 'DXGI' -Classification 'reported' -Confidence 'high'
            driverVersion    = New-MetricEnvelope -Value $w.DriverVersion -Source 'Win32_VideoController' -Method 'CIM' -Classification 'reported' -Confidence 'high'
            driverDate       = $drvDate
            chipType         = if ($regMatch) { $regMatch.chipType } else { $vidProc }
            biosString       = if ($regMatch) { $regMatch.biosString } else { $null }
            nvidiaSmi        = @($nvMatch)
        })
    }

    if ($hardwareGpus.Count -eq 0) {
        [void]$findings.Add((New-Finding -Id 'GPU-NONE-PCI' -Severity 'warning' -Category 'GPU' `
            -Title 'No Hardware PCI Display Adapter Detected' `
            -Summary 'Only virtual or Microsoft Basic Display adapters were detected. Graphics driver may be missing or disabled.' `
            -Evidence @($virtualAdapters | ForEach-Object { $_.name }) `
            -BuyerGuidance 'Check Device Manager -> Display adapters and install official Intel/AMD/NVIDIA drivers.'))
    }

    return [PSCustomObject]@{
        hardwareGpus    = $hardwareGpus.ToArray()
        virtualAdapters = $virtualAdapters.ToArray()
        dxgiRaw         = @($dxgiList)
        findings        = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-GpuInspection')
