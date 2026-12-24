# Minimal test harness (no Pester).
$script:TestRepo = Split-Path -Parent $PSScriptRoot
$script:TestPass = 0
$script:TestFail = 0
$script:TestSkip = 0

function It {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        $script:TestPass++
    } catch {
        $script:TestFail++
        Write-Host "FAIL: $Name"
        Write-Host "      $($_.Exception.Message)"
    }
}

function Assert-True {
    param($Condition, [string]$Message = 'expected true')
    if (-not $Condition) { throw $Message }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Message = '')
    if ("$Expected" -cne "$Actual") { throw "expected <$Expected> but got <$Actual> $Message" }
}

$script:TestRoots = @()
function New-TestRoot {
    $r = Join-Path $env:TEMP ('agykit-test-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $r | Out-Null
    $script:TestRoots += $r
    $r
}

function New-MemoryPathStore {
    param($Value = $null, [string]$Kind = 'ExpandString')
    $state = @{ Exists = ($null -ne $Value); Value = "$Value"; Kind = $Kind; Writes = 0 }
    @{
        State = $state
        Read  = { @{ Exists = $state.Exists; Value = $state.Value; Kind = $state.Kind } }.GetNewClosure()
        Write = { param($v, $k) $state.Exists = $true; $state.Value = $v; $state.Kind = $k; $state.Writes++ }.GetNewClosure()
    }
}

# Root path contains Korean, spaces, &, quote and brackets on purpose.
function New-TestContext {
    param([string[]]$Answers = @(), $PathValue = $null, [string]$SearchPath = '')
    $root = Join-Path (New-TestRoot) "한글 & 'q' [1] (x)"
    $local = Join-Path $root 'Local'
    $prof = Join-Path $root 'Users\PC'
    $docs = Join-Path $prof 'Documents'
    $desk = Join-Path $prof 'Desktop'
    $kitDir = Join-Path $root 'kit'
    foreach ($d in $local, $prof, $docs, $desk, $kitDir) { [void][IO.Directory]::CreateDirectory($d) }
    $bat = Join-Path $kitDir 'Antigravity-CLI_One-Click_Kit.bat'
    [IO.File]::WriteAllText($bat, '@echo off')
    $queue = New-Object System.Collections.Queue
    foreach ($a in $Answers) { $queue.Enqueue($a) }
    $log = @{ Installer = 0; Urls = @(); Procs = @() }
    $ctx = New-KitContext -LocalAppData $local -UserProfile $prof -Documents $docs `
        -PathStore (New-MemoryPathStore -Value $PathValue) -SearchPath $SearchPath -Desktop $desk -KitBat $bat `
        -GetProcesses { $log.Procs }.GetNewClosure() `
        -ReadLine { if ($queue.Count -gt 0) { $queue.Dequeue() } else { $null } }.GetNewClosure() `
        -RunInstaller { $log.Installer++; 0 }.GetNewClosure() `
        -TestUrl { param($u) $log.Urls += $u; $true }.GetNewClosure()
    $ctx.Test = @{ Root = $root; Queue = $queue; Log = $log }
    $ctx
}

$script:FakeAgyBuild = $null
function Get-FakeAgyBuild {
    if ($script:FakeAgyBuild) { return $script:FakeAgyBuild }
    $code = @'
using System;
using System.IO;
using System.Text;
using System.Runtime.InteropServices;
using System.Threading;
public static class FakeAgy {
    [DllImport("kernel32.dll")] static extern bool GenerateConsoleCtrlEvent(uint e, uint group);
    static string Side(string n) { return Path.Combine(AppDomain.CurrentDomain.BaseDirectory, n); }
    static string Read(string n, string d) { return File.Exists(Side(n)) ? File.ReadAllText(Side(n)).Trim() : d; }
    public static int Main(string[] a) {
        if (File.Exists(Side("sleep.txt"))) System.Threading.Thread.Sleep(30000);
        if (a.Length == 1 && a[0] == "--version") {
            Console.WriteLine(Read("version.txt", "1.5.19"));
            return int.Parse(Read("exit.txt", "0"));
        }
        // Only used from a separate hidden console: it signals every process on that console.
        if (a.Length == 1 && a[0] == "ctrlc-selftest") {
            Console.CancelKeyPress += delegate(object s, ConsoleCancelEventArgs e) { e.Cancel = true; };
            GenerateConsoleCtrlEvent(0, 0);
            Thread.Sleep(1500);
            return 0;
        }
        if (a.Length == 1 && a[0] == "--help" && File.Exists(Side("help-stderr.txt")))
            Console.Error.Write(File.ReadAllText(Side("help-stderr.txt")));
        // Probes are answered here and not logged: they are not actions the user chose.
        // Without supports.txt this behaves like an older agy that has no login or usage command.
        if (a.Length == 2 && a[0] == "help") {
            if (Array.IndexOf(Read("supports.txt", "").Split(','), a[1]) < 0) {
                Console.Error.WriteLine("Error: unknown subcommand: " + a[1]);
                return 1;
            }
            Console.Error.WriteLine("Usage: agy.exe " + a[1] + " [flags]\n  --status  Check current authentication status");
            return 0;
        }
        if (a.Length == 2 && a[0] == "login" && a[1] == "--status") {
            Console.WriteLine("Signed in as someone@example.com (Google OAuth).");
            return int.Parse(Read("status-exit.txt", "1"));
        }
        if (a.Length > 0 && a[0] == "login" && File.Exists(Side("login-ok.txt"))) File.WriteAllText(Side("status-exit.txt"), "0");
        if (a.Length == 1 && a[0] == "logout") { if (File.Exists(Side("logout-fail.txt"))) return 1; File.WriteAllText(Side("status-exit.txt"), "1"); }
        var sb = new StringBuilder();
        foreach (var x in a) sb.Append(x).Append('\n');
        sb.Append("--END--\n");
        File.AppendAllText(Side("args.log"), sb.ToString(), new UTF8Encoding(false));
        File.AppendAllText(Side("cwd.log"), Directory.GetCurrentDirectory() + "\n", new UTF8Encoding(false));
        if (a.Length > 0 && a[0] == "update") {
            int ue = int.Parse(Read("update-exit.txt", "0"));
            if (ue != 0) return ue;
            if (File.Exists(Side("next-version.txt"))) File.WriteAllText(Side("version.txt"), Read("next-version.txt", ""));
        }
        return int.Parse(Read("exit.txt", "0"));
    }
}
'@
    $dir = New-TestRoot
    $exe = Join-Path $dir 'agy.exe'
    Add-Type -TypeDefinition $code -OutputAssembly $exe -OutputType ConsoleApplication
    $script:FakeAgyBuild = $exe
    $exe
}

function New-FakeAgy {
    param([string]$Dir)
    [void][IO.Directory]::CreateDirectory($Dir)
    $dst = Join-Path $Dir 'agy.exe'
    [IO.File]::Copy((Get-FakeAgyBuild), $dst, $true)
    $dst
}

function Set-Side([string]$Dir, [string]$Name, [string]$Value) {
    [IO.File]::WriteAllText((Join-Path $Dir $Name), $Value)
}

function Get-DefaultFakeDir($Ctx) { Join-Path $Ctx.LocalAppData 'agy\bin' }

# Returns the recorded invocations as strings "arg|arg|arg".
function Get-FakeCalls([string]$Dir) {
    $f = Join-Path $Dir 'args.log'
    if (-not [IO.File]::Exists($f)) { return @() }
    $calls = @(); $cur = @()
    foreach ($line in [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8)) {
        if ($line -ceq '--END--') { $calls += ($cur -join '|'); $cur = @() } else { $cur += $line }
    }
    $calls
}

# Captures everything written with Write-Host and normal output.
function Get-Console([scriptblock]$Body) {
    ((& $Body) 6>&1 | Out-String -Width 4000)
}
