function New-LinkFile($c, [string]$Target) {
    $shell = New-Object -ComObject WScript.Shell
    $l = $shell.CreateShortcut((Get-ShortcutPath -Ctx $c))
    $l.TargetPath = $Target
    $l.Save()
}
function Read-LinkTarget($c) { (New-Object -ComObject WScript.Shell).CreateShortcut((Get-ShortcutPath -Ctx $c)).TargetPath }
function New-OtherTarget { $f = Join-Path (New-TestRoot) 'other.bat'; [IO.File]::WriteAllText($f, '@echo off'); $f }

It 'the shortcut path is on the context desktop only' {
    $c = New-TestContext
    Assert-Equal (Join-Path $c.Desktop '안티그래비티 CLI 원클릭 키트.lnk') (Get-ShortcutPath -Ctx $c)
    Assert-True $c.Desktop.StartsWith($c.Test.Root) 'tests must never use the real desktop'
}
It 'create, create again, remove' {
    $c = New-TestContext
    Assert-Equal 'none' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'created' (New-KitShortcut -Ctx $c)
    Assert-Equal 'ours' (Get-ShortcutState -Ctx $c)
    Assert-Equal $c.KitBat (Read-LinkTarget $c)
    Assert-Equal 'exists' (New-KitShortcut -Ctx $c)
    Assert-Equal 'removed' (Remove-KitShortcut -Ctx $c)
    Assert-Equal 'none' (Remove-KitShortcut -Ctx $c)
}
It "someone else's shortcut with the same name is never changed or deleted" {
    $c = New-TestContext
    New-LinkFile $c (New-OtherTarget)
    $hash = (Get-FileHash -LiteralPath (Get-ShortcutPath -Ctx $c)).Hash
    Assert-Equal 'other' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'blocked' (New-KitShortcut -Ctx $c)
    Assert-Equal 'blocked' (Remove-KitShortcut -Ctx $c)
    Assert-Equal $hash (Get-FileHash -LiteralPath (Get-ShortcutPath -Ctx $c)).Hash
}
It 'an unreadable shortcut file is left alone' {
    $c = New-TestContext
    [IO.File]::WriteAllText((Get-ShortcutPath -Ctx $c), 'not a shortcut')
    Assert-Equal 'unknown' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'blocked' (Remove-KitShortcut -Ctx $c)
    Assert-True ([IO.File]::Exists((Get-ShortcutPath -Ctx $c)))
}
It 'a missing desktop folder or missing kit file fails cleanly' {
    $c = New-TestContext
    [IO.Directory]::Delete($c.Desktop)
    Assert-Equal 'failed' (New-KitShortcut -Ctx $c)
    $c = New-TestContext
    [IO.File]::Delete($c.KitBat)
    Assert-Equal 'failed' (New-KitShortcut -Ctx $c)
}

function New-ShortcutUninstall {
    param([string[]]$Answers)
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
It 'both uninstall stages list and delete our shortcut' {
    foreach ($a in @(@('1', 'y'), @('2', '전부삭제'))) {
        $c = New-ShortcutUninstall $a
        [void](New-KitShortcut -Ctx $c)
        $r = @{}
        $out = Get-Console { $r.V = Invoke-KitUninstall -Ctx $c }
        Assert-Equal 'done' $r.V $out
        Assert-True $out.Contains('바탕화면 바로가기')
        Assert-Equal 'none' (Get-ShortcutState -Ctx $c)
    }
}
It "uninstall keeps someone else's shortcut and still finishes" {
    $c = New-ShortcutUninstall @('1', 'y')
    New-LinkFile $c (New-OtherTarget)
    Assert-Equal 'done' (Invoke-KitUninstall -Ctx $c)
    Assert-Equal 'other' (Get-ShortcutState -Ctx $c)
}
It 'a tampered shortcut plan entry is refused' {
    $c = New-ShortcutUninstall @()
    $victim = New-OtherTarget
    $res = @(Invoke-UninstallPlan -Ctx $c -Plan @([pscustomobject]@{ Id = 'shortcut'; Path = $victim; Type = 'shortcut'; Exists = $true }))
    Assert-Equal 'failed' $res[0].Result
    Assert-True ([IO.File]::Exists($victim))
}
It 'advanced S creates and removes only after Y' {
    $c = New-ShortcutUninstall @('S', 'y', '')
    $null = Invoke-KitAdvanced -Ctx $c
    Assert-Equal 'ours' (Get-ShortcutState -Ctx $c)
    foreach ($a in @(@('S', '', ''), @('S'))) {
        foreach ($x in $a) { $c.Test.Queue.Enqueue($x) }
        $null = Invoke-KitAdvanced -Ctx $c
        Assert-Equal 'ours' (Get-ShortcutState -Ctx $c) 'removed without Y'
    }
    foreach ($x in 'S', 'y', '') { $c.Test.Queue.Enqueue($x) }
    $null = Invoke-KitAdvanced -Ctx $c
    Assert-Equal 'none' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'S' (Resolve-MenuKey -Items $script:AdvancedItems -Text 'ㄴ')
}
It 'advanced menu is grouped, keeps every item and fits 80x30' {
    $items = @($script:AdvancedItems)
    Assert-Equal '[ 보기 ]|[ 플러그인 ]|[ 외부 도구 연결(MCP) ]|[ 그 밖 ]' ((@($items | Where-Object { $_.Header }) | ForEach-Object { $_.Header }) -join '|')
    $keys = (@($items | Where-Object { $_.Key }) | ForEach-Object { $_.Key } | Sort-Object) -join ''
    Assert-Equal ((('1234567890'.ToCharArray() + 'EDIMRNFSH'.ToCharArray()) | ForEach-Object { "$_" } | Sort-Object) -join '') $keys
    Assert-True (($items.Count + 5) -le 28) "rows: $($items.Count + 5)"
    foreach ($i in $items | Where-Object { $_.Key }) { Assert-True (((Get-DisplayWidth (Format-MenuLine $i)) + 5) -le 78) (Format-MenuLine $i) }
}
