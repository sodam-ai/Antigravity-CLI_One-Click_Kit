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
