$ErrorActionPreference = 'Stop'

$backup = 'D:\Leslie\Kimi\backups\PowerPlan-20261212'
New-Item -ItemType Directory -Path $backup -Force | Out-Null

$log = @()

$tasksToDisable = @(
    'EX1Autostart', 'EX1SilentStart', 'EX1Watchdog',
    'TranslucentTB', 'voice-input', 'Windhawk', 'WindhawkHideTrayIcon',
    'GameViewer', 'RestartTonight2200'
)
foreach ($name in $tasksToDisable) {
    $task = Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
    if (-not $task) { continue }
    try {
        Export-ScheduledTask -TaskName $name | Set-Content -Path (Join-Path $backup ($name + '.xml')) -Encoding UTF8
    } catch { }
    Disable-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue | Out-Null
    $log += 'disabled task: ' + $name
}

Enable-ScheduledTask -TaskName 'GameViewerKeepAlive' -ErrorAction SilentlyContinue | Out-Null

reg export 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' (Join-Path $backup 'HKCU-Run.reg') /y | Out-Null
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'IDMan' -ErrorAction SilentlyContinue
$log += 'removed Run value: IDMan'

Set-Service -Name GameViewerService -StartupType Manual
$log += 'GameViewerService startup: Manual'

Get-Process -Name ex1, xray, mihomo -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2

$cfg = Join-Path $env:APPDATA 'EX1\config.json'
if (Test-Path $cfg) {
    $text = [IO.File]::ReadAllText($cfg, [Text.Encoding]::UTF8)
    $text = [regex]::Replace($text, '"auto_start"\s*:\s*true', '"auto_start": false')
    $text = [regex]::Replace($text, '"silent_start"\s*:\s*true', '"silent_start": false')
    [IO.File]::WriteAllText($cfg, $text, (New-Object Text.UTF8Encoding($false)))
    $log += 'EX1 auto_start/silent_start: false'
}

$proxy = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
if ($proxy.ProxyServer -and $proxy.ProxyServer -like '*10808*') {
    Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -Name 'ProxyEnable' -Value 0 -Type DWord
    $log += 'system proxy disabled (EX1 stopped)'
}

function Register-GameViewerTask {
    param([string]$Name, [string]$At, [string]$Script, [switch]$Wake)
    $action = New-ScheduledTaskAction -Execute 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' `
        -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $Script + '"')
    $trigger = New-ScheduledTaskTrigger -Daily -At $At
    $settingsArgs = @{
        Hidden = $true
        AllowStartIfOnBatteries = $true
        DontStopIfGoingOnBatteries = $true
        ExecutionTimeLimit = [TimeSpan]::Zero
        MultipleInstances = 'IgnoreNew'
        StartWhenAvailable = $true
    }
    if ($Wake) { $settingsArgs['WakeToRun'] = $true }
    $settings = New-ScheduledTaskSettingsSet @settingsArgs
    $principal = New-ScheduledTaskPrincipal -UserId ($env:USERDOMAIN + '\' + $env:USERNAME) `
        -LogonType Interactive -RunLevel Highest
    Register-ScheduledTask -TaskName $Name -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null
    $log += 'registered task: ' + $Name + ' at ' + $At
}

Register-GameViewerTask 'GameViewerNightStart' '20:30' 'D:\SoftWare\GameViewer\config\night-start.ps1' -Wake
Register-GameViewerTask 'GameViewerDayStop' '08:00' 'D:\SoftWare\GameViewer\config\day-stop.ps1'

$keepUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$gvKeep = Get-ScheduledTask -TaskName 'GameViewerKeepAlive' -ErrorAction SilentlyContinue
if ($gvKeep) {
    try {
        $keepPrincipal = New-ScheduledTaskPrincipal -UserId $keepUser -LogonType Interactive -RunLevel Highest
        Set-ScheduledTask -TaskName 'GameViewerKeepAlive' -Principal $keepPrincipal -ErrorAction Stop | Out-Null
        $log += 'GameViewerKeepAlive runlevel: Highest'
    }
    catch {
        $log += 'GameViewerKeepAlive runlevel failed: ' + $_.Exception.Message
    }
}

$killNames = @('windhawk', 'pythonw', 'AutoHotkey64', 'AutoHotkeyU64', 'AutoHotkey',
    'Snipaste', 'IDMan', 'Everything', 'TranslucentTB', 'ProxyOne', 'mihomo', 'xray', 'ex1')
foreach ($name in $killNames) {
    Get-Process -Name $name -ErrorAction SilentlyContinue | Stop-Process -Force
}
$log += 'stopped user background processes'

$t = (Get-Date).TimeOfDay
if (-not (($t -ge [TimeSpan]'20:30:00') -or ($t -lt [TimeSpan]'08:00:00'))) {
    Get-Process -Name GameViewer, GameViewerServer, GameViewerHealthd -ErrorAction SilentlyContinue |
        Stop-Process -Force
    Stop-Service -Name GameViewerService -Force -ErrorAction SilentlyContinue
    $log += 'closed GameViewer (daytime)'
} else {
    $log += 'GameViewer kept running (night window)'
}

$log | Set-Content -Path (Join-Path $backup 'report.txt') -Encoding ASCII
Write-Host 'done'
