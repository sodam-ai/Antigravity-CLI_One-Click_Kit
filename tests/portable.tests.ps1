# These tests start real copies of the launcher. The child process gets fake profile folders and a
# PATH without agy, and the only input is 0 (quit) and Enter, so nothing on this PC is changed.
$script:PortBat = 'Antigravity-CLI_One-Click_Kit.bat'

function New-KitCopy {
    param([string]$Folder = 'kit', [string]$BatName = $script:PortBat, [string]$MenuText, [switch]$NoMenuFile)
    $root = New-TestRoot
    $dir = Join-Path $root $Folder
    [void][IO.Directory]::CreateDirectory($dir)
    $bat = Join-Path $dir $BatName
    [IO.File]::Copy((Join-Path $script:TestRepo $script:PortBat), $bat)
    $menu = Join-Path $dir 'menu.ps1'
    if ($MenuText) { [IO.File]::WriteAllText($menu, $MenuText, (New-Object Text.UTF8Encoding($true))) }
    elseif (-not $NoMenuFile) { [IO.File]::Copy((Join-Path $script:TestRepo 'menu.ps1'), $menu) }
    @{ Root = $root; Dir = $dir; Bat = $bat }
}

function Invoke-KitCopy {
    param($Kit, [string]$PathValue = "$env:SystemRoot\System32")
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Kit.Bat
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.WorkingDirectory = $env:SystemRoot
    $fake = Join-Path $Kit.Root 'fake-home'
    foreach ($d in "$fake\AppData\Local", "$fake\Documents") { [void][IO.Directory]::CreateDirectory($d) }
    $psi.EnvironmentVariables['LOCALAPPDATA'] = "$fake\AppData\Local"
    $psi.EnvironmentVariables['USERPROFILE'] = $fake
    $psi.EnvironmentVariables['Path'] = $PathValue
    $p = [Diagnostics.Process]::Start($psi)
    $out = $p.StandardOutput.ReadToEndAsync()
    $err = $p.StandardError.ReadToEndAsync()
    $p.StandardInput.Write("0`r`n`r`n`r`n")
    $p.StandardInput.Close()
    if (-not $p.WaitForExit(60000)) { & "$env:SystemRoot\System32\taskkill.exe" /T /F /PID $p.Id | Out-Null; throw 'launcher did not finish' }
    @{ Exit = $p.ExitCode; Text = $out.Result + $err.Result }
}

function Test-MenuShown($Run) { $Run.Text.Contains('[0]') -and $Run.Text.Contains('[7]') }

$portKo = -join [char[]](0xD55C, 0xAE00)
$portEmoji = [char]::ConvertFromUtf32(0x1F600)

It 'a renamed bat in an unusual folder starts the menu and exits cleanly' {
    $kit = New-KitCopy -Folder "$portKo $portEmoji & 'q' [1] (x) 100%!^" -BatName "$portKo kit & (2).bat"
    $run = Invoke-KitCopy $kit
    Assert-True (Test-MenuShown $run) $run.Text
    Assert-Equal 0 $run.Exit
}
It 'the launcher hands its own current name to the menu' {
    $stub = "param([string]`$KitBat)`r`n[IO.File]::WriteAllText((Join-Path `$PSScriptRoot 'got.txt'), `$KitBat, [Text.Encoding]::UTF8)`r`nexit 0`r`n"
    $kit = New-KitCopy -Folder "$portKo & 'q' [1] `$x 100%!^ (a)" -BatName "my $portKo `$kit's [2] 5%!^.bat" -MenuText $stub
    $run = Invoke-KitCopy $kit
    $got = Join-Path $kit.Dir 'got.txt'
    Assert-True ([IO.File]::Exists($got)) $run.Text
    Assert-Equal $kit.Bat ([IO.File]::ReadAllText($got, [Text.Encoding]::UTF8))
}
It 'a missing menu.ps1 is explained instead of closing silently' {
    $run = Invoke-KitCopy (New-KitCopy -NoMenuFile)
    Assert-True $run.Text.Contains('menu.ps1 was not found') $run.Text
    Assert-True $run.Text.Contains('TROUBLESHOOT_KO.txt') $run.Text
    Assert-True ($run.Exit -ne 0) 'exit code hides the failure'
}
It 'a negative or positive exit code from the menu shows the failure message' {
    foreach ($code in -196608, -1, 3) {
        $run = Invoke-KitCopy (New-KitCopy -MenuText "param([string]`$KitBat)`r`nexit $code`r`n")
        Assert-True $run.Text.Contains('Could not run the menu') "code $code : $($run.Text)"
        Assert-Equal 1 $run.Exit "code $code"
    }
}
It 'the menu starts even when PATH does not lead to powershell' {
    $run = Invoke-KitCopy (New-KitCopy) -PathValue "$env:SystemRoot\System32"
    Assert-True (Test-MenuShown $run) $run.Text
}
It 'the menu keeps the bat name it was given and falls back safely' {
    $dir = New-TestRoot
    $given = Join-Path $dir 'renamed.bat'
    [IO.File]::WriteAllText($given, '@echo off')
    $fallback = Join-Path $dir $script:PortBat
    Assert-Equal $given (Resolve-KitBatPath -Argument $given -ScriptRoot $dir)
    foreach ($bad in '', 'renamed.bat', (Join-Path $dir 'gone.bat'), (Join-Path $script:TestRepo 'menu.ps1'), 'D:\a|b.bat') {
        Assert-Equal $fallback (Resolve-KitBatPath -Argument $bad -ScriptRoot $dir) $bad
    }
    Assert-True ((Get-Command New-DefaultContext).Definition.Contains('Resolve-KitBatPath'))
}

