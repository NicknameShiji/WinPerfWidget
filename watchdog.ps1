# WinPerf collector watchdog — scheduled every 5 min; restarts collector if port 8766 not listening
$c = Get-NetTCPConnection -LocalPort 8766 -State Listen -ErrorAction SilentlyContinue
if (-not $c) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-ExecutionPolicy','Bypass','-File','C:\ProgramData\WinPerf\collector.ps1' -RedirectStandardOutput 'C:\ProgramData\WinPerf\out2.log' -RedirectStandardError 'C:\ProgramData\WinPerf\err2.log'
}
