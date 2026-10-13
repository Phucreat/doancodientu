param([string]$ReportDirectory = 'reports/foundation_0_3')
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$engine = Join-Path $PSScriptRoot 'Godot_v4.3-stable_win64_console.exe'
$output = Join-Path $repo $ReportDirectory
New-Item -ItemType Directory -Path $output -Force | Out-Null
$results = @()
# Sequential because networking fixtures share UDP port 9999.
foreach ($suite in @('foundation', 'foundation_routes', 'rig_protocol', 'rig_engine', 'rig_accessories', 'physics_regressions', 'traffic_lanes', 'traffic_following', 'scenery_collisions', 'driver_experience')) {
    $log = Join-Path $output ($suite + '.log')
    $started = Get-Date
    $renderer = if ($suite -in @('scenery_collisions', 'driver_experience')) { 'forward_plus' } else { 'gl_compatibility' }
    & $engine --path (Join-Path $repo 'simracing_game_native') --rendering-method $renderer --audio-driver Dummy --script "res://src/test_$suite.gd" -- --rig-test-port=19999 *> $log
    $exitCode = $LASTEXITCODE
    $text = Get-Content -LiteralPath $log -Raw
    $passed = $exitCode -eq 0 -and $text -notmatch '(?m)^(SCRIPT ERROR:|ERROR:)'
    $results += [pscustomobject]@{ suite=$suite; passed=$passed; exitCode=$exitCode; seconds=[math]::Round(((Get-Date)-$started).TotalSeconds,2); log=$log }
    Write-Output "$suite : passed=$passed exit=$exitCode"
}
$results | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $output 'test_results.json') -Encoding utf8
if ($results.passed -contains $false) { throw 'Foundation regression failed; inspect reports/foundation_0_3' }
