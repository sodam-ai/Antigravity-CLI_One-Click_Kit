param([string]$Filter = '*')
. (Join-Path $PSScriptRoot '_harness.ps1')
$menu = Join-Path $script:TestRepo 'menu.ps1'
if (Test-Path -LiteralPath $menu) { . $menu -NoMenu } else { Write-Host 'menu.ps1 missing' }
foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot -Filter "$Filter.tests.ps1" | Sort-Object Name) {
    try { . $file.FullName }
    catch {
        $script:TestFail++
        Write-Host "FAIL: $($file.Name) aborted: $($_.Exception.Message)"
    }
}
Write-Host "PASSED: $($script:TestPass)  SKIPPED: $($script:TestSkip)  FAILED: $($script:TestFail)"
exit $script:TestFail
