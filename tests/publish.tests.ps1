# What a copy on GitHub must carry.
function Read-PubDoc([string]$Name) { [IO.File]::ReadAllText((Join-Path $script:TestRepo $Name), [Text.Encoding]::UTF8) }

It 'readmes describe the public trial release and warn about the automatic source archives' {
    $ko = Read-PubDoc 'README.md'
    foreach ($w in 'v0.10.0', 'pre-release', 'Source code', '은 **공개**입니다') { Assert-True $ko.Contains($w) "ko lacks $w" }
    Assert-True (-not $ko.Contains('은 **비공개**입니다')) 'ko still calls the repository private'
    $en = Read-PubDoc 'README.en.md'
    foreach ($w in 'v0.10.0', 'pre-release', 'Source code', 'is **public**') { Assert-True $en.Contains($w) "en lacks $w" }
    Assert-True (-not $en.Contains('is **private**')) 'en still calls the repository private'
}
It 'license names the rights holder and keeps the Apache 2.0 text' {
    $l = Read-PubDoc 'LICENSE'
    Assert-True $l.Contains('Copyright 2026 SoDam AI Studio') 'holder missing'
    Assert-True (-not $l.Contains('[name of copyright owner]')) 'placeholder left'
    Assert-True ($l.Contains('Apache License') -and $l.Contains('Version 2.0, January 2004') -and $l.Contains('END OF TERMS AND CONDITIONS'))
}
It 'readmes explain settings, environment variables, testing, building, releasing and care in operation' {
    $ko = Read-PubDoc 'README.md'
    foreach ($w in '### 설정 방법과 환경 변수', 'AGY_CLI_DISABLE_AUTO_UPDATE', '### 테스트하는 방법', '### 빌드하는 방법', '### 배포하는 방법', '### 폴더 구조', '### 운영할 때 주의할 점', 'sodam-ai/Antigravity-CLI_One-Click_Kit', '**공개**') {
        Assert-True $ko.Contains($w) "ko lacks $w"
    }
    $en = Read-PubDoc 'README.en.md'
    foreach ($w in '### Settings and environment variables', 'AGY_CLI_DISABLE_AUTO_UPDATE', '### How to test', '### How to build', '### How to release', '### Folder structure', '### Care when operating', 'sodam-ai/Antigravity-CLI_One-Click_Kit', '**public**') {
        Assert-True $en.Contains($w) "en lacks $w"
    }
}
It 'git ignores internal notes and secret files' {
    foreach ($f in 'CHECKPOINT.md', '.env', '.env.local', 'server.pem', 'private.key', 'cert.pfx', 'docs/superpowers/x.md', '.remember/x', 'dist/x.zip') {
        $null = git -C $script:TestRepo check-ignore --no-index -q $f
        Assert-Equal 0 $LASTEXITCODE "not ignored: $f"
    }
}
