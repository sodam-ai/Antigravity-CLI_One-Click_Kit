# Makes README.html and README.en.html from the Markdown files, so both always say the same.
# Edit only the .md files, then run this. It understands just what these two files use:
# headings, paragraphs, lists, tables, code blocks, quotes, <details>, links, pictures, **bold**.
param([string]$OutDir)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = $root }

function ConvertTo-HtmlText([string]$Text) {
    $Text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;')
}

# Code spans are set aside first so nothing inside them is read as markup.
function ConvertTo-Inline([string]$Text) {
    $codes = New-Object Collections.ArrayList
    $t = [regex]::Replace($Text, '`([^`]+)`', { param($m) $n = $codes.Add($m.Groups[1].Value); [string][char]1 + $n + [char]2 })
    $t = ConvertTo-HtmlText $t
    $t = [regex]::Replace($t, '!\[([^\]]*)\]\(([^()\s]+)\)', '<img src="$2" alt="$1" loading="lazy">')
    $t = [regex]::Replace($t, '\[((?:[^\[\]]|\[[^\]]*\])*)\]\(([^()\s]+)\)', {
            param($m)
            $url = $m.Groups[2].Value -replace '^(\./)?README(\.en)?\.md$', 'README$2.html'
            "<a href=`"$url`">$($m.Groups[1].Value)</a>"
        })
    $t = [regex]::Replace($t, '\*\*(.+?)\*\*', '<strong>$1</strong>')
    [regex]::Replace($t, "$([char]1)(\d+)$([char]2)", { param($m) '<code>' + (ConvertTo-HtmlText $codes[[int]$m.Groups[1].Value]) + '</code>' })
}

function Split-TableRow([string]$Line) {
    @($Line.Trim().Trim('|') -split '\|' | ForEach-Object { $_.Trim() })
}

$script:ListItem = '^(\s*)(-|\d+\.)\s+(.*)$'

function ConvertTo-Body([string[]]$Lines) {
    $html = New-Object Collections.ArrayList
    $lists = New-Object Collections.Stack   # open lists: @{ Indent; Tag }
    $anchor = ''
    $closeLists = { param($indent) while ($lists.Count -and $lists.Peek().Indent -gt $indent) { [void]$html.Add("</li></$($lists.Pop().Tag)>") } }
    $i = 0
    while ($i -lt $Lines.Count) {
        $line = $Lines[$i]
        $item = [regex]::Match($line, $script:ListItem)
        if (-not $item.Success) { & $closeLists -1 }

        if ($line -match '^```') {
            $code = @(); $i++
            while ($i -lt $Lines.Count -and $Lines[$i] -notmatch '^```') { $code += $Lines[$i]; $i++ }
            if ($i -ge $Lines.Count) { throw 'a code block is not closed' }
            [void]$html.Add('<pre><code>' + (ConvertTo-HtmlText ($code -join "`n")) + '</code></pre>')
        }
        elseif ($line -match '^<a id="([^"]+)"></a>$') { $anchor = $Matches[1] }
        elseif ($line -match '^(#{1,6})\s+(.*)$') {
            $level = $Matches[1].Length
            $id = if ($anchor) { " id=`"$anchor`"" } else { '' }
            $anchor = ''
            [void]$html.Add("<h$level$id>$(ConvertTo-Inline $Matches[2])</h$level>")
        }
        elseif ($line -match '^<summary>(.*)</summary>$') { [void]$html.Add("<summary>$(ConvertTo-Inline $Matches[1])</summary>") }
        elseif ($line -match '^</?details>$') { [void]$html.Add($line) }
        elseif ($line -match '^>') {
            $quote = @()
            while ($i -lt $Lines.Count -and $Lines[$i] -match '^>') { $quote += ($Lines[$i] -replace '^>\s?', ''); $i++ }
            [void]$html.Add("<blockquote>`n$((ConvertTo-Body $quote) -join "`n")`n</blockquote>")
            continue
        }
        elseif ($line -match '^\|') {
            [void]$html.Add('<div class="table"><table>')
            $head = (Split-TableRow $line | ForEach-Object { "<th>$(ConvertTo-Inline $_)</th>" }) -join ''
            [void]$html.Add("<thead><tr>$head</tr></thead>"); [void]$html.Add('<tbody>')
            $i += 2
            while ($i -lt $Lines.Count -and $Lines[$i] -match '^\|') {
                $cells = (Split-TableRow $Lines[$i] | ForEach-Object { "<td>$(ConvertTo-Inline $_)</td>" }) -join ''
                [void]$html.Add("<tr>$cells</tr>"); $i++
            }
            [void]$html.Add('</tbody></table></div>')
            continue
        }
        elseif ($item.Success) {
            $indent = $item.Groups[1].Value.Length
            $tag = if ($item.Groups[2].Value -eq '-') { 'ul' } else { 'ol' }
            & $closeLists $indent
            if ($lists.Count -and $lists.Peek().Indent -eq $indent) { [void]$html.Add('</li>') }
            else { $lists.Push(@{ Indent = $indent; Tag = $tag }); [void]$html.Add("<$tag>") }
            [void]$html.Add("<li>$(ConvertTo-Inline $item.Groups[3].Value)")
        }
        elseif ($line.Trim()) { [void]$html.Add("<p>$(ConvertTo-Inline $line.Trim())</p>") }
        $i++
    }
    & $closeLists -1
    $html.ToArray()
}

$style = @'
:root{color-scheme:light dark;--bg:#ffffff;--fg:#1c2128;--soft:#f4f6f8;--line:#d5dbe1;--link:#0b63c5;--mark:#c25e00}
@media (prefers-color-scheme:dark){:root{--bg:#12161c;--fg:#e4e8ee;--soft:#1b212a;--line:#323b47;--link:#7ab7ff;--mark:#ffae57}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.75 "Malgun Gothic","Apple SD Gothic Neo","Segoe UI",sans-serif;word-break:keep-all;overflow-wrap:anywhere}
main{max-width:900px;margin:0 auto;padding:24px 18px 72px}
h1{font-size:1.75rem;line-height:1.35;margin:.2em 0 .6em}
h2{font-size:1.35rem;margin:2.4em 0 .7em;padding-bottom:.3em;border-bottom:2px solid var(--line)}
h3{font-size:1.1rem;margin:1.8em 0 .5em}
a{color:var(--link)}
code{font-family:Consolas,"D2Coding",monospace;font-size:.92em;background:var(--soft);padding:.1em .35em;border-radius:4px}
pre{background:var(--soft);border:1px solid var(--line);border-radius:8px;padding:14px 16px;overflow-x:auto;line-height:1.5}
pre code{background:none;padding:0;white-space:pre;word-break:normal;overflow-wrap:normal}
blockquote{margin:1.2em 0;padding:.4em 18px;border-left:5px solid var(--mark);background:var(--soft);border-radius:0 8px 8px 0}
.table{overflow-x:auto;margin:1em 0}
table{border-collapse:collapse;width:100%;min-width:480px}
th,td{border:1px solid var(--line);padding:8px 11px;text-align:left;vertical-align:top}
th{background:var(--soft)}
img{max-width:100%;height:auto;border:1px solid var(--line);border-radius:8px}
details{border:1px solid var(--line);border-radius:8px;padding:8px 16px;margin:.8em 0}
summary{cursor:pointer;font-weight:bold}
li{margin:.25em 0}
@media print{main{max-width:none}pre code{white-space:pre-wrap}}
'@

$utf8 = New-Object Text.UTF8Encoding($false)
foreach ($doc in @(@('README.md', 'README.html', 'ko'), @('README.en.md', 'README.en.html', 'en'))) {
    $lines = [IO.File]::ReadAllText((Join-Path $root $doc[0]), [Text.Encoding]::UTF8) -split "`r?`n"
    $first = @($lines | Where-Object { $_ -match '^# ' })[0]
    if (-not $first) { throw "no title in $($doc[0])" }
    $title = ConvertTo-HtmlText ($first.Substring(2).Trim())
    $page = @(
        '<!doctype html>', "<html lang=`"$($doc[2])`">", '<head>', '<meta charset="utf-8">',
        '<meta name="viewport" content="width=device-width, initial-scale=1">', "<title>$title</title>",
        '<style>', ($style -replace "`r", ''), '</style>', '</head>', '<body>',
        "<!-- Generated from $($doc[0]) by tools/Build-ReadmeHtml.ps1. Do not edit by hand. -->", '<main>'
    ) + @(ConvertTo-Body $lines) + @('</main>', '</body>', '</html>', '')
    [void][IO.Directory]::CreateDirectory($OutDir)
    [IO.File]::WriteAllText((Join-Path $OutDir $doc[1]), ($page -join "`n"), $utf8)
    Write-Host "made: $($doc[1])"
}
exit 0
