Set-StrictMode -Version Latest
$testDir = $PSScriptRoot
$suites = @(
    'SpoofingDetection.Tests.ps1',
    'Regression.Tests.ps1',
    'EndToEnd.Tests.ps1'
)

$overallFailed = 0
foreach ($s in $suites) {
    $path = Join-Path $testDir $s
    Write-Host "`n=== Running $s ===" -ForegroundColor Yellow
    & powershell -NoProfile -ExecutionPolicy Bypass -File $path
    if ($LASTEXITCODE -ne 0) {
        $overallFailed++
        Write-Host "Suite $s FAILED (exit=$LASTEXITCODE)" -ForegroundColor Red
    }
}

Write-Host "`n========================================="
if ($overallFailed -eq 0) {
    Write-Host "ALL TEST SUITES PASSED (0 failed)." -ForegroundColor Green
    exit 0
}
else {
    Write-Host "$overallFailed TEST SUITE(S) FAILED." -ForegroundColor Red
    exit 1
}
