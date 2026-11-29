$uiItems = @(@{ Key = '1'; Label = 'one' }, @{ Key = '2'; Label = 'two' }, @{ Key = 'A'; Label = 'adv' }, @{ Key = '0'; Label = 'exit' })

It 'yes/no accepts only y' {
    foreach ($a in '', 'yes please', 'n', 'ㅛ', 'yy') {
        $c = New-TestContext -Answers $a
        Assert-True (-not (Confirm-YesNo -Ctx $c -Prompt 'q')) "accepted <$a>"
    }
    Assert-True (-not (Confirm-YesNo -Ctx (New-TestContext) -Prompt 'q')) 'EOF accepted'
    foreach ($a in 'y', 'Y', ' y ') {
        Assert-True (Confirm-YesNo -Ctx (New-TestContext -Answers $a) -Prompt 'q') "rejected <$a>"
    }
}
It 'phrase must match exactly' {
    foreach ($a in '전부삭제 ', 'y', '', '전부 삭제') {
        Assert-True (-not (Confirm-Phrase -Ctx (New-TestContext -Answers $a) -Phrase '전부삭제')) "accepted <$a>"
    }
    Assert-True (-not (Confirm-Phrase -Ctx (New-TestContext) -Phrase '전부삭제')) 'EOF accepted'
    Assert-True (Confirm-Phrase -Ctx (New-TestContext -Answers '전부삭제') -Phrase '전부삭제')
}
It 'choice re-prompts on garbage and empty, is case-insensitive' {
    $c = New-TestContext -Answers 'zz', '', '2'
    Assert-Equal '2' (Read-Choice -Ctx $c -Items $uiItems)
    $c = New-TestContext -Answers ' a '
    Assert-Equal 'A' (Read-Choice -Ctx $c -Items $uiItems)
}
It 'choice returns null on EOF and never loops forever on endless empty input' {
    Assert-True ($null -eq (Read-Choice -Ctx (New-TestContext) -Items $uiItems))
    $c = New-TestContext
    $count = @{ N = 0 }
    $c.ReadLine = { $count.N++; '' }.GetNewClosure()
    Assert-True ($null -eq (Read-Choice -Ctx $c -Items $uiItems))
    Assert-True ($count.N -le 100) "read $($count.N) times"
}
It 'main menu exits on EOF' {
    $c = New-TestContext
    $out = Get-Console { Show-MainMenu -Ctx $c }
    Assert-True $out.Contains('비공식')
    Assert-True $out.Contains('추천: 1번')
}
It 'main menu survives an action that throws' {
    function Show-KitHelp { param($Ctx) throw 'boom-help' }
    $c = New-TestContext -Answers '8', '', '0'
    $out = Get-Console { Show-MainMenu -Ctx $c }
    Assert-True $out.Contains('boom-help') 'error not shown'
    Assert-Equal 0 $c.Test.Queue.Count 'menu stopped early'
}
It 'actions needing agy point to [1] when missing' {
    $hit = @{ N = 0 }
    function Invoke-KitStart { param($Ctx) $hit.N++ }
    function Invoke-KitLogin { param($Ctx) $hit.N++ }
    function Invoke-KitLogout { param($Ctx) $hit.N++ }
    function Invoke-KitUpdate { param($Ctx) $hit.N++ }
    function Show-KitVersion { param($Ctx) $hit.N++ }
    function Invoke-KitAdvanced { param($Ctx) $hit.N++ }
    foreach ($k in '2', '3', '4', '5', '6', 'A') {
        $c = New-TestContext
        $out = Get-Console { Invoke-MenuKey -Ctx $c -Key $k }
        Assert-True $out.Contains('[1]') "no guidance for $k"
    }
    Assert-Equal 0 $hit.N
}
It 'display width counts Korean as two columns' {
    Assert-Equal 2 (Get-DisplayWidth 'ab')
    Assert-Equal 4 (Get-DisplayWidth '한글')
    Assert-Equal 2 (Get-DisplayWidth 'ㅁ')
}
It 'every main menu item has a description that fits 80 columns' {
    foreach ($i in $script:MainItems) {
        Assert-True $i.Desc "no description for $($i.Key)"
        $line = Format-MenuLine $i
        Assert-True ($line.Contains($i.Label) -and $line.Contains($i.Desc))
        Assert-True (((Get-DisplayWidth $line) + 4) -le 78) "too wide: $line"
    }
    Assert-Equal '[0] x' (Format-MenuLine @{ Key = '0'; Label = 'x' })
}
It 'typed menu shows descriptions' {
    $out = Get-Console { Show-MainMenu -Ctx (New-TestContext) }
    foreach ($i in $script:MainItems) { Assert-True $out.Contains($i.Desc) $i.Desc }
}
It 'Korean keyboard letters select the matching menu key' {
    Assert-Equal 'A' (Read-Choice -Ctx (New-TestContext -Answers 'ㅁ') -Items $uiItems)
    $adv = $script:AdvancedItems
    $map = @{ 'ㅁ' = $null; 'ㅇ' = 'D'; 'ㄷ' = 'E'; 'ㅗ' = 'H'; 'ㅑ' = 'I'; 'ㅡ' = 'M'; 'ㅜ' = 'N'; 'ㄱ' = 'R'; 'ㄹ' = 'F'; 'ㅋ' = $null }
    foreach ($j in $map.Keys) { Assert-Equal "$($map[$j])" "$(Resolve-MenuKey -Items $adv -Text $j)" $j }
}
It 'virtual key is used only when the typed character is unusable' {
    Assert-Equal 'A' (Resolve-MenuKey -Items $uiItems -Text '' -VirtualKey 'A')
    Assert-Equal 'A' (Resolve-MenuKey -Items $uiItems -Text ([string][char]0) -VirtualKey 'A')
    foreach ($vk in 'Process', 'D2', 'NumPad2', 'Z', '') {
        Assert-True ($null -eq (Resolve-MenuKey -Items $uiItems -Text '' -VirtualKey $vk)) "matched $vk"
    }
    Assert-True ($null -eq (Resolve-MenuKey -Items $uiItems -Text 'z' -VirtualKey 'A')) 'a typed letter was overridden'
}
It 'a composed Korean syllable or other jamo never selects by physical key' {
    foreach ($t in '먀', '아', 'ㅋ', 'é') {
        Assert-True ($null -eq (Resolve-MenuKey -Items $uiItems -Text $t -VirtualKey 'A')) "selected for <$t>"
    }
}
It 'yes/no stays strict for Korean letters' {
    Assert-True (-not (Confirm-YesNo -Ctx (New-TestContext -Answers 'ㅛ') -Prompt 'q'))
}
It 'Escape on the main menu asks before closing and runs nothing' {
    foreach ($case in @(@{ A = @('n'); Reads = 2 }, @{ A = @('y'); Reads = 1 }, @{ A = @(); Reads = 2 })) {
        $seen = @{ N = 0; Ran = 0 }
        function Read-Choice { param($Ctx, $Items, $DefaultKey, $Header, [switch]$ConfirmEscape) $seen.N++; if ($seen.N -eq 1) { 'ESC' } else { $null } }
        function Invoke-MenuKey { param($Ctx, $Key) $seen.Ran++ }
        $c = New-TestContext -Answers $case.A
        $out = Get-Console { Show-MainMenu -Ctx $c }
        Assert-True $out.Contains('끝낼까요') 'no confirmation'
        Assert-Equal $case.Reads $seen.N "answers: $($case.A -join ',')"
        Assert-Equal 0 $seen.Ran
    }
}
It 'arrow mode drops buffered keys before reading' {
    $body = (Get-Command Read-ChoiceKeys).Definition
    $flush = $body.IndexOf('Clear-KeyBuffer')
    Assert-True ($flush -ge 0 -and $flush -lt $body.IndexOf('ReadKey(')) 'buffer not cleared first'
}
