function New-GuideContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $w = Join-Path $c.UserProfile 'w'; [void][IO.Directory]::CreateDirectory($w)
    Add-RecentFolder -Ctx $c -Path $w
    $c
}
function Get-Calls5($c) { @(Get-FakeCalls (Get-DefaultFakeDir $c)) }
function Get-SeenFlag($c) { Join-Path $c.LocalAppData 'AgyOneClickKit\guide-seen' }

It 'first launch waits on the guide; 0 or EOF starts nothing and keeps it unseen' {
    foreach ($a in @(@('0'), @())) {
        $c = New-GuideContext -Answers $a
        Assert-Equal 'cancelled' (Invoke-KitQuickStart -Ctx $c)
        Assert-Equal 0 (Get-Calls5 $c).Count
        Assert-True (-not [IO.File]::Exists((Get-SeenFlag $c)))
    }
}
It 'after Enter agy starts, and the next launch needs no input' {
    $c = New-GuideContext -Answers ''
    Assert-Equal 'started' (Invoke-KitQuickStart -Ctx $c)
    Assert-True ([IO.File]::Exists((Get-SeenFlag $c)))
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitQuickStart -Ctx $c }
    Assert-Equal 'started' $r.V
    Assert-True $out.Contains('/exit') 'note not shown'
    Assert-Equal 2 (Get-Calls5 $c).Count
}
It 'the guide is short and names only the five verified commands' {
    $out = Get-Console { Show-AgyGuide -Ctx (New-TestContext) }
    $lines = @($out.Trim() -split "`r?`n")
    Assert-True ($lines.Count -le 6) "$($lines.Count) lines"
    $cmds = @([regex]::Matches($out, '(?<![\w/\\])/[A-Za-z][\w-]*') | ForEach-Object { $_.Value } | Sort-Object -Unique)
    Assert-Equal '/exit,/help,/logout,/model,/usage' ($cmds -join ',')
    Assert-True $out.Contains('다를 수 있')
}

$sampleHelp = "Usage of agy.exe:`n  -c                              Short alias for --continue`n  --continue                      Continue the most recent conversation`n  --unknown-flag                  Something about update and --continue`n                                  continuation line mentioning update`n`nAvailable subcommands:`n  update          Update CLI`n  mic-serve       Serve microphone`n"

It 'annotated help keeps every original line in order and explains only known items' {
    $lines = @(Format-AnnotatedHelp -Text $sampleHelp)
    $original = @($sampleHelp -split "`n")
    $kept = @($lines | Where-Object { $_ -notmatch '^\s+→' })
    Assert-Equal ($original -join "`n").TrimEnd() ($kept -join "`n").TrimEnd()
    function Get-Next([string]$starts) { $i = 0; while ($i -lt $lines.Count -and -not $lines[$i].StartsWith($starts)) { $i++ }; "$($lines[$i + 1])" }
    foreach ($k in '  -c ', '  --continue ', '  update ', '  mic-serve ') { Assert-True ((Get-Next $k) -match '^\s+→') "no note after $k" }
    foreach ($k in '  --unknown-flag', '                                  continuation', 'Available') { Assert-True ((Get-Next $k) -notmatch '^\s+→') "note after $k" }
}
It 'every item the kit leaves out is marked as risky' {
    foreach ($k in '--dangerously-skip-permissions', '--remote-control', '--remote-agent', '--sandbox', 'mic-serve', 'remote-control', 'acp') {
        Assert-True $script:HelpNotes[$k].StartsWith('위험: 이 키트는 사용하지 않음') $k
    }
}
It 'the notes table is only read to annotate help' {
    $src = [IO.File]::ReadAllText((Join-Path $script:TestRepo 'menu.ps1'), [Text.Encoding]::UTF8)
    $uses = [regex]::Matches($src, '\$script:HelpNotes').Count
    $inFn = [regex]::Matches((Get-Command Format-AnnotatedHelp).Definition, '\$script:HelpNotes').Count
    Assert-Equal ($inFn + 1) $uses 'HelpNotes used outside its definition and the annotator'
}
It 'raw help printed to standard error is shown in full with notes' {
    $c = New-GuideContext -Answers 'H', 'y', ''
    Set-Side (Get-DefaultFakeDir $c) 'help-stderr.txt' $sampleHelp
    $out = Get-Console { $null = Invoke-KitAdvanced -Ctx $c }
    Assert-True $out.Contains('--unknown-flag')
    Assert-True $out.Contains('→')
    Assert-True $out.Contains('1.5.19 기준')
}
It 'raw help that cannot be read gives a Korean explanation' {
    $c = New-GuideContext -Answers 'H', 'y', ''
    $out = Get-Console { $null = Invoke-KitAdvanced -Ctx $c }
    Assert-True $out.Contains('도움말을 읽지 못했습니다')
}
It 'each view command is explained in Korean before it runs' {
    foreach ($k in '1', '2', '3', '4', '5', '6') {
        $c = New-GuideContext -Answers $k, ''
        $out = Get-Console { $null = Invoke-KitAdvanced -Ctx $c }
        Assert-True $script:ViewNotes[$k] "no note for $k"
        Assert-True $out.Contains($script:ViewNotes[$k]) "note not shown for $k"
    }
}
It 'install warns that the official messages are in English' {
    $c = New-TestContext -Answers 'y'
    $out = Get-Console { $null = Invoke-KitInstall -Ctx $c }
    Assert-True $out.Contains('영어')
}
