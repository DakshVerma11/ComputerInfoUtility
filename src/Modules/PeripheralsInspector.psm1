Set-StrictMode -Version Latest

function Convert-EdidUint16ArrayToString {
    param($Arr)
    if ($null -eq $Arr) { return $null }
    $sb = New-Object System.Text.StringBuilder
    foreach ($code in @($Arr)) {
        $v = [int]$code
        if ($v -gt 0 -and $v -lt 127) {
            [void]$sb.Append([char]$v)
        }
    }
    $s = $sb.ToString().Trim()
    if ([string]::IsNullOrWhiteSpace($s)) { return $null }
    return $s
}

function Resolve-PnpProblemText {
    param([int]$Code)
    $map = @{
        1  = 'Code 1: Device not configured correctly'
        10 = 'Code 10: Device cannot start (driver or hardware failure)'
        12 = 'Code 12: Cannot find enough free resources'
        14 = 'Code 14: Device requires restart'
        18 = 'Code 18: Reinstall drivers for this device'
        19 = 'Code 19: Registry configuration damaged'
        22 = 'Code 22: Device is disabled'
        24 = 'Code 24: Device not present or not working properly'
        28 = 'Code 28: Drivers for this device are not installed'
        31 = 'Code 31: Device not working properly (driver load failed)'
        43 = 'Code 43: Windows stopped device because it reported problems'
        45 = 'Code 45: Device is currently not connected'
        52 = 'Code 52: Windows cannot verify digital signature for drivers'
    }
    if ($map.ContainsKey($Code)) { return $map[$Code] }
    return "Code $Code"
}

function Resolve-BluetoothLmpVersion {
    param([int]$Lmp)
    $map = @{
        6  = 'Bluetooth 4.0'
        7  = 'Bluetooth 4.1'
        8  = 'Bluetooth 4.2'
        9  = 'Bluetooth 5.0'
        10 = 'Bluetooth 5.1'
        11 = 'Bluetooth 5.2'
        12 = 'Bluetooth 5.3'
        13 = 'Bluetooth 5.4'
    }
    if ($map.ContainsKey($Lmp)) { return "$($map[$Lmp]) (LMP $Lmp)" }
    return "LMP $Lmp"
}

