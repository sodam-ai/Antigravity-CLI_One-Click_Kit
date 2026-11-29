function Get-BackupFiles($Ctx) {
    $d = Join-Path $Ctx.LocalAppData 'AgyOneClickKit\path-backup'
    if ([IO.Directory]::Exists($d)) { @([IO.Directory]::GetFiles($d)) } else { @() }
}

It 'remove drops only the matching entry and keeps everything else verbatim' {
    $c = New-TestContext
    $bin = Join-Path $c.LocalAppData 'agy\bin'
    $orig = "%USERPROFILE%\x;`"C:\A B`";C:\dup;C:\dup;$bin\;"
    $c.PathStore.State.Exists = $true; $c.PathStore.State.Value = $orig; $c.PathStore.State.Kind = 'ExpandString'
    Assert-Equal 'changed' (Remove-UserPathDir -Ctx $c -Dir $bin)
    Assert-Equal '%USERPROFILE%\x;"C:\A B";C:\dup;C:\dup;' $c.PathStore.State.Value
    Assert-Equal 'ExpandString' $c.PathStore.State.Kind
    $b = @(Get-BackupFiles $c)
    Assert-Equal 1 $b.Count
    $text = [IO.File]::ReadAllText($b[0], [Text.Encoding]::UTF8)
    Assert-True $text.Contains($orig) 'backup lacks original value'
    Assert-True $text.Contains('ExpandString') 'backup lacks kind'
}
It 'remove matches %LOCALAPPDATA% spelling, quotes and case' {
    $c = New-TestContext
    $c.PathStore.State.Exists = $true
    $c.PathStore.State.Value = 'C:\a;"%localappdata%\AGY\Bin\";C:\b'
    $c.PathStore.State.Kind = 'String'
    Assert-Equal 'changed' (Remove-UserPathDir -Ctx $c -Dir (Join-Path $c.LocalAppData 'agy\bin'))
    Assert-Equal 'C:\a;C:\b' $c.PathStore.State.Value
    Assert-Equal 'String' $c.PathStore.State.Kind
}
It 'remove without a match writes nothing' {
    $c = New-TestContext -PathValue 'C:\a;C:\agy\bin2'
    Assert-Equal 'unchanged' (Remove-UserPathDir -Ctx $c -Dir (Join-Path $c.LocalAppData 'agy\bin'))
    Assert-Equal 0 $c.PathStore.State.Writes
    Assert-Equal 0 (Get-BackupFiles $c).Count
}
It 'add to a missing value creates one ExpandString entry' {
    $c = New-TestContext
    $c.PathStore.State.Kind = $null
    $bin = Join-Path $c.LocalAppData 'agy\bin'
    Assert-Equal 'changed' (Add-UserPathDir -Ctx $c -Dir $bin)
    Assert-Equal $bin $c.PathStore.State.Value
    Assert-Equal 'ExpandString' $c.PathStore.State.Kind
}
It 'add to an empty value has no leading separator' {
    $c = New-TestContext -PathValue ''
    $c.PathStore.State.Exists = $true
    $bin = Join-Path $c.LocalAppData 'agy\bin'
    [void](Add-UserPathDir -Ctx $c -Dir $bin)
    Assert-Equal $bin $c.PathStore.State.Value
}
It 'add appends and keeps kind and trailing separator style' {
    $c = New-TestContext -PathValue '%X%\a;C:\b;'
    $c.PathStore.State.Kind = 'String'
    $bin = Join-Path $c.LocalAppData 'agy\bin'
    [void](Add-UserPathDir -Ctx $c -Dir $bin)
    Assert-Equal "%X%\a;C:\b;$bin" $c.PathStore.State.Value
    Assert-Equal 'String' $c.PathStore.State.Kind
}
It 'add when already present is unchanged without backup' {
    $c = New-TestContext
    $bin = Join-Path $c.LocalAppData 'agy\bin'
    $c.PathStore.State.Exists = $true; $c.PathStore.State.Value = "$bin\"
    Assert-Equal 'unchanged' (Add-UserPathDir -Ctx $c -Dir $bin)
    Assert-Equal 0 $c.PathStore.State.Writes
    Assert-Equal 0 (Get-BackupFiles $c).Count
}
It 'backup failure means no write' {
    $c = New-TestContext -PathValue 'C:\a'
    Set-Side $c.LocalAppData 'AgyOneClickKit' 'a file blocks the folder'
    Assert-Equal 'failed' (Add-UserPathDir -Ctx $c -Dir (Join-Path $c.LocalAppData 'agy\bin'))
    Assert-Equal 0 $c.PathStore.State.Writes
}
It 'unreadable store means failed and no write' {
    $c = New-TestContext -PathValue 'C:\a'
    $c.PathStore.Read = { throw 'denied' }
    Assert-Equal 'failed' (Remove-UserPathDir -Ctx $c -Dir 'C:\a')
    Assert-Equal 0 $c.PathStore.State.Writes
}
It 'real registry round trip on a throwaway test key keeps raw value and kind' {
    $sub = 'Software\AgyOneClickKitTest\' + [guid]::NewGuid().ToString('N')
    $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($sub)
    try {
        $key.SetValue('Path', '%SystemRoot%\x;C:\y', [Microsoft.Win32.RegistryValueKind]::ExpandString)
        $store = New-RegistryPathStore -SubKey $sub -NoNotify
        $r = & $store.Read
        Assert-Equal '%SystemRoot%\x;C:\y' $r.Value
        Assert-Equal 'ExpandString' $r.Kind
        & $store.Write '%SystemRoot%\x;C:\z' $r.Kind
        $r2 = & $store.Read
        Assert-Equal '%SystemRoot%\x;C:\z' $r2.Value
        Assert-Equal 'ExpandString' $r2.Kind
    } finally {
        $key.Close()
        [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($sub, $false)
        $parent = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\AgyOneClickKitTest')
        if ($parent) {
            $empty = $parent.SubKeyCount -eq 0
            $parent.Close()
            if ($empty) { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey('Software\AgyOneClickKitTest', $false) }
        }
    }
}
