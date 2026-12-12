$ErrorActionPreference = 'SilentlyContinue'

$root = Join-Path $env:LOCALAPPDATA 'SuperPower'
New-Item -ItemType Directory -Path $root -Force | Out-Null
$services = @('SysMain', 'DiagTrack', 'DoSvc', 'UsoSvc', 'WSAIFabricSvc', 'TrkWks')
$stateFile = Join-Path $root 'bgstate.txt'
$doneFile = Join-Path $root 'bgdone.txt'
$logFile = Join-Path $root 'bg.log'
$mode = ((Get-Content (Join-Path $root 'bgmode.txt') -Raw) -replace '\s', '')

if ($mode -eq 'setup') {
    try {
        & 'D:\SoftWare\SuperPower\Setup-Autostart.ps1' *> (Join-Path $root 'setup.log')
    }
    catch {
        ($_ | Out-String) | Add-Content -Path (Join-Path $root 'setup.log')
    }
    Set-Content -Path $doneFile -Value ('setup;done;' + [DateTime]::Now.Ticks) -Encoding ASCII
    exit 0
}

if ($mode -eq 'on') {
    foreach ($taskName in @('EX1Autostart', 'EX1SilentStart', 'EX1Watchdog')) {
        Disable-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue | Out-Null
    }
    Get-Process -Name ex1, xray, mihomo -ErrorAction SilentlyContinue | Stop-Process -Force
    $state = @{}
    if (Test-Path $stateFile) {
        foreach ($line in Get-Content $stateFile) {
            if ($line -match '^(.+)=(True|False)$') { $state[$Matches[1]] = ($Matches[2] -eq 'True') }
        }
    }
    foreach ($name in $services) {
        $svc = Get-Service -Name $name
        if ($svc) {
            if ($svc.Status -eq 'Running') { $state[$name] = $true }
            elseif (-not $state.ContainsKey($name)) { $state[$name] = $false }
        }
    }
    $lines = @()
    foreach ($key in $state.Keys) { $lines += ($key + '=' + [bool]$state[$key]) }
    Set-Content -Path $stateFile -Value $lines -Encoding ASCII
    foreach ($name in $services) {
        Stop-Service -Name $name -Force
    }
}
elseif ($mode -eq 'off') {
    if (Test-Path $stateFile) {
        foreach ($line in Get-Content $stateFile) {
            if ($line -match '^(.+)=True$') {
                Start-Service -Name $Matches[1]
            }
        }
        Remove-Item -Path $stateFile -Force
    }
}

$result = @()
foreach ($name in $services) {
    $svc = Get-Service -Name $name
    if ($svc) { $result += ($name + '=' + $svc.Status) }
}
$payload = $mode + ';' + ($result -join ';') + ';' + [DateTime]::Now.Ticks
Set-Content -Path $doneFile -Value $payload -Encoding ASCII
Add-Content -Path $logFile -Value (([DateTime]::Now.ToString('s')) + ' ' + $payload)
$lines = @(Get-Content $logFile -ErrorAction SilentlyContinue)
if ($lines.Count -gt 200) {
    $lines | Select-Object -Last 200 | Set-Content -Path $logFile -Encoding ASCII
}
