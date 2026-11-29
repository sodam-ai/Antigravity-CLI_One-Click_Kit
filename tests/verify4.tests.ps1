# Found by the mid-work verification (2026-11-29): independent review and hostile-input probes.
function New-VerifyContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
function Get-UnusedDriveRoot {
    foreach ($letter in [char[]]'QRSTUVWXYZ') { if (-not [IO.Directory]::Exists("${letter}:\")) { return "${letter}:\" } }
    throw 'no unused drive letter'
}
function Set-MarkedLink($c, [string]$Target, [string]$Arguments = '') {
    $path = Get-ShortcutPath -Ctx $c
    if (-not [IO.File]::Exists($path)) { [IO.File]::WriteAllBytes($path, (New-Object byte[] 0)) }
    $l = Get-ShortcutItem -Path $path
    $l.Path = $Target; $l.Description = 'AgyOneClickKit'; $l.Arguments = $Arguments
    $l.Save()
}

It 'a kit shortcut on a disconnected drive is not treated as dead' {
    $gone = (Get-UnusedDriveRoot) + 'kit\a.bat'
    foreach ($target in $gone, '\\no-such-host-agykit\share\kit\a.bat') {
        $c = New-VerifyContext -Answers '1', 'y'
        Set-MarkedLink $c $target
        Assert-Equal 'other' (Get-ShortcutState -Ctx $c) $target
        Assert-Equal 'blocked' (New-KitShortcut -Ctx $c)
        Assert-Equal 'blocked' (Remove-KitShortcut -Ctx $c)
        $null = Get-Console { $null = Invoke-KitUninstall -Ctx $c }
        Assert-True ([IO.File]::Exists((Get-ShortcutPath -Ctx $c))) 'uninstall deleted it'
    }
}
It 'repairing a stale shortcut drops old launch arguments' {
    $c = New-VerifyContext
    Set-MarkedLink $c (Join-Path $c.Test.Root 'gone.bat') '/x extra'
    Assert-Equal 'stale' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'created' (New-KitShortcut -Ctx $c)
    Assert-Equal '' (Get-ShortcutItem -Path (Get-ShortcutPath -Ctx $c)).Arguments
}
It 'a foreign shortcut message says how to get past it' {
    $c = New-VerifyContext
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut((Get-ShortcutPath -Ctx $c))
    $l.TargetPath = Join-Path $c.Test.Root 'old.bat'; $l.Save()
    $out = Get-Console { Invoke-ShortcutMenu -Ctx $c }
    Assert-True ($out.Contains('직접 지운 뒤') -and $out.Contains('[S]')) $out
}
It 'an old file that vanishes during the confirmation counts as already gone' {
    $c = New-VerifyContext
    $old = Join-Path (Get-DefaultFakeDir $c) 'agy.exe.5.old'
    [IO.File]::WriteAllText($old, 'x')
    $plan = @(Get-UninstallPlan -Ctx $c -Stage 1)
    [IO.File]::Delete($old)
    $res = @(Invoke-UninstallPlan -Ctx $c -Plan $plan)
    Assert-Equal 'absent' @($res | Where-Object { $_.Id -eq 'oldexe' })[0].Result
    Assert-Equal 0 @($res | Where-Object { $_.Result -eq 'failed' }).Count
}
It 'a forged old-file entry is still refused' {
    $c = New-VerifyContext
    $bin = Get-AgyBinDir $c
    $outside = New-TestRoot
    $victims = @(
        (Join-Path $outside 'agy.exe.1.old'),
        (Join-Path $bin 'important.txt'),
        (Join-Path $c.LocalAppData 'agy\agy.exe.1.old'),
        (Join-Path $bin '..\agy.exe.2.old')
    )
    foreach ($v in $victims) {
        [IO.File]::WriteAllText($v, 'x')
        $res = @(Invoke-UninstallPlan -Ctx $c -Plan @([pscustomobject]@{ Id = 'oldexe'; Path = $v; Type = 'file'; Exists = $true }))
        Assert-Equal 'failed' $res[0].Result $v
        Assert-True ([IO.File]::Exists($v)) "deleted $v"
    }
}
It 'read-only program files are removed after consent' {
    $c = New-VerifyContext -Answers '1', 'y'
    $old = Join-Path (Get-DefaultFakeDir $c) 'agy.exe.6.old'
    [IO.File]::WriteAllText($old, 'x')
    $exe = Join-Path (Get-DefaultFakeDir $c) 'agy.exe'
    foreach ($f in $old, $exe) { [IO.File]::SetAttributes($f, 'ReadOnly') }
    try {
        $r = @{}
        $out = Get-Console { $r.V = Invoke-KitUninstall -Ctx $c }
        Assert-Equal 'done' $r.V $out
        Assert-True (-not [IO.File]::Exists($old) -and -not [IO.File]::Exists($exe)) $out
    } finally { foreach ($f in $old, $exe) { if ([IO.File]::Exists($f)) { [IO.File]::SetAttributes($f, 'Normal') } } }
}
It 'an over-long conversation id is refused with a Korean message' {
    Assert-True (Test-ConversationId ('a' * 200))
    Assert-True (-not (Test-ConversationId ('a' * 201)))
    $c = New-VerifyContext -Answers '1', '3', ('a' * 40000)
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitStart -Ctx $c }
    Assert-Equal 'cancelled' $r.V $out
    Assert-Equal 0 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count
}
