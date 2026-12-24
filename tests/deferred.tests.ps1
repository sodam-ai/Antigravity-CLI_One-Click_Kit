It 'keys typed early are dropped before the return prompt reads' {
    $body = (Get-Command Wait-Return).Definition
    $flush = $body.IndexOf('Clear-KeyBuffer')
    Assert-True ($flush -ge 0 -and $flush -lt $body.IndexOf('Read-Text')) 'buffer not cleared first'
}
It 'proxy authentication is a problem, other HTTP answers count as reachable' {
    Assert-True ((Get-HttpVerdict -StatusCode 407) -is [string])
    Assert-Equal 'proxy' (Get-HttpVerdict -StatusCode 407)
    foreach ($n in 200, 403, 404, 500) { Assert-True ((Get-HttpVerdict -StatusCode $n) -is [bool]) "$n" }
}
It 'diagnosis names the proxy and mentions network or security settings on failure' {
    $c = New-TestContext
    $c.TestUrl = { param($u) 'proxy' }
    $i = @(Get-KitDiagnosis -Ctx $c | Where-Object { $_.Id -eq 'server' })[0]
    Assert-Equal 'fail' $i.Status
    Assert-True $i.Detail.Contains('프록시') $i.Detail
    $c.TestUrl = { param($u) $false }
    $i = @(Get-KitDiagnosis -Ctx $c | Where-Object { $_.Id -eq 'server' })[0]
    Assert-True $i.Detail.Contains('네트워크나 보안 설정') $i.Detail
    $c.TestUrl = { param($u) $true }
    Assert-Equal 'ok' @(Get-KitDiagnosis -Ctx $c | Where-Object { $_.Id -eq 'server' })[0].Status
}
It 'the installer runs the exact official command on this console, with nothing redirected' {
    $psi = Get-InstallerStartInfo
    Assert-Equal 'powershell.exe' $psi.FileName
    Assert-Equal ('-NoProfile -Command "' + $script:InstallCommand + '"') $psi.Arguments
    Assert-True (-not $psi.UseShellExecute -and -not $psi.RedirectStandardOutput -and -not $psi.RedirectStandardError -and -not $psi.Verb)
    $src = [IO.File]::ReadAllText((Join-Path $script:TestRepo 'menu.ps1'), [Text.Encoding]::UTF8)
    Assert-True ($src -notmatch 'InstallCommand \| Out-Host') 'installer output still piped'
}
It 'alias scan reads only profile files and flags a BOM-less UTF-16 file' {
    $c = New-TestContext
    $d = Join-Path $c.Documents 'WindowsPowerShell'
    [void][IO.Directory]::CreateDirectory($d)
    [IO.File]::WriteAllText((Join-Path $d 'my-script.ps1'), 'Set-Alias agy x')
    [IO.File]::WriteAllText((Join-Path $d 'types.ps1xml'), 'Set-Alias agy x')
    $r = Find-AgyAliases -Ctx $c
    Assert-Equal 0 @($r.Hits).Count 'read a non-profile file'
    [IO.File]::WriteAllBytes((Join-Path $d 'profile.ps1'), [Text.Encoding]::Unicode.GetBytes('Set-Alias agy x'))
    $r = Find-AgyAliases -Ctx $c
    Assert-Equal 1 @($r.Unreadable).Count 'BOM-less UTF-16 reported as clean'
    [IO.File]::WriteAllText((Join-Path $d 'profile.ps1'), 'Set-Alias agy x', [Text.Encoding]::Unicode)
    Assert-Equal 1 @((Find-AgyAliases -Ctx $c).Hits).Count 'UTF-16 with BOM must still be read'
}
It 'READMEs tell people to take the release ZIP and check its hash' {
    foreach ($n in 'README.md', 'README.en.md') {
        $t = [IO.File]::ReadAllText((Join-Path $script:TestRepo $n), [Text.Encoding]::UTF8)
        Assert-True ($t.Contains('.sha256') -and $t.Contains('Antigravity-CLI-One-Click_Kit-0.10.0.zip')) $n
    }
}
