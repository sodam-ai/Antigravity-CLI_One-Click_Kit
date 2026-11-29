# Minimal test harness (no Pester).
$script:TestRepo = Split-Path -Parent $PSScriptRoot
$script:TestPass = 0
$script:TestFail = 0
$script:TestSkip = 0

function It {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        $script:TestPass++
    } catch {
        $script:TestFail++
        Write-Host "FAIL: $Name"
        Write-Host "      $($_.Exception.Message)"
    }
}

function Assert-True {
    param($Condition, [string]$Message = 'expected true')
    if (-not $Condition) { throw $Message }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Message = '')
    if ("$Expected" -cne "$Actual") { throw "expected <$Expected> but got <$Actual> $Message" }
}
