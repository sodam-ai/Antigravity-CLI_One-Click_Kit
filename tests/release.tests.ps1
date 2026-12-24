$relAllow = 'Antigravity-CLI_One-Click_Kit.bat', 'menu.ps1', 'START_HERE_KO.txt', 'TROUBLESHOOT_KO.txt', 'COMMANDS_KO.txt',
    'README.md', 'README.en.md', 'README.html', 'README.en.html', 'LICENSE', 'NOTICE'
$relZipName = 'Antigravity-CLI-One-Click_Kit-0.10.0.zip'

function Invoke-Build([string]$Repo, [string]$Out) {
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'tools\Build-Release.ps1') -OutDir $Out
    $LASTEXITCODE
}
function Get-RelativeFiles([string]$Dir) {
    @([IO.Directory]::GetFiles($Dir, '*', 'AllDirectories') | ForEach-Object { $_.Substring($Dir.Length + 1).Replace('\', '/') } | Sort-Object)
}
function Expand-Build {
    $out = Join-Path (New-TestRoot) 'out'
    Assert-Equal 0 (Invoke-Build $script:TestRepo $out) 'build failed'
    $dest = Join-Path (New-TestRoot) "압축 풀기 & test"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory((Join-Path $out $relZipName), $dest)
    @{ Out = $out; Dest = $dest }
}

It 'zip holds exactly the allowed files plus images the READMEs use' {
    $b = Expand-Build
    $images = @(foreach ($n in 'README.md', 'README.en.md') {
        $t = [IO.File]::ReadAllText((Join-Path $script:TestRepo $n), [Text.Encoding]::UTF8)
        [regex]::Matches($t, '\]\((?:\./)?(docs/images/[^)#\s]+)') | ForEach-Object { $_.Groups[1].Value }
    })
    $expected = @(@($relAllow) + $images | Sort-Object -Unique)
    Assert-Equal ($expected -join ',') ((Get-RelativeFiles $b.Dest) -join ',')
}
It 'zip entry names use forward slashes' {
    $out = Join-Path (New-TestRoot) 'out'
    Assert-Equal 0 (Invoke-Build $script:TestRepo $out)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead((Join-Path $out $relZipName))
    try {
        $bad = @($z.Entries | Where-Object { $_.FullName.Contains('\') } | ForEach-Object { $_.FullName })
        Assert-Equal 0 $bad.Count ($bad -join ', ')
        Assert-True (@($z.Entries | Where-Object { $_.FullName -eq 'docs/images/help.png' }).Count -eq 1)
    } finally { $z.Dispose() }
}
It 'hash file matches the zip' {
    $b = Expand-Build
    $zip = Join-Path $b.Out $relZipName
    $line = [IO.File]::ReadAllText("$zip.sha256").Trim()
    Assert-Equal ('{0}  {1}' -f (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower(), $relZipName) $line
}
It 'extracted copy works from a Korean folder: links resolve, bytes unchanged, menu loads' {
    $b = Expand-Build
    foreach ($n in 'README.md', 'README.en.md') {
        $t = [IO.File]::ReadAllText((Join-Path $b.Dest $n), [Text.Encoding]::UTF8)
        foreach ($m in [regex]::Matches($t, '\]\((?!https?:|#)([^)#]+)')) {
            Assert-True (Test-Path -LiteralPath (Join-Path $b.Dest $m.Groups[1].Value)) "broken link in zip: $($m.Groups[1].Value)"
        }
    }
    foreach ($f in 'menu.ps1', 'Antigravity-CLI_One-Click_Kit.bat', 'START_HERE_KO.txt') {
        Assert-Equal (Get-FileHash -LiteralPath (Join-Path $script:TestRepo $f)).Hash (Get-FileHash -LiteralPath (Join-Path $b.Dest $f)).Hash $f
    }
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $b.Dest 'menu.ps1') -NoMenu
    Assert-Equal 0 $LASTEXITCODE
}
It 'rebuild does not keep stale content' {
    $out = Join-Path (New-TestRoot) 'out'
    [void][IO.Directory]::CreateDirectory($out)
    Set-Side $out $relZipName 'old junk'
    Set-Side $out 'stale.txt' 'old'
    Assert-Equal 0 (Invoke-Build $script:TestRepo $out)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [IO.Compression.ZipFile]::OpenRead((Join-Path $out $relZipName))
    try { Assert-True (@($z.Entries | Where-Object { $_.Name -eq 'stale.txt' }).Count -eq 0) } finally { $z.Dispose() }
}
It 'a missing required file fails the build and leaves no zip' {
    $copy = New-TestRoot
    [void][IO.Directory]::CreateDirectory((Join-Path $copy 'tools'))
    Copy-Item -LiteralPath (Join-Path $script:TestRepo 'tools\Build-Release.ps1') -Destination (Join-Path $copy 'tools')
    foreach ($f in $relAllow | Where-Object { $_ -ne 'COMMANDS_KO.txt' }) { Copy-Item -LiteralPath (Join-Path $script:TestRepo $f) -Destination $copy }
    $out = Join-Path $copy 'out'
    Assert-Equal 1 (Invoke-Build $copy $out)
    Assert-True (-not [IO.File]::Exists((Join-Path $out $relZipName)))
}
