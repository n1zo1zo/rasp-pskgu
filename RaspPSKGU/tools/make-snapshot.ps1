param(
    [Parameter(Mandatory = $true)][string]$Html,
    [Parameter(Mandatory = $true)][string]$Out,
    [string]$Code = '102s'
)

$ErrorActionPreference = 'Stop'
$raw = [IO.File]::ReadAllText($Html, [Text.Encoding]::UTF8)

function ConvertTo-Plain([string]$text) {
    if ($null -eq $text) { return '' }
    $text = [regex]::Replace($text, '<br\s*/?>', ' ', 'IgnoreCase')
    $text = [regex]::Replace($text, '<[^>]+>', '')
    $named = @(
        @('&nbsp;', ' '), @('&amp;', '&'), @('&quot;', '"'), @('&apos;', "'"),
        @('&#39;', "'"), @('&lt;', '<'), @('&gt;', '>'), @('&laquo;', '«'),
        @('&raquo;', '»'), @('&mdash;', '—'), @('&ndash;', '–'), @('&hellip;', '…')
    )
    foreach ($pair in $named) { $text = $text.Replace($pair[0], $pair[1]) }
    if ($text.Contains('&#')) {
        $text = [regex]::Replace($text, '&#(x?[0-9a-fA-F]+);', {
                param($m)
                $raw = $m.Groups[1].Value
                if ($raw.ToLower().StartsWith('x')) {
                    $code = [Convert]::ToInt32($raw.Substring(1), 16)
                } else {
                    $code = [int]$raw
                }
                [char]::ConvertFromUtf32($code)
            })
    }
    $text = [regex]::Replace($text, '\s+', ' ')
    return $text.Trim()
}

function Get-Attr([string]$attrs, [string]$name) {
    $m = [regex]::Match($attrs, $name + '\s*=\s*"([^"]*)"', 'IgnoreCase')
    if ($m.Success) { return $m.Groups[1].Value }
    return $null
}

function Get-First([string]$pattern, [string]$text) {
    $m = [regex]::Match($text, $pattern, 'Singleline,IgnoreCase')
    if ($m.Success -and $m.Groups.Count -gt 1) { return $m.Groups[1].Value }
    return $null
}

$title = Get-First '<div class="numberweek"><h3>[^<]*</h3></div>\s*<h3>(.*?)</h3>' $raw
if ([string]::IsNullOrWhiteSpace($title)) { $title = $Code.ToUpper() }

$lessons = New-Object System.Collections.ArrayList
$rowRegex = [regex]::new('<tr([^>]*schedule-day-row[^>]*)>(.*?)</tr>', 'Singleline,IgnoreCase')
$cellRegex = [regex]::new('<td([^>]*class="[^"]*lesson[^"]*"[^>]*)>(.*?)</td>', 'Singleline,IgnoreCase')
$blockRegex = [regex]::new('<div class="lesscount\d+">', 'Singleline,IgnoreCase')

foreach ($row in $rowRegex.Matches($raw)) {
    $attrs = $row.Groups[1].Value
    $body = $row.Groups[2].Value
    $iso = Get-Attr $attrs 'data-schedule-date-iso'
    if (-not $iso -or $iso.Length -ne 10) { continue }

    foreach ($cell in $cellRegex.Matches($body)) {
        $cellAttrs = $cell.Groups[1].Value
        $cellBody = $cell.Groups[2].Value
        $pairText = Get-Attr $cellAttrs 'data-pair-index'
        if (-not $pairText) { continue }
        $pair = [int]$pairText
        $start = Get-Attr $cellAttrs 'data-start'
        $end = Get-Attr $cellAttrs 'data-end'

        $starts = $blockRegex.Matches($cellBody)
        for ($i = 0; $i -lt $starts.Count; $i++) {
            $from = $starts[$i].Index
            $to = if ($i + 1 -lt $starts.Count) { $starts[$i + 1].Index } else { $cellBody.Length }
            $block = $cellBody.Substring($from, $to - $from)

            $subject = Get-First '<div class="lessonsubject">(.*?)</div>' $block
            if (-not $subject) { continue }
            $subject = ConvertTo-Plain $subject
            if ([string]::IsNullOrWhiteSpace($subject)) { continue }

            $subgroup = Get-First '<h3 class="subgroup">(.*?)</h3>' $block
            if ($subgroup) { $subgroup = ConvertTo-Plain $subgroup }
            if ([string]::IsNullOrWhiteSpace($subgroup)) { $subgroup = $null }

            $kind = ConvertTo-Plain (Get-First '<h3 class="lessontype">(.*?)</h3>' $block)

            $teacherParts = @()
            foreach ($t in [regex]::Matches($block, '<span class="teacher-name-part">(.*?)</span>', 'Singleline,IgnoreCase')) {
                $value = ConvertTo-Plain $t.Groups[1].Value
                if ($value) { $teacherParts += $value }
            }
            $teacher = $teacherParts -join ' '
            if (-not $teacher) {
                $teacher = ConvertTo-Plain (Get-First '<div class="lessonprep">(.*?)</div>' $block)
            }

            $room = ConvertTo-Plain (Get-First '<div class="lessonaud[^"]*">(.*?)</div>' $block)

            [void]$lessons.Add([pscustomobject][ordered]@{
                    dateISO  = $iso
                    pair     = $pair
                    start    = $start
                    end      = $end
                    subgroup = $subgroup
                    kind     = $kind
                    subject  = $subject
                    teacher  = $teacher
                    room     = $room
                })
        }
    }
}

$sorted = $lessons | Sort-Object dateISO, pair, subgroup
$payload = [pscustomobject][ordered]@{
    code      = $Code
    title     = (ConvertTo-Plain $title)
    updatedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    lessons   = @($sorted)
}

$json = $payload | ConvertTo-Json -Depth 6 -Compress
[IO.File]::WriteAllText($Out, $json, [Text.UTF8Encoding]::new($false))
"lessons: $($lessons.Count)"
"size: $([IO.File]::ReadAllBytes($Out).Length) bytes"
