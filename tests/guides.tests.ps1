function Get-Guide([string]$Name) {
    $p = Join-Path $script:TestRepo $Name
    Assert-True ([IO.File]::Exists($p)) "missing $Name"
    [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8)
}
$guideNames = 'START_HERE_KO.txt', 'TROUBLESHOOT_KO.txt', 'COMMANDS_KO.txt'

It 'guide files have utf8 bom and crlf' {
    foreach ($n in $guideNames) {
        [void](Get-Guide $n)
        $b = [IO.File]::ReadAllBytes((Join-Path $script:TestRepo $n))
        Assert-True ($b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) "no BOM: $n"
        for ($i = 1; $i -lt $b.Length; $i++) { if ($b[$i] -eq 10) { Assert-True ($b[$i - 1] -eq 13) "bare LF: $n"; } }
    }
}
It 'start-here fits one screen and gives the first steps' {
    $t = Get-Guide 'START_HERE_KO.txt'
    Assert-True (@($t -split "`r`n").Count -le 40) 'too long'
    foreach ($w in '압축', 'menu.ps1', '[1]', '[3]', '[2]', '시험판', 'TROUBLESHOOT_KO.txt') { Assert-True $t.Contains($w) "lacks $w" }
}
It 'troubleshooting covers the common blocks and never tells people to disable protection' {
    $t = Get-Guide 'TROUBLESHOOT_KO.txt'
    foreach ($w in '압축', '보안 경고', '백신', '조직 정책', '오프라인', '설치', '로그인', '그럴 수 있') { Assert-True $t.Contains($w) "lacks $w" }
    foreach ($w in '끄세요', '해제하세요', '비활성화하세요') { Assert-True (-not $t.Contains($w)) "says $w" }
}
It 'command notes list only the five verified in-session commands' {
    $t = [regex]::Replace((Get-Guide 'COMMANDS_KO.txt'), 'https?://\S+', '')
    $found = @([regex]::Matches($t, '(?<![\w/\\])/[A-Za-z][\w-]*') | ForEach-Object { $_.Value } | Sort-Object -Unique)
    Assert-Equal '/exit,/help,/logout,/model,/usage' ($found -join ',')
}
It 'the launcher failure message points to the Korean guide' {
    $bat = [IO.File]::ReadAllText((Join-Path $script:TestRepo 'Antigravity-CLI_One-Click_Kit.bat'))
    Assert-True $bat.Contains('TROUBLESHOOT_KO.txt')
}
It 'READMEs list Esc and key handling as unverified and do not promise arrow behaviour' {
    $ko = Get-Guide 'README.md'
    Assert-True ($ko -match '(?m)^\|[^|\r\n]*Esc[^|\r\n]*\|\s*미검증') 'ko table lacks Esc row'
    Assert-True ($ko -match '(?m)^\|[^|\r\n]*한글 입력 상태[^|\r\n]*\|\s*미검증') 'ko table lacks Korean input row'
    Assert-True (-not $ko.Contains('상관없이 쓸 수 있습니다')) 'ko states unverified behaviour as fact'
    $en = Get-Guide 'README.en.md'
    Assert-True ($en -match '(?m)^\|[^|\r\n]*Esc[^|\r\n]*\|\s*Not verified') 'en table lacks Esc row'
    Assert-True (-not $en.Contains('Arrow keys always work')) 'en states unverified behaviour as fact'
}
It 'both READMEs show the two screenshots and they are real PNG files' {
    foreach ($n in 'README.md', 'README.en.md') {
        $t = Get-Guide $n
        foreach ($img in 'docs/images/main-menu.png', 'docs/images/help.png') { Assert-True $t.Contains($img) "$n lacks $img" }
    }
    foreach ($img in 'main-menu.png', 'help.png') {
        $p = Join-Path $script:TestRepo "docs\images\$img"
        Assert-True ([IO.File]::Exists($p)) "missing $img"
        $b = [IO.File]::ReadAllBytes($p)
        Assert-True ($b.Length -gt 5000 -and $b[0] -eq 0x89 -and $b[1] -eq 0x50 -and $b[2] -eq 0x4E -and $b[3] -eq 0x47) "not a PNG: $img"
    }
}
It 'both READMEs show the trial version and the troubleshooting guide' {
    foreach ($n in 'README.md', 'README.en.md') {
        $t = Get-Guide $n
        foreach ($w in '0.10.0', 'TROUBLESHOOT_KO.txt', 'START_HERE_KO.txt', '[H]') { Assert-True $t.Contains($w) "$n lacks $w" }
    }
}
