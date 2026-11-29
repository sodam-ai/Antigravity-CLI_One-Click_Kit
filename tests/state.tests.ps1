It 'missing -> recommend 1' {
    $c = New-TestContext
    $s = Get-AgyState -Ctx $c
    Assert-Equal 'missing' $s.Kind
    Assert-Equal '1' (Get-RecommendedKey -State $s)
}
It 'default install with PATH -> version and recommend 1' {
    $c = New-TestContext
    $d = Get-DefaultFakeDir $c
    $exe = New-FakeAgy $d
    $c.PathStore.State.Exists = $true; $c.PathStore.State.Value = "C:\x;$d"
    $s = Get-AgyState -Ctx $c
    Assert-Equal 'default' $s.Kind
    Assert-Equal '1.5.19' $s.Version
    Assert-Equal $exe $s.Exe
    Assert-True $s.PathRegistered
    Assert-Equal '1' (Get-RecommendedKey -State $s)
}
It 'default install without PATH -> recommend 7' {
    $c = New-TestContext
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $s = Get-AgyState -Ctx $c
    Assert-True (-not $s.PathRegistered)
    Assert-Equal '7' (Get-RecommendedKey -State $s)
}
It 'version failing -> broken, recommend 7' {
    $c = New-TestContext
    $d = Get-DefaultFakeDir $c
    [void](New-FakeAgy $d)
    Set-Side $d 'exit.txt' '1'
    $s = Get-AgyState -Ctx $c
    Assert-Equal 'broken' $s.Kind
    Assert-Equal '7' (Get-RecommendedKey -State $s)
}
It 'only on search path -> external, recommend 1' {
    $ext = Join-Path (New-TestRoot) 'tool dir'
    $exe = New-FakeAgy $ext
    $c = New-TestContext -SearchPath "C:\nothing;`"$ext`";Q:\nodrive;bad|dir"
    $s = Get-AgyState -Ctx $c
    Assert-Equal 'external' $s.Kind
    Assert-Equal $exe $s.Exe
    Assert-Equal '1' (Get-RecommendedKey -State $s)
}
It 'default wins over external' {
    $ext = New-TestRoot
    [void](New-FakeAgy $ext)
    $c = New-TestContext -SearchPath $ext
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    Assert-Equal 'default' (Get-AgyState -Ctx $c).Kind
}
It 'agy.cmd and agy.ps1 on search path are ignored' {
    $ext = New-TestRoot
    Set-Side $ext 'agy.cmd' '@echo off'
    Set-Side $ext 'agy.ps1' ''
    $c = New-TestContext -SearchPath $ext
    Assert-Equal 'missing' (Get-AgyState -Ctx $c).Kind
}
It 'unsafe roots throw' {
    $ok = New-TestRoot
    Assert-True (New-KitContext -LocalAppData $ok -UserProfile $ok -Documents $ok -PathStore (New-MemoryPathStore)) 'valid roots rejected'
    foreach ($bad in '', '   ', 'relative\dir', 'C:\', 'C:') {
        $threw = $false
        try { [void](New-KitContext -LocalAppData $ok -UserProfile $bad -Documents $ok -PathStore (New-MemoryPathStore)) } catch { $threw = $true }
        Assert-True $threw "accepted <$bad>"
    }
}
It 'running detection uses name or kit-managed paths' {
    $c = New-TestContext
    $L = $c.LocalAppData
    $cases = @(
        @{ P = @{ Name = 'agy'; Path = 'C:\z\agy.exe' }; E = $true },
        @{ P = @{ Name = 'updater'; Path = "$L\agy\bin\updater.exe" }; E = $true },
        @{ P = @{ Name = 'x'; Path = "$L\antigravity\staging\agy.exe" }; E = $true },
        @{ P = @{ Name = 'Antigravity'; Path = "$L\antigravity\app.exe" }; E = $false },
        @{ P = @{ Name = 'agyx'; Path = "$L\agyx\a.exe" }; E = $false },
        @{ P = @{ Name = 'idle'; Path = $null }; E = $false }
    )
    foreach ($k in $cases) {
        $c.Test.Log.Procs = @([pscustomobject]$k.P)
        Assert-Equal $k.E (Test-AgyRunning -Ctx $c) "$($k.P.Name) $($k.P.Path)"
    }
}
