# WinPerf Collector — HTTP JSON metrics server for the Mac desktop widget
# Listens on http://+:$Port/metrics . Locale-independent (WMI/CIM, no Get-Counter).
param([int]$Port = 8766)
$ErrorActionPreference = 'Stop'

function ParseD($s) {
    $v = 0.0
    [double]::TryParse("$s".Trim(), [ref]$v) | Out-Null
    return $v
}

function Find-NvidiaSmi {
    $cmd = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($p in @("$env:SystemRoot\System32\nvidia-smi.exe",
                     "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe")) {
        if (Test-Path $p) { return $p }
    }
    return $null
}
$script:NvidiaSmi = Find-NvidiaSmi

function Collect-Metrics {
    $os = Get-CimInstance Win32_OperatingSystem
    $totalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $freeGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $usedGB  = [math]::Round($totalGB - $freeGB, 1)
    $ramPct  = if ($totalGB -gt 0) { [math]::Round(($usedGB / $totalGB) * 100, 1) } else { 0 }

    $cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
    if ($null -eq $cpu) { $cpu = 0 }
    $cpu = [math]::Round([double]$cpu, 1)

    $gpus = @()
    if ($script:NvidiaSmi) {
        try {
            $out = & $script:NvidiaSmi --query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader,nounits 2>$null
            foreach ($line in @($out)) {
                if (-not "$line".Trim()) { continue }
                $f = $line -split ','
                $gpus += [pscustomobject]@{
                    name    = $f[0].Trim()
                    util    = [math]::Round((ParseD $f[1]), 0)
                    memUsed = [math]::Round((ParseD $f[2]) / 1024, 1)
                    memTot  = [math]::Round((ParseD $f[3]) / 1024, 1)
                    tempC   = [math]::Round((ParseD $f[4]), 0)
                    powerW  = [math]::Round((ParseD $f[5]), 0)
                }
            }
        } catch { $gpus = @() }
    }
    # 非 N 卡机器（AMD/Intel/核显）回退：WMI GPU 性能计数器，类名与系统语言无关
    if ($gpus.Count -eq 0) {
        try {
            $adapters = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapter -ErrorAction SilentlyContinue)
            $names = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
            for ($i = 0; $i -lt $adapters.Count; $i++) {
                $nm = if ($i -lt $names.Count) { $names[$i] } else { "GPU $i" }
                $gpus += [pscustomobject]@{
                    name    = $nm
                    util    = [math]::Round((ParseD $adapters[$i].UtilizationPercentage), 0)
                    memUsed = 0.0
                    memTot  = 0.0
                    tempC   = 0.0
                    powerW  = 0.0
                }
            }
        } catch {}
    }

    $netDown = 0.0; $netUp = 0.0
    try {
        $ifaces = Get-CimInstance Win32_PerfFormattedData_Tcpip_NetworkInterface -ErrorAction SilentlyContinue |
                  Where-Object { $_.Name -notlike '*Loopback*' }
        foreach ($i in $ifaces) {
            $netDown += ParseD $i.BytesReceivedPersec
            $netUp   += ParseD $i.BytesSentPersec
        }
    } catch {}

    $disks = @()
    try {
        $disks = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
            $t = [math]::Round($_.Size / 1GB, 0)
            $fr = [math]::Round($_.FreeSpace / 1GB, 0)
            $pct = if ($t -gt 0) { [math]::Round((($t - $fr) / $t) * 100, 1) } else { 0 }
            [pscustomobject]@{ mount = $_.DeviceID; totalGB = $t; freeGB = $fr; usedPct = $pct }
        })
    } catch {}

    $up = (Get-Date) - $os.LastBootUpTime

    [pscustomobject]@{
        host   = $env:COMPUTERNAME
        ts     = (Get-Date).ToString('HH:mm:ss')
        cpu    = $cpu
        ram    = [pscustomobject]@{ usedGB = $usedGB; totalGB = $totalGB; pct = $ramPct }
        gpus   = $gpus
        net    = [pscustomobject]@{ downMBs = [math]::Round($netDown / 1MB, 2); upMBs = [math]::Round($netUp / 1MB, 2) }
        disks  = $disks
        uptime = '{0}d {1:00}:{2:00}:{3:00}' -f $up.Days, $up.Hours, $up.Minutes, $up.Seconds
    } | ConvertTo-Json -Depth 5 -Compress
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://+:$Port/")
$listener.Start()
while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    try {
        $path = $ctx.Request.Url.AbsolutePath
        if ($path -eq '/metrics' -or $path -eq '/') {
            $json = Collect-Metrics
            $buf = [System.Text.Encoding]::UTF8.GetBytes($json)
            $ctx.Response.StatusCode = 200
            $ctx.Response.ContentType = 'application/json; charset=utf-8'
            $ctx.Response.Headers.Add('Access-Control-Allow-Origin', '*')
            $ctx.Response.ContentLength64 = $buf.Length
            $ctx.Response.OutputStream.Write($buf, 0, $buf.Length)
        } else {
            $ctx.Response.StatusCode = 404
        }
    } catch {
        try { $ctx.Response.StatusCode = 500 } catch {}
    }
    $ctx.Response.Close()
}