function Get-PeripheralsInspection {
    $findings = New-Object System.Collections.ArrayList

    # --- 1. Displays & Touchscreen (use EnumDisplaySettingsEx for true native resolution independent of DPI scaling!) ---
    $edidMonitors = @(Get-CimInstance -Namespace 'root\WMI' -ClassName WmiMonitorID -ErrorAction SilentlyContinue)
    $edidParams = @(Get-CimInstance -Namespace 'root\WMI' -ClassName WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue)
    $nativeDisplays = @([DeviceInspector.NativeBridge]::GetNativeDisplays())
    $vidControllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.CurrentHorizontalResolution -gt 0 -and $_.PNPDeviceID -match '^PCI\\' })

    $displaysOut = New-Object System.Collections.ArrayList
    $idx = 0
    foreach ($mon in $edidMonitors) {
        $mfg = Convert-EdidUint16ArrayToString $mon.ManufacturerName
        $name = Convert-EdidUint16ArrayToString $mon.UserFriendlyName
        $prodCode = Convert-EdidUint16ArrayToString $mon.ProductCodeID
        $serial = Convert-EdidUint16ArrayToString $mon.SerialNumberID
        $bp = $edidParams | Where-Object { $_.InstanceName -eq $mon.InstanceName } | Select-Object -First 1
        $diagIn = $null
        if ($bp -and $bp.MaxHorizontalImageSize -gt 0 -and $bp.MaxVerticalImageSize -gt 0) {
            $diagCm = [math]::Sqrt(($bp.MaxHorizontalImageSize * $bp.MaxHorizontalImageSize) + ($bp.MaxVerticalImageSize * $bp.MaxVerticalImageSize))
            $diagIn = [math]::Round($diagCm / 2.54, 1)
        }
        $nat = if ($idx -lt $nativeDisplays.Count) { $nativeDisplays[$idx] } elseif ($nativeDisplays.Count -gt 0) { $nativeDisplays[0] } else { $null }
        $vc = if ($idx -lt $vidControllers.Count) { $vidControllers[$idx] } elseif ($vidControllers.Count -gt 0) { $vidControllers[0] } else { $null }
        $resText = if ($nat) { "$($nat.Width) x $($nat.Height)" } elseif ($vc) { "$($vc.CurrentHorizontalResolution) x $($vc.CurrentVerticalResolution)" } else { $null }
        $hz = if ($nat -and $nat.RefreshRateHz -gt 0) { [int]$nat.RefreshRateHz } elseif ($vc -and $vc.CurrentRefreshRate) { [int]$vc.CurrentRefreshRate } else { $null }

        [void]$displaysOut.Add([PSCustomObject]@{
            index            = $idx
            manufacturerCode = $mfg
            panelName        = $(if ($name) { $name } else { "Internal/Generic Panel ($mfg $prodCode)" })
            productCode      = $prodCode
            serial           = $serial
            manufactureYear  = $mon.YearOfManufacture
            manufactureWeek  = $mon.WeekOfManufacture
            diagonalInches   = $diagIn
            resolution       = $resText
            refreshRateHz    = $hz
        })
        $idx++
    }
    if ($displaysOut.Count -eq 0 -and $vidControllers.Count -gt 0) {
        foreach ($vc in $vidControllers) {
            [void]$displaysOut.Add([PSCustomObject]@{
                index          = $idx
                panelName      = $vc.Name
                resolution     = "$($vc.CurrentHorizontalResolution) x $($vc.CurrentVerticalResolution)"
                refreshRateHz  = $vc.CurrentRefreshRate
                diagonalInches = $null
            })
            $idx++
        }
    }

    $maxTouches = 0
    try { $maxTouches = [DeviceInspector.NativeBridge]::GetSystemMetrics(94) } catch { }
    $touchPnp = @(Get-PnpDevice -Class HIDClass -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'touch screen' })
    $touchSupported = ($maxTouches -gt 0 -or $touchPnp.Count -gt 0)

    # --- 2. Network (Wi-Fi, Ethernet, Bluetooth) ---
    $netAdapters = New-Object System.Collections.ArrayList
    $wlanText = ''
    try { $wlanText = ((& netsh.exe wlan show drivers 2>$null) -join "`n") } catch { }
    $wlanRadios = $null
    # Localization-safe match: find line containing 802.11 radio standard tokens
    foreach ($wLine in ($wlanText -split "`r?`n")) {
        if ($wLine -match '802\.11[a-z/ ]+') {
            $wlanRadios = ($wLine -split ':', 2)[-1].Trim()
            break
        }
    }
    $wifiGen = $null
    if ($wlanRadios) {
        if ($wlanRadios -match '802\.11be') { $wifiGen = 'Wi-Fi 7 (802.11be)' }
        elseif ($wlanRadios -match '802\.11ax') { $wifiGen = 'Wi-Fi 6 / 6E (802.11ax)' }
        elseif ($wlanRadios -match '802\.11ac') { $wifiGen = 'Wi-Fi 5 (802.11ac)' }
        elseif ($wlanRadios -match '802\.11n') { $wifiGen = 'Wi-Fi 4 (802.11n)' }
    }

    foreach ($na in @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch 'Virtual|Hyper-V|TAP|VPN|Loopback|Bluetooth|WAN Miniport' })) {
        $stats = $null
        try { $stats = $na | Get-NetAdapterStatistics -ErrorAction SilentlyContinue } catch { }
        $isWifi = ($na.PhysicalMediaType -match '802\.11|Native 802\.11' -or $na.Name -match 'Wi-Fi|WLAN|Wireless' -or $na.InterfaceDescription -match 'Wi-Fi|Wireless|AX\d{3}|AC\s*\d{4}|802\.11')
        [void]$netAdapters.Add([PSCustomObject]@{
            name            = $na.Name
            description     = $na.InterfaceDescription
            type            = $(if ($isWifi) { 'Wi-Fi' } else { 'Ethernet / Wired' })
            wifiGeneration  = $(if ($isWifi) { $wifiGen } else { $null })
            supportedRadios = $(if ($isWifi) { $wlanRadios } else { $null })
            status          = [string]$na.Status
            linkSpeed       = $na.LinkSpeed
            macAddress      = $na.MacAddress
            driverVersion   = $na.DriverVersion
            rxErrors        = $(if ($stats) { $stats.ReceivedPacketErrors } else { $null })
            txErrors        = $(if ($stats) { $stats.OutboundPacketErrors } else { $null })
        })
    }

    $btDevices = @(Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match '^USB\\|^PCI\\|^BTH\\' -and $_.FriendlyName -notmatch 'Enumerator|Transport|RFCOMM|Service|Protocol' } | ForEach-Object {
        $lmpVal = $null
        try {
            $prop = Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName '{A92F26CA-EDA7-4B1D-9DB2-27B68AA5A2EB} 4' -ErrorAction SilentlyContinue
            if ($prop -and $null -ne $prop.Data -and [int]$prop.Data -gt 0 -and [int]$prop.Data -lt 30) {
                $lmpVal = Resolve-BluetoothLmpVersion ([int]$prop.Data)
            }
        }
        catch { }
        [PSCustomObject]@{
            name       = $_.FriendlyName
            status     = [string]$_.Status
            instanceId = $_.InstanceId
            version    = $lmpVal
        }
    })

    # --- 3. Cameras, Audio, Peripherals ---
    $cameras = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { ($_.Class -eq 'Camera' -or $_.Class -eq 'Image') -and $_.InstanceId -notmatch '^SWD\\' } | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $audioEndpoints = @(Get-PnpDevice -Class AudioEndpoint -PresentOnly -ErrorAction SilentlyContinue | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $audioControllers = @(Get-PnpDevice -Class MEDIA -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -notmatch '^BTHENUM\\|^BTHHFENUM\\' } | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $usbControllers = @(Get-PnpDevice -Class USB -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'Host Controller|Root Hub|USB4|Thunderbolt' } | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $connectedUsb = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match '^USB\\VID_' } | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; class = $_.Class; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $biometrics = @(Get-PnpDevice -Class Biometric -ErrorAction SilentlyContinue | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $inputDevices = @(Get-PnpDevice -Class Keyboard, Mouse -PresentOnly -ErrorAction SilentlyContinue | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; class = $_.Class; status = [string]$_.Status; instanceId = $_.InstanceId }
    })
    $cardReadersOptical = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.Class -in @('SDHost', 'CDROM', 'MTD') -or $_.FriendlyName -match 'Card Reader|SDXC|DVD|CD-ROM' } | ForEach-Object {
        [PSCustomObject]@{ name = $_.FriendlyName; class = $_.Class; status = [string]$_.Status; instanceId = $_.InstanceId }
    })

    # --- 4. Device Manager Error & Missing Driver Audit ---
    $allPnp = @(Get-PnpDevice -ErrorAction SilentlyContinue)
    $problemDevices = New-Object System.Collections.ArrayList
    foreach ($dev in $allPnp) {
        if ($dev.Status -ne 'OK' -and $dev.ConfigManagerErrorCode -and [int]$dev.ConfigManagerErrorCode -ne 0) {
            # Ignore Code 45 (simply unplugged historical USB device) in active error count unless needed
            $code = [int]$dev.ConfigManagerErrorCode
            if ($code -eq 45) { continue }
            $hwIds = @()
            try {
                $p = Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction SilentlyContinue
                if ($p -and $p.Data) { $hwIds = @($p.Data | Select-Object -First 3) }
            }
            catch { }
            [void]$problemDevices.Add([PSCustomObject]@{
                name        = $dev.FriendlyName
                class       = $dev.Class
                status      = [string]$dev.Status
                errorCode   = $code
                errorText   = Resolve-PnpProblemText $code
                instanceId  = $dev.InstanceId
                hardwareIds = @($hwIds)
            })
        }
    }

    if ($problemDevices.Count -gt 0) {
        $hasCritical = (@($problemDevices | Where-Object { $_.errorCode -in @(10, 43, 31) }).Count -gt 0)
        $sev = if ($hasCritical) { 'warning' } else { 'info' }
        [void]$findings.Add((New-Finding -Id 'PNP-DEVICE-ERRORS' -Severity $sev -Category 'Devices' `
            -Title "$($problemDevices.Count) Device Manager Issue(s) Detected" `
            -Summary "Windows Device Manager reports $($problemDevices.Count) present device(s) with non-zero error codes (missing drivers, disabled hardware, or driver/hardware faults)." `
            -Evidence @($problemDevices | ForEach-Object { "$($_.name) [$($_.class)]: $($_.errorText)" }) `
            -BuyerGuidance 'Inspect each listed device; Code 28 means missing driver, Code 22 means disabled (seller may have disabled a broken webcam/Wi-Fi/dGPU), and Code 10/43 can mean hardware failure.'))
    }

    return [PSCustomObject]@{
        displays = [PSCustomObject]@{
            monitors           = $displaysOut.ToArray()
            monitorCount       = $displaysOut.Count
            touchscreenPresent = $touchSupported
            maxTouchPoints     = $maxTouches
        }
        network  = [PSCustomObject]@{
            adapters  = $netAdapters.ToArray()
            bluetooth = @($btDevices)
        }
        multimedia = [PSCustomObject]@{
            cameras          = @($cameras)
            audioControllers = @($audioControllers)
            audioEndpoints   = @($audioEndpoints)
        }
        peripherals = [PSCustomObject]@{
            usbControllers     = @($usbControllers)
            connectedUsb       = @($connectedUsb)
            biometrics         = @($biometrics)
            keyboardsAndMice   = @($inputDevices)
            cardReadersOptical = @($cardReadersOptical)
        }
        deviceErrors = $problemDevices.ToArray()
        findings     = $findings.ToArray()
    }
}

Export-ModuleMember -Function @('Get-PeripheralsInspection', 'Resolve-PnpProblemText')
