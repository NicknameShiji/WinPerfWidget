# WinPerf Windows collector uninstaller — elevated PowerShell
param([int]$Port = 8766)
$ErrorActionPreference = 'SilentlyContinue'
Unregister-ScheduledTask -TaskName 'WinPerfCollector' -Confirm:$false
Unregister-ScheduledTask -TaskName 'WinPerfWatch' -Confirm:$false
Remove-NetFirewallRule -DisplayName "WinPerf Widget $Port"
Get-CimInstance Win32_Process | Where-Object {
    $_.Name -eq 'powershell.exe' -and $_.CommandLine -like '*collector.ps1*'
} | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Remove-Item -Recurse -Force 'C:\ProgramData\WinPerf'
Write-Host "WinPerf uninstalled."
