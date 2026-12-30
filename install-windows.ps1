# WinPerf Windows collector installer — run in elevated PowerShell
# usage: .\install-windows.ps1 [-Port 8766]
param([int]$Port = 8766)
$ErrorActionPreference = 'Stop'
$dest = 'C:\ProgramData\WinPerf'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item "$root\collector.ps1" "$dest\collector.ps1" -Force
Copy-Item "$root\watchdog.ps1" "$dest\watchdog.ps1" -Force

if (-not (Get-NetFirewallRule -DisplayName "WinPerf Widget $Port" -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName "WinPerf Widget $Port" -Direction Inbound -LocalPort $Port -Protocol TCP -Action Allow -Profile Any | Out-Null
}

Get-CimInstance Win32_Process | Where-Object {
    $_.Name -eq 'powershell.exe' -and $_.CommandLine -like '*collector.ps1*'
} | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 1
Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-ExecutionPolicy','Bypass','-File',"$dest\collector.ps1",'-Port',$Port -RedirectStandardOutput "$dest\out.log" -RedirectStandardError "$dest\err.log"

$a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-ExecutionPolicy Bypass -File $dest\collector.ps1 -Port $Port"
$t = New-ScheduledTaskTrigger -AtLogOn
Register-ScheduledTask -TaskName 'WinPerfCollector' -Action $a -Trigger $t -RunLevel Highest -Force | Out-Null

$a2 = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-ExecutionPolicy Bypass -File $dest\watchdog.ps1 -Port $Port"
$t2 = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
Register-ScheduledTask -TaskName 'WinPerfWatch' -Action $a2 -Trigger $t2 -RunLevel Highest -Force | Out-Null

Write-Host "WinPerf installed: collector on :$Port, watchdog every 5 min."
Write-Host "Now on your Mac: right-click the widget -> Settings -> set collector address to http://<this-machine>:8766/metrics"
