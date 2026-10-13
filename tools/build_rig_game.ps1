param([string]$OutputDirectory = 'build/SimRacingRig-0.3.5-hardware-only')
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$engine = Join-Path $PSScriptRoot 'Godot_v4.3-stable_win64_console.exe'
$destination = Join-Path $repo $OutputDirectory
$runtime = Join-Path $PSScriptRoot 'export_templates/windows_release_x86_64.exe'
foreach ($required in @($engine, $runtime)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing $required. See README.md for Godot 4.3 engine/export template setup."
    }
}
New-Item -ItemType Directory -Path $destination -Force | Out-Null
& $engine --headless --path (Join-Path $repo 'simracing_game_native') --editor --import
if ($LASTEXITCODE -ne 0) { throw 'Godot asset import failed' }
& $engine --headless --path (Join-Path $repo 'simracing_game_native') --export-pack 'Windows Desktop' (Join-Path $destination 'SimRacingRig.pck')
if ($LASTEXITCODE -ne 0) { throw 'Rig game export failed' }
Copy-Item -LiteralPath $runtime -Destination (Join-Path $destination 'SimRacingRig.exe') -Force
'Run SimRacingRig.exe beside SimRacingRig.pck. Uses updated S3/WROOM hardware protocol. See firmware-Arduino IDE/README.md.' | Set-Content -LiteralPath (Join-Path $destination 'README.txt') -Encoding utf8
$sourceRoot = Join-Path $repo 'simracing_game_native'
$sources = @{}
Get-ChildItem -LiteralPath (Join-Path $sourceRoot 'src') -Recurse -File | Where-Object { $_.Extension -in '.gd', '.tscn', '.gdshader' } | ForEach-Object {
    $sources[$_.FullName.Substring($sourceRoot.Length + 1).Replace('\','/')] = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
}
$manifest = [ordered]@{
    version = '0.3.5-landscape'
    builtAtUtc = [DateTime]::UtcNow.ToString('o')
    engine = 'Godot 4.3 stable'
    pckSha256 = (Get-FileHash -LiteralPath (Join-Path $destination 'SimRacingRig.pck') -Algorithm SHA256).Hash
    exeSha256 = (Get-FileHash -LiteralPath (Join-Path $destination 'SimRacingRig.exe') -Algorithm SHA256).Hash
    projectSha256 = (Get-FileHash -LiteralPath (Join-Path $sourceRoot 'project.godot') -Algorithm SHA256).Hash
    sources = $sources
}
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $destination 'build_manifest.json') -Encoding utf8
Copy-Item -LiteralPath (Join-Path $repo 'docs/history/LANDSCAPE_RELEASE.md') -Destination $destination -Force
Get-Item -LiteralPath (Join-Path $destination 'SimRacingRig.exe'), (Join-Path $destination 'SimRacingRig.pck') | Select-Object Name,Length
