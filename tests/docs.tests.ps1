$docKo = Join-Path $script:TestRepo 'README.md'
$docEn = Join-Path $script:TestRepo 'README.en.md'
function Read-Doc1([string]$p) { Assert-True ([IO.File]::Exists($p)) "missing $p"; [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8) }

It 'both READMEs carry the required links and the delete phrase' {
    foreach ($p in $docKo, $docEn) {
        $t = Read-Doc1 $p
        foreach ($w in 'https://antigravity.google/terms/', 'https://antigravity.google/pricing/', 'https://antigravity.google/docs', 'ARM64', '전부삭제', 'SoDam AI Studio') {
            Assert-True $t.Contains($w) "$(Split-Path -Leaf $p) lacks $w"
        }
    }
}
It 'READMEs say unofficial and list what is unverified' {
    $ko = Read-Doc1 $docKo
    foreach ($w in '비공식', '미검증', '실제 설치', '실제 제거', '로그인', '로그아웃', '업데이트', '다른 Windows 버전') { Assert-True $ko.Contains($w) "ko lacks $w" }
    $en = Read-Doc1 $docEn
    foreach ($w in 'nofficial', 'ot verified', 'real install', 'real uninstall', 'sign-in', 'sign-out', 'update', 'other Windows versions') { Assert-True $en.Contains($w) "en lacks $w" }
}
It 'korean and english readmes have the same shape' {
    $shape = {
        param($t)
        $h = [regex]::Matches($t, '(?m)^#{2,3} ').Count
        $rows = [regex]::Matches($t, '(?m)^\|').Count
        $folds = [regex]::Matches($t, '(?m)^<details>').Count
        $code = [regex]::Matches($t, '(?m)^```').Count
        $anchors = (@([regex]::Matches($t, '<a id="([^"]+)"') | ForEach-Object { $_.Groups[1].Value }) -join ',')
        "headings=$h rows=$rows folds=$folds fences=$code anchors=$anchors"
    }
    Assert-Equal (& $shape (Read-Doc1 $docKo)) (& $shape (Read-Doc1 $docEn))
}
It 'readmes carry every required section' {
    $t = Read-Doc1 $docKo
    foreach ($w in '## 목차', '사전 준비물', '필요 프로그램', '다운로드 방법', '설치 방법', '빠른 시작', '실행 방법', '사용 방법', '작동 방법', '명령어', '업데이트 내용 요약', '파일과 문서 위치', '워크플로우', '아키텍처', '보안과 데이터 흐름', '문제와 오류 대처', '자주 묻는 질문', '법률', '저작권', '라이선스', '상업적 이용') {
        Assert-True $t.Contains($w) "ko lacks $w"
    }
}
It 'readmes state the licence and commercial limits from the official pages' {
    foreach ($n in 'README.md', 'README.en.md') {
        $t = Read-Doc1 (Join-Path $script:TestRepo $n)
        foreach ($w in 'through its supported interfaces', 'directly within third-party software', 'Violations may result in suspension', 'unavailable to users under 18', 'research, products, services and machine learning technologies','develop machine learning models', 'https://policies.google.com/terms', 'https://antigravity.google/docs/faq/', '2026-12-25') {
            Assert-True $t.Contains($w) "$n lacks $w"
        }
        # Sentences no longer on the official pages must not be quoted as current terms.
        foreach ($w in 'is a breach of this Agreement', 'is not supported under consumer plans') { Assert-True (-not $t.Contains($w)) "$n still quotes $w" }
    }
}
It 'relative links point to existing files' {
    foreach ($p in $docKo, $docEn) {
        foreach ($m in [regex]::Matches((Read-Doc1 $p), '\]\((?!https?:|#)([^)#]+)')) {
            $target = Join-Path $script:TestRepo $m.Groups[1].Value
            Assert-True (Test-Path -LiteralPath $target) "broken link $($m.Groups[1].Value)"
        }
    }
}
It 'license is Apache 2.0 and notice names the holder' {
    $l = Read-Doc1 (Join-Path $script:TestRepo 'LICENSE')
    Assert-True ($l.Contains('Apache License') -and $l.Contains('Version 2.0, January 2004') -and $l.Contains('END OF TERMS AND CONDITIONS'))
    $n = Read-Doc1 (Join-Path $script:TestRepo 'NOTICE')
    Assert-True ($n.Contains('Copyright 2026 SoDam AI Studio') -and $n.Contains('Google'))
}
It 'no personal paths or personal email in any file that would be published' {
    $needles = @($env:USERPROFILE, (Split-Path -Parent $script:TestRepo))
    $mail = "$(git config --global user.email)"
    if ($mail -and $mail -notlike '*@users.noreply.github.com') { $needles += $mail }
    $needles += @($needles | ForEach-Object { $_.Replace('\', '/') })
    $files = @(git -C $script:TestRepo -c core.quotepath=false ls-files --cached --others --exclude-standard)
    Assert-True ($files.Count -gt 5) 'file list is empty'
    $hits = foreach ($f in $files) {
        $full = Join-Path $script:TestRepo $f
        $text = [IO.File]::ReadAllText($full, [Text.Encoding]::UTF8)
        foreach ($n in $needles) { if ($text.IndexOf($n, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $f; break } }
    }
    Assert-Equal 0 @($hits).Count "personal data in: $(@($hits) -join ', ')"
}
