param([switch]$NoMenu, [string]$KitBat = '')
# The launcher passes its own full path, so the .bat file can have any name.
$script:KitBatArgument = $KitBat

#region Context
$script:InstallCommand = 'irm https://antigravity.google/cli/install.ps1 | iex'
$script:KitVersion = '0.10.0'
$script:WindowTitle = '안티그래비티 CLI 원클릭 키트 (비공식)'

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
        [bool]$UseKeys = $false,
        [bool]$IsElevated = $false,
        [string]$Desktop = '',
        [string]$KitBat = '',
        # The Windows sign-in session of this kit window.
        [int]$SessionId = [Diagnostics.Process]::GetCurrentProcess().SessionId
    )
    @{
        SessionId    = $SessionId
        # Empty Desktop or KitBat turns the shortcut features off.
        Desktop      = if ($Desktop) { Assert-SafeRoot $Desktop 'Desktop' } else { '' }
        KitBat       = if ($KitBat) { Assert-SafeRoot $KitBat 'KitBat' } else { '' }
        IsElevated   = $IsElevated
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

# Moved folders can point at a drive root. The kit then turns the shortcut off, or falls
# back to the Documents folder under the profile, instead of refusing to start.
function Get-DefaultFolders {
    param([string]$UserProfile, [string]$Documents, [string]$Desktop)
    $usable = { param($p) try { Assert-SafeRoot $p 'folder' } catch { '' } }
    $docs = & $usable $Documents
    if (-not $docs) { $docs = [IO.Path]::Combine($UserProfile, 'Documents') }
    @{ Documents = $docs; Desktop = (& $usable $Desktop) }
}

# Anything that is not an existing .bat with a full path falls back to the shipped name.
function Resolve-KitBatPath {
    param([string]$Argument, [string]$ScriptRoot)
    try {
        if ($Argument -match '^([A-Za-z]:\\|\\\\)' -and [IO.Path]::GetExtension($Argument) -eq '.bat' -and [IO.File]::Exists($Argument)) {
            return [IO.Path]::GetFullPath($Argument)
        }
    } catch {}
    [IO.Path]::Combine($ScriptRoot, 'Antigravity-CLI_One-Click_Kit.bat')
}

function New-DefaultContext {
    $folders = Get-DefaultFolders -UserProfile $env:USERPROFILE -Documents ([Environment]::GetFolderPath('MyDocuments')) `
        -Desktop ([Environment]::GetFolderPath('DesktopDirectory'))
    New-KitContext -LocalAppData $env:LOCALAPPDATA -UserProfile $env:USERPROFILE `
        -Documents $folders.Documents `
        -PathStore (New-RegistryPathStore -SubKey 'Environment') `
        -SearchPath $env:Path `
        -GetProcesses {
            Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
                $p = $null; try { $p = $_.Path } catch {}
                [pscustomobject]@{ Name = $_.ProcessName; Path = $p; SessionId = $_.SessionId }
            }
        } `
        -ReadLine { [Console]::ReadLine() } `
        -RunInstaller {
            # Not piped: the installer writes straight to this window, so nothing is held back.
            $process = [Diagnostics.Process]::Start((Get-InstallerStartInfo))
            $process.WaitForExit()
            $process.ExitCode
        } `
        -TestUrl {
            param($u)
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            try {
                [void](Invoke-WebRequest -Uri $u -Method Head -UseBasicParsing -TimeoutSec 10)
                $true
            } catch { Resolve-UrlError $_.Exception }
        } `
        -UseKeys (-not [Console]::IsInputRedirected) `
        -IsElevated (Test-ProcessElevated) `
        -Desktop $folders.Desktop `
        -KitBat (Resolve-KitBatPath -Argument $script:KitBatArgument -ScriptRoot $PSScriptRoot)
}

function Get-InstallerStartInfo {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = '-NoProfile -Command "' + $script:InstallCommand + '"'
    $psi.UseShellExecute = $false
    $psi
}

# Only reads the current token. The kit never raises its own rights.
function Test-ProcessElevated {
    try {
        $me = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
        $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { $false }
}

function Get-HeaderNotices {
    param($Ctx)
    if ($Ctx.IsElevated) {
        '지금 관리자 권한으로 실행 중입니다. 이 키트는 관리자 권한이 필요 없습니다. 일반 실행을 권장합니다.'
    }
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
    # With an API key the Google sign-in is not needed.
    if ($State.Login -eq 'out' -and -not $env:GEMINI_API_KEY) { return '4' }
    '1'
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
        if ($p.Path -and ((Test-PathInside $p.Path $agyDir) -or (Test-PathInside $p.Path $staging))) { return $true }
        if ($p.Name -ne 'agy') { continue }
        # Another user's program in another sign-in session: its path cannot be read, and it
        # does not use this user's files. Anything less certain than that still blocks.
        if (-not $p.Path -and $null -ne $p.SessionId -and $p.SessionId -ne $Ctx.SessionId) { continue }
        return $true
    }
    $false
}
#endregion

#region Path
# Closures below must use only .NET and cmdlets: script functions are not visible inside them.
function New-RegistryPathStore {
    param([string]$SubKey = 'Environment', [switch]$NoNotify)
    $notify = -not $NoNotify
    @{
        Read  = {
            $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($SubKey)
            if (-not $k) { return @{ Exists = $false; Value = ''; Kind = $null } }
            try {
                if ($k.GetValueNames() -notcontains 'Path') { return @{ Exists = $false; Value = ''; Kind = $null } }
                $v = $k.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                @{ Exists = $true; Value = [string]$v; Kind = [string]$k.GetValueKind('Path') }
            } finally { $k.Close() }
        }.GetNewClosure()
        Write = {
            param($Value, $Kind)
            $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($SubKey)
            try { $k.SetValue('Path', [string]$Value, [Microsoft.Win32.RegistryValueKind]$Kind) } finally { $k.Close() }
            if ($notify) {
                # Setting and clearing a temporary user variable tells Windows the environment changed.
                [Environment]::SetEnvironmentVariable('AgyKitRefresh', '1', 'User')
                [Environment]::SetEnvironmentVariable('AgyKitRefresh', $null, 'User')
            }
        }.GetNewClosure()
    }
}

function Get-KitDataDir($Ctx) { [IO.Path]::Combine($Ctx.LocalAppData, 'AgyOneClickKit') }

function Save-PathBackup {
    param($Ctx, $Current)
    $dir = [IO.Path]::Combine((Get-KitDataDir $Ctx), 'path-backup')
    [void][IO.Directory]::CreateDirectory($dir)
    $file = [IO.Path]::Combine($dir, ('path-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss-fff')))
    $body = "Exists={0}`r`nKind={1}`r`nValue={2}`r`n" -f $Current.Exists, $Current.Kind, $Current.Value
    [IO.File]::WriteAllText($file, $body, (New-Object Text.UTF8Encoding($true)))
}

# The PowerShell files that are loaded when a terminal opens.
function Get-ProfileFiles {
    param($Ctx)
    foreach ($sub in 'WindowsPowerShell', 'PowerShell') {
        $dir = [IO.Path]::Combine($Ctx.Documents, $sub)
        if (-not [IO.Directory]::Exists($dir)) { continue }
        foreach ($name in 'profile.ps1', 'Microsoft.PowerShell_profile.ps1', 'Microsoft.VSCode_profile.ps1', 'Microsoft.PowerShellISE_profile.ps1') {
            $file = [IO.Path]::Combine($dir, $name)
            if ([IO.File]::Exists($file)) { $file }
        }
    }
}

