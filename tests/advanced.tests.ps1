function New-AdvContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}
# Runs the advanced menu with the answers (menu then returns on EOF) and returns recorded calls.
function Invoke-Adv {
    param([string[]]$Answers)
    $c = New-AdvContext -Answers $Answers
    $null = Invoke-KitAdvanced -Ctx $c
    , @(Get-FakeCalls (Get-DefaultFakeDir $c))
}

It 'user token rules' {
    foreach ($bad in '', '  ', '-x', '--env', 'a"b') { Assert-True (-not (Test-UserToken $bad)) "accepted <$bad>" }
    foreach ($ok in 'name', 'plug@market', 'https://x.example/mcp', 'C:\a b') { Assert-True (Test-UserToken $ok) "rejected <$ok>" }
}
It 'view items run exact commands without confirmation' {
    $expect = @{ '1' = 'models'; '2' = 'agents'; '3' = 'changelog'; '4' = 'plugin|list'; '5' = 'mcp|list'; '6' = 'conversations|list' }
    foreach ($k in $expect.Keys) {
        $calls = Invoke-Adv -Answers $k, ''
        Assert-Equal 1 $calls.Count $k
        Assert-Equal $expect[$k] $calls[0] $k
    }
}
It 'plugin validate passes the target as one argument' {
    $calls = Invoke-Adv -Answers '7', 'C:\my plugin', ''
    Assert-Equal 'plugin|validate|C:\my plugin' $calls[0]
}
It 'managed plugin and mcp commands run after confirmation' {
    $expect = @{ '8' = 'plugin|install|nm'; '9' = 'plugin|uninstall|nm'; 'E' = 'plugin|enable|nm'; 'D' = 'plugin|disable|nm'
                 'R' = 'mcp|remove|nm'; 'N' = 'mcp|enable|nm'; 'F' = 'mcp|disable|nm' }
    foreach ($k in $expect.Keys) {
        $calls = Invoke-Adv -Answers $k, 'nm', 'y', ''
        Assert-Equal $expect[$k] $calls[0] $k
        Assert-Equal 0 (Invoke-Adv -Answers $k, 'nm', 'n', '').Count "$k declined"
        Assert-Equal 0 (Invoke-Adv -Answers $k, '--all', 'y', '').Count "$k dash"
        Assert-Equal 0 (Invoke-Adv -Answers $k, '', 'y', '').Count "$k empty"
    }
}
It 'plugin import with and without a source' {
    Assert-Equal 'plugin|import|claude' (Invoke-Adv -Answers 'I', 'claude', 'y', '')[0]
    Assert-Equal 'plugin|import' (Invoke-Adv -Answers 'I', '', 'y', '')[0]
    Assert-Equal 0 (Invoke-Adv -Answers 'I', '-x', 'y', '').Count
}
It 'mcp add puts the command and its args after --' {
    $calls = Invoke-Adv -Answers 'M', 'fs', 'npx', '-y', '@modelcontextprotocol/server-filesystem', 'C:\work dir', '', 'y', ''
    Assert-Equal 'mcp|add|fs|--|npx|-y|@modelcontextprotocol/server-filesystem|C:\work dir' $calls[0]
}
It 'mcp add refuses secret options and dash-leading name or command' {
    foreach ($flag in '--env', '--header', '-e', '-H', '--env=A=B') {
        Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', 'cmd', $flag, '', 'y', '').Count $flag
    }
    Assert-Equal 0 (Invoke-Adv -Answers 'M', '--env', 'y', '').Count 'name'
    Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', '--header', '', 'y', '').Count 'command'
    Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', 'cmd', 'a"b', '', 'y', '').Count 'quote'
}
It 'mcp add refuses secret values glued to the short options' {
    foreach ($flag in '-eKEY=V', '-HAuthorization:x', '-HX-Key=1') {
        Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', 'cmd', $flag, '', 'y', '').Count $flag
    }
}
It 'mcp add still passes ordinary options that merely start with -e or -H' {
    foreach ($flag in '-enable', '-Help', '-y') {
        Assert-Equal "mcp|add|n|--|cmd|$flag" (Invoke-Adv -Answers 'M', 'n', 'cmd', $flag, '', 'y', '')[0] $flag
    }
}
It 'over-long typed values are refused before agy is started' {
    $long = 'a' * 40000
    Assert-Equal $false (Test-UserToken $long) 'token'
    Assert-Equal $true (Test-UserToken ('a' * 2000)) 'limit'
    Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', $long, '', 'y', '').Count 'command'
    Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', 'cmd', $long, '', 'y', '').Count 'extra line'
    $many = @('M', 'n', 'cmd') + @(1..10 | ForEach-Object { 'b' * 1000 }) + @('', 'y', '')
    Assert-Equal 0 (Invoke-Adv -Answers $many).Count 'many lines'
}
It 'mcp add stops on EOF without running' {
    Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', 'cmd', 'arg').Count
}
It 'excluded features are never passed to agy' {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:TestRepo 'menu.ps1'), [ref]$null, [ref]$null)
    # The Korean help-notes table names these items only to warn about them; every other literal is checked.
    $table = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$script:HelpNotes' }, $true)
    $from = if ($table) { $table.Extent.StartOffset } else { -1 }
    $to = if ($table) { $table.Extent.EndOffset } else { -1 }
    $literals = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) |
        Where-Object { $_.Extent.StartOffset -lt $from -or $_.Extent.StartOffset -ge $to } | ForEach-Object { $_.Value }
    foreach ($bad in '--dangerously-skip-permissions', '--remote-control', '--remote-agent', 'remote-control', 'mic-serve', 'acp', '--sandbox', 'clean', 'link') {
        Assert-True ($literals -cnotcontains $bad) "menu.ps1 has the argument literal $bad"
    }
}
It 'help covers first steps, in-session commands, links and disclaimer, and never runs agy' {
    $c = New-AdvContext
    $out = Get-Console { Show-KitHelp -Ctx $c }
    foreach ($w in '/help', '/logout', '/model', '/usage', '/exit', 'https://antigravity.google/docs', '비공식', '[1]', '[9]') {
        Assert-True $out.Contains($w) "help lacks $w"
    }
    Assert-True (-not $out.Contains('--dangerously')) 'risky option shown to beginners'
    Assert-Equal 0 @(Get-FakeCalls (Get-DefaultFakeDir $c)).Count
}
It 'raw agy help warns first and runs only after consent' {
    $c = New-AdvContext -Answers 'H', 'y', ''
    $r = @{}
    $out = Get-Console { $null = Invoke-KitAdvanced -Ctx $c }
    Assert-True $out.Contains('위험한 옵션') 'no warning'
    $calls = @(Get-FakeCalls (Get-DefaultFakeDir $c))
    Assert-Equal 1 $calls.Count
    Assert-Equal '--help' $calls[0]
    Assert-Equal 0 (Invoke-Adv -Answers 'H', 'n', '').Count 'declined'
    Assert-Equal 0 (Invoke-Adv -Answers 'H').Count 'eof'
}
It 'menu header shows the trial version' {
    $out = Get-Console { Show-MainMenu -Ctx (New-TestContext) }
    Assert-Equal '0.10.0' $script:KitVersion
    Assert-True ($out.Contains('0.10.0') -and $out.Contains('시험판')) $out
}
It 'advanced labels use plain words' {
    $labels = ($script:AdvancedItems | ForEach-Object { $_.Label }) -join "`n"
    Assert-True $labels.Contains('외부 도구 연결(MCP)')
    Assert-True $labels.Contains('플러그인 검사')
    Assert-True (-not $labels.Contains('validate')) $labels
}
It 'help works when agy is missing' {
    $out = Get-Console { Show-KitHelp -Ctx (New-TestContext) }
    Assert-True $out.Contains('/logout')
}
