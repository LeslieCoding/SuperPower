$ErrorActionPreference = 'SilentlyContinue'

$root = Join-Path $env:LOCALAPPDATA 'SuperPower'
New-Item -ItemType Directory -Path $root -Force | Out-Null
$services = @('SysMain', 'DiagTrack', 'DoSvc', 'UsoSvc', 'WSAIFabricSvc', 'TrkWks')
$stateFile = Join-Path $root 'bgstate.txt'
$startTypeFile = Join-Path $root 'bgstarttype.txt'
$doneFile = Join-Path $root 'bgdone.txt'
$logFile = Join-Path $root 'bg.log'
$mode = ((Get-Content (Join-Path $root 'bgmode.txt') -Raw) -replace '\s', '')

if ($mode -eq 'camerafix') {
    & 'D:\SoftWare\SuperPower\Fix-Camera.ps1' *> (Join-Path $root 'camerafix.log')
    Set-Content -Path $doneFile -Value ('camerafix;done;' + [DateTime]::Now.Ticks) -Encoding ASCII
    exit 0
}

if ($mode -eq 'deep') {
    & 'D:\SoftWare\SuperPower\DeepClean.ps1' *> (Join-Path $root 'deep.log')
    Set-Content -Path $doneFile -Value ('deep;done;' + [DateTime]::Now.Ticks) -Encoding ASCII
    exit 0
}

if ($mode -eq 'deeprestore') {
    & 'D:\SoftWare\SuperPower\Restore-DeepClean.ps1' *> (Join-Path $root 'deeprestore.log')
    Set-Content -Path $doneFile -Value ('deeprestore;done;' + [DateTime]::Now.Ticks) -Encoding ASCII
    exit 0
}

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
    $startTypes = @{}
    if (Test-Path $startTypeFile) {
        foreach ($line in Get-Content $startTypeFile) {
            if ($line -match '^(.+)=(Automatic|Manual|Disabled)$') { $startTypes[$Matches[1]] = $Matches[2] }
        }
    }
    foreach ($name in $services) {
        $svc = Get-Service -Name $name
        if ($svc) {
            if ($svc.Status -eq 'Running') { $state[$name] = $true }
            elseif (-not $state.ContainsKey($name)) { $state[$name] = $false }
            if (-not $startTypes.ContainsKey($name)) { $startTypes[$name] = [string]$svc.StartType }
        }
    }
    $lines = @()
    foreach ($key in $state.Keys) { $lines += ($key + '=' + [bool]$state[$key]) }
    Set-Content -Path $stateFile -Value $lines -Encoding ASCII
    $typeLines = @()
    foreach ($key in $startTypes.Keys) { $typeLines += ($key + '=' + $startTypes[$key]) }
    Set-Content -Path $startTypeFile -Value $typeLines -Encoding ASCII
    foreach ($name in $services) {
        Set-Service -Name $name -StartupType Disabled
        Stop-Service -Name $name -Force
    }
}
elseif ($mode -eq 'off') {
    $state = @{}
    if (Test-Path $stateFile) {
        foreach ($line in Get-Content $stateFile) {
            if ($line -match '^(.+)=(True|False)$') { $state[$Matches[1]] = ($Matches[2] -eq 'True') }
        }
    }
    if (Test-Path $startTypeFile) {
        foreach ($line in Get-Content $startTypeFile) {
            if ($line -match '^(.+)=(Automatic|Manual|Disabled)$') {
                Set-Service -Name $Matches[1] -StartupType $Matches[2]
            }
        }
    }
    foreach ($key in $state.Keys) {
        if ($state[$key]) { Start-Service -Name $key }
    }
    Remove-Item -Path $stateFile -Force
    Remove-Item -Path $startTypeFile -Force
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
