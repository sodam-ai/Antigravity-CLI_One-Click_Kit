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
