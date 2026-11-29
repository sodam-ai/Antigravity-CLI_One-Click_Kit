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
It 'mcp add stops on EOF without running' {
    Assert-Equal 0 (Invoke-Adv -Answers 'M', 'n', 'cmd', 'arg').Count
}
It 'excluded features are never passed to agy' {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:TestRepo 'menu.ps1'), [ref]$null, [ref]$null)
    $literals = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { $_.Value }
    foreach ($bad in '--dangerously-skip-permissions', '--remote-control', '--remote-agent', 'remote-control', 'mic-serve', 'acp', '--sandbox', 'clean', 'link') {
        Assert-True ($literals -cnotcontains $bad) "menu.ps1 has the argument literal $bad"
    }
}
It 'help covers first steps, in-session commands, links and disclaimer, and runs agy --help' {
    $c = New-AdvContext
    $r = @{}
    $out = Get-Console { Show-KitHelp -Ctx $c }
    foreach ($w in '/help', '/logout', '/model', '/usage', '/exit', 'https://antigravity.google/docs', '비공식', '[1]', '[9]') {
        Assert-True $out.Contains($w) "help lacks $w"
    }
    Assert-Equal '--help' @(Get-FakeCalls (Get-DefaultFakeDir $c))[0]
}
It 'help works when agy is missing' {
    $out = Get-Console { Show-KitHelp -Ctx (New-TestContext) }
    Assert-True $out.Contains('/logout')
}
