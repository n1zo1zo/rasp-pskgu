param(
    [Parameter(Mandatory = $true)][string]$PagesDir,
    [string]$Out = '',
    [string[]]$Codes = @('102s', '101sisa', '101mtrpo')
)

$ErrorActionPreference = 'Stop'
$single = Join-Path $PSScriptRoot 'make-snapshot.ps1'
if ([string]::IsNullOrWhiteSpace($Out)) {
    $Out = Join-Path $PSScriptRoot '..\Shared\ScheduleSnapshots.json'
}
$outPath = $Out
if (-not [IO.Path]::IsPathRooted($outPath)) {
    $outPath = Join-Path (Get-Location).Path $outPath
}
$outPath = [IO.Path]::GetFullPath($outPath)

$tempDir = Join-Path $env:TEMP ('rasp-snapshots-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tempDir | Out-Null

try {
    $store = [ordered]@{}

    foreach ($code in $Codes) {
        $html = Join-Path $PagesDir "$code.html"
        if (-not (Test-Path -LiteralPath $html)) {
            throw "Не найден HTML группы $code : $html"
        }

        $json = Join-Path $tempDir "$code.json"
        & $single -Html $html -Out $json -Code $code | Out-Host

        $store[$code] = [IO.File]::ReadAllText($json, [Text.Encoding]::UTF8) | ConvertFrom-Json
    }

    $body = $store | ConvertTo-Json -Depth 8 -Compress
    $parent = Split-Path -Parent $outPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    [IO.File]::WriteAllText($outPath, $body, [Text.UTF8Encoding]::new($false))

    "groups: $($store.Keys -join ', ')"
    "size: $([IO.File]::ReadAllBytes($outPath).Length) bytes"
}
finally {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}
