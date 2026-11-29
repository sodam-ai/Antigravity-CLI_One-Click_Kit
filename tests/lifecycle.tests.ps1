function New-InstalledContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}

It 'install command is exactly the official one' {
    Assert-Equal 'irm https://antigravity.google/cli/install.ps1 | iex' $script:InstallCommand
}

It 'native argument quoting' {
    Assert-Equal 'abc' (ConvertTo-SafeNativeArg 'abc')
    Assert-Equal '"a b"' (ConvertTo-SafeNativeArg 'a b')
    Assert-Equal '"C:\a b\\"' (ConvertTo-SafeNativeArg 'C:\a b\')
    Assert-Equal 'C:\ab\' (ConvertTo-SafeNativeArg 'C:\ab\')
    foreach ($bad in '', 'a"b') {
        $threw = $false
        try { [void](ConvertTo-SafeNativeArg $bad) } catch { $threw = $true }
        Assert-True $threw "accepted <$bad>"
    }
}

It 'agy receives each argument intact and its output is not captured into the pipeline' {
    $c = New-InstalledContext
    $d = Get-DefaultFakeDir $c
    $got = @(Invoke-Agy -Ctx $c -Exe (Get-DefaultAgyPath $c) -Arguments 'a b', 'x&y', 'C:\p q\', '한글', "it's")
    Assert-Equal 0 $got.Count 'Invoke-Agy must not emit pipeline output'
    Assert-Equal 0 $script:LastAgyExit
    Assert-Equal "a b|x&y|C:\p q\|한글|it's" @(Get-FakeCalls $d)[0]
}

It 'install declined -> cancelled, installer not called' {
    $c = New-TestContext -Answers 'n'
    Assert-Equal 'cancelled' (Invoke-KitInstall -Ctx $c)
    Assert-Equal 0 $c.Test.Log.Installer
}
It 'install skipped when default, broken or external exists' {
    $c = New-InstalledContext -Answers 'y'
    Assert-Equal 'skipped' (Invoke-KitInstall -Ctx $c)
    Set-Side (Get-DefaultFakeDir $c) 'exit.txt' '1'
    Assert-Equal 'skipped' (Invoke-KitInstall -Ctx $c)
    $ext = New-TestRoot; [void](New-FakeAgy $ext)
    $e = New-TestContext -Answers 'y' -SearchPath $ext
    Assert-Equal 'skipped' (Invoke-KitInstall -Ctx $e)
    Assert-Equal 0 ($c.Test.Log.Installer + $e.Test.Log.Installer)
}
It 'installer exit 0 but no file -> failed' {
    $c = New-TestContext -Answers 'y'
    Assert-Equal 'failed' (Invoke-KitInstall -Ctx $c)
    Assert-Equal 1 $c.Test.Log.Installer
}
It 'installer creates file and PATH -> installed' {
    $c = New-TestContext -Answers 'y'
    $c.RunInstaller = {
        [void](New-FakeAgy (Get-DefaultFakeDir $c))
        $c.PathStore.State.Exists = $true; $c.PathStore.State.Value = Get-AgyBinDir $c
        0
    }
    Assert-Equal 'installed' (Invoke-KitInstall -Ctx $c)
}
It 'installer creates file only -> installed-no-path' {
    $c = New-TestContext -Answers 'y'
    $c.RunInstaller = { [void](New-FakeAgy (Get-DefaultFakeDir $c)); 0 }
    Assert-Equal 'installed-no-path' (Invoke-KitInstall -Ctx $c)
}
It 'non-zero installer code with a working file is judged by the file, with a warning' {
    $c = New-TestContext -Answers 'y'
    $c.RunInstaller = { [void](New-FakeAgy (Get-DefaultFakeDir $c)); 3 }
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitInstall -Ctx $c }
    Assert-Equal 'installed-no-path' $r.V
    Assert-True $out.Contains('종료 코드 3')
}
It 'installer that throws -> failed' {
    $c = New-TestContext -Answers 'y'
    $c.RunInstaller = { throw 'network down' }
    Assert-Equal 'failed' (Invoke-KitInstall -Ctx $c)
}

It 'update with new version -> updated' {
    $c = New-InstalledContext -Answers 'y'
    Set-Side (Get-DefaultFakeDir $c) 'next-version.txt' '1.6.0'
    Assert-Equal 'updated' (Invoke-KitUpdate -Ctx $c)
    Assert-Equal 'update' @(Get-FakeCalls (Get-DefaultFakeDir $c))[0]
}
It 'update with same version says freshness is unconfirmed' {
    $c = New-InstalledContext -Answers 'y'
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitUpdate -Ctx $c }
    Assert-Equal 'unchanged' $r.V
    Assert-True $out.Contains('최신인지는 키트가 확인할 수 없')
}
It 'update non-zero exit -> failed' {
    $c = New-InstalledContext -Answers 'y'
    Set-Side (Get-DefaultFakeDir $c) 'update-exit.txt' '5'
    Assert-Equal 'failed' (Invoke-KitUpdate -Ctx $c)
}
It 'update blocked while agy is running' {
    $c = New-InstalledContext -Answers 'y'
    $c.Test.Log.Procs = @([pscustomobject]@{ Name = 'agy'; Path = $null })
    Assert-Equal 'blocked' (Invoke-KitUpdate -Ctx $c)
    Assert-Equal 0 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count
}
It 'update blocked for external install' {
    $ext = New-TestRoot; [void](New-FakeAgy $ext)
    $c = New-TestContext -Answers 'y' -SearchPath $ext
    Assert-Equal 'blocked' (Invoke-KitUpdate -Ctx $c)
    Assert-Equal 0 @(Get-FakeCalls $ext).Count
}
It 'update declined -> cancelled' {
    $c = New-InstalledContext -Answers ''
    Assert-Equal 'cancelled' (Invoke-KitUpdate -Ctx $c)
    Assert-Equal 0 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count
}
It 'version screen shows location and version' {
    $c = New-InstalledContext
    $out = Get-Console { Show-KitVersion -Ctx $c }
    Assert-True $out.Contains('1.5.19')
    Assert-True $out.Contains((Get-DefaultAgyPath $c))
}
