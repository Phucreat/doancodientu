# Run as Administrator. Adds the firmware's PC address; preserves existing IPs.
[CmdletBinding()]
param([string]$InterfaceAlias = 'Ethernet')
$ErrorActionPreference = 'Stop'
$adapter = Get-NetAdapter -Name $InterfaceAlias
if ($adapter.InterfaceDescription -notlike '*I219-LM*') {
    throw 'This setup is for the diagnosed Intel I219-LM adapter only. Inspect the adapter before changing this script.'
}
$addresses = @(Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4)
if (-not ($addresses | Where-Object IPAddress -eq '192.168.1.100')) {
    New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress '192.168.1.100' -PrefixLength 24 -SkipAsSource $false | Out-Null
}
$ruleName = 'SimRacing-S3-UDP9999-Direct'
if (-not (Get-NetFirewallRule -Name $ruleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name $ruleName -DisplayName 'SimRacing S3 direct Ethernet UDP 9999' -Direction Inbound -Action Allow -Protocol UDP -LocalPort 9999 -LocalAddress '192.168.1.100' -RemoteAddress '192.168.1.150' -InterfaceAlias $InterfaceAlias -Profile Any | Out-Null
}
Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 | Format-Table IPAddress,PrefixLength,AddressState
Write-Host 'Setup complete. Open calibration in the game and check input packets.'
