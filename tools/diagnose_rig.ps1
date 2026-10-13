# Receive-only diagnostic. Close the game before running. Never sends feedback.
[CmdletBinding()]
param([ValidateRange(1,60)][int]$Seconds = 10)
$ErrorActionPreference = 'Stop'
$reportDir = Join-Path $PSScriptRoot '..\reports\hardware_debug'
New-Item -ItemType Directory -Force -Path $reportDir | Out-Null
$report = [ordered]@{ captured_at = (Get-Date -Format o); status = 'no_packets'; received = 0; valid_v2 = 0; sent_packets = 0; samples = @() }
$client = [System.Net.Sockets.UdpClient]::new()
try {
    $client.Client.ExclusiveAddressUse = $true
    $client.Client.Bind([System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any,9999))
    $client.Client.ReceiveTimeout = 250
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    while ($timer.Elapsed.TotalSeconds -lt $Seconds) {
        $peer = [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any,0)
        try { $bytes = $client.Receive([ref]$peer) }
        catch [System.Net.Sockets.SocketException] {
            if ($_.Exception.SocketErrorCode -eq 'TimedOut') { continue }
            throw
        }
        $report.received++
        if ($bytes.Length -notin @(27,28)) { continue }
        if ([BitConverter]::ToUInt16($bytes,0) -ne 0x5349 -or [BitConverter]::ToUInt16($bytes,2) -ne 2) { continue }
        $valid = $bytes[18] -le 6 -and $bytes[25] -le 1 -and [BitConverter]::ToUInt16($bytes,19) -le 1023
        foreach ($offset in @(12,14,16,21,23)) { if ([BitConverter]::ToUInt16($bytes,$offset) -gt 4095) { $valid = $false } }
        if (-not $valid) { continue }
        $report.valid_v2++
        if ($report.samples.Count -lt 120) {
            $report.samples += [ordered]@{ peer = $peer.ToString(); timestamp = [BitConverter]::ToUInt32($bytes,4); encoder = [BitConverter]::ToInt32($bytes,8); throttle = [BitConverter]::ToUInt16($bytes,12); brake = [BitConverter]::ToUInt16($bytes,14); clutch = [BitConverter]::ToUInt16($bytes,16); gear = $bytes[18]; buttons = [BitConverter]::ToUInt16($bytes,19); gear_fault = [bool]($bytes[26] -band 1) }
        }
    }
    if ($report.valid_v2 -gt 0) { $report.status = 'received_valid_v2' }
} catch {
    $report.status = 'socket_error'
    $report.error = $_.Exception.Message
} finally { $client.Dispose() }
$path = Join-Path $reportDir 'live_packets.json'
$report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $path -Encoding UTF8
Write-Host "Status=$($report.status) Received=$($report.received) ValidV2=$($report.valid_v2) Sent=0"
Write-Host "Report: $path"
if ($report.status -ne 'received_valid_v2') { exit 1 }
