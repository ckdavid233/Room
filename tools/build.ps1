param([string]$OutputDirectory,[switch]$Compact,[switch]$RequireCommitted)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$native = Join-Path $projectRoot 'native'
$game = if ($OutputDirectory) { [IO.Path]::GetFullPath($OutputDirectory) } else { Join-Path $projectRoot 'Windows' }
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
$revision = ''
$short = ''
$dirty = $true
if (Get-Command git -ErrorAction SilentlyContinue) {
    $rev = @(& git -C $projectRoot rev-parse --verify HEAD 2>$null)
    if ($LASTEXITCODE -eq 0 -and $rev.Count -eq 1 -and $rev[0] -match '^[0-9a-f]{40,64}$') {
        $revision = $rev[0]
        $short = $revision.Substring(0,10)
        $change = @(& git -C $projectRoot status --porcelain=v1 --untracked-files=all -- native tools README.md Windows/Licenses .gitignore 2>$null)
        if ($LASTEXITCODE -ne 0) { throw 'Could not verify the build source state.' }
        $dirty = $change.Count -gt 0
    }
}
if ($RequireCommitted -and ($dirty -or -not $revision)) {
    throw 'A clean commit is required for this build; inspect source changes after engine import.'
}
$identity = [ordered]@{ commit = $revision; short = $short; dirty = $dirty } | ConvertTo-Json -Compress
$stamp = Join-Path $native 'build_revision.json'
$already = if (Test-Path -LiteralPath $stamp) { [IO.File]::ReadAllBytes($stamp) } else { $null }
$staged = Join-Path $game ('Afterlight-build-' + [guid]::NewGuid().ToString('N') + '.exe')
try {
    [IO.File]::WriteAllText($stamp,($identity + [Environment]::NewLine),[Text.UTF8Encoding]::new($false))
    & $engine.FullName --headless --path $native --export-release 'Windows Desktop' $staged
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $staged)) { throw 'Windows export failed.' }
    if ($RequireCommitted) {
        $current = @(& git -C $projectRoot rev-parse --verify HEAD 2>$null)
        if ($LASTEXITCODE -ne 0 -or $current.Count -ne 1 -or $current[0] -cne $revision) { throw 'Commit changed while exporting.' }
        $after = @(& git -C $projectRoot status --porcelain=v1 --untracked-files=all -- native tools README.md Windows/Licenses .gitignore 2>$null)
        if ($LASTEXITCODE -ne 0 -or $after.Count -ne 0) { throw 'Source changed while exporting.' }
    }
} finally {
    if ($null -ne $already) { [IO.File]::WriteAllBytes($stamp,$already) }
    elseif (Test-Path -LiteralPath $stamp) { Remove-Item -LiteralPath $stamp }
}
if ($Compact) {
    $compactFile = Join-Path $game ('Afterlight-compact-' + [guid]::NewGuid().ToString('N') + '.exe')
    & python (Join-Path $PSScriptRoot 'dedupe_windows_pack.py') $staged $compactFile
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $compactFile)) {
        throw "Compact export verification failed. Unmodified candidate: $staged"
    }
    [IO.File]::Move($compactFile,(Join-Path $game 'Afterlight.exe'),$true)
    Remove-Item -LiteralPath $staged
} else {
    [IO.File]::Move($staged,(Join-Path $game 'Afterlight.exe'),$true)
}
[IO.File]::WriteAllText((Join-Path $game "BUILD.json"),($identity + [Environment]::NewLine),[Text.UTF8Encoding]::new($false))
$licenses = Join-Path $game 'Licenses'
New-Item -ItemType Directory -Force -Path $licenses | Out-Null
$staticLicenses = Join-Path $projectRoot 'Windows/Licenses'
if ([IO.Path]::GetFullPath($licenses) -ine [IO.Path]::GetFullPath($staticLicenses)) {
    foreach ($name in @('Bedding.txt','Engine-third-party.txt','Engine.txt','Textures.txt','Waterways.txt')) {
        Copy-Item -LiteralPath (Join-Path $staticLicenses $name) -Destination $licenses -Force
    }
}
Copy-Item -LiteralPath (Join-Path $native 'archive/SOURCES.txt') -Destination (Join-Path $licenses 'Darkroom.txt') -Force
Copy-Item -LiteralPath (Join-Path $native 'hands/SOURCES.txt') -Destination (Join-Path $licenses 'Hand.txt') -Force
foreach ($entry in @{'surfaces'='Surfaces';'desk_details'='Desk';'dressing'='Furnishings';'mirror'='Resident';'lighting'='WorkLight';'bedding'='Cushion';'home'='Household'}.GetEnumerator()) {
    Copy-Item -LiteralPath (Join-Path $native ($entry.Key + '/SOURCES.txt')) -Destination (Join-Path $licenses ($entry.Value + '.txt')) -Force
}
Copy-Item -LiteralPath (Join-Path $native 'guide/fonts/OFL.txt') -Destination (Join-Path $licenses 'MaShanZheng-OFL.txt') -Force
Copy-Item -LiteralPath (Join-Path $native 'forest/SOURCES.txt') -Destination (Join-Path $licenses 'Forest.txt') -Force
