It 'no file ever asks for administrator rights' {
    $files = @('menu.ps1', 'Antigravity-CLI_One-Click_Kit.bat') + @(Get-ChildItem -LiteralPath (Join-Path $script:TestRepo 'tools') -File | ForEach-Object { "tools\$($_.Name)" })
    foreach ($f in $files) {
        $t = [IO.File]::ReadAllText((Join-Path $script:TestRepo $f), [Text.Encoding]::UTF8)
        Assert-True ($t -notmatch '(?i)\brunas\b|requireAdministrator|highestAvailable|-Verb\s') "$f asks for elevation"
    }
}
It 'an elevated run gets a plain recommendation, a normal run gets nothing' {
    $c = New-TestContext
    Assert-Equal 0 @(Get-HeaderNotices -Ctx $c).Count
    $c.IsElevated = $true
    $text = @(Get-HeaderNotices -Ctx $c) -join ' '
    Assert-True ($text.Contains('관리자 권한이 필요 없습니다') -and $text.Contains('일반 실행')) $text
}
It 'main menu shows the elevation notice' {
    $c = New-TestContext
    $c.IsElevated = $true
    $out = Get-Console { Show-MainMenu -Ctx $c }
    Assert-True $out.Contains('관리자 권한이 필요 없습니다')
}
It 'the window title is Korean and is applied at startup' {
    Assert-Equal '안티그래비티 CLI 원클릭 키트 (비공식)' $script:WindowTitle
    $t = [IO.File]::ReadAllText((Join-Path $script:TestRepo 'menu.ps1'), [Text.Encoding]::UTF8)
    Assert-True ($t -match 'WindowTitle\s*=\s*\$script:WindowTitle') 'title constant not applied'
}
