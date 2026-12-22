$ErrorActionPreference = 'Stop'

$Root = (Get-Location).ProviderPath
$HtmlFile = Join-Path $Root 'index.html'

if (-not (Test-Path -LiteralPath $HtmlFile -PathType Leaf)) {
    [Console]::Error.WriteLine("Error: HTML file not found: $HtmlFile")
    exit 1
}

Copy-Item -LiteralPath $HtmlFile -Destination "$HtmlFile.bak" -Force

$utf8 = New-Object System.Text.UTF8Encoding($false)
$html = [System.IO.File]::ReadAllText($HtmlFile, $utf8)
$nl = if ($html.Contains("`r`n")) { "`r`n" } else { "`n" }

$VideoExt = '.mp4', '.mkv', '.avi', '.mov', '.webm', '.m4v'

function JsEscape([string]$s) {
    return $s.Replace('\', '\\').Replace('"', '\"')
}

function IsVideo([string]$name) {
    return $VideoExt -contains [System.IO.Path]::GetExtension($name).ToLowerInvariant()
}

function Has([string]$text, [string]$needle) {
    return $text.IndexOf($needle, [System.StringComparison]::Ordinal) -ge 0
}

function SortOrdinal([string[]]$items) {
    $copy = [string[]]@($items)
    [System.Array]::Sort($copy, [System.StringComparer]::Ordinal)
    return , $copy
}

function MovieBlock([string]$esc) {
    $lines = '      {',
        "        path: `"$esc`",",
        '        poster_image_file_url:',
        '          "",',
        '      },'
    return ($lines -join $nl) + $nl
}

function EpisodeLines([string[]]$paths) {
    $out = ''
    foreach ($p in $paths) { $out += "          `"$(JsEscape $p)`"," + $nl }
    return $out
}

# Adds $ins just before the closing line of the array that starts at $openPattern
# (searching from position $from). $closePattern matches that closing line.
function AddToArray([string]$text, [string]$openPattern, [string]$closePattern, [int]$from, [string]$ins) {
    $open = (New-Object System.Text.RegularExpressions.Regex($openPattern, 'Multiline')).Match($text, $from)
    if (-not $open.Success) { return $text }
    $end = $open.Index + $open.Length

    if ($text[$end] -eq ']') {
        # empty array like "[]," or "[];" - open it up
        $lineStart = $text.LastIndexOf("`n", $open.Index) + 1
        $indent = [regex]::Match($text.Substring($lineStart), '^[ \t]*').Value
        return $text.Substring(0, $end) + $nl + $ins + $indent + $text.Substring($end)
    }

    $close = (New-Object System.Text.RegularExpressions.Regex($closePattern, 'Multiline')).Match($text, $end)
    if (-not $close.Success) { return $text }
    return $text.Substring(0, $close.Index) + $ins + $text.Substring($close.Index)
}

$newMovies = ''
$addedMovies = 0
$seriesNames = @()
$seriesEps = @()

$entries = Get-ChildItem -LiteralPath $Root | Where-Object { $_.Name -notlike '.*' }
$names = SortOrdinal ($entries | ForEach-Object { $_.Name })

foreach ($name in $names) {
    $entry = $entries | Where-Object { $_.Name -ceq $name } | Select-Object -First 1

    if (-not $entry.PSIsContainer) {
        if (IsVideo $name) {
            $esc = JsEscape $name
            if (-not (Has $html "`"$esc`"")) {
                $newMovies += MovieBlock $esc
                $addedMovies++
            }
        }
    }
    else {
        $files = @(Get-ChildItem -LiteralPath $entry.FullName -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { IsVideo $_.Name })
        $eps = @()
        foreach ($f in $files) {
            $eps += $f.FullName.Substring($Root.Length).TrimStart('\', '/').Replace('\', '/')
        }
        $eps = SortOrdinal $eps

        if ($eps.Count -eq 1) {
            $esc = JsEscape $eps[0]
            if (-not (Has $html "`"$esc`"")) {
                $newMovies += MovieBlock $esc
                $addedMovies++
            }
        }
        elseif ($eps.Count -gt 1) {
            $seriesNames += $name
            $seriesEps += , $eps
        }
    }
}

if ($newMovies) {
    $html = AddToArray $html 'const\s+MOVIES\s*=\s*\[' '^[ \t]*\];' 0 $newMovies
}

$newSeries = ''
$addedSeries = 0
$addedEpisodes = 0

for ($i = 0; $i -lt $seriesNames.Count; $i++) {
    $sEsc = JsEscape $seriesNames[$i]
    $eps = $seriesEps[$i]
    $marker = "path: `"$sEsc`""

    if (Has $html $marker) {
        $missing = @()
        foreach ($rel in $eps) {
            if (-not (Has $html "`"$(JsEscape $rel)`"")) { $missing += $rel }
        }
        if ($missing.Count -gt 0) {
            $from = $html.IndexOf($marker, [System.StringComparison]::Ordinal)
            $html = AddToArray $html 'episode_paths\s*:\s*\[' '^[ \t]*\],' $from (EpisodeLines $missing)
            $addedEpisodes += $missing.Count
        }
    }
    else {
        $lines = '      {',
            "        path: `"$sEsc`",",
            '        poster_image_file_url:',
            '          "",',
            '        episode_paths: ['
        $newSeries += ($lines -join $nl) + $nl + (EpisodeLines $eps) + '        ],' + $nl + '      },' + $nl
        $addedEpisodes += $eps.Count
        $addedSeries++
    }
}

if ($newSeries) {
    $html = AddToArray $html 'const\s+SERIES\s*=\s*\[' '^[ \t]*\];' 0 $newSeries
}

[System.IO.File]::WriteAllText($HtmlFile, $html, $utf8)

Write-Host "Done! Added $addedMovies movie(s), $addedSeries series, and $addedEpisodes episode(s). Backup saved to $HtmlFile.bak"