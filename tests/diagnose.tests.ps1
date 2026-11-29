function New-DiagContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
function New-LockFile($c) {
    $d = Join-Path $c.UserProfile '.gemini\antigravity-cli\updater'
    [void][IO.Directory]::CreateDirectory($d)
    $f = Join-Path $d 'update.lock'
    [IO.File]::WriteAllText($f, '')
    $f
}
function Get-Item1($items, [string]$id) { @($items | Where-Object { $_.Id -eq $id })[0] }

It 'masking hides names in paths but keeps ordinary words' {
    $c = New-TestContext
    $in = "Z:\Users\PC\a`r`nZ:/Users/PC/a`r`n$($c.UserProfile)`r`n$($c.UserProfile.Replace('\','/'))/b`r`nD:\Users\Other\x`r`nthis PC is fine"
    $out = Protect-ReportText -Ctx $c -Text $in
    Assert-True ($out -notmatch '(?i)Users[\\/]PC') $out
    Assert-True (-not $out.Contains('Other')) $out
    Assert-True (-not $out.Contains($c.UserProfile)) $out
    Assert-True $out.Contains('this PC is fine') $out
    Assert-True $out.Contains('%USERPROFILE%') $out
}
It 'report never contains key values, settings content or log content' {
    $old = $env:GEMINI_API_KEY
    try {
        $env:GEMINI_API_KEY = 'SECRET-VALUE-999'
        $c = New-DiagContext
        $d = Join-Path $c.UserProfile '.gemini\antigravity-cli'
        [void][IO.Directory]::CreateDirectory($d)
        Set-Side $d 'settings.json' 'MARK-SETTINGS-777'
        Set-Side $d 'cli.log' 'MARK-LOG-888'
        $items = Get-KitDiagnosis -Ctx $c
        $file = Save-KitReport -Ctx $c -Items $items
        $text = [IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)
        foreach ($bad in 'SECRET-VALUE-999', 'MARK-SETTINGS-777', 'MARK-LOG-888', $c.UserProfile) {
            Assert-True (-not $text.Contains($bad)) "leaked $bad"
        }
        Assert-True $text.Contains('GEMINI_API_KEY')
        Assert-True ((Split-Path -Leaf $file) -match '^agy-diagnose-\d{8}-\d{6}\.txt$')
    } finally { $env:GEMINI_API_KEY = $old }
}
It 'a failing network check is unknown and diagnosis finishes' {
    $c = New-DiagContext
    $c.TestUrl = { param($u) throw 'no network' }
    $items = @(Get-KitDiagnosis -Ctx $c)
    Assert-Equal 'unknown' (Get-Item1 $items 'server').Status
    Assert-True (Get-Item1 $items 'apikey')
}
It 'broken install tells to remove program only, then reinstall' {
    $c = New-DiagContext
    Set-Side (Get-DefaultFakeDir $c) 'exit.txt' '1'
    $i = Get-Item1 (Get-KitDiagnosis -Ctx $c) 'install'
    Assert-Equal 'fail' $i.Status
    Assert-True ($i.Fix.Contains('[9]') -and $i.Fix.Contains('[1]')) $i.Fix
}
It 'diagnosis leaves no write-test file behind' {
    $c = New-DiagContext
    $before = @([IO.Directory]::GetFiles((Get-DefaultFakeDir $c))).Count
    [void](Get-KitDiagnosis -Ctx $c)
    Assert-Equal $before @([IO.Directory]::GetFiles((Get-DefaultFakeDir $c))).Count
}
It 'update lock: none / blocked while running / cancelled / removed' {
    $c = New-DiagContext
    Assert-Equal 'none' (Remove-UpdateLock -Ctx $c)
    $f = New-LockFile $c
    $c.Test.Log.Procs = @([pscustomobject]@{ Name = 'agy'; Path = $null })
    Assert-Equal 'blocked' (Remove-UpdateLock -Ctx $c)
    $c.Test.Log.Procs = @()
    Assert-Equal 'cancelled' (Remove-UpdateLock -Ctx $c)
    Assert-True ([IO.File]::Exists($f))
    $c.Test.Queue.Enqueue('y')
    Assert-Equal 'removed' (Remove-UpdateLock -Ctx $c)
    Assert-True (-not [IO.File]::Exists($f))
}
It 'update lock behind a linked folder is left alone' {
    $c = New-DiagContext -Answers 'y'
    $outside = New-TestRoot
    [void][IO.Directory]::CreateDirectory((Join-Path $outside 'updater'))
    Set-Side (Join-Path $outside 'updater') 'update.lock' ''
    $cli = Join-Path $c.UserProfile '.gemini\antigravity-cli'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $cli))
    New-Item -ItemType Junction -Path $cli -Target $outside | Out-Null
    try {
        Assert-Equal 'blocked' (Remove-UpdateLock -Ctx $c)
        Assert-True ([IO.File]::Exists((Join-Path $outside 'updater\update.lock')))
    } finally { [IO.Directory]::Delete($cli, $false) }
}
It 'PATH repair edits PATH itself and never runs agy install' {
    $c = New-DiagContext -Answers 'y', 'n'
    [void](Invoke-KitDiagnose -Ctx $c)
    Assert-True (Test-PathHasDir -Value $c.PathStore.State.Value -Dir (Get-AgyBinDir $c) -Ctx $c)
    Assert-Equal 0 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count
}
It 'declining repair and report changes nothing' {
    $c = New-DiagContext -Answers 'n', 'n'
    [void](Invoke-KitDiagnose -Ctx $c)
    Assert-Equal 0 $c.PathStore.State.Writes
    Assert-Equal 0 @([IO.Directory]::GetFiles($c.Documents)).Count
}

It 'the user name is also masked as a folder name outside the home folder' {
    $c = New-TestContext
    $in = "D:\tools\PC\agy.cmd`r`nE:/x/pc`r`nD:\PCgames\a`r`nD:\x\myPC\b`r`nthis PC is fine"
    $out = Protect-ReportText -Ctx $c -Text $in
    Assert-True $out.Contains('D:\tools\<user>\agy.cmd') $out
    Assert-True $out.Contains('E:/x/<user>') $out
    Assert-True $out.Contains('D:\PCgames\a') $out
    Assert-True $out.Contains('D:\x\myPC\b') $out
    Assert-True $out.Contains('this PC is fine') $out
}
