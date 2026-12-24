# agy 1.6.x has login, logout, login --status and usage. Older agy has none of them.
function New-SignInContext {
    param([string[]]$Answers = @(), [int]$StatusExit = 1, [switch]$Old)
    $c = New-TestContext -Answers $Answers
    $dir = Get-DefaultFakeDir $c
    $exe = New-FakeAgy $dir
    if (-not $Old) { Set-Side $dir 'supports.txt' 'login,usage'; Set-Side $dir 'status-exit.txt' "$StatusExit" }
    @{ C = $c; Dir = $dir; Exe = $exe }
}

It 'sign-in status comes from the exit code, and old agy is unsupported' {
    Assert-Equal 'in' (Get-AgyLoginStatus -Exe (New-SignInContext -StatusExit 0).Exe)
    Assert-Equal 'out' (Get-AgyLoginStatus -Exe (New-SignInContext -StatusExit 1).Exe)
    Assert-Equal 'unknown' (Get-AgyLoginStatus -Exe (New-SignInContext -StatusExit 3).Exe)
    Assert-Equal 'unsupported' (Get-AgyLoginStatus -Exe (New-SignInContext -Old).Exe)
}

It 'the main screen shows the sign-in state and recommends login when signed out' {
    $saved = $env:GEMINI_API_KEY
    try {
        foreach ($case in @(@{ Exit = 0; Text = '로그인: 됨'; Key = '1'; Api = $null }, @{ Exit = 1; Text = '로그인: 안 됨'; Key = '4'; Api = $null },
                @{ Exit = 1; Text = '로그인: 안 됨'; Key = '1'; Api = 'test-value' })) {
            $env:GEMINI_API_KEY = $case.Api
            $s = New-SignInContext -StatusExit $case.Exit -Answers '0'
            $s.C.PathStore = New-MemoryPathStore -Value $s.Dir
            $out = Get-Console { Show-MainMenu -Ctx $s.C }
            Assert-True $out.Contains($case.Text) $out
            Assert-True $out.Contains("추천: $($case.Key)번") $out
            Assert-True (-not $out.Contains('example.com')) 'account e-mail was shown'
        }
    } finally { $env:GEMINI_API_KEY = $saved }
}

It 'login when already signed in does not start anything' {
    $s = New-SignInContext -StatusExit 0
    $out = Get-Console { Assert-Equal 'started' (Invoke-KitLogin -Ctx $s.C) }
    Assert-Equal 0 @(Get-FakeCalls $s.Dir).Count
    Assert-True $out.Contains('이미 로그인') $out
}

It 'login runs agy login in the empty login folder and confirms the result' {
    $s = New-SignInContext -Answers ''
    Set-Side $s.Dir 'login-ok.txt' '1'
    $out = Get-Console { Assert-Equal 'started' (Invoke-KitLogin -Ctx $s.C) }
    Assert-Equal 'login' (@(Get-FakeCalls $s.Dir) -join ';')
    Assert-True ([IO.File]::ReadAllText((Join-Path $s.Dir 'cwd.log')).Trim().EndsWith('login-folder'))
    Assert-True $out.Contains('[성공]') $out
}

It 'a login that does not take offers the copy-the-address way' {
    $s = New-SignInContext -Answers '', 'y'
    $out = Get-Console { Assert-Equal 'failed' (Invoke-KitLogin -Ctx $s.C) }
    Assert-Equal 'login;login|--no-browser' (@(Get-FakeCalls $s.Dir) -join ';')
    Assert-True $out.Contains('[실패]') $out
}

It 'logout asks first and warns that other agy work is signed out too' {
    $s = New-SignInContext -StatusExit 0 -Answers ''
    $out = Get-Console { Assert-Equal 'cancelled' (Invoke-KitLogout -Ctx $s.C) }
    Assert-Equal 0 @(Get-FakeCalls $s.Dir).Count
    Assert-True $out.Contains('다른 agy') $out
}

