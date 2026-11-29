function New-SetupContext {
    param([string[]]$Answers = @(), [switch]$NoPath)
    $c = New-TestContext -Answers $Answers
    $noPath = [bool]$NoPath
    $c.RunInstaller = {
        [void](New-FakeAgy (Get-DefaultFakeDir $c))
        if (-not $noPath) { $c.PathStore.State.Exists = $true; $c.PathStore.State.Value = Get-AgyBinDir $c }
        0
    }.GetNewClosure()
    $c
}
function Get-SetupCalls($c) { @(Get-FakeCalls (Get-DefaultFakeDir $c)) }

It 'declined or failed install asks nothing further' {
    foreach ($a in @(@('n'), @(''), @())) {
        $c = New-TestContext -Answers $a
        Assert-Equal 'install-stopped' (Invoke-KitFirstSetup -Ctx $c)
        Assert-Equal 0 $c.Test.Log.Installer
    }
    $c = New-TestContext -Answers 'y', 'y', '', '', 'y', 'y'
    Assert-Equal 'install-stopped' (Invoke-KitFirstSetup -Ctx $c)
    # Six answers were queued and only the install confirmation may use one.
    Assert-Equal 5 $c.Test.Queue.Count 'asked more questions after a failed install'
}
It 'stops at the first question that is not answered with Y' {
    foreach ($a in @(@('y'), @('y', ''), @('y', 'n'))) {
        $c = New-SetupContext -Answers $a
        $r = @{}
        $out = Get-Console { $r.V = Invoke-KitFirstSetup -Ctx $c }
        Assert-Equal 'installed-only' $r.V ($a -join ',')
        Assert-True $out.Contains('[4]') 'no next step'
        Assert-Equal 0 (Get-SetupCalls $c).Count
    }
}
It 'cancelling at the sign-in note stops there' {
    $c = New-SetupContext -Answers 'y', 'y', '0'
    Assert-Equal 'installed-only' (Invoke-KitFirstSetup -Ctx $c)
    Assert-Equal 0 (Get-SetupCalls $c).Count
}
It 'declining the shortcut or the start stops after sign-in' {
    $c = New-SetupContext -Answers 'y', 'y', '', '', ''
    Assert-Equal 'logged-in' (Invoke-KitFirstSetup -Ctx $c)
    Assert-Equal 1 (Get-SetupCalls $c).Count
    Assert-Equal 'none' (Get-ShortcutState -Ctx $c)
    $c = New-SetupContext -Answers 'y', 'y', '', '', 'y', ''
    Assert-Equal 'logged-in' (Invoke-KitFirstSetup -Ctx $c)
    Assert-Equal 'ours' (Get-ShortcutState -Ctx $c)
    Assert-Equal 1 (Get-SetupCalls $c).Count
}
It 'all yes runs install, sign-in, shortcut and quick start in order' {
    $c = New-SetupContext -Answers 'y', 'y', '', '', 'y', 'y', 'y'
    Assert-Equal 'done' (Invoke-KitFirstSetup -Ctx $c)
    Assert-Equal 2 (Get-SetupCalls $c).Count
    Assert-Equal 'ours' (Get-ShortcutState -Ctx $c)
    $cwd = @([IO.File]::ReadAllLines((Join-Path (Get-DefaultFakeDir $c) 'cwd.log'), [Text.Encoding]::UTF8))
    Assert-True $cwd[0].EndsWith('login-folder') $cwd[0]
    Assert-True $cwd[1].EndsWith('AntigravityWork') $cwd[1]
}
It 'without a PATH entry it points to diagnosis' {
    $c = New-SetupContext -Answers 'y' -NoPath
    $out = Get-Console { $null = Invoke-KitFirstSetup -Ctx $c }
    Assert-True $out.Contains('[7]')
}
It 'menu key 1 starts first setup when agy is missing' {
    $hit = @{ N = 0 }
    function Invoke-KitFirstSetup { param($Ctx) $hit.N++ }
    Invoke-MenuKey -Ctx (New-TestContext) -Key '1'
    Assert-Equal 1 $hit.N
}
