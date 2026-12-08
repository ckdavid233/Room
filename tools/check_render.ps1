param(
    [string]$Executable,
    [switch]$Source,
    [switch]$LegacyFilm,
    [switch]$SphWater,
    [switch]$RocketboxResident,
    [switch]$WindProof,
    [switch]$BotanicProof,
    [ValidateRange(0.25,1.0)][double]$FixedScale,
    [ValidateSet('all','life','furniture','fridge','traversal','pulse_range','creek_wade','herb','radio','arcade','outdoors','courtyard','forest','lounge','interior_materials','garden','wildlife','cipher','record_transmission','water','paper','grinder','embodiment','resolve','circuits','resident','look','house','ferry','room','living','sound','optics','tea','harbour','window','deck','studio','post','mirror','light','clock','yard','materials','silver','interior','visitor','raw','restart')][string]$Suite = 'all'
)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ($Source) {
    $engineDir = if ($env:AFTERLIGHT_ENGINE_DIR) { $env:AFTERLIGHT_ENGINE_DIR } else { Join-Path $env:LOCALAPPDATA 'AfterlightTools/FasterGodot-4.6.4' }
    $Executable = (Get-ChildItem -LiteralPath $engineDir -Filter '*_win64.exe').FullName
} elseif (-not $Executable) { $Executable = Join-Path $projectRoot 'Windows/Afterlight.exe' }
if (-not (Test-Path -LiteralPath $Executable)) { throw 'Build the game before running render checks.' }
$reportDir = Join-Path $env:TEMP ("Afterlight-Verification-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + "-" + [guid]::NewGuid().ToString("N").Substring(0,8))
New-Item -Path $reportDir -ItemType Directory | Out-Null
$env:AFTERLIGHT_QA_DIR = $reportDir
$log = Join-Path $reportDir 'game.log'
$options = @('--audio-driver','Dummy','--log-file',$log)
if ($Source) { $options += @('--path',(Join-Path $projectRoot 'native')) }
$options += @('--','--qa')
if ($PSBoundParameters.ContainsKey('FixedScale')) { $options += ('--fixed-scale=' + $FixedScale.ToString([Globalization.CultureInfo]::InvariantCulture)) }
if ($Suite -eq 'life') { $options += '--life-detail-check' }
if ($Suite -eq 'furniture') { $options += '--furniture-contact-check' }
if ($Suite -eq 'traversal') { $options += '--traversal-check' }
if ($Suite -eq 'pulse_range') { $options += '--pulse-range-check' }
if ($Suite -eq 'creek_wade') { $options += '--creek-wade-check' }
if ($Suite -eq 'fridge') { $options += '--fridge-check' }
if ($Suite -eq 'paper') { $options += '--paper-check' }
if ($Suite -eq 'herb') { $options += '--herb-check' }
if ($Suite -eq 'radio') { $options += '--radio-check' }
if ($Suite -eq 'arcade') { $options += '--arcade-check' }
if ($Suite -eq 'outdoors') { $options += '--outdoors-check' }
if ($Suite -eq 'garden') { $options += '--garden-check' }
if ($Suite -eq 'wildlife') { $options += '--wildlife-check' }
if ($BotanicProof) { $options += '--courtyard-botanic-proof' }
if ($Suite -eq 'interior_materials') { $options += '--interior-materials-check' }
if ($Suite -eq 'forest') { $options += '--forest-visit-check' }
if ($Suite -eq 'lounge') { $options += '--lounge-finish-check' }
if ($Suite -eq 'courtyard') { $options += '--courtyard-check' }
if ($Suite -eq 'cipher') { $options += '--courtyard-cipher-check' }
if ($Suite -eq 'record_transmission') { $options += '--record-transmission-check' }
if ($WindProof) { $options += '--courtyard-wind-proof' }
if ($Suite -eq 'water') { $options += '--water-motion-check' }
if ($Suite -eq 'grinder') { $options += '--grinder-check' }
if ($Suite -eq 'embodiment') { $options += '--embodiment-check' }
if ($Suite -eq 'resolve') { $options += '--resolve-check' }
if ($Suite -eq 'circuits') { $options += '--circuit-check' }
if ($Suite -eq 'resident') { $options += '--resident-check' }
if ($Suite -eq 'look') { $options += '--house-look' }
if ($Suite -eq 'house') { $options += '--house-check' }
if ($Suite -eq 'ferry') { $options += '--ferry-check' }
if ($Suite -eq 'room') { $options += '--room-check' }
if ($Suite -eq 'living') { $options += '--living-check' }
if ($Suite -eq 'sound') { $options += '--sound-check' }
if ($Suite -eq 'optics') { $options += '--optics-check' }
if ($Suite -eq 'tea') { $options += '--tea-check' }
if ($Suite -eq 'harbour') { $options += '--harbour-check' }
if ($Suite -eq 'window') { $options += '--window-check' }
if ($Suite -eq 'deck') { $options += '--deck-check' }
if ($Suite -eq 'studio') { $options += '--studio-check' }
if ($Suite -eq 'post') { $options += '--post-check' }
if ($Suite -eq 'mirror') { $options += '--mirror-check' }
if ($Suite -eq 'light') { $options += '--light-check' }
if ($Suite -eq 'clock') { $options += '--clock-check' }
if ($Suite -eq 'yard') { $options += '--yard-check' }
if ($Suite -eq 'materials') { $options += '--material-check' }
if ($Suite -eq 'silver') { $options += '--silver-check' }
if ($Suite -eq 'interior') { $options += '--interior-check' }
if ($Suite -eq 'visitor') { $options += '--visitor-check' }
if ($Suite -eq 'raw') { $options += '--raw-check' }
if ($SphWater) { $options += '--sph-water' }
if ($RocketboxResident) { $options += '--rocketbox-resident' }
if ($LegacyFilm) { $options += '--legacy-film' }
if ($Suite -eq 'restart') {
    $first = @($options) + '--leave-check'
    & python (Join-Path $PSScriptRoot 'private_render.py') --timeout 90 $Executable @first
    if ($LASTEXITCODE -ne 0 -or -not (Select-String -LiteralPath $log -SimpleMatch 'QA RESULT PASS' -Quiet)) { exit 1 }
    Move-Item -LiteralPath $log -Destination (Join-Path $reportDir 'first-session.log')
    # Simulate losing the primary file during replacement inside the isolated test directory.
    $primary = Join-Path $reportDir 'progress/room.cfg'
    Move-Item -LiteralPath $primary -Destination (Join-Path $reportDir 'progress/room.cfg.interrupted')
    $options += '--return-check'
}
& python (Join-Path $PSScriptRoot 'private_render.py') --timeout 330 $Executable @options
$result = $LASTEXITCODE
if ($Suite -eq 'fridge' -and $result -eq 0 -and (Select-String -LiteralPath $log -SimpleMatch 'QA RESULT PASS' -Quiet)) {
    foreach ($phase in @(@('fridge-run.log','--fridge-reload-check'),@('fridge-reload.log','--fridge-shelf-check'))) {
        if (Select-String -LiteralPath $log -Pattern '^\s*(SCRIPT ERROR|ERROR|CHECK FAIL)' -Quiet) { exit 1 }
        Get-Content -LiteralPath $log | Select-String 'CHECK |QA RESULT|QA CARTON'
        Move-Item -LiteralPath $log -Destination (Join-Path $reportDir $phase[0])
        $phaseOptions = @($options | Where-Object { $_ -ne '--fridge-check' }) + $phase[1]
        & python (Join-Path $PSScriptRoot 'private_render.py') --timeout 115 $Executable @phaseOptions
        $result = $LASTEXITCODE
        if ($result -ne 0 -or -not (Select-String -LiteralPath $log -SimpleMatch 'QA RESULT PASS' -Quiet)) { break }
    }
}
Get-Content -LiteralPath $log | Select-String 'CHECK |QA RESULT|QA FRAME|QA ADAPTER|QA FILM|QA RESOLVE|QA CIRCUIT|QA HOUSE|ERROR'
Write-Output $reportDir
if ($result -ne 0) { exit $result }
if (Select-String -LiteralPath $log -Pattern '^\s*(SCRIPT ERROR|ERROR):' -Quiet) { exit 1 }
if (-not (Select-String -LiteralPath $log -SimpleMatch 'QA RESULT PASS' -Quiet)) { exit 1 }
exit 0

