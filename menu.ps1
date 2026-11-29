param([switch]$NoMenu)

#region Context
$script:InstallCommand = 'irm https://antigravity.google/cli/install.ps1 | iex'

function Assert-SafeRoot {
    param([string]$Path, [string]$Name)
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path -notmatch '^([A-Za-z]:\\|\\\\)') {
        throw "$Name 경로가 비어 있거나 전체 경로가 아닙니다."
    }
    $full = [IO.Path]::GetFullPath($Path)
    if ($full.TrimEnd('\') -eq ([IO.Path]::GetPathRoot($full)).TrimEnd('\')) {
        throw "$Name 경로가 드라이브 최상위입니다."
    }
    $full.TrimEnd('\')
}

function New-KitContext {
    param(
        [string]$LocalAppData,
        [string]$UserProfile,
        [string]$Documents,
        [hashtable]$PathStore,
        [string]$SearchPath = '',
        [scriptblock]$GetProcesses = { @() },
        [scriptblock]$ReadLine = { $null },
        [scriptblock]$RunInstaller = { 1 },
        [scriptblock]$TestUrl = { param($u) $false },
        [string]$WindowsDir = $env:SystemRoot,
        [string[]]$ProgramDirs = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData),
        [bool]$UseKeys = $false
    )
    @{
        LocalAppData = Assert-SafeRoot $LocalAppData 'LocalAppData'
        UserProfile  = Assert-SafeRoot $UserProfile 'UserProfile'
        Documents    = Assert-SafeRoot $Documents 'Documents'
        PathStore    = $PathStore
        SearchPath   = $SearchPath
        GetProcesses = $GetProcesses
        ReadLine     = $ReadLine
        RunInstaller = $RunInstaller
        TestUrl      = $TestUrl
        WindowsDir   = $WindowsDir
        ProgramDirs  = @($ProgramDirs | Where-Object { $_ })
        UseKeys      = $UseKeys
    }
}

function New-DefaultContext {
    New-KitContext -LocalAppData $env:LOCALAPPDATA -UserProfile $env:USERPROFILE `
        -Documents ([Environment]::GetFolderPath('MyDocuments')) `
        -PathStore (New-RegistryPathStore -SubKey 'Environment') `
        -SearchPath $env:Path `
        -GetProcesses {
            Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
                $p = $null; try { $p = $_.Path } catch {}
                [pscustomobject]@{ Name = $_.ProcessName; Path = $p }
            }
        } `
        -ReadLine { Read-Host } `
        -RunInstaller {
            & powershell.exe -NoProfile -Command $script:InstallCommand | Out-Host
            $LASTEXITCODE
        } `
        -TestUrl {
            param($u)
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            [void](Invoke-WebRequest -Uri $u -Method Head -UseBasicParsing -TimeoutSec 10)
            $true
        } `
        -UseKeys (-not [Console]::IsInputRedirected)
}
#endregion

#region State
function Get-DefaultAgyPath($Ctx) { [IO.Path]::Combine($Ctx.LocalAppData, 'agy\bin\agy.exe') }
function Get-AgyBinDir($Ctx) { [IO.Path]::Combine($Ctx.LocalAppData, 'agy\bin') }

function ConvertTo-ComparablePath {
    param([string]$Entry)
    [Environment]::ExpandEnvironmentVariables($Entry.Trim().Trim('"')).TrimEnd('\').ToLowerInvariant()
}

# $Expand maps %LOCALAPPDATA% to the context root so tests never depend on the real one.
function Expand-KitPathEntry {
    param($Ctx, [string]$Entry)
    $e = $Entry.Trim().Trim('"')
    if ($Ctx) {
        $e = [regex]::Replace($e, '(?i)%LOCALAPPDATA%', { $Ctx.LocalAppData })
        $e = [regex]::Replace($e, '(?i)%USERPROFILE%', { $Ctx.UserProfile })
    }
    ConvertTo-ComparablePath $e
}

function Test-PathHasDir {
    param([string]$Value, [string]$Dir, $Ctx = $null)
    $want = ConvertTo-ComparablePath $Dir
    foreach ($entry in ("$Value" -split ';')) {
        if ($entry.Trim() -and (Expand-KitPathEntry $Ctx $entry) -eq $want) { return $true }
    }
    $false
}

function Get-AgyVersion {
    param([string]$Exe)
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $Exe
        $psi.Arguments = '--version'
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true
        $proc = [Diagnostics.Process]::Start($psi)
        $out = $proc.StandardOutput.ReadToEndAsync()
        [void]$proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit(20000)) { try { $proc.Kill() } catch {}; return $null }
        if ($proc.ExitCode -ne 0) { return $null }
        $m = [regex]::Match($out.Result.Trim(), '^\d+\.\d+\.\d+')
        if ($m.Success) { return $m.Value }
        return $null
    } catch { return $null }
}

function Find-ExternalAgy {
    param($Ctx)
    $default = ConvertTo-ComparablePath (Get-DefaultAgyPath $Ctx)
    foreach ($entry in ("$($Ctx.SearchPath)" -split ';')) {
        $dir = [Environment]::ExpandEnvironmentVariables($entry.Trim().Trim('"'))
        if (-not $dir) { continue }
        try {
            $candidate = [IO.Path]::Combine($dir, 'agy.exe')
            if ([IO.File]::Exists($candidate) -and (ConvertTo-ComparablePath $candidate) -ne $default) { return $candidate }
        } catch {}
    }
    $null
}

function Get-AgyState {
    param($Ctx)
    $default = Get-DefaultAgyPath $Ctx
    $kind = 'missing'; $exe = $null; $version = $null
    if ([IO.File]::Exists($default)) { $exe = $default; $kind = 'default' }
    else {
        $exe = Find-ExternalAgy $Ctx
        if ($exe) { $kind = 'external' }
    }
    if ($exe) {
        $version = Get-AgyVersion $exe
        if (-not $version) { $kind = 'broken' }
    }
    $registered = $false
    try {
        $p = & $Ctx.PathStore.Read
        $registered = Test-PathHasDir -Value $p.Value -Dir (Get-AgyBinDir $Ctx) -Ctx $Ctx
    } catch {}
    @{ Kind = $kind; Exe = $exe; Version = $version; PathRegistered = $registered }
}

function Get-RecommendedKey {
    param($State)
    if ($State.Kind -eq 'missing') { return '1' }
    if ($State.Kind -eq 'broken') { return '7' }
    if ($State.Kind -eq 'default' -and -not $State.PathRegistered) { return '7' }
    '2'
}

function Test-PathInside {
    param([string]$Path, [string]$Root)
    (ConvertTo-ComparablePath $Path).StartsWith((ConvertTo-ComparablePath $Root) + '\')
}

function Test-AgyRunning {
    param($Ctx)
    $agyDir = [IO.Path]::Combine($Ctx.LocalAppData, 'agy')
    $staging = [IO.Path]::Combine($Ctx.LocalAppData, 'antigravity\staging')
    foreach ($p in @(& $Ctx.GetProcesses)) {
        if ($p.Name -eq 'agy') { return $true }
        if ($p.Path -and ((Test-PathInside $p.Path $agyDir) -or (Test-PathInside $p.Path $staging))) { return $true }
    }
    $false
}
#endregion

if ($NoMenu) { return }
