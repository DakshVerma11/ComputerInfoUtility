Set-StrictMode -Version Latest

function ConvertTo-SafeEmbeddedJson {
    param([Parameter(Mandatory = $true)][string]$JsonText)
    return $JsonText.Replace('<', '\u003c').Replace('>', '\u003e').Replace('&', '\u0026')
}

function Export-InspectionReports {
    param(
        [Parameter(Mandatory = $true)]$ReportObject,
        [Parameter(Mandatory = $true)][string]$OutputDir,
        [string]$DashboardDir = ''
    )
    if (-not $DashboardDir) {
        $DashboardDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'dashboard'
    }
    if (-not (Test-Path $OutputDir)) {
        New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    }

    $canonicalJson = ConvertTo-CanonicalPayloadJson -ReportObject $ReportObject
    $ReportObject = Add-ReportIntegrity -ReportObject $ReportObject

    $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
    $baseName = "DeviceInspection-$($env:COMPUTERNAME)-$stamp"
    $jsonPath = Join-Path $OutputDir "$baseName.json"
    $htmlPath = Join-Path $OutputDir "$baseName.html"

    $prettyJson = $ReportObject | ConvertTo-Json -Depth 15
    Write-Utf8NoBom -Path $jsonPath -Content $prettyJson

    $tpl = Read-Utf8Text -Path (Join-Path $DashboardDir 'template.html')
    $css = Read-Utf8Text -Path (Join-Path $DashboardDir 'styles.css')
    $js = Read-Utf8Text -Path (Join-Path $DashboardDir 'app.js')

    $fullJsonSafe = ConvertTo-SafeEmbeddedJson ($ReportObject | ConvertTo-Json -Depth 15 -Compress)
    $canonStrLiteral = ConvertTo-SafeEmbeddedJson ($canonicalJson | ConvertTo-Json -Compress)

    $html = $tpl.Replace('/* __INLINE_CSS__ */', $css)
    $html = $html.Replace('/* __INLINE_JS__ */', $js)
    $html = $html.Replace('__REPORT_JSON__', $fullJsonSafe)
    $html = $html.Replace('__CANONICAL_JSON_STRING__', $canonStrLiteral)

    Write-Utf8NoBom -Path $htmlPath -Content $html

    return [PSCustomObject]@{
        jsonPath        = $jsonPath
        htmlPath        = $htmlPath
        canonicalSha256 = $ReportObject.integrity.canonicalSha256
    }
}

function Start-LoopbackReportServer {
    param(
        [Parameter(Mandatory = $true)][string]$HtmlPath,
        [int]$Port = 0,
        $ReportObject = $null,
        [string]$ToolsDir = ''
    )
    if (-not (Test-Path $HtmlPath)) { throw "HTML file not found: $HtmlPath" }
    $htmlBytes = [System.IO.File]::ReadAllBytes($HtmlPath)

    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)
    $listener.Start()
    $boundPort = ($listener.LocalEndpoint).Port
    $url = "http://127.0.0.1:$boundPort/"
    Write-Host "Local loopback report server running at $url (enables WebRTC Camera/Mic & 1-click Stress Tests). Press Ctrl+C to stop." -ForegroundColor Cyan
    Start-Process $url

    try {
        while ($true) {
            if ($listener.Pending()) {
                $client = $listener.AcceptTcpClient()
                try {
                    $client.ReceiveTimeout = 2000
                    $client.SendTimeout = 2000
                    $stream = $client.GetStream()
                    $reader = New-Object System.IO.StreamReader($stream)
                    $reqLine = $reader.ReadLine()
                    if ([string]::IsNullOrWhiteSpace($reqLine)) { continue }
                    while ($true) {
                        $line = $reader.ReadLine()
                        if ([string]::IsNullOrEmpty($line)) { break }
                    }
                    if ($reqLine -match '^GET\s+/favicon\.ico') {
                        $resp = [System.Text.Encoding]::ASCII.GetBytes("HTTP/1.1 204 No Content`r`nConnection: close`r`n`r`n")
                        $stream.Write($resp, 0, $resp.Length)
                    }
                    elseif ($reqLine -match '^POST\s+/api/stress\?([^ ]+)') {
                        $qs = $Matches[1]
                        $mode = 'Quick'; $dur = 30
                        if ($qs -match 'mode=([A-Za-z]+)') { $mode = $Matches[1] }
                        if ($qs -match 'duration=(\d+)') { $dur = [int]$Matches[1] }
                        if ($mode -notin @('Quick', 'CPU', 'RAM', 'GPU', 'Storage', 'Battery', 'Combined')) { $mode = 'Quick' }
                        if ($dur -lt 5) { $dur = 5 } elseif ($dur -gt 900) { $dur = 900 }

                        Write-Host "  [UI Request] Running $mode stress test (${dur}s)..." -ForegroundColor Magenta
                        $stressOut = Invoke-StressSuite -Mode $mode -DurationSeconds $dur -HardwareReport $ReportObject -ToolsDir $ToolsDir
                        if ($null -ne $ReportObject) { $ReportObject.stressTest = $stressOut }
                        $jsonBody = ([PSCustomObject]@{ stressTest = $stressOut } | ConvertTo-Json -Depth 15 -Compress)
                        $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes($jsonBody)
                        $header = "HTTP/1.1 200 OK`r`nContent-Type: application/json; charset=utf-8`r`nContent-Length: $($bodyBytes.Length)`r`nConnection: close`r`n`r`n"
                        $hdrBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
                        $stream.Write($hdrBytes, 0, $hdrBytes.Length)
                        $stream.Write($bodyBytes, 0, $bodyBytes.Length)
                    }
                    else {
                        $header = "HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nContent-Length: $($htmlBytes.Length)`r`nConnection: close`r`n`r`n"
                        $hdrBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
                        $stream.Write($hdrBytes, 0, $hdrBytes.Length)
                        $stream.Write($htmlBytes, 0, $htmlBytes.Length)
                    }
                    $stream.Flush()
                }
                catch { }
                finally {
                    try { $client.Close() } catch { }
                }
            }
            else {
                Start-Sleep -Milliseconds 75
            }
        }
    }
    finally {
        $listener.Stop()
    }
}

Export-ModuleMember -Function @('Export-InspectionReports', 'Start-LoopbackReportServer')
