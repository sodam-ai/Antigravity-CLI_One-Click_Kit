# Builds the user download: only the files in the list below, plus images the READMEs use.
param([string]$OutDir)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $root 'dist' }
$stage = $null
try {
    $allow = @(
        'Antigravity-CLI_One-Click_Kit.bat', 'menu.ps1', 'START_HERE_KO.txt', 'TROUBLESHOOT_KO.txt',
        'COMMANDS_KO.txt', 'README.md', 'README.en.md', 'README.html', 'README.en.html', 'LICENSE', 'NOTICE'
    )
    foreach ($readme in 'README.md', 'README.en.md') {
        $text = [IO.File]::ReadAllText((Join-Path $root $readme), [Text.Encoding]::UTF8)
        $allow += [regex]::Matches($text, '\]\((?:\./)?(docs/images/[^)#\s]+)') | ForEach-Object { $_.Groups[1].Value }
    }
    $allow = @($allow | Sort-Object -Unique)

    # Check everything first so a failed build leaves no half-made zip.
    $missing = @($allow | Where-Object { -not [IO.File]::Exists((Join-Path $root $_)) })
    if ($missing.Count) { throw "missing files: $($missing -join ', ')" }
    $menu = [IO.File]::ReadAllText((Join-Path $root 'menu.ps1'), [Text.Encoding]::UTF8)
    $version = [regex]::Match($menu, "(?m)^\`$script:KitVersion = '([0-9.]+)'").Groups[1].Value
    if (-not $version) { throw 'version not found in menu.ps1' }

    $name = "Antigravity-CLI-One-Click_Kit-$version.zip"
    $zip = Join-Path $OutDir $name
    # A fresh staging folder: nothing from an earlier build can slip in.
    $stage = Join-Path ([IO.Path]::GetTempPath()) ('agykit-stage-' + [guid]::NewGuid().ToString('N'))
    foreach ($rel in $allow) {
        $target = Join-Path $stage $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy((Join-Path $root $rel), $target)
    }
    [void][IO.Directory]::CreateDirectory($OutDir)
    foreach ($old in $zip, "$zip.sha256") { if ([IO.File]::Exists($old)) { [IO.File]::Delete($old) } }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    # Entries are added one by one: CreateFromDirectory on older .NET writes backslashes,
    # which the zip format does not allow.
    Add-Type -AssemblyName System.IO.Compression
    $archive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($rel in $allow) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, (Join-Path $stage $rel), $rel.Replace('\', '/'))
        }
    } finally { $archive.Dispose() }
    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    [IO.File]::WriteAllText("$zip.sha256", "$hash  $name`r`n", (New-Object Text.ASCIIEncoding))
    Write-Host "built: $zip"
    Write-Host "sha256: $hash"
    $code = 0
} catch {
    Write-Host "build failed: $($_.Exception.Message)"
    $code = 1
} finally {
    # Our own freshly created temp folder; it only ever holds plain copied files.
    if ($stage -and [IO.Directory]::Exists($stage)) { [IO.Directory]::Delete($stage, $true) }
}
exit $code
