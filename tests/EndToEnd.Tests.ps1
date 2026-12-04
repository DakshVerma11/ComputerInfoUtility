Set-StrictMode -Version Latest

$rootDir = Split-Path -Parent $PSScriptRoot
$modDir = Join-Path $rootDir 'src\Modules'
Import-Module (Join-Path $modDir 'Core.psm1') -Force

$tmpOut = Join-Path $env:TEMP ("devinsp_e2e_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpOut -Force | Out-Null

try {
    Write-Host "Running live Quick Stress End-to-End inspection (12s)..." -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $rootDir 'Inspect-Device.ps1') -StressMode Quick -DurationSeconds 12 -OutputDir $tmpOut -NoBrowser
    if ($LASTEXITCODE -ne 0) { throw "Inspect-Device.ps1 exited with $LASTEXITCODE" }

    $jsonFile = Get-ChildItem -Path $tmpOut -Filter '*.json' | Select-Object -First 1
    $htmlFile = Get-ChildItem -Path $tmpOut -Filter '*.html' | Select-Object -First 1
    if (-not $jsonFile -or -not $htmlFile) { throw "Expected JSON and HTML outputs in $tmpOut" }

    $rawJson = Read-Utf8Text -Path $jsonFile.FullName
    $parsed = $rawJson | ConvertFrom-Json
    if (-not $parsed.session.sessionId) { throw "Missing sessionId" }
    if (-not $parsed.cpu.summary.verifiedModel.value) { throw "Missing verified CPU model" }
    if ($parsed.storage.drives.Count -lt 1) { throw "Expected at least 1 storage drive" }
    if (-not $parsed.stressTest -or @($parsed.stressTest.results).Count -lt 3) { throw "Expected Quick stress results (CPU, RAM, GPU, Storage)" }
    if (@($parsed.stressTest.telemetry.samples).Count -lt 5) { throw "Expected >=5 1Hz telemetry samples during 12s+ Quick stress" }

    # Verify canonical SHA-256 matches recalculated digest
    $recalc = Get-CanonicalSha256 (ConvertTo-CanonicalPayloadJson -ReportObject $parsed)
    if ($recalc -ne $parsed.integrity.canonicalSha256) {
        throw "Canonical SHA-256 mismatch! File=$($parsed.integrity.canonicalSha256), Recalc=$recalc"
    }

    # Verify HTML is standalone and embedded __CANONICAL_PAYLOAD__ decodes to exact SHA-256
    $htmlText = Read-Utf8Text -Path $htmlFile.FullName
    if ($htmlText -match '__REPORT_JSON__|__INLINE_CSS__|__INLINE_JS__|__CANONICAL_JSON_STRING__') {
        throw "HTML still contains unreplaced template placeholders!"
    }
    if ($htmlText -match 'window\.__CANONICAL_PAYLOAD__\s*=\s*(".*");') {
        $embeddedCanon = $Matches[1] | ConvertFrom-Json
        $htmlHash = Get-CanonicalSha256 $embeddedCanon
        if ($htmlHash -ne $parsed.integrity.canonicalSha256) {
            throw "Embedded HTML __CANONICAL_PAYLOAD__ SHA-256 ($htmlHash) != JSON integrity ($($parsed.integrity.canonicalSha256))"
        }
    }
    else {
        throw "Could not extract window.__CANONICAL_PAYLOAD__ from generated HTML!"
    }

    Write-Host "[PASS] EndToEnd.Tests passed (Quick Stress + JSON + HTML embedded SHA-256 verified)." -ForegroundColor Green
    exit 0
}
catch {
    Write-Host "[FAIL] EndToEnd.Tests: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
finally {
    if (Test-Path $tmpOut) { Remove-Item -Path $tmpOut -Recurse -Force -ErrorAction SilentlyContinue }
}
