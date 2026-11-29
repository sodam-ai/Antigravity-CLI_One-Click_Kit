function Add-File([string]$Path, [string]$Body = 'x') {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, $Body)
    $Path
}

# Builds every uninstall target plus files that must survive.
function New-UninstallContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    $L = $c.LocalAppData; $U = $c.UserProfile
    [void](New-FakeAgy (Join-Path $L 'agy\bin'))
    $c.Test.Targets = @{
        Exe     = Join-Path $L 'agy\bin\agy.exe'
        Staging = Add-File (Join-Path $L 'antigravity\staging\agy.exe')
        CliData = Join-Path $U '.gemini\antigravity-cli'
        KitFile = Add-File (Join-Path $L 'AgyOneClickKit\recent.txt')
        Backup  = Add-File (Join-Path $L 'AgyOneClickKit\path-backup\old.txt')
    }
    $ro = Add-File (Join-Path $c.Test.Targets.CliData 'conversations\a\readonly.db')
    [IO.File]::SetAttributes($ro, 'ReadOnly')
    $h = Add-File (Join-Path $c.Test.Targets.CliData '.hidden')
    [IO.File]::SetAttributes($h, 'Hidden')
    $keep = @(
        (Add-File (Join-Path $U '.gemini\oauth_creds.json') 'keep1'),
        (Add-File (Join-Path $U '.gemini\settings.json') 'keep2'),
        (Add-File (Join-Path $U '.gemini\config\mcp_config.json') 'keep3'),
        (Add-File (Join-Path $U '.gemini\antigravity\x') 'keep4'),
        (Add-File (Join-Path $L 'antigravity\other.dat') 'keep5')
    )
    $c.Test.Keep = @{}
    foreach ($k in $keep) { $c.Test.Keep[$k] = (Get-FileHash -LiteralPath $k).Hash }
    $c.PathStore.State.Exists = $true
    $c.PathStore.State.Value = "C:\keep;$(Join-Path $L 'agy\bin')"
    $c
}
function Assert-Survivors($c) {
    foreach ($k in $c.Test.Keep.Keys) {
        Assert-True ([IO.File]::Exists($k)) "deleted: $k"
        Assert-Equal $c.Test.Keep[$k] (Get-FileHash -LiteralPath $k).Hash $k
    }
}
function Assert-Untouched($c) {
    foreach ($p in $c.Test.Targets.Exe, $c.Test.Targets.Staging, $c.Test.Targets.KitFile) {
        Assert-True ([IO.File]::Exists($p)) "deleted: $p"
    }
    Assert-True ([IO.Directory]::Exists($c.Test.Targets.CliData))
    Assert-Equal 0 $c.PathStore.State.Writes
    Assert-Survivors $c
}

