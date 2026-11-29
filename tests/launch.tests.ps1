function New-LaunchContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    # The first-run note has its own tests; here it has already been seen.
    [void][IO.Directory]::CreateDirectory((Join-Path $c.LocalAppData 'AgyOneClickKit'))
    Set-Side (Join-Path $c.LocalAppData 'AgyOneClickKit') 'guide-seen' ''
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
function Get-LoginDir($c) { Join-Path $c.LocalAppData 'AgyOneClickKit\login-folder' }

It 'logout needs one confirmation, runs in the kit login folder and explains /logout and /exit first' {
    $c = New-LaunchContext -Answers ''
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitLogout -Ctx $c }
    Assert-Equal 'started' $r.V
    Assert-True ($out.Contains('/logout') -and $out.Contains('/exit'))
    Assert-True (-not $out.Contains('어느 폴더에서')) 'folder picker shown'
    Assert-Equal 1 (Get-LaunchCalls $c).Count
    Assert-Equal '' @(Get-LaunchCalls $c)[0]
    Assert-Equal (Get-LoginDir $c) (Get-LastCwd $c)
    Assert-Equal 0 @(Get-RecentFolders -Ctx $c).Count 'login folder must not become the start folder'
    foreach ($stop in @(@('0'), @())) {
        $c = New-LaunchContext -Answers $stop
        Assert-Equal 'cancelled' (Invoke-KitLogout -Ctx $c)
        Assert-Equal 0 (Get-LaunchCalls $c).Count
    }
}
It 'login needs one confirmation and runs without arguments in the kit login folder' {
    $c = New-LaunchContext -Answers ''
    Assert-Equal 'started' (Invoke-KitLogin -Ctx $c)
    Assert-Equal '' @(Get-LaunchCalls $c)[0]
    Assert-Equal (Get-LoginDir $c) (Get-LastCwd $c)
    Assert-Equal 'cancelled' (Invoke-KitLogin -Ctx (New-LaunchContext -Answers '0'))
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
It 'a linked or blocked login folder never starts agy' {
    $c = New-LaunchContext -Answers ''
    $outside = New-TestRoot
    New-Item -ItemType Junction -Path (Get-LoginDir $c) -Target $outside | Out-Null
    try {
        Assert-Equal 'blocked' (Invoke-KitLogin -Ctx $c)
        Assert-Equal 0 (Get-LaunchCalls $c).Count
    } finally { [IO.Directory]::Delete((Get-LoginDir $c), $false) }
    $c = New-LaunchContext -Answers ''
    Set-Side (Join-Path $c.LocalAppData 'AgyOneClickKit') 'login-folder' 'a file is in the way'
    Assert-Equal 'blocked' (Invoke-KitLogout -Ctx $c)
    Assert-Equal 0 (Get-LaunchCalls $c).Count
}
It 'files inside the login folder are mentioned' {
    $c = New-LaunchContext -Answers '0'
    [void][IO.Directory]::CreateDirectory((Get-LoginDir $c))
    Set-Side (Get-LoginDir $c) 'note.txt' 'x'
    $out = Get-Console { Invoke-KitLogin -Ctx $c }
    Assert-True $out.Contains('비어 있지 않습니다')
}

function Add-Recent1($c, [string]$Name) {
    $d = Join-Path $c.UserProfile $Name
    [void][IO.Directory]::CreateDirectory($d)
    Add-RecentFolder -Ctx $c -Path $d
    $d
}
It 'quick start opens the recent folder with no questions' {
    $c = New-LaunchContext
    $d = Add-Recent1 $c "한글 & 공백 [1] 'q'"
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c)
    Assert-Equal '' @(Get-LaunchCalls $c)[0]
    Assert-Equal $d (Get-LastCwd $c)
}
It 'quick continue passes --continue' {
    $c = New-LaunchContext
    [void](Add-Recent1 $c 'p')
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c -Continue)
    Assert-Equal '--continue' @(Get-LaunchCalls $c)[0]
}
It 'first quick start creates the default folder only after Y' {
    foreach ($a in @(@(''), @(), @('n'))) {
        $c = New-LaunchContext -Answers $a
        Assert-Equal 'cancelled' (Invoke-KitQuickStart -Ctx $c)
        Assert-True (-not [IO.Directory]::Exists((Join-Path $c.Documents 'AntigravityWork')))
        Assert-Equal 0 (Get-LaunchCalls $c).Count
    }
    $c = New-LaunchContext -Answers 'y'
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c)
    Assert-Equal (Join-Path $c.Documents 'AntigravityWork') (Get-LastCwd $c)
}
It 'quick start asks again every time for a broad folder' {
    $c = New-LaunchContext -Answers 'y'
    Add-RecentFolder -Ctx $c -Path $c.UserProfile
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c)
    foreach ($a in '', 'n') {
        $c.Test.Queue.Enqueue($a)
        Assert-Equal 'cancelled' (Invoke-KitQuickStart -Ctx $c)
    }
    Assert-Equal 'cancelled' (Invoke-KitQuickStart -Ctx $c) 'EOF'
    Assert-Equal 1 (Get-LaunchCalls $c).Count
}
It 'quick start skips a deleted or forbidden recent folder' {
    $c = New-LaunchContext
    $old = Add-Recent1 $c 'older'
    $gone = Add-Recent1 $c 'gone'
    Add-RecentFolder -Ctx $c -Path $env:SystemRoot
    [IO.Directory]::Delete($gone)
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c)
    Assert-Equal $old (Get-LastCwd $c)
    $c = New-LaunchContext -Answers 'y'
    Add-RecentFolder -Ctx $c -Path $env:SystemRoot
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c)
    Assert-Equal (Join-Path $c.Documents 'AntigravityWork') (Get-LastCwd $c)
}
It 'Ctrl+C inside agy does not stop the kit' {
    $dir = New-TestRoot
    $fake = New-FakeAgy (Join-Path $dir 'Local\agy\bin')
    $child = Join-Path $dir 'child.ps1'
    $mark = Join-Path $dir 'survived.txt'
    $q = { param($v) "'" + $v.Replace("'", "''") + "'" }
    $body = @(
        # Test runners often inherit "ignore Ctrl+C". Clear it so this console behaves like a double-clicked window.
        "Add-Type -Name N -Namespace KitTest -MemberDefinition '[DllImport(`"kernel32.dll`")] public static extern bool SetConsoleCtrlHandler(System.IntPtr h, bool add);'",
        "[void][KitTest.N]::SetConsoleCtrlHandler([IntPtr]::Zero, `$false)",
        ". $(& $q (Join-Path $script:TestRepo 'menu.ps1')) -NoMenu",
        "`$c = New-KitContext -LocalAppData $(& $q (Join-Path $dir 'Local')) -UserProfile $(& $q (Join-Path $dir 'home')) -Documents $(& $q (Join-Path $dir 'docs')) -PathStore @{}",
        "Invoke-Agy -Ctx `$c -Exe $(& $q $fake) -Arguments 'ctrlc-selftest' -WorkingDirectory $(& $q $dir)",
        "Start-Sleep -Milliseconds 500",
        "[IO.File]::WriteAllText($(& $q $mark), ('code=' + `$script:LastAgyExit))"
    ) -join "`r`n"
    [IO.File]::WriteAllText($child, $body, (New-Object Text.UTF8Encoding($true)))
    $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$child`"" -WindowStyle Hidden -PassThru
    Assert-True ($p.WaitForExit(60000)) 'child console did not finish'
    Assert-True ([IO.File]::Exists($mark)) 'the kit script was stopped by Ctrl+C'
    Assert-Equal 'code=0' ([IO.File]::ReadAllText($mark))
}
