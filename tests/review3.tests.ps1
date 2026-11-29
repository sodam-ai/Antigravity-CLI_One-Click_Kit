It 'an unusable desktop or documents location never stops the kit' {
    $home3 = New-TestRoot
    $f = Get-DefaultFolders -UserProfile $home3 -Documents 'D:\' -Desktop 'D:\'
    Assert-Equal '' $f.Desktop
    Assert-Equal (Join-Path $home3 'Documents') $f.Documents
    foreach ($bad in '', 'relative', 'C:') { Assert-Equal '' (Get-DefaultFolders -UserProfile $home3 -Documents $home3 -Desktop $bad).Desktop $bad }
    $f = Get-DefaultFolders -UserProfile $home3 -Documents (Join-Path $home3 'Docs') -Desktop (Join-Path $home3 'Desk')
    Assert-Equal (Join-Path $home3 'Desk') $f.Desktop
    Assert-True ((Get-Command New-DefaultContext).Definition.Contains('Get-DefaultFolders'))
}
It 'with no desktop the shortcut menu explains instead of failing' {
    $c = New-TestContext -Answers 'y'
    $c.Desktop = ''
    $out = Get-Console { Invoke-ShortcutMenu -Ctx $c }
    Assert-True $out.Contains('바탕화면 위치를 쓸 수 없') $out
}
It 'help fits an 80x30 window' {
    $lines = @((Get-Console { Show-KitHelp -Ctx (New-TestContext) }).TrimEnd() -split "`r?`n")
    Assert-True ($lines.Count -le 27) "rows: $($lines.Count)"
    foreach ($l in $lines) { Assert-True ((Get-DisplayWidth $l.TrimEnd()) -le 78) "too wide ($(Get-DisplayWidth $l.TrimEnd())): $l" }
}
function New-PathContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
It 'the folder picker does not show the home path' {
    $c = New-PathContext -Answers '0'
    $d = Join-Path $c.UserProfile 'proj'; [void][IO.Directory]::CreateDirectory($d)
    Add-RecentFolder -Ctx $c -Path $d
    $out = Get-Console { $null = Select-StartFolder -Ctx $c }
    Assert-True (-not $out.Contains($c.UserProfile)) $out
    Assert-True ($out.Contains('내 폴더\proj') -and $out.Contains('문서\AntigravityWork')) $out
    $c = New-PathContext -Answers '1', 'n'
    $out = Get-Console { $null = Select-StartFolder -Ctx $c }
    Assert-True (-not $out.Contains($c.UserProfile)) 'create question shows the home path'
}
It 'diagnosis, uninstall and already-installed screens do not show the home path' {
    $c = New-PathContext -Answers 'n', 'n'
    $out = Get-Console { Invoke-KitDiagnose -Ctx $c }
    Assert-True (-not $out.Contains($c.UserProfile)) 'diagnosis'
    Assert-True (-not $out.Contains($c.LocalAppData)) 'diagnosis local path'
    $c = New-PathContext -Answers '1', 'n'
    $out = Get-Console { $null = Invoke-KitUninstall -Ctx $c }
    Assert-True (-not $out.Contains($c.LocalAppData)) 'uninstall list'
    $c = New-PathContext
    $out = Get-Console { $null = Invoke-KitInstall -Ctx $c }
    Assert-True (-not $out.Contains($c.LocalAppData)) 'already installed'
}
It 'the first sign-in and sign-out need one Enter only' {
    foreach ($fn in 'Invoke-KitLogin', 'Invoke-KitLogout') {
        $c = New-PathContext -Answers ''
        Assert-Equal 'started' (& $fn -Ctx $c) $fn
        Assert-Equal 1 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count $fn
        $c = New-PathContext -Answers '0'
        Assert-Equal 'cancelled' (& $fn -Ctx $c)
        Assert-True (-not [IO.File]::Exists((Join-Path $c.LocalAppData 'AgyOneClickKit\guide-seen'))) 'marked seen although cancelled'
    }
}
It 'READMEs list everything the kit stores' {
    foreach ($n in 'README.md', 'README.en.md') {
        $t = [IO.File]::ReadAllText((Join-Path $script:TestRepo $n), [Text.Encoding]::UTF8)
        foreach ($w in 'guide-seen', 'login-folder', 'recent') { Assert-True $t.Contains($w) "$n lacks $w" }
    }
}
