param(
    [string]$ArduinoCli = 'C:/Program Files/Arduino IDE/resources/app/lib/backend/resources/arduino-cli.exe',
    [string]$CppCompiler = 'C:/MinGW/bin/g++.exe'
)
# Re-run from PowerShell in this repository. Requires the tools used for development.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$cli = $ArduinoCli
$godot = Join-Path $PSScriptRoot 'Godot_v4.3-stable_win64_console.exe'
$out = Join-Path $repo 'build/firmware'
New-Item -ItemType Directory -Path $out -Force | Out-Null
function Invoke-RigCheck($file, $arguments, $log) {
    & $file @arguments *> $log
    if ($LASTEXITCODE -ne 0) { Get-Content $log -Tail 40; throw "Failed: $log" }
    if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|\[RIG FAIL\]|\[ACCESSORY FAIL\]|\[RIG ENGINE FAIL\]' -Quiet) {
        Get-Content $log -Tail 40
        throw "Runtime assertion/script error: $log"
    }
    Get-Content $log -Tail 4
}
Invoke-RigCheck $cli @('compile','--fqbn','esp32:esp32:esp32s3:CDCOnBoot=cdc','--build-path',"$out/ControlBoxS3","$repo/firmware-Arduino IDE/ControlBoxS3") "$out/control_compile.log"
Invoke-RigCheck $cli @('compile','--fqbn','esp32:esp32:esp32s3:CDCOnBoot=default','--build-path',"$out/ControlBoxS3_CDCOff","$repo/firmware-Arduino IDE/ControlBoxS3") "$out/control_cdc_off_compile.log"
Invoke-RigCheck $cli @('compile','--fqbn','esp32:esp32:esp32','--build-path',"$out/TouchscreenWroom","$repo/firmware-Arduino IDE/TouchscreenWroom") "$out/touch_compile.log"
Invoke-RigCheck $CppCompiler @('-std=c++11','-Wall','-Wextra','-pedantic',"$repo/firmware-Arduino IDE/tests/protocol_test.cpp",'-o',"$out/protocol_test.exe") "$out/cpp_compile.log"
Invoke-RigCheck "$out/protocol_test.exe" @() "$out/protocol_test.log"
foreach ($test in @('test_rig_protocol','test_rig_accessories','test_rig_engine')) {
    Invoke-RigCheck $godot @('--headless','--path',"$repo/simracing_game_native",'--script',"res://src/$test.gd",'--','--rig-test-port=19999') "$out/$test.log"
}
Write-Output 'Firmware and rig protocol checks passed. Headless mesh renderer messages, if any, are retained in logs.'