It 'stage 1 removes the program only' {
    $c = New-UninstallContext -Answers '1', 'y'
    Assert-Equal 'done' (Invoke-KitUninstall -Ctx $c)
    Assert-True (-not [IO.File]::Exists($c.Test.Targets.Exe))
    Assert-True (-not [IO.File]::Exists($c.Test.Targets.Staging))
    Assert-True (-not [IO.Directory]::Exists((Join-Path $c.LocalAppData 'agy')))
    Assert-True (-not [IO.Directory]::Exists((Join-Path $c.LocalAppData 'antigravity\staging')))
    Assert-True ([IO.Directory]::Exists($c.Test.Targets.CliData))
    Assert-True ([IO.File]::Exists($c.Test.Targets.KitFile))
    Assert-Equal 'C:\keep' $c.PathStore.State.Value
    Assert-Survivors $c
}
It 'unknown files in bin keep the folder' {
    $c = New-UninstallContext -Answers '1', 'y'
    $dll = Add-File (Join-Path $c.LocalAppData 'agy\bin\unknown.dll')
    Assert-Equal 'done' (Invoke-KitUninstall -Ctx $c)
    Assert-True ([IO.File]::Exists($dll))
}
It 'stage 2 also removes CLI data and kit data but keeps PATH backups' {
    $c = New-UninstallContext -Answers '2', '전부삭제'
    $r = @{}
    $out = Get-Console { $r.V = Invoke-KitUninstall -Ctx $c }
    Assert-Equal 'done' $r.V $out
    Assert-True (-not [IO.Directory]::Exists($c.Test.Targets.CliData)) 'cli data left'
    Assert-True (-not [IO.File]::Exists($c.Test.Targets.KitFile))
    Assert-True ([IO.File]::Exists($c.Test.Targets.Backup))
    Assert-True $out.Contains('다시 로그인해야 할 수 있')
    Assert-True ($out -notmatch '로그아웃(됐|되었|했습)') 'claims logout'
    Assert-Survivors $c
}
It 'links inside CLI data are removed without following them' {
    $c = New-UninstallContext -Answers '2', '전부삭제'
    $outside = New-TestRoot
    $precious = Add-File (Join-Path $outside 'sub\precious.txt') 'precious'
    $link = Join-Path $c.Test.Targets.CliData 'skills\linked'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $link))
    New-Item -ItemType Junction -Path $link -Target $outside | Out-Null
    Assert-Equal 'done' (Invoke-KitUninstall -Ctx $c)
    Assert-True ([IO.File]::Exists($precious)) 'followed the link'
    Assert-True (-not [IO.Directory]::Exists($c.Test.Targets.CliData))
}
It 'a linked CLI data folder or linked .gemini is skipped' {
    foreach ($which in 'cli', 'gemini') {
        $c = New-UninstallContext -Answers '2', '전부삭제'
        $link = if ($which -eq 'cli') { $c.Test.Targets.CliData } else { Join-Path $c.UserProfile '.gemini' }
        $moved = Join-Path (New-TestRoot) 'real'
        [IO.Directory]::Move($link, $moved)
        New-Item -ItemType Junction -Path $link -Target $moved | Out-Null
        try {
            $before = @([IO.Directory]::GetFiles($moved, '*', 'AllDirectories')).Count
            Assert-Equal 'partial' (Invoke-KitUninstall -Ctx $c) $which
            Assert-Equal $before @([IO.Directory]::GetFiles($moved, '*', 'AllDirectories')).Count $which
        } finally { [IO.Directory]::Delete($link, $false) }
    }
}
It 'tampered plan entries are refused' {
    $c = New-UninstallContext
    $evil = @(
        [pscustomobject]@{ Id = 'agyexe'; Path = (Join-Path $c.UserProfile '.gemini\oauth_creds.json'); Type = 'file'; Exists = $true },
        [pscustomobject]@{ Id = 'agydir'; Path = (Join-Path $c.LocalAppData 'agy'); Type = 'tree'; Exists = $true },
        [pscustomobject]@{ Id = 'clidata'; Path = (Join-Path $c.UserProfile '.gemini'); Type = 'tree'; Exists = $true },
        [pscustomobject]@{ Id = 'clidata'; Path = (Join-Path $c.UserProfile '.gemini\antigravity-cli\..'); Type = 'tree'; Exists = $true }
    )
    $res = @(Invoke-UninstallPlan -Ctx $c -Plan $evil)
    Assert-Equal 4 @($res | Where-Object { $_.Result -eq 'failed' }).Count
    Assert-Untouched $c
}
It 'plan paths come only from the context roots' {
    $c = New-UninstallContext
    foreach ($i in Get-UninstallPlan -Ctx $c -Stage 2) {
        Assert-True ($i.Path.StartsWith($c.LocalAppData + '\') -or $i.Path.StartsWith($c.UserProfile + '\') -or $i.Path.StartsWith($c.Desktop + '\')) $i.Path
    }
    Assert-Equal 7 @(Get-UninstallPlan -Ctx $c -Stage 1).Count
    Assert-Equal 9 @(Get-UninstallPlan -Ctx $c -Stage 2).Count
}
It 'a locked agy.exe gives partial, keeps the PATH entry and never says complete' {
    $c = New-UninstallContext -Answers '1', 'y'
    $lock = [IO.File]::Open($c.Test.Targets.Exe, 'Open', 'Read', 'None')
    try {
        $r = @{}
        $out = Get-Console { $r.V = Invoke-KitUninstall -Ctx $c }
        Assert-Equal 'partial' $r.V
        Assert-True (-not $out.Contains('완료')) $out
        Assert-Equal 0 $c.PathStore.State.Writes
    } finally { $lock.Close() }
}
It 'a locked file inside CLI data gives partial' {
    $c = New-UninstallContext -Answers '2', '전부삭제'
    $f = Add-File (Join-Path $c.Test.Targets.CliData 'busy.db')
    $lock = [IO.File]::Open($f, 'Open', 'Read', 'None')
    try { Assert-Equal 'partial' (Invoke-KitUninstall -Ctx $c) } finally { $lock.Close() }
    Assert-Survivors $c
}
It 'running agy blocks uninstall' {
    $c = New-UninstallContext -Answers '1', 'y'
    $c.Test.Log.Procs = @([pscustomobject]@{ Name = 'agy'; Path = $c.Test.Targets.Exe })
    Assert-Equal 'blocked' (Invoke-KitUninstall -Ctx $c)
    Assert-Untouched $c
}
It 'agy started after confirmation still blocks' {
    $c = New-UninstallContext -Answers '1', 'y'
    $n = @{ Calls = 0 }
    $c.GetProcesses = { $n.Calls++; if ($n.Calls -gt 1) { [pscustomobject]@{ Name = 'agy'; Path = $null } } }
    Assert-Equal 'blocked' (Invoke-KitUninstall -Ctx $c)
    Assert-Untouched $c
}
It 'external install is not uninstalled' {
    $ext = New-TestRoot; $exe = New-FakeAgy $ext
    $c = New-TestContext -Answers '1', 'y' -SearchPath $ext
    Assert-Equal 'blocked' (Invoke-KitUninstall -Ctx $c)
    Assert-True ([IO.File]::Exists($exe))
}
It 'cancel paths delete nothing' {
    foreach ($a in @(@('0'), @(), @('1', 'n'), @('1', ''), @('2', 'y'), @('2', '전부삭제 '), @('2'))) {
        $c = New-UninstallContext -Answers $a
        Assert-Equal 'cancelled' (Invoke-KitUninstall -Ctx $c) ($a -join ',')
        Assert-Untouched $c
    }
}
It 'nothing to remove is reported without error' {
    $c = New-TestContext -Answers '1', 'y'
    Assert-Equal 'done' (Invoke-KitUninstall -Ctx $c)
}
