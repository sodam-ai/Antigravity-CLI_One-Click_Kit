function New-KindState([string]$Kind, [bool]$Registered = $true) {
    @{ Kind = $Kind; Exe = 'x'; Version = '1.5.19'; PathRegistered = $Registered }
}
function Get-Keys($Items) { (@($Items | Where-Object { $_.Key }) | ForEach-Object { $_.Key }) -join '' }
function New-InstalledMenuContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c.PathStore.State.Exists = $true; $c.PathStore.State.Value = Get-AgyBinDir $c
    $c
}

It 'visible keys per state' {
    Assert-Equal '123456789A0' (Get-Keys (Get-MainItems -State (New-KindState 'default')))
    Assert-Equal '123456789A0' (Get-Keys (Get-MainItems -State (New-KindState 'external')))
    Assert-Equal '17890' (Get-Keys (Get-MainItems -State (New-KindState 'missing')))
    Assert-Equal '7890' (Get-Keys (Get-MainItems -State (New-KindState 'broken')))
}
It 'recommended key per state' {
    Assert-Equal '1' (Get-RecommendedKey -State (New-KindState 'missing'))
    Assert-Equal '7' (Get-RecommendedKey -State (New-KindState 'broken'))
    Assert-Equal '7' (Get-RecommendedKey -State (New-KindState 'default' $false))
    Assert-Equal '1' (Get-RecommendedKey -State (New-KindState 'default'))
    Assert-Equal '1' (Get-RecommendedKey -State (New-KindState 'external' $false))
}
It 'installed screen has four group titles, every item described, fits 80x30' {
    $items = @(Get-MainItems -State (New-KindState 'default'))
    Assert-Equal '[ 시작하기 ]|[ 계정 ]|[ 관리 ]|[ 그 밖 ]' ((@($items | Where-Object { $_.Header }) | ForEach-Object { $_.Header }) -join '|')
    foreach ($i in $items | Where-Object { $_.Key }) {
        Assert-True $i.Desc "no description for $($i.Key)"
        Assert-True (((Get-DisplayWidth (Format-MenuLine $i)) + 5) -le 78) "too wide: $(Format-MenuLine $i)"
    }
    $c = New-InstalledMenuContext
    $c.IsElevated = $true
    $head = @(Get-MainHeaderLines -Ctx $c -State (New-KindState 'default' $false) -Recommended '7')
    foreach ($h in $head) { Assert-True ((Get-DisplayWidth $h.Text) + 2 -le 78) "header too wide: $($h.Text)" }
    Assert-True (($head.Count + $items.Count + 3) -le 28) "rows: $($head.Count + $items.Count + 3)"
}
It 'group titles can never be chosen and hidden keys are rejected' {
    $items = @(Get-MainItems -State (New-KindState 'missing'))
    $c = New-TestContext -Answers '[ 시작하기 ]', '2', 'A', '7'
    Assert-Equal '7' (Read-Choice -Ctx $c -Items $items)
}
It 'arrow movement skips group titles and wraps around' {
    $items = @(Get-MainItems -State (New-KindState 'default'))
    $first = 0; while (-not $items[$first].Key) { $first++ }
    $i = Step-MenuIndex -Items $items -Index $first -Delta -1
    Assert-Equal '0' $items[$i].Key
    $i = Step-MenuIndex -Items $items -Index $i -Delta 1
    Assert-Equal '1' $items[$i].Key
    $walk = $first; $seen = ''
    foreach ($n in 1..11) { $seen += $items[$walk].Key; $walk = Step-MenuIndex -Items $items -Index $walk -Delta 1 }
    Assert-Equal '123456789A0' $seen
}
It 'short paths hide the user name under documents and home only' {
    $c = New-TestContext
    Assert-Equal '문서\AntigravityWork' (Format-ShortPath -Ctx $c -Path (Join-Path $c.Documents 'AntigravityWork'))
    Assert-Equal '문서' (Format-ShortPath -Ctx $c -Path $c.Documents)
    Assert-Equal '내 폴더\work' (Format-ShortPath -Ctx $c -Path (Join-Path $c.UserProfile 'work'))
    Assert-Equal '내 폴더\Documents2\a' (Format-ShortPath -Ctx $c -Path (Join-Path $c.UserProfile 'Documents2\a'))
    Assert-Equal 'D:\work\x' (Format-ShortPath -Ctx $c -Path 'D:\work\x')
}
It 'header shows version and start folder without the home path' {
    $c = New-InstalledMenuContext
    $out = Get-Console { Show-MainMenu -Ctx $c }
    Assert-True $out.Contains('버전 1.5.19') $out
    Assert-True $out.Contains('시작 폴더: 문서\AntigravityWork') $out
    Assert-True (-not $out.Contains($c.UserProfile)) 'home path visible'
    $work = Join-Path $c.UserProfile 'proj one'; [void][IO.Directory]::CreateDirectory($work)
    Add-RecentFolder -Ctx $c -Path $work
    $out = Get-Console { Show-MainMenu -Ctx $c }
    Assert-True $out.Contains('시작 폴더: 내 폴더\proj one') $out
    Assert-True (-not $out.Contains($c.UserProfile)) 'home path visible'
}
It 'a very long start folder is shortened to fit' {
    $c = New-InstalledMenuContext
    $long = Join-Path $c.UserProfile (('아주긴폴더이름' * 8) + '\끝폴더')
    [void][IO.Directory]::CreateDirectory($long)
    Add-RecentFolder -Ctx $c -Path $long
    $head = @(Get-MainHeaderLines -Ctx $c -State (New-KindState 'default') -Recommended '1')
    $line = @($head | Where-Object { $_.Text.StartsWith('시작 폴더') })[0].Text
    Assert-True ((Get-DisplayWidth $line) + 2 -le 78) $line
    Assert-True ($line.EndsWith('끝폴더')) $line
}
It 'each key calls its own action' {
    $log = New-Object System.Collections.ArrayList
    function Invoke-KitQuickStart { param($Ctx, [switch]$Continue) [void]$log.Add($(if ($Continue) { 'continue' } else { 'quick' })) }
    function Invoke-KitStart { param($Ctx) [void]$log.Add('folder') }
    function Invoke-KitLogin { param($Ctx) [void]$log.Add('login') }
    function Invoke-KitLogout { param($Ctx) [void]$log.Add('logout') }
    function Invoke-KitUpdate { param($Ctx) [void]$log.Add('update') }
    function Invoke-KitDiagnose { param($Ctx) [void]$log.Add('diagnose') }
    function Show-KitHelp { param($Ctx) [void]$log.Add('help') }
    function Invoke-KitUninstall { param($Ctx) [void]$log.Add('uninstall') }
    function Invoke-KitAdvanced { param($Ctx) [void]$log.Add('advanced') }
    $c = New-InstalledMenuContext
    foreach ($k in '1', '2', '3', '4', '5', '6', '7', '8', '9', 'A') { Invoke-MenuKey -Ctx $c -Key $k }
    Assert-Equal 'quick,continue,folder,login,logout,update,diagnose,help,uninstall,advanced' ($log -join ',')
}
It 'diagnosis shows the install location and version (replaces the version menu)' {
    $c = New-InstalledMenuContext
    $items = Get-KitDiagnosis -Ctx $c
    Assert-Equal (Get-DefaultAgyPath $c) @($items | Where-Object { $_.Id -eq 'install' })[0].Detail
    Assert-Equal '1.5.19' @($items | Where-Object { $_.Id -eq 'version' })[0].Detail
}
It 'help explains the new numbers' {
    $out = Get-Console { Show-KitHelp -Ctx (New-TestContext) }
    foreach ($w in '[1] 바로 시작', '[2] 이어서 하기', '[3] 폴더 바꿔 시작', '[4] 로그인', '[5] 로그아웃', '[6] 업데이트', '[7] 문제 진단', '[8] 도움말', '[9] 제거') {
        Assert-True $out.Contains($w) "help lacks $w"
    }
    Assert-True (-not $out.Contains('버전 확인 :')) 'old version item still described'
}
