function Get-Doc9([string]$Name) { [IO.File]::ReadAllText((Join-Path $script:TestRepo $Name), [Text.Encoding]::UTF8) }

It 'guides describe the new first steps and numbers' {
    foreach ($n in 'README.md', 'START_HERE_KO.txt') {
        $t = Get-Doc9 $n
        foreach ($w in '[1] 설치하기(처음 설정)', '바로 시작') { Assert-True $t.Contains($w) "$n lacks $w" }
        Assert-True (-not $t.Contains('[1] 설치하기 → [3] 로그인')) "$n keeps the old order"
    }
    $en = Get-Doc9 'README.en.md'
    Assert-True ($en.Contains('first setup') -and $en.Contains('quick start')) 'en first steps'
}
It 'README menu tables match the new menu' {
    $ko = Get-Doc9 'README.md'
    foreach ($row in '| 1 | 바로 시작', '| 2 | 이어서 하기', '| 3 | 폴더 바꿔 시작', '| 4 | 로그인', '| 5 | 로그아웃', '| 6 | 업데이트', '| 7 | 문제 진단', '| 9 | 제거') { Assert-True $ko.Contains($row) "ko lacks row $row" }
    Assert-True (-not $ko.Contains('| 6 | 버전 확인')) 'old version row'
    $en = Get-Doc9 'README.en.md'
    foreach ($row in '| 1 | Quick start', '| 2 | Continue', '| 3 | Start in another folder', '| 4 | Sign in', '| 5 | Sign out', '| 6 | Update') { Assert-True $en.Contains($row) "en lacks row $row" }
}
It 'READMEs cover shortcut, sign-in folder and no administrator rights' {
    $ko = Get-Doc9 'README.md'
    foreach ($w in '바로가기', 'login-folder', '관리자 권한') { Assert-True $ko.Contains($w) "ko lacks $w" }
    $en = Get-Doc9 'README.en.md'
    foreach ($w in 'shortcut', 'login-folder', 'administrator') { Assert-True $en.Contains($w) "en lacks $w" }
}
It 'new behaviour is listed as unverified' {
    $ko = Get-Doc9 'README.md'
    foreach ($w in '바로 시작', '처음 설정 안내', '바탕화면 바로가기') { Assert-True ($ko -match "(?m)^\|[^|\r\n]*$w[^|\r\n]*\|[^\r\n]*미검증") "ko table lacks $w" }
}
It 'troubleshooting explains administrator prompts' {
    $t = Get-Doc9 'TROUBLESHOOT_KO.txt'
    Assert-True ($t.Contains('관리자') -and -not $t.Contains('[4] 로그아웃'))
}
# The internal checklist is not part of the copy on GitHub, so there it is counted as skipped.
if (-not [IO.File]::Exists((Join-Path $script:TestRepo 'docs\superpowers\new-account-verification.md'))) { $script:TestSkip++ }
else {
    It 'the new-account checklist uses the new numbers and records English screens' {
        $t = Get-Doc9 'docs\superpowers\new-account-verification.md'
        Assert-True $t.Contains('영어 문구') 'no column for English text'
        Assert-True ($t.Contains('`5` 로그아웃') -and $t.Contains('`6` 업데이트')) 'old numbers'
    }
}
