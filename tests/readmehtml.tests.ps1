# The HTML READMEs must say exactly what the Markdown READMEs say.
$pairs = @(@('README.md', 'README.html'), @('README.en.md', 'README.en.html'))

function Read-Utf8Doc([string]$Name) {
    $p = Join-Path $script:TestRepo $Name
    Assert-True ([IO.File]::Exists($p)) "missing $Name"
    [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8)
}
# Only the characters a reader sees: no markup, no spacing.
function Get-MarkdownWords([string]$Text) {
    $inCode = $false
    $out = foreach ($line in ($Text -split "`r?`n")) {
        if ($line -match '^\s*```') { $inCode = -not $inCode; continue }
        if ($inCode) { $line; continue }
        if ($line -match '^\s*\|[\s:|-]+\|\s*$') { continue }
        $l = $line -replace '^\s*#{1,6}\s+', '' -replace '^\s*>\s?', '' -replace '^\s*([-]|\d+\.)\s+', ''
        $l = $l -replace '</?(details|summary)>', '' -replace '<a id="[^"]*"></a>', ''
        $l = $l -replace '!\[[^\]]*\]\([^)]*\)', '' -replace '\[((?:[^\[\]]|\[[^\]]*\])*)\]\((?:[^()\s]+)\)', '$1'
        $l
    }
    ($out -join '') -replace '[\s|*`]', ''
}
function Get-HtmlWords([string]$Html) {
    $body = [regex]::Match($Html, '(?s)<main>(.*)</main>').Groups[1].Value
    Assert-True ($body.Length -gt 100) 'no <main> content'
    $plain = [Net.WebUtility]::HtmlDecode(($body -replace '<[^>]+>', ''))
    $plain -replace '[\s|*`]', ''
}

It 'html readmes are exactly what the generator makes from the markdown' {
    $out = New-TestRoot
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $script:TestRepo 'tools\Build-ReadmeHtml.ps1') -OutDir $out
    Assert-Equal 0 $LASTEXITCODE 'generator failed'
    foreach ($p in $pairs) {
        $fresh = [IO.File]::ReadAllText((Join-Path $out $p[1]), [Text.Encoding]::UTF8)
        Assert-True ($fresh -ceq (Read-Utf8Doc $p[1])) "$($p[1]) is stale: run tools\Build-ReadmeHtml.ps1"
    }
}
It 'every visible character is the same in markdown and html' {
    foreach ($p in $pairs) {
        $md = Get-MarkdownWords (Read-Utf8Doc $p[0])
        $html = Get-HtmlWords (Read-Utf8Doc $p[1])
        $i = 0; while ($i -lt $md.Length -and $i -lt $html.Length -and $md[$i] -ceq $html[$i]) { $i++ }
        $near = { param($s) $s.Substring([Math]::Max(0, $i - 30), [Math]::Min(60, $s.Length - [Math]::Max(0, $i - 30))) }
        Assert-True ($md -ceq $html) "$($p[0]) differs at $i`: md=<$(& $near $md)> html=<$(& $near $html)>"
    }
}
It 'every link and picture in the markdown is in the html' {
    foreach ($p in $pairs) {
        $md = [regex]::Replace((Read-Utf8Doc $p[0]), '(?ms)^```.*?^```', '')
        $html = Read-Utf8Doc $p[1]
        foreach ($m in [regex]::Matches($md, '\]\(([^()\s]+)\)')) {
            $url = $m.Groups[1].Value -replace '^(\./)?README(\.en)?\.md$', 'README$2.html'
            $found = $html.Contains("href=`"$([Net.WebUtility]::HtmlEncode($url))`"") -or $html.Contains("src=`"$url`"")
            Assert-True $found "$($p[1]) lacks $url"
        }
    }
}
It 'every in-page link has a target and there are no outside scripts or styles' {
    foreach ($p in $pairs) {
        $html = Read-Utf8Doc $p[1]
        $ids = @([regex]::Matches($html, '\sid="([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
        foreach ($m in [regex]::Matches($html, 'href="#([^"]+)"')) { Assert-True ($ids -ccontains $m.Groups[1].Value) "$($p[1]) dead anchor #$($m.Groups[1].Value)" }
        Assert-Equal 0 ($ids.Count - @($ids | Sort-Object -Unique).Count) 'duplicate id'
        Assert-True (-not ($html -match '<script|<link |@import|url\(')) "$($p[1]) loads something"
    }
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
    Assert-Equal (& $shape (Read-Utf8Doc 'README.md')) (& $shape (Read-Utf8Doc 'README.en.md'))
}
It 'readmes carry every required section' {
    $t = Read-Utf8Doc 'README.md'
    foreach ($w in '## 목차', '사전 준비물', '필요 프로그램', '다운로드 방법', '설치 방법', '빠른 시작', '실행 방법', '사용 방법', '작동 방법', '명령어', '업데이트 내용 요약', '파일과 문서 위치', '워크플로우', '아키텍처', '보안과 데이터 흐름', '문제와 오류 대처', '자주 묻는 질문', '법률', '저작권', '라이선스', '상업적 이용') {
        Assert-True $t.Contains($w) "ko lacks $w"
    }
}
It 'readmes state the licence and commercial limits from the official pages' {
    foreach ($n in 'README.md', 'README.en.md') {
        $t = Read-Utf8Doc $n
        foreach ($w in 'through its supported interfaces', 'directly within third-party software', 'Violations may result in suspension', 'unavailable to users under 18', 'research, products, services and machine learning technologies','develop machine learning models', 'https://policies.google.com/terms', 'https://antigravity.google/docs/faq/', '2026-12-25') {
            Assert-True $t.Contains($w) "$n lacks $w"
        }
        # Sentences no longer on the official pages must not be quoted as current terms.
        foreach ($w in 'is a breach of this Agreement', 'is not supported under consumer plans') { Assert-True (-not $t.Contains($w)) "$n still quotes $w" }
    }
}