# Copies them byte for byte before the installer may rewrite them. Returns the backup folder,
# or nothing when there was no file to copy. Throws when a copy fails.
function Save-ProfileBackup {
    param($Ctx)
    $files = @(Get-ProfileFiles -Ctx $Ctx)
    if (-not $files.Count) { return }
    $dir = [IO.Path]::Combine((Get-KitDataDir $Ctx), 'profile-backup', (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    foreach ($file in $files) {
        $to = [IO.Path]::Combine($dir, [IO.Path]::GetFileName([IO.Path]::GetDirectoryName($file)))
        [void][IO.Directory]::CreateDirectory($to)
        [IO.File]::Copy($file, [IO.Path]::Combine($to, [IO.Path]::GetFileName($file)))
    }
    $dir
}

function Set-UserPathValue {
    param($Ctx, $Current, [string]$NewValue)
    try {
        Save-PathBackup $Ctx $Current
        $kind = if ($Current.Exists -and $Current.Kind) { $Current.Kind } else { 'ExpandString' }
        & $Ctx.PathStore.Write $NewValue $kind
        $after = & $Ctx.PathStore.Read
        if ($after.Value -ceq $NewValue) { return 'changed' }
        'failed'
    } catch { 'failed' }
}

function Add-UserPathDir {
    param($Ctx, [string]$Dir)
    try { $cur = & $Ctx.PathStore.Read } catch { return 'failed' }
    $value = if ($cur.Exists) { [string]$cur.Value } else { '' }
    if (Test-PathHasDir -Value $value -Dir $Dir -Ctx $Ctx) { return 'unchanged' }
    $new = if (-not $value) { $Dir } elseif ($value.EndsWith(';')) { $value + $Dir } else { "$value;$Dir" }
    Set-UserPathValue $Ctx $cur $new
}

function Remove-UserPathDir {
    param($Ctx, [string]$Dir)
    try { $cur = & $Ctx.PathStore.Read } catch { return 'failed' }
    if (-not $cur.Exists -or -not (Test-PathHasDir -Value $cur.Value -Dir $Dir -Ctx $Ctx)) { return 'unchanged' }
    $want = ConvertTo-ComparablePath $Dir
    $kept = @(([string]$cur.Value -split ';') | Where-Object { -not ($_.Trim() -and (Expand-KitPathEntry $Ctx $_) -eq $want) })
    Set-UserPathValue $Ctx $cur ($kept -join ';')
}
#endregion

#region Actions
function ConvertTo-SafeNativeArg {
    param([string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { throw '빈 값은 전달할 수 없습니다.' }
    if ($Value.Contains('"')) { throw '큰따옴표(")가 든 값은 전달할 수 없습니다.' }
    if ($Value -notmatch '\s') { return $Value }
    # Backslashes right before the closing quote must be doubled.
    $trail = [regex]::Match($Value, '\\*$').Value
    '"' + $Value + $trail + '"'
}

# agy shares this console, so Ctrl+C reaches the kit too and would end its script. While agy runs,
# the kit's own process swallows Ctrl+C and Ctrl+Break. A handler is not inherited, so agy still gets it.
function Enter-CtrlGuard {
    if (-not ('AgyKit.CtrlGuard' -as [type])) {
        Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace AgyKit {
    public static class CtrlGuard {
        public delegate bool Handler(uint type);
        [DllImport("kernel32.dll")] static extern bool SetConsoleCtrlHandler(Handler handler, bool add);
        static readonly Handler Swallow = t => t == 0 || t == 1;
        public static void Enter() { SetConsoleCtrlHandler(Swallow, true); }
        public static void Exit() { SetConsoleCtrlHandler(Swallow, false); }
    }
}
'@
    }
    [AgyKit.CtrlGuard]::Enter()
}

function Exit-CtrlGuard { [AgyKit.CtrlGuard]::Exit() }

# agy is interactive: it must inherit the console. Calling it with '&' inside a function whose
# result is captured would redirect its screen, so it is started as a process and
# the exit code is returned through $script:LastAgyExit. This function emits nothing.
function Invoke-Agy {
    param($Ctx, [string]$Exe, [string[]]$Arguments = @(), [string]$WorkingDirectory)
    $script:LastAgyExit = -1
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = (@($Arguments | ForEach-Object { ConvertTo-SafeNativeArg $_ }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.WorkingDirectory = if ($WorkingDirectory) { $WorkingDirectory } else { $Ctx.UserProfile }
    Enter-CtrlGuard
    try {
        $proc = [Diagnostics.Process]::Start($psi)
        $proc.WaitForExit()
        $script:LastAgyExit = $proc.ExitCode
    } finally { Exit-CtrlGuard }
}

function Invoke-KitInstall {
    param($Ctx)
    $state = Get-AgyState -Ctx $Ctx
    if ($state.Kind -ne 'missing') {
        Write-KitLine "이미 설치 파일이 있습니다: $(Hide-HomePath -Ctx $Ctx -Text $state.Exe)" 'Yellow'
        Write-KitLine '공식 설치 스크립트는 파일이 있으면 다시 설치하지 않습니다.'
        $next = switch ($state.Kind) { 'broken' { '7' } 'external' { '1' } default { '6' } }
        if ($state.Kind -eq 'external') { Write-KitLine '다른 설치 도구로 설치한 것으로 보여 중복 설치를 하지 않습니다.' }
        Write-KitLine "다음: [$next]번" 'Cyan'
        return 'skipped'
    }
    Write-KitLine 'Antigravity CLI 를 설치합니다.' 'White'
    Write-KitLine "실행하는 공식 명령: $($script:InstallCommand)"
    Write-KitLine '바뀌는 것: 내 사용자 폴더에 프로그램이 설치됩니다.'
    Write-KitLine '설치 과정에서 PATH(명령 찾기 목록)와 터미널 시작 설정이 바뀔 수 있습니다.'
    Write-KitLine '  - 내가 만들어 둔 agy 별칭은 지워질 수 있습니다. 시작하기 전에 설정 파일을 백업합니다.'
    foreach ($hit in @((Find-AgyAliases -Ctx $Ctx).Hits)) {
        Write-KitLine "    지워질 수 있는 별칭: $(Hide-HomePath -Ctx $Ctx -Text ('{0}:{1}' -f $hit.File, $hit.Line))" 'Yellow'
    }
    Write-KitLine '만 18세 미만은 Antigravity 를 쓸 수 없습니다(Google 공식 FAQ).' 'Yellow'
    Write-KitLine '이용 약관: https://antigravity.google/terms/'
    Write-KitLine '설치가 끝날 때까지 창을 닫거나 Ctrl+C 를 누르지 마세요.' 'Yellow'
    if (-not (Confirm-YesNo $Ctx '설치할까요?')) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    try {
        $current = & $Ctx.PathStore.Read
        Save-PathBackup $Ctx $current
        $saved = Save-ProfileBackup -Ctx $Ctx
        if ($saved) { Write-KitLine "터미널 시작 설정을 백업했습니다: $(Hide-HomePath -Ctx $Ctx -Text $saved)" }
    } catch {
        Write-KitLine "백업하지 못했습니다: $(Hide-HomePath -Ctx $Ctx -Text $_.Exception.Message)" 'Red'
        if (-not (Confirm-YesNo $Ctx '백업 없이 설치할까요?')) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    }
    Write-KitLine '이제 공식 설치 프로그램의 영어 메시지가 나옵니다. 끝나면 결과를 한글로 알려 드립니다.' 'Cyan'
    $code = $null
    try { $code = @(& $Ctx.RunInstaller)[-1] }
    catch { Write-KitLine "설치 실행 중 오류: $($_.Exception.Message)" 'Red' }
    $after = Get-AgyState -Ctx $Ctx
    if ($after.Kind -ne 'default') {
        Show-Result -Ok $false -Message '설치를 확인하지 못했습니다. 인터넷 연결과 위의 메시지를 확인하세요.' -NextKey '7'
        return 'failed'
    }
    if ("$code" -ne '0') { Write-KitLine "주의: 설치 명령이 종료 코드 $code 로 끝났습니다. 아래는 설치된 파일로 판정한 결과입니다." 'Yellow' }
    if (-not $after.PathRegistered) {
        Show-Result -Ok $true -Message "설치됐습니다(버전 $($after.Version)). 다만 PATH 등록이 확인되지 않았습니다." -NextKey '7'
        return 'installed-no-path'
    }
    Show-Result -Ok $true -Message "설치됐습니다(버전 $($after.Version))." -NextKey '4'
    'installed'
}

function Invoke-KitUpdate {
    param($Ctx)
    $state = Get-AgyState -Ctx $Ctx
    if ($state.Kind -eq 'external') {
        Show-Problem -Cause "다른 위치에 설치돼 있습니다: $(Hide-HomePath -Ctx $Ctx -Text $state.Exe)" -Fix '설치할 때 사용한 도구로 업데이트하세요.'
        return 'blocked'
    }
    if ($state.Kind -ne 'default') {
        Show-Problem -Cause '지금은 업데이트할 수 있는 상태가 아닙니다.' -Fix '문제 진단으로 상태를 확인하세요.' -NextKey '7'
        return 'blocked'
    }
    if (Test-AgyRunning -Ctx $Ctx) {
        Show-Problem -Cause 'Antigravity CLI 가 실행 중입니다.' -Fix '열려 있는 agy 창을 모두 닫고 다시 시도하세요. 창이 없는데도 이 안내가 나오면 PC 를 다시 시작하세요.' -NextKey '6'
        return 'blocked'
    }
    Write-KitLine "현재 버전: $($state.Version)"
    Write-KitLine '참고: agy 에는 자체 자동 업데이트도 있어 이 메뉴와 별개로 동작할 수 있습니다.'
    if (-not (Confirm-YesNo $Ctx '업데이트를 실행할까요?')) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    Invoke-Agy -Ctx $Ctx -Exe $state.Exe -Arguments 'update'
    $code = $script:LastAgyExit
    $after = Get-AgyVersion $state.Exe
    if ($code -ne 0 -or -not $after) {
        Show-Result -Ok $false -Message "업데이트에 실패했습니다(종료 코드 $code)." -NextKey '7'
        return 'failed'
    }
    if ($after -ne $state.Version) {
        Show-Result -Ok $true -Message "새 버전으로 바뀌었습니다: $($state.Version) → $after" -NextKey '1'
        return 'updated'
    }
    Write-KitLine "버전 변화 없음($after). 이미 최신인지는 키트가 확인할 수 없습니다. 위의 agy 메시지를 확인하세요." 'Yellow'
    'unchanged'
}

function Resolve-FullFolder {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path -notmatch '^([A-Za-z]:\\|\\\\)') { return $null }
    try {
        $full = [IO.Path]::GetFullPath($Path)
        if (-not [IO.Directory]::Exists($full)) { return $null }
        if ($full.Length -gt 3) { $full = $full.TrimEnd('\') }
        $full
    } catch { $null }
}

function Get-FolderRisk {
    param($Ctx, [string]$Path)
    $full = Resolve-FullFolder $Path
    if (-not $full) { return 'invalid' }
    $p = $full.TrimEnd('\').ToLowerInvariant()
    $under = { param($root) $r = ([string]$root).TrimEnd('\').ToLowerInvariant(); $r -and ($p -eq $r -or $p.StartsWith("$r\")) }
    if (& $under $Ctx.WindowsDir) { return 'deny' }
    if ($p -eq ([IO.Path]::GetPathRoot($full)).TrimEnd('\').ToLowerInvariant()) { return 'warn' }
    # The home folder itself, or any folder that contains it.
    $home2 = $Ctx.UserProfile.ToLowerInvariant()
    if ($home2 -eq $p -or $home2.StartsWith("$p\")) { return 'warn' }
    foreach ($d in $Ctx.ProgramDirs) { if (& $under $d) { return 'warn' } }
    'ok'
}

function Get-DefaultWorkDir($Ctx) { [IO.Path]::Combine($Ctx.Documents, 'AntigravityWork') }

# The kit's own empty work folder is made without asking: the question confused people
# who thought they were installing. Broad or important folders are still confirmed.
function New-DefaultWorkDir {
    param($Ctx, [string]$Path)
    try { [void][IO.Directory]::CreateDirectory($Path) }
    catch {
        Show-Problem -Cause "작업 폴더를 만들지 못했습니다: $(Format-ShortPath -Ctx $Ctx -Path $Path)" -Fix '같은 이름의 파일이 있는지 확인하거나 [3] 폴더 바꿔 시작을 쓰세요.' -NextKey '3'
        return $false
    }
    Write-KitLine "작업 폴더를 만들었습니다: $(Format-ShortPath -Ctx $Ctx -Path $Path) (AI 는 여기서 일합니다)" 'Cyan'
    $true
}

function Get-RecentFolders {
    param($Ctx)
    $file = [IO.Path]::Combine((Get-KitDataDir $Ctx), 'recent.txt')
    if (-not [IO.File]::Exists($file)) { return @() }
    try { $lines = [IO.File]::ReadAllLines($file, [Text.Encoding]::UTF8) } catch { return @() }
    @($lines | Where-Object { $_ -and [IO.Directory]::Exists($_) } | Select-Object -First 8)
}

function Add-RecentFolder {
    param($Ctx, [string]$Path)
    try {
        $dir = Get-KitDataDir $Ctx
        [void][IO.Directory]::CreateDirectory($dir)
        $clean = if ($Path.Length -gt 3) { $Path.TrimEnd('\') } else { $Path }
        $rest = @(Get-RecentFolders -Ctx $Ctx | Where-Object { $_.TrimEnd('\') -ne $clean.TrimEnd('\') })
        $all = @(@($clean) + $rest | Select-Object -First 8)
        [IO.File]::WriteAllLines([IO.Path]::Combine($dir, 'recent.txt'), [string[]]$all, (New-Object Text.UTF8Encoding($true)))
    } catch {}   # The recent list is a convenience only.
}

function Select-StartFolder {
    param($Ctx)
    $default = Get-DefaultWorkDir $Ctx
    $recent = @(Get-RecentFolders -Ctx $Ctx | Where-Object { $_ -ne $default } | Select-Object -First 7)
    $items = @(@{ Key = '1'; Label = "기본 작업 폴더 (추천): $(Format-ShortPath -Ctx $Ctx -Path $default)" })
    for ($i = 0; $i -lt $recent.Count; $i++) { $items += @{ Key = "$($i + 2)"; Label = "최근: $(Format-ShortPath -Ctx $Ctx -Path $recent[$i])" } }
    $items += @{ Key = 'P'; Label = '폴더 경로 직접 입력' }
    $items += @{ Key = '0'; Label = '취소' }
    $key = Read-Choice -Ctx $Ctx -Items $items -DefaultKey '1' -Header {
        Write-Host ''
        Write-KitLine '어느 폴더에서 작업할까요? AI 는 이 폴더의 파일을 읽고 바꿀 수 있습니다.' 'White'
    }
    if ($null -eq $key -or $key -eq '0') { return $null }
    if ($key -eq '1') {
        if (-not [IO.Directory]::Exists($default) -and -not (New-DefaultWorkDir -Ctx $Ctx -Path $default)) { return $null }
        $path = $default
    } elseif ($key -eq 'P') {
        $path = "$(Read-Text $Ctx '폴더 경로를 붙여 넣고 Enter:')".Trim().Trim('"')
    } else {
        $path = $recent[[int]$key - 2]
    }
    Confirm-StartFolder -Ctx $Ctx -Path $path
}

# Applies the folder risk rules. Returns the folder to use, or nothing.
function Confirm-StartFolder {
    param($Ctx, [string]$Path)
    $risk = Get-FolderRisk -Ctx $Ctx -Path $Path
    if ($risk -eq 'invalid') { Show-Problem -Cause '존재하는 폴더의 전체 경로가 아닙니다.' -Fix '예: D:\작업\내폴더'; return $null }
    if ($risk -eq 'deny') { Show-Problem -Cause 'Windows 시스템 폴더입니다.' -Fix '다른 작업 폴더를 고르세요.'; return $null }
    if ($risk -eq 'warn') {
        Write-KitLine "주의: 범위가 아주 넓거나 중요한 폴더입니다($(Format-ShortPath -Ctx $Ctx -Path $Path)). AI 가 이 안의 많은 파일을 읽고 바꿀 수 있습니다." 'Yellow'
        if (-not (Confirm-YesNo $Ctx '그래도 이 폴더에서 시작할까요?')) { return $null }
    }
    $full = Resolve-FullFolder $Path
    Add-RecentFolder -Ctx $Ctx -Path $full
    $full
}

function Test-ConversationId {
    param([string]$Id)
    # The length cap keeps the Windows command line limit from surfacing as an English error.
    $Id.Length -le 200 -and $Id -match '^[A-Za-z0-9][A-Za-z0-9_-]*$'
}

function Get-LaunchableState {
    param($Ctx)
    $state = Get-AgyState -Ctx $Ctx
    if ($state.Kind -eq 'default' -or $state.Kind -eq 'external') { return $state }
    Show-Problem -Cause 'Antigravity CLI 를 실행할 수 없는 상태입니다.' -Fix '문제 진단으로 상태를 확인하세요.' -NextKey '7'
    $null
}

# A short Korean note for the English screen that is about to open.
function Show-AgyGuide {
    param($Ctx)
    Write-KitLine '─ agy 화면 쪽지 (agy 화면은 영어입니다) ─' 'Cyan'
    Write-KitLine '/help 도움말   /model 모델 바꾸기   /usage 사용량'
    Write-KitLine '/logout 로그아웃   /exit 끝내기'
    Write-KitLine '원하는 일을 평소 말로 적어 보세요. 허용을 묻는 질문은 이해한 뒤에 답하세요.'
    Write-KitLine '화면의 영어 문구는 agy 버전에 따라 다를 수 있습니다.'
}

# Shows the note before agy opens. Only the very first time waits, so later starts stay one step.
function Invoke-AgyGuideOnce {
    param($Ctx)
    Show-AgyGuide -Ctx $Ctx
    if ([IO.File]::Exists((Get-GuideFlag $Ctx))) { return $true }
    if (-not (Wait-StartConsent $Ctx)) { return $false }
    Set-GuideSeen $Ctx
    $true
}

function Get-GuideFlag($Ctx) { [IO.Path]::Combine((Get-KitDataDir $Ctx), 'guide-seen') }

function Set-GuideSeen($Ctx) {
    try { [void][IO.Directory]::CreateDirectory((Get-KitDataDir $Ctx)); [IO.File]::WriteAllText((Get-GuideFlag $Ctx), '') } catch {}
}

# Returns $true when agy was started.
function Start-AgySession {
    param($Ctx, $State, [string]$Folder, [string[]]$Arguments = @())
    if (-not (Invoke-AgyGuideOnce $Ctx)) { Write-KitLine '취소했습니다.'; return $false }
    Write-KitLine "시작 폴더: $(Format-ShortPath -Ctx $Ctx -Path $Folder)" 'Cyan'
    Invoke-Agy -Ctx $Ctx -Exe $State.Exe -Arguments $Arguments -WorkingDirectory $Folder
    if ($script:LastAgyExit -ne 0) { Write-KitLine "agy 가 종료 코드 $($script:LastAgyExit) 로 끝났습니다. 문제가 있으면 [7] 진단을 사용하세요." 'Yellow' }
    $true
}

function Invoke-KitStart {
    param($Ctx)
    $state = Get-LaunchableState $Ctx
    if (-not $state) { return 'blocked' }
    $folder = Select-StartFolder $Ctx
    if (-not $folder) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    $items = @(@{ Key = '1'; Label = '새 대화' }, @{ Key = '2'; Label = '이 폴더의 마지막 대화 이어하기' },
        @{ Key = '3'; Label = '대화 ID 로 열기' }, @{ Key = '0'; Label = '취소' })
    $mode = Read-Choice -Ctx $Ctx -Items $items -DefaultKey '1' -Header { Write-Host ''; Write-KitLine '어떻게 시작할까요?' 'White' }
    $arguments = @()
    if ($mode -eq '2') { $arguments = @('--continue') }
    elseif ($mode -eq '3') {
        $id = "$(Read-Text $Ctx '대화 ID 를 입력하세요 (ID 는 [A] 고급 기능의 대화 목록에서 확인):')".Trim()
        if (-not (Test-ConversationId $id)) { Show-Problem -Cause '대화 ID 형식이 아닙니다.' -Fix '영문, 숫자, - , _ 만 쓸 수 있습니다.'; return 'cancelled' }
        $arguments = @('--resume', $id)
    } elseif ($mode -ne '1') { Write-KitLine '취소했습니다.'; return 'cancelled' }
    if (-not (Start-AgySession $Ctx $state $folder $arguments)) { return 'cancelled' }
    'started'
}

function Invoke-KitQuickStart {
    param($Ctx, [switch]$Continue)
    $state = Get-LaunchableState $Ctx
    if (-not $state) { return 'blocked' }
    $start = Get-StartFolder -Ctx $Ctx
    if (-not $start.Exists -and -not (New-DefaultWorkDir -Ctx $Ctx -Path $start.Path)) { return 'blocked' }
    $folder = Confirm-StartFolder -Ctx $Ctx -Path $start.Path
    if (-not $folder) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    $arguments = @()
    if ($Continue) { $arguments = @('--continue') }
    if (-not (Start-AgySession $Ctx $state $folder $arguments)) { return 'cancelled' }
    'started'
}

# An empty folder of the kit's own, so sign-in never opens inside the user's files.
function Get-LoginFolder {
    param($Ctx)
    $dir = [IO.Path]::Combine((Get-KitDataDir $Ctx), 'login-folder')
    try {
        if (Test-HasReparseAncestor -Path $dir -Root $Ctx.LocalAppData) { return $null }
        [void][IO.Directory]::CreateDirectory($dir)
        if (Test-HasReparseAncestor -Path $dir -Root $Ctx.LocalAppData) { return $null }
        if (@([IO.Directory]::GetFileSystemEntries($dir)).Count) {
            Write-KitLine "참고: 로그인용 폴더가 비어 있지 않습니다: $(Hide-HomePath -Ctx $Ctx -Text $dir)" 'Yellow'
        }
        $dir
    } catch { $null }
}

function Show-LoginFolderProblem {
    Show-Problem -Cause '로그인용 폴더를 안전하게 쓸 수 없습니다(연결 폴더이거나 만들 수 없음).' -Fix '문제 진단으로 상태를 확인하세요.' -NextKey '7'
}

# Walks a new user from install to the first conversation. Every step still needs its own Y.
function Invoke-KitFirstSetup {
    param($Ctx)
    $installed = Invoke-KitInstall -Ctx $Ctx
    if ($installed -ne 'installed' -and $installed -ne 'installed-no-path') { return 'install-stopped' }
    if ($installed -eq 'installed-no-path') { Write-KitLine '나중에 [7] 문제 진단에서 PATH 를 복구하세요. 키트 안에서는 그대로 쓸 수 있습니다.' 'Yellow' }
    if (-not (Confirm-YesNo $Ctx '이어서 로그인할까요?')) { Write-KitLine '나중에 첫 화면에서 [4] 로그인을 누르세요.' 'Cyan'; return 'installed-only' }
    if ((Invoke-KitLogin -Ctx $Ctx) -ne 'started') { Write-KitLine '나중에 첫 화면에서 [4] 로그인을 누르세요.' 'Cyan'; return 'installed-only' }
    if (@('none', 'stale') -contains (Get-ShortcutState -Ctx $Ctx)) {
        if (-not (Confirm-YesNo $Ctx '바탕화면에 바로가기를 만들까요?')) { Write-KitLine '다음에는 첫 화면에서 [1] 바로 시작을 누르세요.' 'Cyan'; return 'logged-in' }
        if ((New-KitShortcut -Ctx $Ctx) -eq 'created') { Write-KitLine '바로가기를 만들었습니다. 폴더나 .bat 이름을 바꾸면 [A] → [S] 로 고치세요.' 'Green' }
        else { Write-KitLine '바로가기를 만들지 못했습니다. [A] 고급 기능에서 다시 시도할 수 있습니다.' 'Yellow' }
    }
    if (-not (Confirm-YesNo $Ctx '지금 바로 시작할까요?')) { Write-KitLine '다음에는 첫 화면에서 [1] 바로 시작을 누르세요.' 'Cyan'; return 'logged-in' }
    if ((Invoke-KitQuickStart -Ctx $Ctx) -ne 'started') { return 'logged-in' }
    'done'
}

function Wait-StartConsent {
    param($Ctx)
    $line = Read-Text $Ctx '안내를 읽었으면 Enter (그만두려면 0):'
    ($null -ne $line) -and ("$line".Trim() -ne '0')
}

function Invoke-KitLogin {
    param($Ctx)
    $state = Get-LaunchableState $Ctx
    if (-not $state) { return 'blocked' }
    $folder = Get-LoginFolder $Ctx
    if (-not $folder) { Show-LoginFolderProblem; return 'blocked' }
    $status = Get-AgyLoginStatus -Exe $state.Exe
    if ($status -eq 'in') {
        Write-KitLine '이미 로그인돼 있습니다.' 'Green'
        Write-KitLine '다른 계정으로 바꾸려면 [5] 로그아웃을 한 뒤 [4] 로그인을 다시 누르세요.'
        return 'started'
    }
    Write-Host ''
    Write-KitLine '로그인 안내 (Google 계정)' 'White'
    if ($status -eq 'unsupported') {
        Write-KitLine 'agy 를 켜면 저장된 로그인을 먼저 확인합니다. 없으면 브라우저가 열려 Google 로그인을 안내합니다.'
        Write-KitLine '브라우저에서 로그인을 마친 뒤 이 창으로 돌아오세요. 끝낼 때는 /exit 를 입력합니다.'
    } else {
        Write-KitLine 'agy login 을 실행합니다. 브라우저가 열리면 Google 로그인을 마친 뒤 이 창으로 돌아오세요.'
        Write-KitLine '영어 대화 화면이 열린 채로 있으면 /exit 를 입력해 닫으세요.'
    }
    Write-KitLine 'API 키나 회사(Google Cloud) 계정은 공식 문서를 보세요: https://antigravity.google/docs'
    Write-KitLine '이 키트는 비밀번호나 키를 입력받지 않습니다.'
    if ($env:GEMINI_API_KEY) { Write-KitLine '참고: GEMINI_API_KEY 환경 변수가 설정돼 있습니다(값은 읽어 표시하지 않습니다).' 'Yellow' }
    if (-not (Wait-StartConsent $Ctx)) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    if ($status -eq 'unsupported') {
        Set-GuideSeen $Ctx
        if (-not (Start-AgySession $Ctx $state $folder)) { return 'cancelled' }
        return 'started'
    }
    $arguments = @('login')
    while ($true) {
        Invoke-Agy -Ctx $Ctx -Exe $state.Exe -Arguments $arguments -WorkingDirectory $folder
        if ((Get-AgyLoginStatus -Exe $state.Exe) -eq 'in') {
            Show-Result -Ok $true -Message '로그인을 확인했습니다.' -NextKey '1'
            return 'started'
        }
        Show-Result -Ok $false -Message '로그인을 확인하지 못했습니다.' -NextKey '4'
        if ($arguments.Count -gt 1 -or -not (Confirm-YesNo $Ctx '브라우저가 열리지 않았나요? 주소를 복사해 로그인하는 방식으로 다시 할까요?')) { return 'failed' }
        $arguments = @('login', '--no-browser')
    }
}

function Invoke-KitLogout {
    param($Ctx)
    $state = Get-LaunchableState $Ctx
    if (-not $state) { return 'blocked' }
    $folder = Get-LoginFolder $Ctx
    if (-not $folder) { Show-LoginFolderProblem; return 'blocked' }
    $status = Get-AgyLoginStatus -Exe $state.Exe
    if ($status -ne 'unsupported') {
        Write-Host ''
        if ($status -eq 'out') { Write-KitLine '로그아웃 상태로 보입니다. 확인이 실패했을 수도 있으니, 원하면 한 번 더 지울 수 있습니다.' 'Cyan' }
        Write-KitLine 'agy logout 으로 저장된 로그인 정보를 지웁니다.' 'White'
        Write-KitLine '주의: 이 Windows 계정에서 쓰는 다른 agy 창과 작업도 함께 로그아웃됩니다.' 'Yellow'
        if (Test-AgyRunning -Ctx $Ctx) { Write-KitLine '지금 실행 중인 agy 가 있습니다. 그 작업이 끝난 뒤에 하는 것을 권합니다.' 'Yellow' }
        if ($env:GEMINI_API_KEY) { Write-KitLine '참고: GEMINI_API_KEY 환경 변수는 로그아웃해도 남습니다.' 'Yellow' }
        if (-not (Confirm-YesNo $Ctx '로그아웃할까요?')) { Write-KitLine '취소했습니다.'; return 'cancelled' }
        Invoke-Agy -Ctx $Ctx -Exe $state.Exe -Arguments 'logout' -WorkingDirectory $folder
        if ($script:LastAgyExit -eq 0 -and (Get-AgyLoginStatus -Exe $state.Exe) -eq 'out') { Show-Result -Ok $true -Message '로그아웃을 확인했습니다.'; return 'done' }
        Show-Result -Ok $false -Message '로그아웃을 확인하지 못했습니다. 위의 agy 메시지를 확인하세요.' -NextKey '7'
        return 'failed'
    }
    Write-Host ''
    Write-KitLine '┌─ 로그아웃 따라 하기 ─────────────────────┐' 'Cyan'
    Write-KitLine '  1. agy 화면이 열리면   /logout   을 입력하고 Enter' 'White'
    Write-KitLine '  2. 끝나면              /exit     를 입력하고 Enter' 'White'
    Write-KitLine '└───────────────────────────────────┘' 'Cyan'
    Write-KitLine '새 화면이 이 안내를 가릴 수 있으니 두 명령을 기억해 두세요.'
    if ($env:GEMINI_API_KEY) {
        Write-KitLine '주의: GEMINI_API_KEY 환경 변수가 설정돼 있습니다. API 키 방식에서는 /logout 이 효과가 없습니다.' 'Yellow'
    }
    if (-not (Wait-StartConsent $Ctx)) { Write-KitLine '취소했습니다.'; return 'cancelled' }
    Set-GuideSeen $Ctx
    if (-not (Start-AgySession $Ctx $state $folder)) { return 'cancelled' }
    Write-KitLine '로그아웃이 됐는지는 키트가 확인할 수 없습니다.' 'Yellow'
    Write-KitLine '[4] 로그인에서 다시 켰을 때 로그인을 요청하면 로그아웃된 것입니다.'
    'started'
}
#endregion

#region Diagnose
# 407 means a proxy wants a sign-in, so the server was not really reached.
function Get-HttpVerdict {
    param([int]$StatusCode)
    if ($StatusCode -eq 407) { return 'proxy' }
    $true
}

# True: the server answered (any HTTP status). False: it could not be reached.
# Anything else is re-thrown so the caller shows "unknown".
function Resolve-UrlError {
    param($Exception)
    if ($Exception -is [Net.WebException]) {
        if ($Exception.Response) { return Get-HttpVerdict -StatusCode ([int]$Exception.Response.StatusCode) }
        if ("$($Exception.Status)" -eq 'ProtocolError') { return $true }
        if (@('NameResolutionFailure', 'ConnectFailure', 'Timeout', 'SendFailure', 'ReceiveFailure', 'ProxyNameResolutionFailure') -contains "$($Exception.Status)") { return $false }
    }
    throw $Exception
}

# Looks for an agy alias or function in the user's PowerShell profile files. Profiles can hold
# secrets, so only the file path and line number are returned, never the line itself.
function Find-AgyAliases {
    param($Ctx)
    $patterns = @(
        '(?i)^\s*(Set-Alias|New-Alias|sal|nal)\s+["'']?agy["'']?(\s|$)',
        '(?i)^\s*(Set-Alias|New-Alias|sal|nal)\b.*\s-Name\s+["'']?agy["'']?(\s|$)',
        '(?i)^\s*function\s+(global:|script:)?agy(?![\w-])'
    )
    $hits = @(); $unreadable = @()
    foreach ($file in @(Get-ProfileFiles -Ctx $Ctx)) {
        try {
            if ((New-Object IO.FileInfo($file)).Length -gt 2MB) { $unreadable += $file; continue }
            $bytes = [IO.File]::ReadAllBytes($file)
            $hasMark = $bytes.Length -ge 2 -and (($bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) -or ($bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF))
            # Zero bytes without a byte-order mark: probably UTF-16 that would be misread as clean.
            if (-not $hasMark -and [Array]::IndexOf($bytes, [byte]0) -ge 0) { $unreadable += $file; continue }
            $lines = [IO.File]::ReadAllLines($file)
        } catch { $unreadable += $file; continue }
        for ($n = 0; $n -lt $lines.Length; $n++) {
            foreach ($p in $patterns) {
                if ($lines[$n] -match $p) { $hits += [pscustomobject]@{ File = $file; Line = $n + 1 }; break }
            }
        }
    }
    @{ Hits = $hits; Unreadable = $unreadable }
}

function Test-ReparsePoint {
    param([string]$Path)
    try { ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) -ne 0 }
    catch [IO.FileNotFoundException] { $false }
    catch [IO.DirectoryNotFoundException] { $false }
}

# True when Path or any folder between it and Root is a link. Also true (refuse) when Path
# is not under Root or its attributes cannot be read.
function Test-HasReparseAncestor {
    param([string]$Path, [string]$Root)
    try {
        $stop = [IO.Path]::GetFullPath($Root).TrimEnd('\')
        $current = [IO.Path]::GetFullPath($Path).TrimEnd('\')
        while ($current -and $current -ne $stop) {
            if (Test-ReparsePoint $current) { return $true }
            $current = [IO.Path]::GetDirectoryName($current)
        }
        -not $current
    } catch { $true }
}

function Get-UpdateLockPath($Ctx) { [IO.Path]::Combine($Ctx.UserProfile, '.gemini\antigravity-cli\updater\update.lock') }

function Remove-UpdateLock {
    param($Ctx)
    $lock = Get-UpdateLockPath $Ctx
    if (-not [IO.File]::Exists($lock)) { return 'none' }
    if (Test-HasReparseAncestor -Path $lock -Root $Ctx.UserProfile) {
        Show-Problem -Cause '잠금 파일이 연결 폴더 안에 있어 건드리지 않습니다.' -Fix '직접 확인해 주세요.'
        return 'blocked'
    }
    if (Test-AgyRunning -Ctx $Ctx) {
        Show-Problem -Cause 'agy 가 실행 중입니다.' -Fix '모두 닫은 뒤 다시 시도하세요.' -NextKey '7'
        return 'blocked'
    }
    Write-KitLine "업데이트 잠금 파일이 있습니다. 마지막 수정: $([IO.File]::GetLastWriteTime($lock).ToString('yyyy-MM-dd HH:mm'))"
    Write-KitLine '얼마나 지나야 오래된 것인지는 공식 문서에 없습니다. 업데이트가 계속 막힐 때만 지우세요.'
    if (-not (Confirm-YesNo $Ctx '잠금 파일을 삭제할까요?')) { return 'cancelled' }
    try { [IO.File]::Delete($lock); 'removed' } catch { 'failed' }
}

function New-DiagItem {
    param([string]$Id, [string]$Name, [string]$Status, [string]$Detail = '', [string]$Fix = '', [string]$NextKey = '')
    [pscustomobject]@{ Id = $Id; Name = $Name; Status = $Status; Detail = $Detail; Fix = $Fix; NextKey = $NextKey }
}

function Test-FolderWritable {
    param([string]$Dir)
    $probe = [IO.Path]::Combine($Dir, 'agykit-write-test-' + [guid]::NewGuid().ToString('N'))
    try { [IO.File]::WriteAllText($probe, ''); [IO.File]::Delete($probe); $true } catch { $false }
}

function Get-KitDiagnosis {
    param($Ctx)
    $s = Get-AgyState -Ctx $Ctx
    $items = @()
    switch ($s.Kind) {
        'missing' { $items += New-DiagItem 'install' '설치' 'fail' 'agy.exe 를 찾지 못했습니다.' '[1] 설치하기를 실행하세요.' '1' }
        'broken' {
            $why = "파일은 있지만 버전 확인이 실패합니다: $($s.Exe)"
            # The kit only removes its own default location, so another tool's copy is not sent to [9].
            if ($s.Exe -eq (Get-DefaultAgyPath $Ctx)) { $items += New-DiagItem 'install' '설치' 'fail' $why '[9] 의 1단계(설정·기록 유지)로 프로그램만 지운 뒤 [1] 로 다시 설치하세요. 백신이 격리했는지도 확인하세요.' '9' }
            else { $items += New-DiagItem 'install' '설치' 'fail' $why '다른 설치 도구로 설치한 것으로 보입니다. 설치할 때 쓴 도구로 다시 설치하거나 제거하세요. 백신이 격리했는지도 확인하세요.' }
        }
        'external' { $items += New-DiagItem 'install' '설치' 'ok' "기본 위치가 아닌 곳에 있습니다: $($s.Exe)" }
        default { $items += New-DiagItem 'install' '설치' 'ok' $s.Exe }
    }
    if ($s.Version) { $items += New-DiagItem 'version' '버전' 'ok' $s.Version }
    else { $items += New-DiagItem 'version' '버전' 'unknown' '확인하지 못했습니다.' }
    if ($s.Kind -eq 'default' -or $s.Kind -eq 'external') {
        switch (Get-AgyLoginStatus -Exe $s.Exe) {
            'in' { $items += New-DiagItem 'login' '로그인' 'ok' '로그인됨' }
            'out' { $items += New-DiagItem 'login' '로그인' 'warn' '로그인 안 됨' '[4] 로그인을 하세요.' '4' }
            'unknown' { $items += New-DiagItem 'login' '로그인' 'unknown' '확인하지 못했습니다.' }
        }
    }

    $others = @()
    foreach ($entry in ("$($Ctx.SearchPath)" -split ';')) {
        $dir = [Environment]::ExpandEnvironmentVariables($entry.Trim().Trim('"'))
        if (-not $dir) { continue }
        foreach ($name in 'agy.exe', 'agy.cmd', 'agy.bat', 'agy.ps1') {
            try {
                $f = [IO.Path]::Combine($dir, $name)
                if ([IO.File]::Exists($f) -and $f -ne $s.Exe -and -not (Test-PathInside $f (Get-AgyBinDir $Ctx))) { $others += $f }
            } catch {}
        }
    }
    if ($others.Count) { $items += New-DiagItem 'others' '다른 agy' 'warn' (($others | Select-Object -Unique) -join ', ') '명령창에서 agy 를 입력하면 다른 파일이 실행될 수 있습니다. 쓰지 않는 것은 설치한 도구로 정리하세요.' }
    else { $items += New-DiagItem 'others' '다른 agy' 'ok' '없음' }

    if ($s.Kind -eq 'default' -and -not $s.PathRegistered) {
        $items += New-DiagItem 'path' 'PATH(명령 찾기 목록)' 'warn' 'agy 폴더가 사용자 PATH 에 없습니다.' '아래에서 복구를 선택하세요.' '7'
    } elseif ($s.PathRegistered) { $items += New-DiagItem 'path' 'PATH(명령 찾기 목록)' 'ok' '등록됨' }
    else { $items += New-DiagItem 'path' 'PATH(명령 찾기 목록)' 'unknown' '해당 없음' }

    $lock = Get-UpdateLockPath $Ctx
    if ([IO.File]::Exists($lock)) {
        $items += New-DiagItem 'lock' '업데이트 잠금 파일' 'warn' "있음, 마지막 수정 $([IO.File]::GetLastWriteTime($lock).ToString('yyyy-MM-dd HH:mm'))" '업데이트가 막힐 때만 삭제를 선택하세요.' '7'
    } else { $items += New-DiagItem 'lock' '업데이트 잠금 파일' 'ok' '없음' }

    $bin = Get-AgyBinDir $Ctx
    if (-not [IO.Directory]::Exists($bin)) { $items += New-DiagItem 'writable' '설치 폴더 쓰기' 'unknown' '설치 폴더 없음' }
    elseif (Test-FolderWritable $bin) { $items += New-DiagItem 'writable' '설치 폴더 쓰기' 'ok' '가능' }
    else { $items += New-DiagItem 'writable' '설치 폴더 쓰기' 'fail' '불가' '폴더 권한이나 백신의 차단 기록을 확인하세요.' }

    $urls = $script:InstallCommand.Split(' ')[1], 'https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/windows_amd64.json'
    $status = 'ok'; $detail = '연결됨'
    foreach ($u in $urls) {
        try {
            $answer = & $Ctx.TestUrl $u
            # $true -eq 'proxy' is true in PowerShell, so the type is checked first.
            if ($answer -is [string] -and $answer -eq 'proxy') { $status = 'fail'; $detail = "프록시 로그인이 필요하다는 응답(407): $u" }
            elseif (-not $answer) { $status = 'fail'; $detail = "연결 실패(인터넷 연결, 네트워크나 보안 설정 문제일 수 있음): $u" }
        }
        catch { if ($status -eq 'ok') { $status = 'unknown'; $detail = "확인 실패: $u" } }
    }
    $fix = if ($status -eq 'ok') { '' } else { '인터넷, 프록시, 방화벽, 백신의 차단 기록을 확인하세요.' }
    $items += New-DiagItem 'server' '설치·업데이트 서버' $status $detail $fix

    $alias = Find-AgyAliases -Ctx $Ctx
    $unread = @($alias.Unreadable)
    if (@($alias.Hits).Count) {
        $where = (@($alias.Hits) | ForEach-Object { '{0}:{1}' -f $_.File, $_.Line }) -join ', '
        $items += New-DiagItem 'alias' '터미널 시작 설정의 agy 별칭' 'warn' $where '명령창에서 agy 가 다른 것을 실행할 수 있습니다. 표시된 파일과 줄을 직접 확인하세요. 키트는 이 파일을 고치지 않습니다.'
    } elseif ($unread.Count) {
        $items += New-DiagItem 'alias' '터미널 시작 설정의 agy 별칭' 'unknown' "읽지 못한 파일: $($unread -join ', ')"
    } else { $items += New-DiagItem 'alias' '터미널 시작 설정의 agy 별칭' 'ok' '없음 (문서 폴더의 PowerShell 설정 파일 기준)' }

    $items += New-DiagItem 'system' 'Windows / PowerShell' 'ok' "$([Environment]::OSVersion.Version) / $($PSVersionTable.PSVersion) / $env:PROCESSOR_ARCHITECTURE"
    $key = if ($env:GEMINI_API_KEY) { '설정돼 있음 (값은 읽어 저장하지 않음)' } else { '설정 안 됨' }
    $items += New-DiagItem 'apikey' 'GEMINI_API_KEY' 'ok' $key
    $items
}

function Protect-ReportText {
    param($Ctx, [string]$Text)
    $out = $Text
    foreach ($form in $Ctx.UserProfile, $Ctx.UserProfile.Replace('\', '/')) {
        $out = [regex]::Replace($out, '(?i)' + [regex]::Escape($form) + '(?=$|[\\/\s"'';,])', '%USERPROFILE%')
    }
    # The user name used as a whole folder name anywhere (for example on another drive).
    $name = [IO.Path]::GetFileName($Ctx.UserProfile)
    if ($name) {
        $out = [regex]::Replace($out, '(?im)(?<=[\\/])' + [regex]::Escape($name) + '(?=$|[\\/\r\n"'';,|<>)])', '<user>')
    }
    # Any remaining name that follows a Users folder.
    [regex]::Replace($out, '(?i)([\\/]Users[\\/])[^\\/\r\n"'';|,<>]+', '${1}<user>')
}

function Format-Diagnosis {
    param($Items)
    $mark = @{ ok = '[정상]'; warn = '[주의]'; fail = '[문제]'; unknown = '[확인 불가]' }
    foreach ($i in $Items) {
        '{0} {1}: {2}' -f $mark[$i.Status], $i.Name, $i.Detail
        if ($i.Fix) { "      해결: $($i.Fix)" }
    }
}

function Save-KitReport {
    param($Ctx, $Items)
    $file = [IO.Path]::Combine($Ctx.Documents, ('agy-diagnose-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss')))
    $lines = @('Antigravity CLI 원클릭 키트(비공식) 진단 결과', (Get-Date -Format 'yyyy-MM-dd HH:mm'), '') + @(Format-Diagnosis $Items)
    $body = Protect-ReportText -Ctx $Ctx -Text ($lines -join "`r`n")
    [IO.File]::WriteAllText($file, $body, (New-Object Text.UTF8Encoding($true)))
    $file
}

function Invoke-KitDiagnose {
    param($Ctx)
    Write-KitLine '상태를 확인하는 중입니다. 서버 연결 확인에 시간이 걸릴 수 있습니다.'
    $items = @(Get-KitDiagnosis -Ctx $Ctx)
    Write-Host ''
    $color = @{ ok = 'Green'; warn = 'Yellow'; fail = 'Red'; unknown = 'DarkGray' }
    foreach ($i in $items) {
        $lines = @(Format-Diagnosis @($i))
        foreach ($l in $lines) { Write-KitLine (Hide-HomePath -Ctx $Ctx -Text $l) $color[$i.Status] }
    }
    $path = @($items | Where-Object { $_.Id -eq 'path' -and $_.Status -eq 'warn' })
    if ($path.Count) {
        Write-Host ''
        Write-KitLine '복구: 사용자 PATH 에 agy 폴더 한 항목만 추가합니다. 원래 값은 백업합니다.'
        if (Confirm-YesNo $Ctx 'PATH 를 복구할까요?') {
            $r = Add-UserPathDir -Ctx $Ctx -Dir (Get-AgyBinDir $Ctx)
            if ($r -eq 'failed') { Show-Result -Ok $false -Message 'PATH 를 바꾸지 못했습니다.' }
            else { Show-Result -Ok $true -Message 'PATH 에 등록했습니다. 새로 여는 명령창부터 적용됩니다.' }
        }
    }
    if (@($items | Where-Object { $_.Id -eq 'lock' -and $_.Status -eq 'warn' }).Count) {
        $r = Remove-UpdateLock -Ctx $Ctx
        if ($r -eq 'removed') { Show-Result -Ok $true -Message '잠금 파일을 삭제했습니다.' -NextKey '6' }
        elseif ($r -eq 'failed') { Show-Result -Ok $false -Message '잠금 파일을 삭제하지 못했습니다.' }
    }
    Write-Host ''
    if (Confirm-YesNo $Ctx '도움을 요청할 때 쓸 결과 파일을 저장할까요? (사용자 이름과 홈 경로는 가립니다)') {
        try {
            $file = Save-KitReport -Ctx $Ctx -Items $items
            Write-KitLine "저장했습니다: $(Hide-HomePath -Ctx $Ctx -Text $file)" 'Green'
            Write-KitLine '공유하기 전에 파일을 한 번 열어 확인하세요.'
        } catch {
            Show-Problem -Cause '결과 파일을 저장하지 못했습니다(문서 폴더에 쓸 수 없습니다).' -Fix '문서 폴더의 권한, 남은 공간, 백신의 차단 기록을 확인하세요. 위의 진단 내용은 화면을 찍어 보내도 됩니다.'
        }
    }
}
#endregion

#region Shortcut
function Get-ShortcutPath {
    param($Ctx)
    if (-not $Ctx.Desktop) { return '' }
    [IO.Path]::Combine($Ctx.Desktop, '안티그래비티 CLI 원클릭 키트.lnk')
}

$script:ShortcutMark = 'AgyOneClickKit'

# Shell.Application keeps Unicode. WScript.Shell fails on characters outside the PC's code page.
function Get-ShortcutItem {
    param([string]$Path)
    $folder = (New-Object -ComObject Shell.Application).NameSpace([IO.Path]::GetDirectoryName($Path))
    $folder.ParseName([IO.Path]::GetFileName($Path)).GetLink
}

# 'ours': points at this .bat. 'stale': this kit made it, but that .bat is gone (renamed or moved).
function Get-ShortcutState {
    param($Ctx)
    $path = Get-ShortcutPath -Ctx $Ctx
    if (-not $path -or -not [IO.File]::Exists($path)) { return 'none' }
    try {
        $link = Get-ShortcutItem -Path $path
        $target = $link.Path
        if (-not $target) { return 'unknown' }
        if ($Ctx.KitBat -and $target -eq $Ctx.KitBat) { return 'ours' }
        # An unplugged or offline drive also makes the file "missing", so its root must be reachable.
        if ($link.Description -ceq $script:ShortcutMark -and -not [IO.File]::Exists($target) -and
            [IO.Directory]::Exists([IO.Path]::GetPathRoot($target))) { return 'stale' }
        'other'
    } catch { 'unknown' }
}

function New-KitShortcut {
    param($Ctx)
    switch (Get-ShortcutState -Ctx $Ctx) {
        'ours' { return 'exists' }
        'other' { return 'blocked' }
        'unknown' { return 'blocked' }
    }
    $path = Get-ShortcutPath -Ctx $Ctx
    if (-not $path -or -not $Ctx.KitBat -or -not [IO.File]::Exists($Ctx.KitBat) -or -not [IO.Directory]::Exists($Ctx.Desktop)) { return 'failed' }
    $madeEmpty = $false
    try {
        # Shell.Application only edits an existing link, so a new one starts as an empty file.
        if (-not [IO.File]::Exists($path)) { [IO.File]::WriteAllBytes($path, (New-Object byte[] 0)); $madeEmpty = $true }
        $link = Get-ShortcutItem -Path $path
        $link.Path = $Ctx.KitBat
        $link.WorkingDirectory = [IO.Path]::GetDirectoryName($Ctx.KitBat)
        $link.Description = $script:ShortcutMark
        $link.Arguments = ''
        $link.Save()
        if ((Get-ShortcutState -Ctx $Ctx) -eq 'ours') { return 'created' }
    } catch {}
    if ($madeEmpty) { try { [IO.File]::Delete($path) } catch {} }
    'failed'
}

function Remove-KitShortcut {
    param($Ctx)
    switch (Get-ShortcutState -Ctx $Ctx) {
        'none' { return 'none' }
        'other' { return 'blocked' }
        'unknown' { return 'blocked' }
    }
    try { [IO.File]::Delete((Get-ShortcutPath -Ctx $Ctx)); 'removed' } catch { 'failed' }
}

function Invoke-ShortcutMenu {
    param($Ctx)
    if (-not (Get-ShortcutPath -Ctx $Ctx)) {
        Show-Problem -Cause '이 PC의 바탕화면 위치를 쓸 수 없습니다(드라이브 최상위로 옮겨진 경우 등).' -Fix 'Windows 에서 바탕화면 위치를 확인하세요. 다른 기능은 그대로 쓸 수 있습니다.'
        return
    }
    $state = Get-ShortcutState -Ctx $Ctx
    if ($state -eq 'other' -or $state -eq 'unknown') {
        Show-Problem -Cause '바탕화면에 같은 이름의 다른 바로가기가 있습니다.' -Fix '키트는 그 파일을 바꾸거나 지우지 않습니다. 필요 없는 옛 바로가기면 바탕화면에서 직접 지운 뒤 [A] → [S] 를 다시 누르세요.'
        return
    }
    if ($state -eq 'ours') {
        if (-not (Confirm-YesNo $Ctx '바탕화면 바로가기를 지울까요?')) { Write-KitLine '취소했습니다.'; return }
        $r = Remove-KitShortcut -Ctx $Ctx
        Show-Result -Ok ($r -eq 'removed') -Message $(if ($r -eq 'removed') { '바로가기를 지웠습니다.' } else { '바로가기를 지우지 못했습니다.' })
        return
    }
    $question = if ($state -eq 'stale') { '이름이나 위치가 바뀌기 전의 바로가기가 있습니다. 지금 위치로 고칠까요?' } else { '바탕화면에 바로가기를 만들까요?' }
    if (-not (Confirm-YesNo $Ctx $question)) { Write-KitLine '취소했습니다.'; return }
    $r = New-KitShortcut -Ctx $Ctx
    if ($r -eq 'created') { Show-Result -Ok $true -Message '바로가기를 만들었습니다. 폴더나 .bat 이름을 바꾸면 [A] → [S] 로 고치세요.' }
    else { Show-Result -Ok $false -Message '바로가기를 만들지 못했습니다.' }
}
#endregion

#region Uninstall
function New-PlanItem {
    param([string]$Id, [string]$Path, [string]$Type)
    $exists = switch ($Type) {
        'file' { [IO.File]::Exists($Path) }
        'pathentry' { $false }
        'shortcut' { $false }
        default { [IO.Directory]::Exists($Path) }
    }
    [pscustomobject]@{ Id = $Id; Path = $Path; Type = $Type; Exists = $exists }
}

# An update can leave the previous program as agy.exe.<digits>.old. Only that exact shape, files only.
function Test-OldProgramName([string]$Name) { $Name -match '^agy\.exe\.[0-9]+\.old$' }

function Get-OldProgramFiles {
    param($Ctx)
    $bin = Get-AgyBinDir $Ctx
    try {
        if (-not [IO.Directory]::Exists($bin)) { return @() }
        @([IO.Directory]::GetFiles($bin) | Where-Object { Test-OldProgramName ([IO.Path]::GetFileName($_)) } | Sort-Object)
    } catch { @() }
}

# The only list of things this kit may ever delete. Every path comes from the context roots.
function Get-UninstallPlan {
    param($Ctx, [int]$Stage)
    $L = $Ctx.LocalAppData
    $plan = @((New-PlanItem 'agyexe' ([IO.Path]::Combine($L, 'agy\bin\agy.exe')) 'file'))
    # Old program copies must go before the folders that hold them.
    foreach ($old in Get-OldProgramFiles -Ctx $Ctx) { $plan += New-PlanItem 'oldexe' $old 'file' }
    $plan += @(
        (New-PlanItem 'bin' ([IO.Path]::Combine($L, 'agy\bin')) 'emptydir'),
        (New-PlanItem 'agydir' ([IO.Path]::Combine($L, 'agy')) 'emptydir'),
        # The parent 'antigravity' folder is never listed: on Windows it can hold other products' data.
        (New-PlanItem 'stagingexe' ([IO.Path]::Combine($L, 'antigravity\staging\agy.exe')) 'file'),
        (New-PlanItem 'staging' ([IO.Path]::Combine($L, 'antigravity\staging')) 'emptydir'),
        (New-PlanItem 'path' (Get-AgyBinDir $Ctx) 'pathentry')
    )
    try {
        $cur = & $Ctx.PathStore.Read
        $pathItem = @($plan | Where-Object { $_.Id -eq 'path' })[0]
        $pathItem.Exists = Test-PathHasDir -Value $cur.Value -Dir (Get-AgyBinDir $Ctx) -Ctx $Ctx
    } catch {}
    $link = Get-ShortcutPath -Ctx $Ctx
    if ($link) {
        $item = New-PlanItem 'shortcut' $link 'shortcut'
        $item.Exists = @('ours', 'stale') -contains (Get-ShortcutState -Ctx $Ctx)
        $plan += $item
    }
    if ($Stage -eq 2) {
        $plan += New-PlanItem 'clidata' ([IO.Path]::Combine($Ctx.UserProfile, '.gemini\antigravity-cli')) 'tree'
        $plan += New-PlanItem 'kitdata' (Get-KitDataDir $Ctx) 'kitdata'
    }
    $plan
}

# Id, type and path must all equal the built-in plan.
function Test-AllowedTarget {
    param($Ctx, $Item)
    # Old copies are checked by their exact shape, so one that vanished meanwhile is "already gone".
    if ($Item.Id -ceq 'oldexe') {
        $name = [IO.Path]::GetFileName("$($Item.Path)")
        return $Item.Type -ceq 'file' -and (Test-OldProgramName $name) -and
            $Item.Path -eq [IO.Path]::Combine((Get-AgyBinDir $Ctx), $name)
    }
    foreach ($a in Get-UninstallPlan -Ctx $Ctx -Stage 2) {
        if ($a.Id -ceq $Item.Id -and $a.Type -ceq $Item.Type -and $a.Path -eq $Item.Path) { return $true }
    }
    $false
}

function Remove-LinkOnly {
    param([string]$Path, [IO.FileAttributes]$Attributes)
    if ($Attributes -band [IO.FileAttributes]::Directory) { [IO.Directory]::Delete($Path, $false) }
    else { [IO.File]::Delete($Path) }
}

# Deletes a folder without ever entering a link. Returns the list of failures.
# Remove-Item -Recurse is not used: Windows PowerShell 5.1 can follow junctions.
function Remove-TreeNoFollow {
    param([string]$Path)
    $failures = @()
    try {
        $attr = [IO.File]::GetAttributes($Path)
        if ($attr -band [IO.FileAttributes]::ReparsePoint) { Remove-LinkOnly $Path $attr; return }
        $entries = [IO.Directory]::GetFileSystemEntries($Path)
    } catch { return "${Path}: $($_.Exception.Message)" }
    foreach ($entry in $entries) {
        try {
            $a = [IO.File]::GetAttributes($entry)
            if ($a -band [IO.FileAttributes]::ReparsePoint) { Remove-LinkOnly $entry $a }
            elseif ($a -band [IO.FileAttributes]::Directory) { $failures += @(Remove-TreeNoFollow -Path $entry) }
            else {
                if ($a -band [IO.FileAttributes]::ReadOnly) { [IO.File]::SetAttributes($entry, [IO.FileAttributes]::Normal) }
                [IO.File]::Delete($entry)
            }
        } catch { $failures += "${entry}: $($_.Exception.Message)" }
    }
    try {
        if ($attr -band [IO.FileAttributes]::ReadOnly) { [IO.File]::SetAttributes($Path, [IO.FileAttributes]::Directory) }
        [IO.Directory]::Delete($Path, $false)
    } catch { $failures += "${Path}: $($_.Exception.Message)" }
    $failures
}

function New-PlanResult {
    param([string]$Id, [string]$Result, [string]$Detail = '')
    [pscustomobject]@{ Id = $Id; Result = $Result; Detail = $Detail }
}

function Remove-KitData {
    param([string]$Dir)
    $failures = @()
    foreach ($entry in [IO.Directory]::GetFileSystemEntries($Dir)) {
        if (@('path-backup', 'profile-backup') -contains [IO.Path]::GetFileName($entry)) { continue }
        $a = [IO.File]::GetAttributes($entry)
        if ($a -band [IO.FileAttributes]::Directory) { $failures += @(Remove-TreeNoFollow -Path $entry) }
        else { try { [IO.File]::Delete($entry) } catch { $failures += "${entry}: $($_.Exception.Message)" } }
    }
    if (@([IO.Directory]::GetFileSystemEntries($Dir)).Count -eq 0) { [IO.Directory]::Delete($Dir, $false) }
    $failures
}

function Invoke-PlanItem {
    param($Ctx, $Item, $Done)
    if (-not (Test-AllowedTarget -Ctx $Ctx -Item $Item)) { return New-PlanResult $Item.Id 'failed' "허용 목록에 없는 대상: $($Item.Path)" }
    # A program file that cannot be deleted may be running, so its data stays too.
    if ($Item.Id -eq 'clidata' -and @($Done | Where-Object { $_.Id -eq 'agyexe' -and $_.Result -eq 'failed' }).Count) {
        return New-PlanResult $Item.Id 'skipped' '프로그램 파일을 지우지 못했습니다(사용 중일 수 있음). 대화 기록과 설정은 그대로 둡니다.'
    }
    if ($Item.Type -eq 'pathentry') {
        if (@($Done | Where-Object { $_.Id -eq 'agyexe' -and ($_.Result -eq 'failed' -or $_.Result -eq 'skipped') }).Count) {
            return New-PlanResult $Item.Id 'skipped' '프로그램 파일이 남아 있어 PATH 는 그대로 둡니다.'
        }
        switch (Remove-UserPathDir -Ctx $Ctx -Dir $Item.Path) {
            'changed' { return New-PlanResult $Item.Id 'removed' }
            'unchanged' { return New-PlanResult $Item.Id 'absent' }
            default { return New-PlanResult $Item.Id 'failed' 'PATH 를 바꾸지 못했습니다.' }
        }
    }
    if ($Item.Type -eq 'shortcut') {
        if (Test-HasReparseAncestor -Path $Item.Path -Root $Ctx.Desktop) { return New-PlanResult $Item.Id 'skipped' "연결 항목이라 건드리지 않았습니다: $($Item.Path)" }
        switch (Get-ShortcutState -Ctx $Ctx) {
            'none' { return New-PlanResult $Item.Id 'absent' }
            'other' { return New-PlanResult $Item.Id 'kept' '이 키트를 가리키지 않아 남겼습니다.' }
            'unknown' { return New-PlanResult $Item.Id 'skipped' "읽을 수 없는 바로가기라 남겼습니다: $($Item.Path)" }
        }
        if ((Remove-KitShortcut -Ctx $Ctx) -eq 'removed') { return New-PlanResult $Item.Id 'removed' }
        return New-PlanResult $Item.Id 'failed' $Item.Path
    }
    $there = if ($Item.Type -eq 'file') { [IO.File]::Exists($Item.Path) } else { [IO.Directory]::Exists($Item.Path) }
    $root = if (Test-PathInside $Item.Path $Ctx.LocalAppData) { $Ctx.LocalAppData } else { $Ctx.UserProfile }
    if (Test-HasReparseAncestor -Path $Item.Path -Root $root) {
        return New-PlanResult $Item.Id 'skipped' "연결 폴더(바로가기식 폴더)가 포함돼 건드리지 않았습니다: $($Item.Path)"
    }
    if (-not $there) { return New-PlanResult $Item.Id 'absent' }
    try {
        switch ($Item.Type) {
            'file' {
                $attr = [IO.File]::GetAttributes($Item.Path)
                if ($attr -band [IO.FileAttributes]::ReadOnly) { [IO.File]::SetAttributes($Item.Path, [IO.FileAttributes]::Normal) }
                [IO.File]::Delete($Item.Path)
                if ([IO.File]::Exists($Item.Path)) { return New-PlanResult $Item.Id 'failed' $Item.Path }
            }
            'emptydir' {
                if (@([IO.Directory]::GetFileSystemEntries($Item.Path)).Count) { return New-PlanResult $Item.Id 'kept' "다른 파일이 있어 남겼습니다: $($Item.Path)" }
                [IO.Directory]::Delete($Item.Path, $false)
            }
            'tree' {
                $f = @(Remove-TreeNoFollow -Path $Item.Path)
                if ($f.Count) { return New-PlanResult $Item.Id 'failed' "$($f.Count)개 항목을 지우지 못했습니다. 예: $($f[0])" }
            }
            'kitdata' {
                $f = @(Remove-KitData -Dir $Item.Path)
                if ($f.Count) { return New-PlanResult $Item.Id 'failed' "$($f.Count)개 항목을 지우지 못했습니다. 예: $($f[0])" }
            }
        }
    } catch { return New-PlanResult $Item.Id 'failed' "$($Item.Path): $($_.Exception.Message)" }
    New-PlanResult $Item.Id 'removed'
}

function Invoke-UninstallPlan {
    param($Ctx, $Plan)
    $results = @()
    foreach ($item in $Plan) { $results += Invoke-PlanItem -Ctx $Ctx -Item $item -Done $results }
    $results
}

$script:PlanNames = @{
    agyexe = '프로그램 파일 agy.exe'; oldexe = '업데이트가 남긴 옛 프로그램 파일'; bin = '설치 폴더 bin (비었을 때만)'; agydir = '설치 폴더 agy (비었을 때만)'
    stagingexe = '설치 임시 파일'; staging = '설치 임시 폴더 (비었을 때만)'; path = '사용자 PATH 의 agy 항목'
    shortcut = '이 키트의 바탕화면 바로가기'; clidata = 'CLI 전용 데이터 (대화 기록·설정)'; kitdata = '이 키트의 기록 (PATH·터미널 설정 백업은 남김)'
}

function Test-UninstallBlocked {
    param($Ctx)
    if (Test-AgyRunning -Ctx $Ctx) {
        Show-Problem -Cause 'agy 가 실행 중입니다. 키트는 프로그램을 강제로 끄지 않습니다.' -Fix 'agy 창을 모두 닫고 다시 시도하세요. 창이 없는데도 이 안내가 나오면 PC 를 다시 시작하세요.' -NextKey '9'
        return $true
    }
    $false
}

function Invoke-KitUninstall {
    param($Ctx)
    $state = Get-AgyState -Ctx $Ctx
    if ($state.Kind -eq 'external' -or ($state.Kind -eq 'broken' -and $state.Exe -ne (Get-DefaultAgyPath $Ctx))) {
        Show-Problem -Cause "다른 위치에 설치돼 있습니다: $(Hide-HomePath -Ctx $Ctx -Text $state.Exe)" -Fix '설치할 때 사용한 도구(예: winget)로 제거하세요.'
        return 'blocked'
    }
    if (Test-UninstallBlocked $Ctx) { return 'blocked' }
    $items = @(
        @{ Key = '1'; Label = '프로그램만 지우기 (설정·대화 기록은 남김) - 기본' },
        @{ Key = '2'; Label = '최대한 지우기: 프로그램 + 대화 기록·설정 (되돌릴 수 없음)' },
        @{ Key = '0'; Label = '취소' }
    )
    $choice = Read-Choice -Ctx $Ctx -Items $items -DefaultKey '1' -Header { Write-Host ''; Write-KitLine '어디까지 지울까요?' 'White' }
    if ($choice -ne '1' -and $choice -ne '2') { Write-KitLine '취소했습니다.'; return 'cancelled' }
    $plan = @(Get-UninstallPlan -Ctx $Ctx -Stage ([int]$choice))
    Write-Host ''
    Write-KitLine '지울 것 (지금 있는 것만):' 'Yellow'
    $present = @($plan | Where-Object { $_.Exists })
    if (-not $present.Count) { Write-KitLine '  없음' }
    foreach ($p in $present) { Write-KitLine "  - $($script:PlanNames[$p.Id]): $(Hide-HomePath -Ctx $Ctx -Text $p.Path)" }
    Write-KitLine '남길 것:' 'Green'
    Write-KitLine '  - Gemini CLI 등 .gemini 폴더의 다른 자료와 공유 설정(config)'
    Write-KitLine '  - Windows 자격 증명 관리자의 로그인 항목 (남아 있으며, 로그아웃한 것이 아닙니다)'
    if ($choice -eq '1') { Write-KitLine '  - CLI 전용 데이터(대화 기록·설정)' }
    Write-KitLine '  - 설치 때 바뀐 터미널 시작 설정은 되돌리지 않습니다.'
    if ($state.Kind -eq 'default') { Write-KitLine '로그아웃도 원하면 취소한 뒤 [5] 로그아웃을 먼저 하세요.' }
    else { Write-KitLine '로그아웃은 agy 가 실행되는 상태에서만 할 수 있습니다. 필요하면 다시 설치한 뒤 하세요.' }
    if ($choice -eq '2') {
        Write-KitLine '주의: CLI 전용 폴더에 로그인 정보가 파일로 저장돼 있었다면 함께 삭제되어 다시 로그인해야 할 수 있습니다.' 'Yellow'
        $ok = Confirm-Phrase $Ctx '전부삭제'
    } else { $ok = Confirm-YesNo $Ctx '지울까요?' }
    if (-not $ok) { Write-KitLine '취소했습니다. 아무것도 지우지 않았습니다.'; return 'cancelled' }
    # agy may have been started while the confirmation was on screen.
    if (Test-UninstallBlocked $Ctx) { return 'blocked' }
    $results = @(Invoke-UninstallPlan -Ctx $Ctx -Plan $plan)
    $label = @{ removed = '삭제됨'; absent = '원래 없음'; kept = '남김'; skipped = '건너뜀'; failed = '실패' }
    Write-Host ''
    foreach ($r in $results) {
        $color = if ($r.Result -eq 'failed' -or $r.Result -eq 'skipped') { 'Red' } else { 'Gray' }
        Write-KitLine (Hide-HomePath -Ctx $Ctx -Text ("[{0}] {1} {2}" -f $label[$r.Result], $script:PlanNames[$r.Id], $r.Detail)) $color
    }
    if (@($results | Where-Object { $_.Result -eq 'failed' -or $_.Result -eq 'skipped' }).Count) {
        Show-Result -Ok $false -Message '일부 항목이 남았습니다. 위의 이유를 확인하세요.' -NextKey '7'
        return 'partial'
    }
    Show-Result -Ok $true -Message '제거 완료. 새로 여는 명령창부터 PATH 변경이 적용됩니다.'
    'done'
}
#endregion

#region Advanced
function Test-UserToken {
    param([string]$Value)
    # The length cap keeps the Windows command line limit from surfacing as an English error.
    (-not [string]::IsNullOrWhiteSpace($Value)) -and ($Value.Length -le 2000) -and (-not $Value.StartsWith('-')) -and (-not $Value.Contains('"'))
}

function Read-UserToken {
    param($Ctx, [string]$Prompt)
    $v = "$(Read-Text $Ctx $Prompt)".Trim()
    if (Test-UserToken $v) { return $v }
    Show-Problem -Cause '비어 있거나, - 로 시작하거나, 큰따옴표가 들었거나, 너무 긴 값입니다.' -Fix '이름이나 주소만 입력하세요.'
    $null
}

function Invoke-AdvAgy {
    param($Ctx, $State, [string[]]$Arguments)
    Invoke-Agy -Ctx $Ctx -Exe $State.Exe -Arguments $Arguments
    if ($script:LastAgyExit -ne 0) { Write-KitLine "agy 가 종료 코드 $($script:LastAgyExit) 로 끝났습니다. 위의 메시지를 확인하세요." 'Yellow' }
}

function Confirm-ThenRun {
    param($Ctx, $State, [string[]]$Arguments, [string]$Warning)
    Write-KitLine $Warning 'Yellow'
    Write-KitLine "실행할 명령: agy $($Arguments -join ' ')"
    if (Confirm-YesNo $Ctx '실행할까요?') { Invoke-AdvAgy $Ctx $State $Arguments }
    else { Write-KitLine '취소했습니다.' }
}

function Invoke-McpAdd {
    param($Ctx, $State)
    Write-KitLine '토큰·비밀번호·API 키는 이 메뉴에 입력하지 마세요. 주소(URL) 안에도 넣지 마세요.' 'Yellow'
    Write-KitLine '--env, --header 가 필요한 연결은 공식 문서를 보고 직접 실행하세요: https://antigravity.google/docs'
    $name = Read-UserToken $Ctx '연결 이름:'
    if (-not $name) { return }
    $command = Read-UserToken $Ctx '실행할 명령 또는 URL (예: npx):'
    if (-not $command) { return }
    $extra = @()
    while ($true) {
        $line = Read-Text $Ctx '추가 인자를 한 줄에 하나씩 (없으면 그냥 Enter):'
        if ($null -eq $line) { Write-KitLine '취소했습니다.'; return }
        if ($line.Trim() -eq '') { break }
        $a = $line.Trim()
        # -eKEY=V and -HName:value carry the value glued to the short option.
        if ($a.Contains('"') -or $a -cmatch '^(--env|--header|-e|-H)(=.*)?$' -or $a -cmatch '^(-e[^=]*=|-H[^:=]*[:=])') {
            Show-Problem -Cause '지원하지 않는 값입니다(비밀 값을 받는 옵션 또는 큰따옴표).' -Fix '공식 문서를 보고 직접 실행하세요.'
            return
        }
        $extra += $a
        if (($extra -join ' ').Length -gt 8000) {
            Show-Problem -Cause '추가 인자가 너무 깁니다.' -Fix '공식 문서를 보고 직접 실행하세요.'
            return
        }
    }
    Confirm-ThenRun $Ctx $State (@('mcp', 'add', $name, '--', $command) + $extra) '외부 도구(MCP) 연결은 다른 사람이 만든 프로그램을 내 컴퓨터에서 실행할 수 있습니다. 믿을 수 있는 것만 추가하세요.'
}

$script:AdvancedItems = @(
    @{ Header = '[ 보기 ]' },
    @{ Key = '1'; Label = '사용할 수 있는 모델' }, @{ Key = '2'; Label = '에이전트 목록' },
    @{ Key = '3'; Label = '변경 기록' }, @{ Key = '4'; Label = '설치한 플러그인' },
    @{ Key = '5'; Label = '외부 도구 연결(MCP) 목록' }, @{ Key = '6'; Label = '저장된 대화와 용량' },
    @{ Header = '[ 플러그인 ]' },
    @{ Key = '7'; Label = '플러그인 검사' }, @{ Key = '8'; Label = '플러그인 설치' },
    @{ Key = '9'; Label = '플러그인 삭제' }, @{ Key = 'E'; Label = '플러그인 켜기' }, @{ Key = 'D'; Label = '플러그인 끄기' },
    @{ Key = 'I'; Label = '플러그인 가져오기(gemini/claude)' },
    @{ Header = '[ 외부 도구 연결(MCP) ]' },
    @{ Key = 'M'; Label = '외부 도구 연결(MCP) 추가' }, @{ Key = 'R'; Label = '외부 도구 연결(MCP) 삭제' },
    @{ Key = 'N'; Label = '외부 도구 연결(MCP) 켜기' }, @{ Key = 'F'; Label = '외부 도구 연결(MCP) 끄기' },
    @{ Header = '[ 그 밖 ]' },
    @{ Key = 'S'; Label = '바탕화면 바로가기 만들기/지우기' }, @{ Key = 'H'; Label = 'agy 원문 도움말(영어+한글 설명)' },
    @{ Key = '0'; Label = '이전 메뉴' }
)

$script:ViewNotes = @{
    '1' = '아래 영어 목록은 지금 고를 수 있는 AI 모델 이름입니다.'
    '2' = '아래 영어 목록은 사용할 수 있는 에이전트(역할을 가진 AI)입니다.'
    '3' = '아래 영어 글은 agy 의 버전별 변경 기록입니다.'
    '4' = '아래는 설치한 플러그인(추가 기능) 목록입니다. 비어 있으면 설치한 것이 없습니다.'
    '5' = '아래는 연결해 둔 외부 도구(MCP) 목록입니다.'
    '6' = '아래는 저장된 대화와 차지하는 용량입니다. 대화 ID 는 [3] 폴더 바꿔 시작에서 쓸 수 있습니다.'
    'U' = '아래는 내 계정의 사용량(한도) 정보입니다. 로그인돼 있어야 나옵니다.'
}

function Invoke-KitAdvanced {
    param($Ctx)
    $state = Get-LaunchableState $Ctx
    if (-not $state) { return }
    $views = @{ '1' = @('models'); '2' = @('agents'); '3' = @('changelog'); '4' = @('plugin', 'list'); '5' = @('mcp', 'list'); '6' = @('conversations', 'list') }
    $pluginVerbs = @{ '8' = 'install'; '9' = 'uninstall'; 'E' = 'enable'; 'D' = 'disable' }
    $mcpVerbs = @{ 'R' = 'remove'; 'N' = 'enable'; 'F' = 'disable' }
    $menu = $script:AdvancedItems
    if (Test-AgyCommand -Exe $state.Exe -Name 'usage') {
        $menu = @($script:AdvancedItems | ForEach-Object { $_; if ($_.Key -eq '6') { @{ Key = 'U'; Label = '사용량(계정 한도) 보기' } } })
        $views['U'] = @('usage')
    }
    while ($true) {
        $key = Read-Choice -Ctx $Ctx -Items $menu -Header { Write-Host ''; Write-KitLine '고급 기능' 'White' }
        if ($null -eq $key -or $key -eq '0') { return }
        if ($views.ContainsKey($key)) { Write-KitLine $script:ViewNotes[$key] 'Cyan'; Invoke-AdvAgy $Ctx $state $views[$key] }
        elseif ($key -eq '7') {
            $t = Read-UserToken $Ctx '검사할 폴더·ZIP·주소(전체 경로 권장):'
            if ($t) { Invoke-AdvAgy $Ctx $state @('plugin', 'validate', $t) }
        } elseif ($pluginVerbs.ContainsKey($key)) {
            $t = Read-UserToken $Ctx '플러그인 이름 (설치는 이름@마켓 가능):'
            if ($t) { Confirm-ThenRun $Ctx $state @('plugin', $pluginVerbs[$key], $t) '플러그인은 다른 사람이 만든 코드가 실행될 수 있습니다. 출처를 확인하세요.' }
        } elseif ($key -eq 'I') {
            $t = Read-Text $Ctx '가져올 곳 (gemini 또는 claude, 비우면 기본값):'
            if ($null -ne $t) {
                $t = $t.Trim()
                if ($t -eq '') { Confirm-ThenRun $Ctx $state @('plugin', 'import') '다른 도구의 플러그인을 가져옵니다.' }
                elseif (Test-UserToken $t) { Confirm-ThenRun $Ctx $state @('plugin', 'import', $t) '다른 도구의 플러그인을 가져옵니다.' }
                else { Show-Problem -Cause '지원하지 않는 값입니다.' }
            }
        } elseif ($key -eq 'M') { Invoke-McpAdd $Ctx $state }
        elseif ($key -eq 'H') { Show-RawAgyHelp -Ctx $Ctx -State $state }
        elseif ($key -eq 'S') { Invoke-ShortcutMenu -Ctx $Ctx }
        elseif ($mcpVerbs.ContainsKey($key)) {
            $t = Read-UserToken $Ctx 'MCP 연결 이름:'
            if ($t) { Confirm-ThenRun $Ctx $state @('mcp', $mcpVerbs[$key], $t) 'MCP 설정을 바꿉니다.' }
        }
        Wait-Return $Ctx
    }
}
#endregion

#region Help
function Show-KitHelp {
    param($Ctx)
    $lines = @(
        'Antigravity CLI 원클릭 키트 (비공식) - 도움말',
        '처음 쓰는 순서:  [1] 설치하기(처음 설정) → 로그인 → [1] 바로 시작',
        '',
        '[1] 바로 시작      : 시작 폴더에서 새 대화 (미설치면 설치)',
        '[2] 이어서 하기    : 같은 폴더의 마지막 대화',
        '[3] 폴더 바꿔 시작 : 폴더 선택 → 새 대화 · 이어서 · 대화 ID',
        '[4] 로그인         : Google 로그인 (옛 agy 는 화면을 켜서 로그인)',
        '[5] 로그아웃       : 저장된 로그인 지우기 (옛 agy 는 /logout 입력 안내)',
        '[6] 업데이트       : agy update 실행',
        '[7] 문제 진단      : 설치 위치·버전 점검, PATH·업데이트 잠금 복구',
        '[8] 도움말         : 지금 이 화면',
        '[9] 제거           : 프로그램만, 또는 CLI 전용 데이터까지',
        '[A] 고급 기능      : 플러그인·외부 도구(MCP)·바로가기, [H] 원문 도움말',
        '',
        '쉬운 말 풀이',
        '  CLI  : 검은 창에 글자를 입력해서 쓰는 프로그램',
        '  PATH : Windows 가 명령 이름으로 프로그램을 찾는 폴더 목록',
        '  MCP  : AI 가 외부 도구를 쓰도록 연결하는 방식',
        '공식 문서: https://antigravity.google/docs',
        '약관: https://antigravity.google/terms/',
        '요금: https://antigravity.google/pricing/',
        '비공식 도우미입니다. Google 과 관계없으며 사용 책임은 사용자에게 있습니다.'
    )
    foreach ($l in $lines) { Write-KitLine $l }
    Show-AgyGuide -Ctx $Ctx
}

# agy's own help lists options this kit leaves out on purpose, so it is never shown unasked.
function Show-RawAgyHelp {
    param($Ctx, $State)
    Write-KitLine '다음은 agy 가 만든 영어 도움말입니다.' 'Yellow'
    Write-KitLine '이 키트가 일부러 뺀 위험한 옵션도 들어 있습니다. 뜻을 모르는 옵션은 따라 하지 마세요.' 'Yellow'
    if (-not (Confirm-YesNo $Ctx '원문 도움말을 볼까요?')) { Write-KitLine '취소했습니다.'; return }
    $text = Get-AgyText -Exe $State.Exe -Arguments '--help'
    if (-not $text) { Show-Problem -Cause 'agy 도움말을 읽지 못했습니다.' -Fix '문제 진단으로 상태를 확인하세요.' -NextKey '7'; return }
    Write-KitLine '화살표(→) 줄은 키트가 붙인 한글 설명입니다 (agy 1.6.4 기준). 설명이 없는 줄은 원문만 보입니다.' 'Cyan'
    foreach ($line in @(Format-AnnotatedHelp -Text $text)) { Write-Host $line }
}

# Runs agy without a window of its own and with nothing on its input, so it can never wait
# for typing. Returns the exit code and the printed text, or nothing when it did not finish.
function Invoke-AgyCaptured {
    param([string]$Exe, [string[]]$Arguments, [int]$TimeoutMs = 20000)
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $Exe
        $psi.Arguments = (@($Arguments | ForEach-Object { ConvertTo-SafeNativeArg $_ }) -join ' ')
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardInput = $true
        $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
        $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
        $psi.CreateNoWindow = $true
        $proc = [Diagnostics.Process]::Start($psi)
        $proc.StandardInput.Close()
        $out = $proc.StandardOutput.ReadToEndAsync()
        $err = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit($TimeoutMs)) { try { $proc.Kill() } catch {}; return $null }
        # A background program started by agy could keep the output open, so reading is bounded.
        [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($out, $err), 3000)
        $text = (@($out, $err) | Where-Object { $_.IsCompleted -and $_.Result } | ForEach-Object { $_.Result }) -join "`n"
        @{ Exit = $proc.ExitCode; Text = $text }
    } catch { $null }
}

# Reads what agy prints (help may go to standard error) instead of letting it write to the screen.
function Get-AgyText {
    param([string]$Exe, [string[]]$Arguments)
    $r = Invoke-AgyCaptured -Exe $Exe -Arguments $Arguments
    if ($r -and $r.Text.Trim()) { return $r.Text }
    $null
}

# agy 1.6 added login, logout and usage. An older agy is asked first, because a word it does
# not know could be taken as a question for the AI.
function Test-AgyCommand {
    param([string]$Exe, [string]$Name)
    $r = Invoke-AgyCaptured -Exe $Exe -Arguments 'help', $Name
    [bool]($r -and $r.Exit -eq 0 -and $r.Text -match "(?m)^Usage:.*\s$Name(\s|$)")
}

# 'in', 'out', 'unknown', or 'unsupported' (old agy). Only the exit code is used: the text
# holds the account e-mail, which the kit never shows or stores.
function Get-AgyLoginStatus {
    param([string]$Exe)
    if (-not (Test-AgyCommand -Exe $Exe -Name 'login')) { return 'unsupported' }
    # Shorter limit: the main screen waits for this every time it is drawn.
    $r = Invoke-AgyCaptured -Exe $Exe -Arguments 'login', '--status' -TimeoutMs 8000
    if (-not $r) { return 'unknown' }
    switch ($r.Exit) { 0 { 'in' } 1 { 'out' } default { 'unknown' } }
}

$script:RiskNote = '위험: 이 키트는 사용하지 않음. '
# Korean meanings for names listed by agy 1.6.4 help. Used only to annotate that text.
$script:HelpNotes = @{
    '--add-dir' = '작업 폴더를 더 추가'; '--agent' = '이번 대화에 쓸 에이전트'; '-c' = '--continue 의 짧은 이름'
    '--continue' = '마지막 대화 이어서'; '--conversation' = '대화 ID 로 이어서'; '--disable-slash-commands' = '한 번 실행 모드에서 / 명령 끄기'
    '--effort' = '생각하는 정도(none, low ~ max)';'-i' = '--prompt-interactive 의 짧은 이름'; '--input-format' = '한 번 실행 모드의 입력 형식'
    '--json-schema' = '결과 형식을 정하는 틀(개발자용)'; '--log-file' = '기록 파일 위치 바꾸기'; '--mode' = '실행 방식(accept-edits, auto, plan)'
    '--model' = '이번 대화에 쓸 모델'; '--new-project' = '새 프로젝트 만들기'; '--output-format' = '한 번 실행 모드의 출력 형식'
    '-p' = '--print 의 짧은 이름'; '--print' = '질문 한 번만 실행하고 결과 출력'; '--print-timeout' = '한 번 실행의 시간 제한'
    '--project' = '프로젝트 지정'; '--prompt' = '--print 의 다른 이름'; '--prompt-interactive' = '첫 질문을 넣고 대화 계속'
    '-r' = '--conversation 의 짧은 이름'; '--resume' = '--conversation 의 다른 이름'; '--settings' = '이번 실행에만 쓰는 설정'
    'agent' = '에이전트 목록'; 'agents' = '에이전트 목록'; 'changelog' = '변경 기록 보기'; 'conversations' = '저장된 대화 관리(정리는 대화가 삭제됨)'
    'help' = '하위 명령 도움말'; 'install' = 'PATH 와 터미널 설정 구성'; 'mcp' = '외부 도구 연결(MCP) 관리'; 'models' = '모델 목록'
    'plugin' = '플러그인 관리'; 'plugins' = 'plugin 의 다른 이름'; 'update' = '프로그램 업데이트'
    '--dangerously-skip-permissions' = $script:RiskNote + 'AI 의 모든 요청을 묻지 않고 허용합니다.'
    '--remote-control' = $script:RiskNote + '이 PC 의 대화에 원격 연결을 만듭니다.'
    '--remote-agent' = $script:RiskNote + '원격 에이전트로 실행합니다.'
    '--sandbox' = $script:RiskNote + '터미널을 제한한 실행 방식입니다.'
    'mic-serve' = $script:RiskNote + '이 PC 의 마이크를 다른 컴퓨터에 제공합니다.'
    'remote-control' = $script:RiskNote + '원격 조종용 배경 프로그램을 관리합니다.'
    'acp' = $script:RiskNote + '편집 프로그램 연동용 서버입니다.'
    '--hub' = $script:RiskNote + '검은 창 대신 이 PC 의 포트에 웹 화면을 엽니다.'
    '--hub-port' = $script:RiskNote + '--hub 웹 화면의 포트 번호입니다.'
    '--server' = '이미 켜진 공유 배경 프로그램에 연결(없으면 실패)'; '--no-server' = '공유 배경 프로그램 없이 단독 실행'
    'agentview' = '모든 대화와 내 확인을 기다리는 일 보기'; 'server' = '공유 배경 프로그램 관리'
    'login' = '로그인'; 'logout' = '로그아웃(저장된 로그인 삭제)'; 'usage' = '계정 사용량(한도) 보기'
}

# Every original line is kept. A note is added only under a line that lists a known name:
# two leading spaces, the name, then at least two more spaces.
function Format-AnnotatedHelp {
    param([string]$Text)
    foreach ($line in ($Text -split "`r?`n")) {
        $line
        $m = [regex]::Match($line, '^  (\S+)\s{2,}')
        if ($m.Success -and $script:HelpNotes.ContainsKey($m.Groups[1].Value)) { "      → $($script:HelpNotes[$m.Groups[1].Value])" }
    }
}
#endregion

#region UI
function Write-KitLine {
    param([string]$Text = '', [string]$Color = 'Gray')
    Write-Host "  $Text" -ForegroundColor $Color
}

# Two-set Korean keyboard: the jamo that sits on the same key as each menu letter.
# Used for choosing menu items only, never for Y confirmations.
$script:JamoKeys = @{
    'ㅁ' = 'A'; 'ㅇ' = 'D'; 'ㄷ' = 'E'; 'ㄹ' = 'F'; 'ㅗ' = 'H'
    'ㅑ' = 'I'; 'ㅡ' = 'M'; 'ㅜ' = 'N'; 'ㅔ' = 'P'; 'ㄱ' = 'R'; 'ㄴ' = 'S'; 'ㅕ' = 'U'
}

function Resolve-MenuKey {
    param($Items, [string]$Text, [string]$VirtualKey)
    $t = "$Text".Trim([char[]]@(0, 9, 32))
    $candidates = @()
    if ($t) {
        $candidates += $t
        if ($t.Length -eq 1 -and $script:JamoKeys.ContainsKey($t)) { $candidates += $script:JamoKeys[$t] }
    }
    # The physical key counts only when no character arrived. A composed syllable or another
    # character must never pick an item just because of the key it came from.
    if ($VirtualKey -cmatch '^[A-Z]$' -and -not $t) { $candidates += $VirtualKey }
    foreach ($c in $candidates) { foreach ($i in $Items) { if ($i.Key -and $i.Key -eq $c) { return $i.Key } } }
    $null
}

function Get-DisplayWidth {
    param([string]$Text)
    $width = 0
    foreach ($ch in "$Text".ToCharArray()) {
        $n = [int]$ch
        $wide = ($n -ge 0x1100 -and $n -le 0x11FF) -or ($n -ge 0x2E80 -and $n -le 0xA4CF) -or
                ($n -ge 0xAC00 -and $n -le 0xD7A3) -or ($n -ge 0xF900 -and $n -le 0xFAFF) -or ($n -ge 0xFF00 -and $n -le 0xFF60)
        $width += if ($wide) { 2 } else { 1 }
    }
    $width
}

function Format-MenuLine {
    param($Item)
    if ($Item.Header) { return $Item.Header }
    $line = '[{0}] {1}' -f $Item.Key, $Item.Label
    if ($Item.Desc) { $line += (' ' * [Math]::Max(2, 17 - (Get-DisplayWidth $Item.Label))) + $Item.Desc }
    $line
}

# Next selectable row in the given direction; group titles are skipped and the list wraps.
function Step-MenuIndex {
    param($Items, [int]$Index, [int]$Delta)
    $n = @($Items).Count
    for ($step = 0; $step -lt $n; $step++) {
        $Index = ($Index + $Delta + $n) % $n
        if ($Items[$Index].Key) { break }
    }
    $Index
}

function Clear-KeyBuffer {
    try { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } } catch {}
}

function Read-ChoiceTyped {
    param($Ctx, $Items)
    for ($try = 0; $try -lt 50; $try++) {
        Write-Host '  번호를 입력하고 Enter: ' -NoNewline -ForegroundColor White
        $line = & $Ctx.ReadLine
        Write-Host ''
        if ($null -eq $line) { return $null }
        $match = Resolve-MenuKey -Items $Items -Text "$line"
        if ($match) { return $match }
        Write-KitLine '목록에 있는 번호(또는 글자)를 입력해 주세요.' 'Yellow'
    }
    $null
}

function Read-ChoiceKeys {
    param($Items, [string]$DefaultKey, [scriptblock]$Header, [switch]$ConfirmEscape)
    $idx = if ($Items[0].Key) { 0 } else { Step-MenuIndex -Items $Items -Index 0 -Delta 1 }
    for ($i = 0; $i -lt $Items.Count; $i++) { if ($Items[$i].Key -and $Items[$i].Key -eq $DefaultKey) { $idx = $i } }
    # A key pressed while something else was running must not choose an item here.
    Clear-KeyBuffer
    while ($true) {
        Clear-Host
        if ($Header) { & $Header }
        for ($i = 0; $i -lt $Items.Count; $i++) {
            $text = Format-MenuLine $Items[$i]
            if ($Items[$i].Header) { Write-Host "  $text" -ForegroundColor Yellow }
            elseif ($i -eq $idx) { Write-Host "  > $text " -ForegroundColor Black -BackgroundColor Cyan }
            else { Write-Host "    $text" }
        }
        Write-Host ''
        Write-KitLine '↑↓ 로 고르고 Enter, 또는 번호를 바로 누르세요.' 'DarkGray'
        $key = [Console]::ReadKey($true)
        if ($key.Key -eq 'UpArrow') { $idx = Step-MenuIndex -Items $Items -Index $idx -Delta -1 }
        elseif ($key.Key -eq 'DownArrow') { $idx = Step-MenuIndex -Items $Items -Index $idx -Delta 1 }
        elseif ($key.Key -eq 'Enter') { return $Items[$idx].Key }
        elseif ($key.Key -eq 'Escape') {
            if ($ConfirmEscape) { return 'ESC' }
            foreach ($i in $Items) { if ($i.Key -eq '0') { return '0' } }
        }
        else {
            $match = Resolve-MenuKey -Items $Items -Text "$($key.KeyChar)" -VirtualKey "$($key.Key)"
            if ($match) { return $match }
        }
    }
}

function Read-Choice {
    param($Ctx, $Items, [string]$DefaultKey, [scriptblock]$Header, [switch]$ConfirmEscape)
    $Items = @($Items)
    if ($Ctx.UseKeys) {
        try { return Read-ChoiceKeys -Items $Items -DefaultKey $DefaultKey -Header $Header -ConfirmEscape:$ConfirmEscape }
        catch { $Ctx.UseKeys = $false }
    }
    if ($Header) { & $Header }
    foreach ($i in $Items) {
        if ($i.Header) { Write-KitLine (Format-MenuLine $i) 'Yellow' } else { Write-KitLine ('  ' + (Format-MenuLine $i)) }
    }
    Write-Host ''
    Read-ChoiceTyped $Ctx $Items
}

function Read-Text {
    param($Ctx, [string]$Prompt)
    Write-Host "  $Prompt " -NoNewline -ForegroundColor White
    $line = & $Ctx.ReadLine
    Write-Host ''
    $line
}

function Confirm-YesNo {
    param($Ctx, [string]$Prompt)
    $line = Read-Text $Ctx "$Prompt (Y 를 입력하면 진행, 그 밖에는 취소):"
    "$line".Trim() -eq 'y'
}

function Confirm-Phrase {
    param($Ctx, [string]$Phrase)
    $line = Read-Text $Ctx "진행하려면 '$Phrase' 를 그대로 입력하세요 (그 밖에는 취소):"
    "$line" -ceq $Phrase
}

function Wait-Return {
    param($Ctx)
    # A key pressed while the work was running must not skip past its messages.
    Clear-KeyBuffer
    [void](Read-Text $Ctx 'Enter 를 누르면 메뉴로 돌아갑니다.')
}

function Show-Result {
    param([bool]$Ok, [string]$Message, [string]$NextKey)
    Write-Host ''
    if ($Ok) { Write-KitLine "[성공] $Message" 'Green' } else { Write-KitLine "[실패] $Message" 'Red' }
    if ($NextKey) { Write-KitLine "다음: [$NextKey]번" 'Cyan' }
}

function Show-Problem {
    param([string]$Cause = '원인 미확인', [string]$Fix, [string]$NextKey)
    Write-Host ''
    Write-KitLine "원인: $Cause" 'Yellow'
    if ($Fix) { Write-KitLine "해결: $Fix" }
    if ($NextKey) { Write-KitLine "다음: [$NextKey]번" 'Cyan' }
}

# Items depend on the state. A number keeps its meaning whenever it is shown.
function Get-MainItems {
    param($State)
    $manage = @(
        @{ Key = '7'; Label = '문제 진단'; Desc = '문제 찾기와 간단한 복구' },
        @{ Key = '8'; Label = '도움말'; Desc = '사용법과 쉬운 말 풀이' },
        @{ Key = '9'; Label = '제거'; Desc = '프로그램만 / 설정까지 지우기' }
    )
    $exit = @{ Key = '0'; Label = '끝내기'; Desc = '창 닫기' }
    if ($State.Kind -eq 'missing') {
        return @(@{ Header = '[ 처음 설정 ]' }, @{ Key = '1'; Label = '설치하기'; Desc = '설치부터 차례로 안내 (Enter)' },
            @{ Header = '[ 관리 ]' }) + $manage + @(@{ Header = '[ 그 밖 ]' }, $exit)
    }
    if ($State.Kind -eq 'broken') {
        return @(@{ Header = '[ 관리 ]' }) + $manage + @(@{ Header = '[ 그 밖 ]' }, $exit)
    }
    @(
        @{ Header = '[ 시작하기 ]' },
        @{ Key = '1'; Label = '바로 시작'; Desc = '위 폴더에서 AI 와 새 대화 (Enter)' },
        @{ Key = '2'; Label = '이어서 하기'; Desc = '마지막 대화 이어서' },
        @{ Key = '3'; Label = '폴더 바꿔 시작'; Desc = '폴더를 고른 뒤 시작' },
        @{ Header = '[ 계정 ]' },
        @{ Key = '4'; Label = '로그인'; Desc = 'Google 계정으로 로그인' },
        @{ Key = '5'; Label = '로그아웃'; Desc = '저장된 로그인 지우기' },
        @{ Header = '[ 관리 ]' },
        @{ Key = '6'; Label = '업데이트'; Desc = '새 버전으로 바꾸기' }
    ) + $manage + @(
        @{ Header = '[ 그 밖 ]' },
        @{ Key = 'A'; Label = '고급 기능'; Desc = '모델 · 플러그인 · 외부 도구' },
        $exit
    )
}

# Hides the user's folders inside any text shown on screen.
function Hide-HomePath {
    param($Ctx, [string]$Text)
    foreach ($pair in @(@($Ctx.Documents, '문서'), @($Ctx.LocalAppData, '%LOCALAPPDATA%'), @($Ctx.UserProfile, '내 폴더'))) {
        $Text = [regex]::Replace($Text, '(?i)' + [regex]::Escape($pair[0].TrimEnd('\')) + '(?=$|[\\\s,;:)''"])', $pair[1])
    }
    $Text
}

# Shortens a path for the screen so the user name does not show.
function Format-ShortPath {
    param($Ctx, [string]$Path)
    # LocalAppData comes last: it only matters when it was moved outside the profile.
    foreach ($pair in @(@($Ctx.Documents, '문서'), @($Ctx.UserProfile, '내 폴더'), @($Ctx.LocalAppData, '%LOCALAPPDATA%'))) {
        $root = $pair[0].TrimEnd('\')
        if ($Path.TrimEnd('\') -eq $root) { return $pair[1] }
        if ($Path.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase)) { return $pair[1] + $Path.Substring($root.Length) }
    }
    $Path
}

# The folder that "quick start" will use: the newest usable recent folder, else the default one.
function Get-StartFolder {
    param($Ctx)
    foreach ($f in @(Get-RecentFolders -Ctx $Ctx)) {
        $risk = Get-FolderRisk -Ctx $Ctx -Path $f
        if ($risk -eq 'ok' -or $risk -eq 'warn') { return @{ Path = $f; Exists = $true; IsDefault = ($f -eq (Get-DefaultWorkDir $Ctx)) } }
    }
    $d = Get-DefaultWorkDir $Ctx
    @{ Path = $d; Exists = [IO.Directory]::Exists($d); IsDefault = $true }
}

function Limit-DisplayText {
    param([string]$Text, [int]$Width)
    if ((Get-DisplayWidth $Text) -le $Width) { return $Text }
    while ($Text.Length -gt 1 -and (Get-DisplayWidth $Text) -gt ($Width - 2)) { $Text = $Text.Substring(1) }
    "…$Text"
}

function Get-MainHeaderLines {
    param($Ctx, $State, [string]$Recommended)
    $lines = @(
        @{ Text = ''; Color = 'Gray' },
        @{ Text = "안티그래비티 CLI 원클릭 키트 (비공식) · $($script:KitVersion) 시험판"; Color = 'White' },
        @{ Text = ("상태: {0}    추천: {1}번" -f (Get-StateText $State), $Recommended); Color = 'Cyan' }
    )
    if ($State.Kind -eq 'default' -or $State.Kind -eq 'external') {
        $start = Get-StartFolder -Ctx $Ctx
        $note = if ($start.Exists) { '' } else { ' (시작하면 자동 생성)' }
        $shown = Limit-DisplayText (Format-ShortPath -Ctx $Ctx -Path $start.Path) (62 - (Get-DisplayWidth $note))
        $lines += @{ Text = "시작 폴더: $shown$note"; Color = 'Cyan' }
    }
    foreach ($notice in @(Get-HeaderNotices -Ctx $Ctx)) {
        # The notice is long, so it is printed one sentence per line.
        foreach ($part in ($notice -split '(?<=\.) ')) { $lines += @{ Text = $part; Color = 'Yellow' } }
    }
    if ($State.Login -and $State.Login -ne 'unsupported') {
        $text = switch ($State.Login) { 'in' { '됨' } 'out' { '안 됨' } default { '확인 못 함' } }
        $lines += @{ Text = "로그인: $text"; Color = if ($State.Login -eq 'in') { 'Cyan' } else { 'Yellow' } }
    }
    $lines += @{ Text = '─────────────────────────────'; Color = 'DarkGray' }
    $lines
}

function Get-StateText {
    param($State)
    switch ($State.Kind) {
        'missing' { '설치 안 됨' }
        'broken' { '설치 파일은 있지만 실행되지 않음' }
        'external' { "설치됨(다른 위치) · 버전 $($State.Version)" }
        default {
            $t = "설치됨 · 버전 $($State.Version)"
            if (-not $State.PathRegistered) { $t += ' · PATH 등록 필요' }
            $t
        }
    }
}

function Invoke-MenuKey {
    param($Ctx, [string]$Key)
    $state = Get-AgyState -Ctx $Ctx
    $visible = @(Get-MainItems -State $state | ForEach-Object { $_.Key })
    if ($visible -notcontains $Key) {
        if ($state.Kind -eq 'missing') {
            Show-Problem -Cause 'Antigravity CLI 가 아직 설치되어 있지 않습니다.' -Fix '먼저 [1] 설치하기를 실행하세요.' -NextKey '1'
        } else {
            Show-Problem -Cause '지금 상태에서는 쓸 수 없는 메뉴입니다.' -Fix '[7] 문제 진단으로 상태를 확인하세요.' -NextKey '7'
        }
        return
    }
    switch ($Key) {
        '1' { if ($state.Kind -eq 'missing') { $null = Invoke-KitFirstSetup -Ctx $Ctx } else { $null = Invoke-KitQuickStart -Ctx $Ctx } }
        '2' { $null = Invoke-KitQuickStart -Ctx $Ctx -Continue }
        '3' { $null = Invoke-KitStart -Ctx $Ctx }
        '4' { $null = Invoke-KitLogin -Ctx $Ctx }
        '5' { $null = Invoke-KitLogout -Ctx $Ctx }
        '6' { $null = Invoke-KitUpdate -Ctx $Ctx }
        '7' { $null = Invoke-KitDiagnose -Ctx $Ctx }
        '8' { $null = Show-KitHelp -Ctx $Ctx }
        '9' { $null = Invoke-KitUninstall -Ctx $Ctx }
        'A' { $null = Invoke-KitAdvanced -Ctx $Ctx }
    }
}

function Show-MainMenu {
    param($Ctx)
    while ($true) {
        # The version check can take up to 20 seconds (for example while antivirus scans the program).
        Write-KitLine '상태를 확인하는 중입니다. 잠시만 기다려 주세요.' 'DarkGray'
        $state = Get-AgyState -Ctx $Ctx
        if ($state.Kind -eq 'default' -or $state.Kind -eq 'external') { $state.Login = Get-AgyLoginStatus -Exe $state.Exe }
        $recommended = Get-RecommendedKey -State $state
        $headerLines = @(Get-MainHeaderLines -Ctx $Ctx -State $state -Recommended $recommended)
        $header = { foreach ($h in $headerLines) { Write-KitLine $h.Text $h.Color } }
        $key = Read-Choice -Ctx $Ctx -Items @(Get-MainItems -State $state) -DefaultKey $recommended -Header $header -ConfirmEscape
        if ($null -eq $key -or $key -eq '0') { return }
        if ($key -eq 'ESC') {
            if (Confirm-YesNo $Ctx '키트를 끝낼까요?') { return }
            continue
        }
        try { Invoke-MenuKey -Ctx $Ctx -Key $key }
        catch { Show-Problem -Cause "예상하지 못한 오류: $(Hide-HomePath -Ctx $Ctx -Text $_.Exception.Message)" -Fix '[7] 문제 진단으로 상태를 확인하세요.' -NextKey '7' }
        Wait-Return $Ctx
    }
}
#endregion

if ($NoMenu) { return }

try {
    try { $Host.UI.RawUI.WindowTitle = $script:WindowTitle } catch {}
    Show-MainMenu -Ctx (New-DefaultContext)
    exit 0
} catch {
    Write-Host "  키트를 시작하지 못했습니다: $($_.Exception.Message)" -ForegroundColor Red
    [void](Read-Host '  Enter 를 누르면 닫습니다')
    exit 0
}
