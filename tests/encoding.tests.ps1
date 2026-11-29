$encBat = Join-Path $script:TestRepo 'Antigravity-CLI_One-Click_Kit.bat'

function Get-BareLfCount([byte[]]$Bytes) {
    $n = 0
    for ($i = 0; $i -lt $Bytes.Length; $i++) {
        if ($Bytes[$i] -eq 10 -and ($i -eq 0 -or $Bytes[$i - 1] -ne 13)) { $n++ }
    }
    $n
}

It 'bat is ascii with crlf only' {
    Assert-True (Test-Path -LiteralPath $encBat) 'bat missing'
    $b = [IO.File]::ReadAllBytes($encBat)
    Assert-Equal 0 @($b | Where-Object { $_ -ge 128 }).Count 'non-ascii bytes'
    Assert-Equal 0 (Get-BareLfCount $b) 'bare LF'
}

$encScripts = @(Get-ChildItem -LiteralPath $script:TestRepo -Filter *.ps1 -File) +
    @(Get-ChildItem -LiteralPath (Join-Path $script:TestRepo 'tests') -Filter *.ps1 -File) +
    @(Get-ChildItem -LiteralPath (Join-Path $script:TestRepo 'tools') -Filter *.ps1 -File)

It 'every ps1 has utf8 bom and crlf' {
    foreach ($f in $encScripts) {
        $b = [IO.File]::ReadAllBytes($f.FullName)
        Assert-True ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) "no BOM: $($f.Name)"
        Assert-Equal 0 (Get-BareLfCount $b) "bare LF: $($f.Name)"
    }
}

It 'every ps1 parses' {
    foreach ($f in $encScripts) {
        $tokens = $null; $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
        Assert-Equal 0 @($errors).Count "parse errors in $($f.Name)"
    }
}

It 'menu.ps1 -NoMenu returns without prompting' {
    $menu = Join-Path $script:TestRepo 'menu.ps1'
    Assert-True (Test-Path -LiteralPath $menu) 'menu.ps1 missing'
    $out = & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $menu -NoMenu
    Assert-Equal 0 $LASTEXITCODE
    Assert-Equal 0 @($out).Count 'unexpected output'
}
