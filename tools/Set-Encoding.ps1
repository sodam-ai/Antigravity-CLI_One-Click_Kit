# Normalizes line endings and encoding. ASCII only: must run before it has a BOM.
# .ps1 and root .txt guides -> UTF-8 with BOM, CRLF.  .bat -> ASCII, CRLF, no BOM.
$root = Split-Path -Parent $PSScriptRoot
$files = @()
$files += Get-ChildItem -LiteralPath $root -File | Where-Object { $_.Extension -in '.ps1', '.bat', '.txt' }
foreach ($sub in 'tests', 'tools') {
    $dir = Join-Path $root $sub
    if (Test-Path -LiteralPath $dir) {
        $files += Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Extension -in '.ps1', '.bat' }
    }
}
$strict = New-Object System.Text.UTF8Encoding($false, $true)
$unreadable = 0
foreach ($f in $files) {
    # A failed read must skip the file. Otherwise $text still holds the previous file
    # and would be written over this one.
    # ReadAllText switches to a lenient decoder when it sees a BOM, so decode the bytes here.
    try {
        $raw = [IO.File]::ReadAllBytes($f.FullName)
        $skip = if ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF) { 3 } else { 0 }
        $text = $strict.GetString($raw, $skip, $raw.Length - $skip)
    }
    catch { Write-Host "NOT UTF-8, left unchanged: $($f.Name)"; $unreadable++; continue }
    $text = ($text -replace "`r`n", "`n") -replace "`n", "`r`n"
    if ($f.Extension -eq '.bat') {
        if ($text -match '[^\x00-\x7F]') { Write-Host "NON-ASCII in $($f.Name)"; exit 1 }
        $enc = New-Object System.Text.ASCIIEncoding
        $bytes = $enc.GetBytes($text)
    } else {
        $enc = New-Object System.Text.UTF8Encoding($true)
        $bytes = [byte[]]($enc.GetPreamble() + $enc.GetBytes($text))
    }
    $old = [IO.File]::ReadAllBytes($f.FullName)
    if ([Convert]::ToBase64String($old) -ne [Convert]::ToBase64String($bytes)) {
        [IO.File]::WriteAllBytes($f.FullName, $bytes)
        Write-Host "normalized: $($f.Name)"
    }
}
if ($unreadable) { exit 1 }
exit 0
