function New-LaunchContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
function Get-LaunchCalls($c) { @(Get-FakeCalls (Get-DefaultFakeDir $c)) }
function Get-LastCwd($c) {
    $f = Join-Path (Get-DefaultFakeDir $c) 'cwd.log'
    @([IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8))[-1]
}

It 'folder risk classes' {
    $c = New-TestContext
    $work = Join-Path $c.UserProfile 'work'; [void][IO.Directory]::CreateDirectory($work)
    Assert-Equal 'ok' (Get-FolderRisk -Ctx $c -Path $work)
    Assert-Equal 'warn' (Get-FolderRisk -Ctx $c -Path $c.UserProfile)
    Assert-Equal 'warn' (Get-FolderRisk -Ctx $c -Path ($c.UserProfile + '\'))
    Assert-Equal 'warn' (Get-FolderRisk -Ctx $c -Path (Split-Path -Parent $c.UserProfile))
    Assert-Equal 'warn' (Get-FolderRisk -Ctx $c -Path ([IO.Path]::GetPathRoot($c.UserProfile)))
    Assert-Equal 'warn' (Get-FolderRisk -Ctx $c -Path $env:ProgramFiles)
    Assert-Equal 'deny' (Get-FolderRisk -Ctx $c -Path $env:SystemRoot)
    Assert-Equal 'deny' (Get-FolderRisk -Ctx $c -Path (Join-Path $env:SystemRoot 'System32'))
    Assert-Equal 'deny' (Get-FolderRisk -Ctx $c -Path "$work\..\..\..\..\..\..\..\..\..\..\..\..\Windows")
    foreach ($bad in '', 'relative', (Join-Path $work 'nope'), 'C:\bad|path') {
        Assert-Equal 'invalid' (Get-FolderRisk -Ctx $c -Path $bad) $bad
    }
}
It 'recent folders: newest first, no duplicates, 8 max, missing ones hidden' {
    $c = New-TestContext
    $dirs = 1..10 | ForEach-Object { $d = Join-Path $c.UserProfile "p$_"; [void][IO.Directory]::CreateDirectory($d); $d }
    foreach ($d in $dirs) { Add-RecentFolder -Ctx $c -Path $d }
    Add-RecentFolder -Ctx $c -Path ($dirs[5].ToUpper() + '\')
    $r = @(Get-RecentFolders -Ctx $c)
    Assert-Equal 8 $r.Count
    Assert-Equal ($dirs[5].ToUpper()) $r[0]
    Assert-Equal $dirs[9] $r[1]
    [IO.Directory]::Delete($dirs[9])
    Assert-True (@(Get-RecentFolders -Ctx $c) -notcontains $dirs[9])
}
It 'new conversation in a folder with special characters keeps that folder' {
    $c = New-LaunchContext
    $weird = Join-Path $c.UserProfile "한글 & 공백 'q' [1] (a)"
    [void][IO.Directory]::CreateDirectory($weird)
    foreach ($a in 'P', "`"$weird`"", '1') { $c.Test.Queue.Enqueue($a) }
    Assert-Equal 'started' (Invoke-KitStart -Ctx $c)
    Assert-Equal $weird (Get-LastCwd $c)
    Assert-Equal '' @(Get-LaunchCalls $c)[0]
}
It 'continue and resume-by-id pass exact arguments' {
    $c = New-LaunchContext -Answers '1', 'y', '2'
    Assert-Equal 'started' (Invoke-KitStart -Ctx $c)
    Assert-Equal '--continue' @(Get-LaunchCalls $c)[0]
    Assert-Equal (Join-Path $c.Documents 'AntigravityWork') (Get-LastCwd $c)
    $c = New-LaunchContext -Answers '1', 'y', '3', 'abc-123_X'
    Assert-Equal 'started' (Invoke-KitStart -Ctx $c)
    Assert-Equal '--resume|abc-123_X' @(Get-LaunchCalls $c)[0]
}
It 'bad conversation ids never reach agy' {
    foreach ($id in '-x', 'a b', '', 'a;b', '--dangerously-skip-permissions') {
        $c = New-LaunchContext -Answers '1', 'y', '3', $id
        Assert-Equal 'cancelled' (Invoke-KitStart -Ctx $c) $id
        Assert-Equal 0 (Get-LaunchCalls $c).Count $id
    }
}
It 'declining to create the default folder creates nothing' {
    $c = New-LaunchContext -Answers '1', 'n'
    Assert-Equal 'cancelled' (Invoke-KitStart -Ctx $c)
    Assert-True (-not [IO.Directory]::Exists((Join-Path $c.Documents 'AntigravityWork')))
    Assert-Equal 0 (Get-LaunchCalls $c).Count
}
It 'warn folder needs consent; deny folder never starts' {
    $c = New-LaunchContext
    foreach ($a in 'P', $c.UserProfile, 'n') { $c.Test.Queue.Enqueue($a) }
    Assert-Equal 'cancelled' (Invoke-KitStart -Ctx $c)
    $c = New-LaunchContext -Answers 'P', $env:SystemRoot, 'y', '1'
    Assert-Equal 'cancelled' (Invoke-KitStart -Ctx $c)
    Assert-Equal 0 (Get-LaunchCalls $c).Count
}
It 'EOF during start cancels' {
    $c = New-LaunchContext
    Assert-Equal 'cancelled' (Invoke-KitStart -Ctx $c)
    Assert-Equal 0 (Get-LaunchCalls $c).Count
}
It 'logout explains /logout and /exit and waits before starting without arguments' {
    $c = New-LaunchContext -Answers '', '1', 'y'
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitLogout -Ctx $c }
    Assert-Equal 'started' $r.V
    Assert-True $out.Contains('/logout')
    Assert-True $out.Contains('/exit')
    Assert-Equal 1 (Get-LaunchCalls $c).Count
    Assert-Equal '' @(Get-LaunchCalls $c)[0]
    foreach ($stop in @(, @('0')) + @(, @())) {
        $c = New-LaunchContext -Answers $stop
        Assert-Equal 'cancelled' (Invoke-KitLogout -Ctx $c)
        Assert-Equal 0 (Get-LaunchCalls $c).Count
    }
}
It 'API key presence is reported but its value never printed' {
    $old = $env:GEMINI_API_KEY
    try {
        $env:GEMINI_API_KEY = 'SECRET-VALUE-12345'
        foreach ($fn in 'Invoke-KitLogout', 'Invoke-KitLogin') {
            $c = New-LaunchContext -Answers '0'
            $out = Get-Console { & $fn -Ctx $c }
            Assert-True $out.Contains('GEMINI_API_KEY') $fn
            Assert-True (-not $out.Contains('SECRET-VALUE-12345')) "$fn leaked value"
        }
        $c = New-LaunchContext -Answers '0'
        $out = Get-Console { Invoke-KitLogout -Ctx $c }
        Assert-True $out.Contains('효과가 없')
    } finally { $env:GEMINI_API_KEY = $old }
}
It 'login starts agy with no arguments after consent' {
    $c = New-LaunchContext -Answers '', '1', 'y'
    Assert-Equal 'started' (Invoke-KitLogin -Ctx $c)
    Assert-Equal '' @(Get-LaunchCalls $c)[0]
}
