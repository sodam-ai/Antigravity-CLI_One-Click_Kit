# Found by the pre-release verification (2026-11-29).
function New-PreContext {
    param([string[]]$Answers = @())
    $c = New-TestContext -Answers $Answers
    [void](New-FakeAgy (Get-DefaultFakeDir $c))
    $c
}

It 'the first screen says it is checking before the version check can stall' {
    $c = New-PreContext -Answers '0'
    $out = Get-Console { Show-MainMenu -Ctx $c }
    $wait = $out.IndexOf('상태를 확인하는 중')
    Assert-True ($wait -ge 0) $out
    Assert-True ($wait -lt $out.IndexOf('원클릭 키트')) 'said after the screen was already built'
}
It 'a report that cannot be saved is explained without the home path' {
    $c = New-PreContext -Answers 'n', 'y', ''
    [IO.Directory]::Delete($c.Documents, $true)
    [IO.File]::WriteAllText($c.Documents, 'x')
    $out = Get-Console { Invoke-KitDiagnose -Ctx $c }
    Assert-True $out.Contains('결과 파일을 저장하지 못했습니다') $out
    Assert-True (-not $out.Contains($c.UserProfile)) 'home path shown'
    Assert-True (-not $out.Contains('저장했습니다:')) 'claims it was saved'
}
It 'an unexpected error never prints the home path' {
    $c = New-PreContext -Answers '8', '', '0'
    $secretPath = Join-Path $c.UserProfile 'private\file.txt'
    function Invoke-MenuKey { param($Ctx, $Key) throw "Access to the path '$secretPath' is denied." }
    $out = Get-Console { Show-MainMenu -Ctx $c }
    Assert-True $out.Contains('예상하지 못한 오류') $out
    Assert-True (-not $out.Contains($c.UserProfile)) $out
}
It 'a local data folder outside the profile is still shortened' {
    $c = New-PreContext -Answers '0'
    Assert-True (-not $c.LocalAppData.StartsWith($c.UserProfile)) 'fixture changed'
    Assert-Equal '%LOCALAPPDATA%\AgyOneClickKit\login-folder' (Format-ShortPath -Ctx $c -Path (Join-Path $c.LocalAppData 'AgyOneClickKit\login-folder'))
    $out = Get-Console { $null = Invoke-KitLogin -Ctx $c }
    Assert-True (-not $out.Contains($c.LocalAppData)) $out
}
It 'inside the profile the short form stays as before' {
    $c = New-PreContext
    $inside = @{ Documents = $c.Documents; UserProfile = $c.UserProfile; LocalAppData = (Join-Path $c.UserProfile 'AppData\Local') }
    Assert-Equal '내 폴더\AppData\Local\x' (Format-ShortPath -Ctx $inside -Path (Join-Path $inside.LocalAppData 'x'))
}
It 'removing the agy PATH entry never changes any other entry' {
    $c = New-TestContext
    $agy = Get-AgyBinDir $c
    $pool = 'C:\Windows', '%SystemRoot%\x', '%USERPROFILE%\bin', 'D:\한글 폴더\bin', '"C:\quoted dir"', 'C:\trail\', '', ' ', ' C:\spaced ', '\\server\share\bin', '%UNDEFINED_VAR%\z', 'C:\a & b (1)', 'C:\agy\bin', ('C:\' + ('long' * 60))
    $rng = New-Object Random 7
    foreach ($i in 1..60) {
        $list = [Collections.ArrayList]@(1..$rng.Next(1, 20) | ForEach-Object { $pool[$rng.Next($pool.Count)] })
        $expected = $list -join ';'
        $list.Insert($rng.Next($list.Count + 1), (($agy, "$agy\", $agy.ToUpperInvariant(), "`"$agy`"")[$rng.Next(4)]))
        $c.PathStore = New-MemoryPathStore -Value ($list -join ';') -Kind 'String'
        Assert-Equal 'changed' (Remove-UserPathDir -Ctx $c -Dir $agy) "case $i"
        Assert-True ($c.PathStore.State.Value -ceq $expected) "case $i changed other entries"
        Assert-Equal 'String' $c.PathStore.State.Kind
    }
}
It 'PATH is left alone when its backup cannot be written' {
    $c = New-TestContext
    $value = "C:\keep;$(Get-AgyBinDir $c)"
    $c.PathStore = New-MemoryPathStore -Value $value
    [IO.File]::WriteAllText((Get-KitDataDir $c), 'a file blocks the backup folder')
    Assert-Equal 'failed' (Remove-UserPathDir -Ctx $c -Dir (Get-AgyBinDir $c))
    Assert-Equal 0 $c.PathStore.State.Writes
}
