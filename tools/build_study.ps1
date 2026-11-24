param([string]$BlenderPath, [string]$EnginePath)
$ErrorActionPreference = 'Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $EnginePath) {
    $EnginePath=(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'AfterlightTools/FasterGodot-4.6.4/*_console.exe') | Select-Object -First 1).FullName
}
if (-not $BlenderPath) { $BlenderPath=Join-Path $env:LOCALAPPDATA 'AfterlightTools/blender-4.5.16-windows-x64/blender.exe' }
if (-not (Test-Path -LiteralPath $BlenderPath)) { throw 'Set -BlenderPath to the Blender executable.' }
$scratch=Join-Path $env:TEMP ('Afterlight-Study-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $scratch | Out-Null
$env:AFTERLIGHT_QA_DIR=$scratch
$env:AFTERLIGHT_STUDY_GLB=Join-Path $scratch 'Room07.glb'
& $EnginePath --headless --path (Join-Path $project 'native') --import
if ($LASTEXITCODE -ne 0) { throw 'Godot resource import failed.' }
& $EnginePath --headless --path (Join-Path $project 'native') --script (Join-Path $PSScriptRoot 'export_room_study.gd') -- --qa --study
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $env:AFTERLIGHT_STUDY_GLB)) { throw 'Scene export failed.' }
& $BlenderPath -b --python-exit-code 1 --python (Join-Path $PSScriptRoot 'room_lighting_study.py')
if ($LASTEXITCODE -ne 0) { throw 'Blender scene assembly failed.' }
