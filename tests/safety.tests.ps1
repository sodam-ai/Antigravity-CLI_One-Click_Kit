# Protect the user's files: encoding tool, install backups, "agy is running" check.
function Invoke-EncodingToolCopy {
    $root = New-TestRoot
    [void][IO.Directory]::CreateDirectory((Join-Path $root 'tools'))
    Copy-Item -LiteralPath (Join-Path $script:TestRepo 'tools\Set-Encoding.ps1') -Destination (Join-Path $root 'tools')
    [IO.File]::WriteAllText((Join-Path $root 'a.ps1'), 'first file', (New-Object Text.UTF8Encoding($false)))
    $ansi = [byte[]](0xC7, 0xD1, 0xB1, 0xDB)
    [IO.File]::WriteAllBytes((Join-Path $root 'b.txt'), $ansi)
    $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\Set-Encoding.ps1') 2>&1
    @{ Root = $root; Exit = $LASTEXITCODE; Bytes = [IO.File]::ReadAllBytes((Join-Path $root 'b.txt')); Ansi = $ansi }
}

function New-InstallContext {
    param([string[]]$Answers)
    $c = New-TestContext -Answers $Answers -PathValue 'C:\keep-me'
    $dir = Join-Path $c.Documents 'WindowsPowerShell'
    [void][IO.Directory]::CreateDirectory($dir)
    [IO.File]::WriteAllText((Join-Path $dir 'profile.ps1'), "Set-Alias agy C:\mine.exe`r`n# my settings")
    $c
}
function Get-BackupFiles($Ctx, [string]$Kind) {
    $d = Join-Path $Ctx.LocalAppData "AgyOneClickKit\$Kind"
    if (-not [IO.Directory]::Exists($d)) { return @() }
    @([IO.Directory]::GetFiles($d, '*', 'AllDirectories'))
}

It 'the encoding tool leaves a non UTF-8 file untouched and reports failure' {
    $r = Invoke-EncodingToolCopy
    Assert-Equal ([Convert]::ToBase64String($r.Ansi)) ([Convert]::ToBase64String($r.Bytes)) 'file was overwritten'
    Assert-True ($r.Exit -ne 0) 'exit code hides the problem'
}

It 'install backs up PATH and the terminal start-up files before the installer runs' {
    $c = New-InstallContext 'y'
    $seen = @{}
    $c.RunInstaller = { $seen.Profile = @(Get-BackupFiles $c 'profile-backup').Count; $seen.Path = @(Get-BackupFiles $c 'path-backup').Count; 0 }.GetNewClosure()
    $out = Get-Console { $null = Invoke-KitInstall -Ctx $c }
    Assert-Equal 1 $seen.Profile 'profile backup missing before installer'
    Assert-Equal 1 $seen.Path 'PATH backup missing before installer'
    $copy = @(Get-BackupFiles $c 'profile-backup')[0]
    Assert-True ([IO.File]::ReadAllText($copy).Contains('# my settings')) 'backup content differs'
    Assert-True $out.Contains('profile.ps1:1') 'the alias that may be removed is not named'
    Assert-True (-not $out.Contains('C:\mine.exe')) 'profile content was shown'
    Assert-True $out.Contains('만 18세') 'age limit missing on the install screen'
}

It 'a cancelled install makes no backup' {
    $c = New-InstallContext 'n'
    $null = Get-Console { $null = Invoke-KitInstall -Ctx $c }
    Assert-Equal 0 @(Get-BackupFiles $c 'profile-backup').Count
    Assert-Equal 0 @(Get-BackupFiles $c 'path-backup').Count
}

It 'when the backup fails the installer runs only after a second yes' {
    foreach ($case in @(@{ Answers = 'y', ''; Runs = 0 }, @{ Answers = 'y', 'y'; Runs = 1 })) {
        $c = New-InstallContext $case.Answers
        [void][IO.Directory]::CreateDirectory((Join-Path $c.LocalAppData 'AgyOneClickKit'))
        [IO.File]::WriteAllText((Join-Path $c.LocalAppData 'AgyOneClickKit\profile-backup'), 'in the way')
        $null = Get-Console { $null = Invoke-KitInstall -Ctx $c }
        Assert-Equal $case.Runs $c.Test.Log.Installer
    }
}

It 'full removal keeps the terminal start-up backup' {
    $c = New-TestContext
    $kit = Join-Path $c.LocalAppData 'AgyOneClickKit'
    [void][IO.Directory]::CreateDirectory((Join-Path $kit 'profile-backup\x'))
    [IO.File]::WriteAllText((Join-Path $kit 'profile-backup\x\profile.ps1'), 'keep')
    [IO.File]::WriteAllText((Join-Path $kit 'recent.txt'), 'x')
    $null = Invoke-UninstallPlan -Ctx $c -Plan (Get-UninstallPlan -Ctx $c -Stage 2)
    Assert-True ([IO.File]::Exists((Join-Path $kit 'profile-backup\x\profile.ps1'))) 'backup was deleted'
    Assert-True (-not [IO.File]::Exists((Join-Path $kit 'recent.txt')))
}

It 'agy of another Windows sign-in session does not block the kit' {
    $c = New-TestContext
    $mine = $c.SessionId
    $c.Test.Log.Procs = @([pscustomobject]@{ Name = 'agy'; Path = $null; SessionId = $mine + 7 })
    Assert-True (-not (Test-AgyRunning -Ctx $c)) 'another session blocked'
    foreach ($p in
        [pscustomobject]@{ Name = 'agy'; Path = $null; SessionId = $mine },
        [pscustomobject]@{ Name = 'agy'; Path = 'D:\other\agy.exe'; SessionId = $mine + 7 },
        [pscustomobject]@{ Name = 'x'; Path = (Join-Path $c.LocalAppData 'agy\bin\agy.exe'); SessionId = $mine + 7 },
        [pscustomobject]@{ Name = 'agy'; Path = $null }) {
        $c.Test.Log.Procs = @($p)
        Assert-True (Test-AgyRunning -Ctx $c) "missed: $($p.Name) $($p.Path) $($p.SessionId)"
    }
}
