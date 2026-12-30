# WinPerf collector watchdog — scheduled every 5 min; restarts collector if port not listening
param([int]$Port = 8766)
$c = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
if (-not $c) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-ExecutionPolicy','Bypass','-File','C:\ProgramData\WinPerf\collector.ps1','-Port',$Port -RedirectStandardOutput 'C:\ProgramData\WinPerf\out2.log' -RedirectStandardError 'C:\ProgramData\WinPerf\err2.log'
}
