<#
.SYNOPSIS
Compares the same normal W route at the same fixed graphics settings.
.EXAMPLE
./tools/forest_benchmark.ps1 -ReferencePack C:/Temp/reference.pck -Quality 3 -FixedScale .65 -RenderSize 1920x1080
./tools/forest_benchmark.ps1 -Quality 3 -FixedScale .65 -RenderSize 1920x1080
.EXAMPLE
./tools/forest_benchmark.ps1 -Executable ./Windows/Afterlight.exe -Quality 3 -FixedScale .65
.NOTES
Use the same adapter, power state, window size, quality and scale for both.
Run tests sequentially, with the regular game and other GPU work stopped.
One route warms up; two timed normal walking routes yield P50/P95/max and a CSV.
Forest entry total is separate from the timed walks. Compare those separately.
A reference resource pack preserves the original scene, settings and physics code
and uses the same standalone Faster-Godot runtime as the source pass.
#>
param(
    [ValidateSet(0,1,3)][int]$Quality=3,
    [ValidateRange(0.25,1.0)][double]$FixedScale=.65,
    [string]$ReferencePack,
    [string]$Executable,
    [ValidatePattern('^[0-9]{3,4}x[0-9]{3,4}$')][string]$RenderSize,
    [string]$Engine,
    [string]$Python,
    [string]$TempRoot=$env:TEMP
)
$ErrorActionPreference='Stop'
if ($ReferencePack -and $Executable) { throw 'Use -ReferencePack or -Executable, not both.' }
$repo=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $Executable -and -not $Engine) {
    $engineRoot=if($env:AFTERLIGHT_ENGINE_DIR){$env:AFTERLIGHT_ENGINE_DIR}else{Join-Path $env:LOCALAPPDATA 'AfterlightTools/FasterGodot-4.6.4'}
    $Engine=(Get-ChildItem -LiteralPath $engineRoot -Filter '*_win64.exe').FullName
}
if (-not $Python) { $Python=(Get-Command python -CommandType Application | Select-Object -First 1).Source }
$kind=if($ReferencePack){'stock'}elseif($Executable){'export'}else{'source'}
$folder=Join-Path $TempRoot ('Afterlight-ForestBench-'+$kind+'-q'+$Quality+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -Path (Join-Path $folder 'progress') -ItemType Directory -Force | Out-Null
# A new private save compares the requested mode, never the player's settings.
"[room]`nquality=$Quality`ntemporal=true`nhead_motion=2`nforecast=1" | Set-Content -LiteralPath (Join-Path $folder 'progress/room.cfg') -Encoding UTF8
$log=Join-Path $folder 'game.log'
$base=@('--audio-driver','Dummy','--log-file',$log)
if($RenderSize){$base+=@('--windowed','--resolution',$RenderSize)}
$scale='--fixed-scale='+$FixedScale.ToString([Globalization.CultureInfo]::InvariantCulture)
$old=$env:AFTERLIGHT_QA_DIR
try{
    $env:AFTERLIGHT_QA_DIR=$folder
    Write-Output $folder
    if($Executable){
        $base+=@('--','--qa','--forest-benchmark',$scale)
        & $Python (Join-Path $PSScriptRoot 'private_render.py') --timeout 65 (Resolve-Path $Executable).Path @base
    } else {
        if($ReferencePack){$base+=@('--main-pack',(Resolve-Path $ReferencePack).Path)}
        else{$base+=@('--path',(Join-Path $repo 'native'))}
        $base+=@('--script',(Join-Path $PSScriptRoot 'forest_benchmark_run.gd'),'--','--qa','--study',$scale,('--forest-module='+(Join-Path $repo 'native/forest/forest_benchmark.gd')))
        & $Python (Join-Path $PSScriptRoot 'private_render.py') --timeout 65 (Resolve-Path $Engine).Path @base
    }
    $code=$LASTEXITCODE
    if(Test-Path -LiteralPath $log){Get-Content -LiteralPath $log | Select-String 'FOREST BENCH|QA RESULT|CHECK |^SCRIPT ERROR:|^ERROR:'}
    if($code -ne 0 -or -not (Test-Path -LiteralPath $log) -or -not (Select-String -LiteralPath $log -SimpleMatch 'FOREST BENCH metrics' -Quiet) -or (Select-String -LiteralPath $log -Pattern '^SCRIPT ERROR:|^ERROR:' -Quiet) -or -not (Select-String -LiteralPath $log -SimpleMatch 'QA RESULT PASS' -Quiet)){exit 1}
} finally {$env:AFTERLIGHT_QA_DIR=$old}