It 'logout runs agy logout and reports only what was confirmed' {
    $s = New-SignInContext -StatusExit 0 -Answers 'y'
    $out = Get-Console { Assert-Equal 'done' (Invoke-KitLogout -Ctx $s.C) }
    Assert-Equal 'logout' (@(Get-FakeCalls $s.Dir) -join ';')
    Assert-True $out.Contains('로그아웃을 확인') $out
    $f = New-SignInContext -StatusExit 0 -Answers 'y'
    Set-Side $f.Dir 'logout-fail.txt' '1'
    Assert-Equal 'failed' (Invoke-KitLogout -Ctx $f.C)
}

# Exit code 1 might also mean the check itself failed, so logout stays available.
It 'a signed-out answer still lets the user run logout and never claims more than it saw' {
    $o = New-SignInContext -StatusExit 1 -Answers ''
    $out = Get-Console { Assert-Equal 'cancelled' (Invoke-KitLogout -Ctx $o.C) }
    Assert-Equal 0 @(Get-FakeCalls $o.Dir).Count
    Assert-True $out.Contains('로그아웃 상태로 보입니다') $out
    $y = New-SignInContext -StatusExit 1 -Answers 'y'
    Assert-Equal 'done' (Invoke-KitLogout -Ctx $y.C)
    Assert-Equal 'logout' (@(Get-FakeCalls $y.Dir) -join ';')
    $n = New-SignInContext -StatusExit 1 -Answers 'y'
    Set-Side $n.Dir 'logout-fail.txt' '1'
    Assert-Equal 'failed' (Invoke-KitLogout -Ctx $n.C)
}

It 'diagnosis reports the sign-in state without the e-mail' {
    $s = New-SignInContext -StatusExit 1
    $items = @(Get-KitDiagnosis -Ctx $s.C)
    $login = @($items | Where-Object { $_.Id -eq 'login' })[0]
    Assert-Equal 'warn' $login.Status
    Assert-Equal '4' $login.NextKey
    Assert-True (-not ((Format-Diagnosis $items) -join "`n").Contains('example.com'))
}

It 'a broken agy from another tool is not sent to the remove menu' {
    $c = New-TestContext
    $dir = Join-Path $c.Test.Root 'other'
    $null = New-FakeAgy $dir
    Set-Side $dir 'exit.txt' '1'
    $c.SearchPath = $dir
    $item = @(Get-KitDiagnosis -Ctx $c | Where-Object { $_.Id -eq 'install' })[0]
    Assert-Equal 'fail' $item.Status
    Assert-True ($item.NextKey -ne '9' -and -not $item.Fix.Contains('[9]')) $item.Fix
}

It 'the remove screen does not point to a logout that cannot run' {
    $s = New-SignInContext -Answers '1', 'n'
    Set-Side $s.Dir 'exit.txt' '1'
    $out = Get-Console { $null = Invoke-KitUninstall -Ctx $s.C }
    Assert-True (-not $out.Contains('[5] 로그아웃을 먼저')) $out
}

It 'usage is offered in advanced features only when agy has it' {
    $s = New-SignInContext -Answers 'U', '', '0'
    $out = Get-Console { Invoke-KitAdvanced -Ctx $s.C }
    Assert-True $out.Contains('[U]') $out
    Assert-Equal 'usage' (@(Get-FakeCalls $s.Dir) -join ';')
    $o = New-SignInContext -Old -Answers '0'
    $old = Get-Console { Invoke-KitAdvanced -Ctx $o.C }
    Assert-True (-not $old.Contains('[U]')) 'offered on old agy'
}

It 'agy help notes cover the 1.6 options and flag the web server as risky' {
    foreach ($n in '--hub', '--hub-port', '--no-server', '--server', 'agentview', 'login', 'logout', 'server', 'usage') {
        Assert-True $script:HelpNotes.ContainsKey($n) "no note for $n"
    }
    Assert-True $script:HelpNotes['--hub'].StartsWith($script:RiskNote)
}
