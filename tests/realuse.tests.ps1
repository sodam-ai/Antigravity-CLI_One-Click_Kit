# Fixes for what confused or surprised the first real user (2026-11-29).
function New-RealUseContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
function Get-WorkDir($c) { Join-Path $c.Documents 'AntigravityWork' }

It 'quick start makes the default work folder without a question and says so' {
    $c = New-RealUseContext -Answers ''
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitQuickStart -Ctx $c }
    Assert-Equal 'started' $r.V $out
    Assert-True ([IO.Directory]::Exists((Get-WorkDir $c)))
    Assert-True ($out.Contains('작업 폴더를 만들었습니다') -and $out.Contains('AI 는 여기서 일합니다')) $out
    Assert-True (-not $out.Contains('새로 만들까요')) 'still asks'
    Assert-True (-not $out.Contains($c.UserProfile)) 'home path shown'
}
It 'picking the default folder in the list also needs no extra question' {
    $c = New-RealUseContext -Answers '1', '1', ''
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitStart -Ctx $c }
    Assert-Equal 'started' $r.V $out
    Assert-True (-not $out.Contains('새로 만들까요')) $out
}
It 'a file in the way of the work folder is explained and agy is not started' {
    $c = New-RealUseContext
    [IO.File]::WriteAllText((Get-WorkDir $c), 'x')
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitQuickStart -Ctx $c }
    Assert-Equal 'blocked' $r.V $out
    Assert-True $out.Contains('작업 폴더를 만들지 못했습니다') $out
    Assert-Equal 0 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count
}

$script:OldName = 'agy.exe.1795871678417096800.old'
function Add-BinFile($c, [string]$Name) {
    $p = Join-Path (Get-DefaultFakeDir $c) $Name
    [IO.File]::WriteAllText($p, 'x')
    $p
}
It 'uninstall lists and removes the old program file an update left behind' {
    foreach ($answers in @(@('1', 'y'), @('2', '전부삭제'))) {
        $c = New-RealUseContext -Answers $answers
        $old = Add-BinFile $c $script:OldName
        $old2 = Add-BinFile $c 'agy.exe.42.old'
        $r = @{}
        $out = Get-Console { $r.V = Invoke-KitUninstall -Ctx $c }
        Assert-Equal 'done' $r.V $out
        Assert-True $out.Contains($script:OldName) 'not shown before deleting'
        Assert-True (-not [IO.File]::Exists($old) -and -not [IO.File]::Exists($old2)) $out
        Assert-True (-not [IO.Directory]::Exists((Join-Path $c.LocalAppData 'agy'))) 'folder left behind'
    }
}
It 'look-alike files are never deleted' {
    $c = New-RealUseContext -Answers '1', 'y'
    $keep = foreach ($n in 'agy.exe.old', 'agy.exe.12a.old', 'agy.exe.12.old.txt', 'xagy.exe.12.old', 'agy.exe.12.bak', 'notes.old') { Add-BinFile $c $n }
    $folder = Join-Path (Get-DefaultFakeDir $c) 'agy.exe.77.old'
    [void][IO.Directory]::CreateDirectory($folder)
    $out = Get-Console { $null = Invoke-KitUninstall -Ctx $c }
    foreach ($k in $keep) { Assert-True ([IO.File]::Exists($k)) "deleted: $k" }
    Assert-True ([IO.Directory]::Exists($folder)) 'a folder was deleted'
}
It 'cancelling keeps the old program file' {
    $c = New-RealUseContext -Answers '1', ''
    $old = Add-BinFile $c $script:OldName
    Assert-Equal 'cancelled' (Invoke-KitUninstall -Ctx $c)
    Assert-True ([IO.File]::Exists($old))
}
It 'only the old file can be removed when agy itself is already gone' {
    $c = New-TestContext -Answers '1', 'y'
    [void][IO.Directory]::CreateDirectory((Get-DefaultFakeDir $c))
    $old = Add-BinFile $c $script:OldName
    Assert-Equal 'done' (Invoke-KitUninstall -Ctx $c)
    Assert-True (-not [IO.File]::Exists($old))
}
It 'an old file reached through a linked folder is left alone' {
    $c = New-TestContext -Answers '1', 'y'
    $outside = New-TestRoot
    $victim = Join-Path $outside $script:OldName
    [IO.File]::WriteAllText($victim, 'x')
    [void][IO.Directory]::CreateDirectory((Join-Path $c.LocalAppData 'agy'))
    New-Item -ItemType Junction -Path (Get-DefaultFakeDir $c) -Target $outside | Out-Null
    try {
        $null = Get-Console { $null = Invoke-KitUninstall -Ctx $c }
        Assert-True ([IO.File]::Exists($victim)) 'deleted through a link'
    } finally { [IO.Directory]::Delete((Get-DefaultFakeDir $c), $false) }
}

It 'the first screen says what 1 and 9 really do' {
    $items = @(Get-MainItems -State ([pscustomobject]@{ Kind = 'default' }))
    $one = @($items | Where-Object { $_.Key -eq '1' })[0]
    $nine = @($items | Where-Object { $_.Key -eq '9' })[0]
    Assert-True $one.Desc.Contains('AI 와') $one.Desc
    Assert-True ($nine.Desc.Contains('프로그램만') -and $nine.Desc.Contains('설정까지')) $nine.Desc
}
It 'the uninstall choice names the biggest option plainly without promising everything' {
    $c = New-RealUseContext -Answers '0'
    $out = Get-Console { $null = Invoke-KitUninstall -Ctx $c }
    Assert-True ($out.Contains('최대한 지우기') -and $out.Contains('대화 기록·설정')) $out
    Assert-True (-not $out.Contains('완전')) 'promises a complete removal'
}
It 'install warns before the confirmation not to close or interrupt' {
    $c = New-TestContext -Answers 'n'
    $out = Get-Console { $null = Invoke-KitInstall -Ctx $c }
    $warn = $out.IndexOf('Ctrl+C')
    Assert-True ($warn -ge 0 -and $warn -lt $out.IndexOf('설치할까요?')) $out
    Assert-True $out.Contains('창을 닫') $out
}