function Set-KitBatName($c, [string]$NewName) {
    $new = Join-Path ([IO.Path]::GetDirectoryName($c.KitBat)) $NewName
    [IO.File]::Move($c.KitBat, $new)
    $c.KitBat = $new
}
It 'the shortcut works with names outside the Korean code page' {
    $c = New-TestContext
    $thai = -join [char[]](0x0E01, 0x0E02)
    $dir = Join-Path $c.Test.Root "$thai $portEmoji"
    [void][IO.Directory]::CreateDirectory($dir)
    $c.KitBat = Join-Path $dir "$portEmoji.bat"
    [IO.File]::WriteAllText($c.KitBat, '@echo off')
    Assert-Equal 'created' (New-KitShortcut -Ctx $c)
    Assert-Equal 'ours' (Get-ShortcutState -Ctx $c)
    Assert-Equal $c.KitBat (Get-ShortcutItem -Path (Get-ShortcutPath -Ctx $c)).Path
}
It 'after a rename the old kit shortcut is repaired only with consent' {
    $c = New-TestContext
    Assert-Equal 'created' (New-KitShortcut -Ctx $c)
    Set-KitBatName $c 'renamed.bat'
    Assert-Equal 'stale' (Get-ShortcutState -Ctx $c)
    $c.Test.Queue.Enqueue('')
    $null = Get-Console { Invoke-ShortcutMenu -Ctx $c }
    Assert-Equal 'stale' (Get-ShortcutState -Ctx $c) 'changed without Y'
    $c.Test.Queue.Enqueue('y')
    $out = Get-Console { Invoke-ShortcutMenu -Ctx $c }
    Assert-Equal 'ours' (Get-ShortcutState -Ctx $c) $out
    Assert-Equal $c.KitBat (Get-ShortcutItem -Path (Get-ShortcutPath -Ctx $c)).Path
}
It 'a marked shortcut whose kit still exists belongs to another copy' {
    $c = New-TestContext
    Assert-Equal 'created' (New-KitShortcut -Ctx $c)
    $second = Join-Path $c.Test.Root 'second.bat'
    [IO.File]::WriteAllText($second, '@echo off')
    $c.KitBat = $second
    Assert-Equal 'other' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'blocked' (New-KitShortcut -Ctx $c)
    Assert-Equal 'blocked' (Remove-KitShortcut -Ctx $c)
}
It 'a dead shortcut without the kit mark is left alone' {
    $c = New-TestContext
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut((Get-ShortcutPath -Ctx $c))
    $l.TargetPath = Join-Path $c.Test.Root 'never-existed.bat'
    $l.Save()
    Assert-Equal 'other' (Get-ShortcutState -Ctx $c)
    Assert-Equal 'blocked' (Remove-KitShortcut -Ctx $c)
}
It 'uninstall removes a stale kit shortcut' {
    $c = New-TestContext -Answers '1', 'y'
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    Assert-Equal 'created' (New-KitShortcut -Ctx $c)
    Set-KitBatName $c 'renamed.bat'
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitUninstall -Ctx $c }
    Assert-Equal 'done' $r.V $out
    Assert-Equal 'none' (Get-ShortcutState -Ctx $c) $out
}
It 'a failed create leaves no empty shortcut file behind' {
    $c = New-TestContext
    function Get-ShortcutItem { param([string]$Path) throw 'simulated shell failure' }
    Assert-Equal 'failed' (New-KitShortcut -Ctx $c)
    Assert-True (-not [IO.File]::Exists((Get-ShortcutPath -Ctx $c))) 'empty file left on the desktop'
}
It 'guides say what may be renamed and what Windows cannot run' {
    $t = [IO.File]::ReadAllText((Join-Path $script:TestRepo 'TROUBLESHOOT_KO.txt'), [Text.Encoding]::UTF8)
    foreach ($w in '이름을 바꿔도', 'menu.ps1', '%이름%', '너무 긴') { Assert-True $t.Contains($w) "troubleshoot lacks $w" }
    foreach ($n in 'START_HERE_KO.txt', 'README.md') {
        Assert-True ([IO.File]::ReadAllText((Join-Path $script:TestRepo $n), [Text.Encoding]::UTF8).Contains('이름을 바꿔도')) "$n lacks the rename rule"
    }
    Assert-True ([IO.File]::ReadAllText((Join-Path $script:TestRepo 'README.en.md'), [Text.Encoding]::UTF8).Contains('You can rename')) 'en lacks the rename rule'
}
