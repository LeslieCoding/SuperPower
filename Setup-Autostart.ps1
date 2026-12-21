$ErrorActionPreference = 'Stop'

$backup = 'D:\Leslie\Kimi\backups\PowerPlan-20261212'
New-Item -ItemType Directory -Path $backup -Force | Out-Null

$log = @()

$tasksToDisable = @(
    'EX1Autostart', 'EX1SilentStart', 'EX1Watchdog',
    'TranslucentTB', 'voice-input', 'Windhawk', 'WindhawkHideTrayIcon',
    'GameViewerNightStart', 'GameViewerDayStop', 'RestartTonight2200'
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

$extraTaskNames = @(
    'EX1TunWorker',
    'Office Automatic Updates 2.0',
    'Office Feature Updates',
    'Office Feature Updates Logon',
    'Office Performance Monitor',
    'XblGameSaveTask',
    'DirectXDatabaseUpdater',
    'ScanForUpdates',
    'ScanForUpdatesAsUser',
    'PCR Prediction Framework Firmware Update Task',
    'RemoteTouchpadSyncDataAvailable',
    'TouchpadSyncDataAvailable',
    'SoftLandingCreativeManagementTask'
)
foreach ($name in $extraTaskNames) {
    $found = Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue
    foreach ($task in @($found)) {
        if ($task -and $task.State -ne 'Disabled') {
            try {
                Export-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName | Set-Content -Path (Join-Path $backup ($task.TaskName + '.xml')) -Encoding UTF8
            } catch { }
            Disable-ScheduledTask -InputObject $task -ErrorAction SilentlyContinue | Out-Null
            $log += 'disabled extra task: ' + $task.TaskName
        }
    }
}

Enable-ScheduledTask -TaskName 'GameViewer' -ErrorAction SilentlyContinue | Out-Null
Enable-ScheduledTask -TaskName 'GameViewerKeepAlive' -ErrorAction SilentlyContinue | Out-Null

reg export 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' (Join-Path $backup 'HKCU-Run.reg') /y | Out-Null
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'IDMan' -ErrorAction SilentlyContinue
$log += 'removed Run value: IDMan'

Set-Service -Name GameViewerService -StartupType Automatic
$log += 'GameViewerService startup: Automatic'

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

Start-Service -Name GameViewerService -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
Start-ScheduledTask -TaskName 'GameViewer' -ErrorAction SilentlyContinue
$log += 'GameViewer 24x7 enabled'

$log | Set-Content -Path (Join-Path $backup 'report.txt') -Encoding ASCII
Write-Host 'done'
