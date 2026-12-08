$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$native = Join-Path $projectRoot 'native'
$game = Join-Path $projectRoot 'Windows'
$engineDir = if ($env:AFTERLIGHT_ENGINE_DIR) { $env:AFTERLIGHT_ENGINE_DIR } else { Join-Path $env:LOCALAPPDATA 'AfterlightTools/FasterGodot-4.6.4' }
$engine = Get-ChildItem -LiteralPath $engineDir -Filter '*console.exe' | Where-Object Name -Match 'Godot' | Select-Object -First 1
if (-not $engine) { throw 'Run python tools/get_engine.py first.' }
$templateDir = Join-Path $native '.templates'
New-Item -ItemType Directory -Force -Path $templateDir,$game | Out-Null
New-Item -ItemType File -Force -Path (Join-Path $templateDir '.gdignore') | Out-Null
foreach ($target in 'release','debug') {
    $template = Get-Item -LiteralPath (Join-Path $engineDir ("windows_{0}_x86_64.exe" -f $target))
    Copy-Item -LiteralPath $template.FullName -Destination $templateDir -Force
}
$verifyDir = Join-Path ([IO.Path]::GetTempPath()) ('Afterlight-build-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $verifyDir | Out-Null
$importLog = Join-Path $verifyDir 'import.log'
$checkLog = Join-Path $verifyDir 'startup.log'
$oldQaDir = $env:AFTERLIGHT_QA_DIR
try {
    $env:AFTERLIGHT_QA_DIR = $verifyDir
    & $engine.FullName --headless --path $native --import --log-file $importLog
    if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $importLog -Pattern '^(SCRIPT ERROR|ERROR):' -Quiet)) {
        throw "Asset import failed. See $importLog"
    }
    & $engine.FullName --headless --path $native --log-file $checkLog --max-fps 60 --quit-after 3600 -- --qa --study --startup-check
    if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $checkLog -Pattern '^(SCRIPT ERROR|ERROR):' -Quiet) -or -not (Select-String -LiteralPath $checkLog -SimpleMatch 'AFTERLIGHT READY' -Quiet)) {
        throw "Native project smoke check failed. See $checkLog"
    }
} finally {
    $env:AFTERLIGHT_QA_DIR = $oldQaDir
}
$staged = Join-Path $game ('Afterlight-build-' + [guid]::NewGuid().ToString('N') + '.exe')
& $engine.FullName --headless --path $native --export-release 'Windows Desktop' $staged
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $staged)) { throw 'Windows export failed.' }
[IO.File]::Move($staged,(Join-Path $game 'Afterlight.exe'),$true)
$licenses = Join-Path $game 'Licenses'
New-Item -ItemType Directory -Force -Path $licenses | Out-Null
Copy-Item -LiteralPath (Join-Path $native 'archive/SOURCES.txt') -Destination (Join-Path $licenses 'Darkroom.txt') -Force
Copy-Item -LiteralPath (Join-Path $native 'hands/SOURCES.txt') -Destination (Join-Path $licenses 'Hand.txt') -Force
foreach ($entry in @{'surfaces'='Surfaces';'desk_details'='Desk';'dressing'='Furnishings';'mirror'='Resident';'lighting'='WorkLight';'bedding'='Cushion';'home'='Household'}.GetEnumerator()) {
    Copy-Item -LiteralPath (Join-Path $native ($entry.Key + '/SOURCES.txt')) -Destination (Join-Path $licenses ($entry.Value + '.txt')) -Force
}
Copy-Item -LiteralPath (Join-Path $native 'guide/fonts/OFL.txt') -Destination (Join-Path $licenses 'MaShanZheng-OFL.txt') -Force
