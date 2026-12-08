param(
    [ValidateSet(0,1,2,3)][int]$Quality = 1,
    [string]$StockPack,
    [ValidateRange(0.25,1.0)][double]$FixedScale,
    [switch]$Long,
    [switch]$MainOnly,
    [switch]$SeedQuality,
    [string]$Engine,
    [string]$Python,
    [string]$TempRoot = $env:TEMP
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Engine) {
    $engineHome = if ($env:AFTERLIGHT_ENGINE_DIR) { $env:AFTERLIGHT_ENGINE_DIR } else { Join-Path $env:LOCALAPPDATA 'AfterlightTools/FasterGodot-4.6.4' }
    $Engine = (Get-ChildItem -LiteralPath $engineHome -Filter '*_win64.exe').FullName
}
if (-not $Python) { $Python = (Get-Command python -CommandType Application).Source }
$tag = if ($StockPack) { 'stock' } else { 'candidate' }
$report = Join-Path $TempRoot ('Afterlight-Perf-' + $tag + '-q' + $Quality + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -Path $report -ItemType Directory | Out-Null
$old = $env:AFTERLIGHT_QA_DIR
try {
    $env:AFTERLIGHT_QA_DIR = $report
    if ($SeedQuality) {
        $progress = Join-Path $report 'progress'
        New-Item -Path $progress -ItemType Directory | Out-Null
        "[room]`nquality=$Quality`nmirror_detail=2" | Set-Content -LiteralPath (Join-Path $progress 'room.cfg') -Encoding UTF8
    }
    $log = Join-Path $report 'game.log'
    $cli = @('--log-file',$log,'--audio-driver','Dummy')
    if ($StockPack) { $cli += @('--main-pack',(Resolve-Path $StockPack).Path) }
    else { $cli += @('--path',(Join-Path $project 'native')) }
    $cli += @('--script',(Join-Path $PSScriptRoot 'benchmark_render.gd'),'--','--qa','--study',("--bench-quality=" + $Quality))
    if ($PSBoundParameters.ContainsKey('FixedScale')) { $cli += ('--fixed-scale=' + $FixedScale.ToString([Globalization.CultureInfo]::InvariantCulture)) }
    if ($Long) { $cli += '--bench-long' }
    if ($MainOnly) { $cli += '--bench-main-only' }
    Write-Output $report
    & $Python (Join-Path $PSScriptRoot 'private_render.py') --timeout 120 $Engine @cli
    if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log | Select-String 'PERF|AFTERLIGHT BOOT|AFTERLIGHT READY|ERROR' }
    if ($LASTEXITCODE -ne 0 -or -not (Select-String -LiteralPath $log -SimpleMatch 'PERF DONE' -Quiet) -or (Select-String -LiteralPath $log -Pattern '^SCRIPT ERROR:|^ERROR:' -Quiet)) { exit 1 }
} finally {
    $env:AFTERLIGHT_QA_DIR = $old
}
