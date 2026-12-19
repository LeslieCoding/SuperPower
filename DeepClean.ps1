$ErrorActionPreference = 'Continue'

$backup = 'D:\Leslie\Kimi\backups\DeepClean-20261213'
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$servicesBackup = Join-Path $backup 'services.json'
$tasksBackup = Join-Path $backup 'tasks.json'
$reportFile = Join-Path $backup 'report.txt'
$runsLog = Join-Path $backup 'runs.log'

$log = @()
$log += 'time=' + (Get-Date -Format 's')

# ---------- services ----------
$disableServices = @(
    'WpnService', 'DPS', 'DusmSvc', 'whesvc', 'PcaSvc', 'InventorySvc', 'LanmanServer',
    'SSDPSRV', 'upnphost', 'FDResPub', 'fdPHost', 'SNMPTRAP', 'QWAVE', 'lmhosts', 'HvHost',
    'SensorService', 'lfsvc', 'seclogon', 'DsSvc', 'WdiSystemHost', 'WdiServiceHost', 'WerSvc',
    'DsmSvc', 'WpcMonSvc', 'RetailDemo', 'MapsBroker', 'WalletService', 'PhoneSvc',
    'SharedAccess', 'SstpSvc', 'RasMan', 'XboxGipSvc', 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc',
    'CDPSvc', 'wlidsvc', 'logi_lamparray_service'
)
$manualServices = @('wuauserv', 'BITS', 'FrameServer', 'FrameServerMonitor', 'InstallService', 'ClipSVC', 'LicenseManager')
$stopOnlyServices = @('DoSvc')
$stopPatterns = @(
    'WpnUserService*', 'CDPUserSvc*', 'DevicesFlowUserSvc*', 'PimIndexMaintenanceSvc*',
    'NPSMSvc*', 'OneSyncSvc*', 'BcastDVRUserService*'
)

$targets = New-Object System.Collections.Generic.List[string]
foreach ($name in $disableServices) {
    if (Get-Service -Name $name -ErrorAction SilentlyContinue) { $targets.Add($name) }
}
foreach ($name in $manualServices) {
    if (Get-Service -Name $name -ErrorAction SilentlyContinue) { $targets.Add($name) }
}
foreach ($name in $stopOnlyServices) {
    if (Get-Service -Name $name -ErrorAction SilentlyContinue) { $targets.Add($name) }
}
$patternTargets = @()
foreach ($pattern in $stopPatterns) {
    foreach ($svc in Get-Service -Name $pattern -ErrorAction SilentlyContinue) {
        $patternTargets += $svc.Name
    }
}
$patternTargets = $patternTargets | Sort-Object -Unique
$allTargets = (@($targets) + @($patternTargets)) | Sort-Object -Unique

if (-not (Test-Path $servicesBackup)) {
    $rows = @()
    foreach ($name in $allTargets) {
        $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
        if ($svc) {
            $rows += [pscustomobject]@{
                Name = $name
                Status = [string]$svc.Status
                StartType = [string]$svc.StartType
            }
        }
    }
    $rows | ConvertTo-Json -Depth 3 | Set-Content -Path $servicesBackup -Encoding UTF8
}

$failedServices = @()
foreach ($name in $allTargets) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) { continue }
    if ($patternTargets -contains $name -or $stopOnlyServices -contains $name) {
        Stop-Service -Name $name -Force -ErrorAction SilentlyContinue
        continue
    }
    $type = if ($manualServices -contains $name) { 'Manual' } else { 'Disabled' }
    try {
        Set-Service -Name $name -StartupType $type -ErrorAction Stop
    }
    catch {
        $failedServices += ($name + ' startType: ' + $_.Exception.Message)
    }
    Stop-Service -Name $name -Force -ErrorAction SilentlyContinue
}
$log += 'services target=' + $allTargets.Count
$log += 'services failures=' + $failedServices.Count
foreach ($f in $failedServices) { $log += '  ' + $f }

# ---------- scheduled tasks ----------
$taskFull = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Application Experience\StartupAppTask',
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\Maintenance\WinSAT',
    '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask',
    '\Microsoft\Windows\Speech\SpeechModelDownloadTask',
    '\Microsoft\Windows\Maps\MapsUpdateTask',
    '\Microsoft\Windows\Maps\MapsToastTask',
    '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem',
    '\Microsoft\Windows\Sysmain\ResPriStaticDbSync',
    '\Microsoft\Windows\Sysmain\WsSwapAssessmentTask',
    '\Microsoft\Windows\DiskCleanup\SilentCleanup',
    '\Microsoft\Windows\WindowsUpdate\Scheduled Start',
    '\Microsoft\Windows\UpdateOrchestrator\Schedule Scan',
    '\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static Task',
    '\Microsoft\Windows\Device Information\Device',
    '\Microsoft\Windows\Diagnosis\Scheduled',
    '\Microsoft\Windows\Device Setup\Metadata Refresh',
    '\Microsoft\Windows\ApplicationData\DsSvcCleanup',
    '\KimiCode-AutoUpdate'
)
$foundTasks = @()
foreach ($full in $taskFull) {
    $idx = $full.LastIndexOf('\')
    $path = $full.Substring(0, $idx + 1)
    $name = $full.Substring($idx + 1)
    $task = Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue
    if ($task) { $foundTasks += $task }
}
if (-not (Test-Path $tasksBackup)) {
    $rows = @()
    foreach ($task in $foundTasks) {
        $rows += [pscustomobject]@{
            TaskPath = $task.TaskPath
            TaskName = $task.TaskName
            State = [string]$task.State
        }
    }
    $rows | ConvertTo-Json -Depth 3 | Set-Content -Path $tasksBackup -Encoding UTF8
}
foreach ($task in $foundTasks) {
    try {
        Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
        Stop-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction SilentlyContinue
    } catch { }
}
$log += 'tasks disabled=' + $foundTasks.Count

# ---------- registry backups and settings ----------
$regKeys = @(
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications', 'hkcu-backgroundapps.reg'),
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\Search', 'hkcu-search.reg'),
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced', 'hkcu-explorer-advanced.reg'),
    @('HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot', 'hkcu-copilot.reg'),
    @('HKCU\System\GameConfigStore', 'hkcu-gameconfig.reg'),
    @('HKCU\Software\Microsoft\GameBar', 'hkcu-gamebar.reg'),
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager', 'hkcu-contentdelivery.reg'),
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\Feeds', 'hkcu-feeds.reg'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection', 'hklm-datacollection.reg'),
    @('HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent', 'hklm-cloudcontent.reg'),
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', 'hkcu-startupapproved-run.reg'),
    @('HKCU\Software\Microsoft\TabletTip\1.7', 'hkcu-tablettip.reg'),
    @('HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder', 'hkcu-startupapproved-folder.reg')
)
foreach ($entry in $regKeys) {
    $file = Join-Path $backup $entry[1]
    if (-not (Test-Path $file)) {
        & reg.exe export $entry[0] $file /y | Out-Null
    }
}

function Set-Dword {
    param([string]$path, [string]$name, [int]$value)
    if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
    Set-ItemProperty -Path $path -Name $name -Value $value -Type DWord -ErrorAction SilentlyContinue
}

Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 1
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BackgroundAppGlobalToggle' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0
Set-Dword 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
Set-Dword 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
Set-Dword 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SoftLandingEnabled' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338389Enabled' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338388Enabled' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-338387Enabled' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContent-310093Enabled' 0
Set-Dword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Feeds' 'ShellFeedsTaskbarViewMode' 2
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
Set-Dword 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 1
Set-Dword 'HKCU:\Software\Microsoft\TabletTip\1.7' 'EnableDesktopModeAutoInvoke' 0
Set-Dword 'HKCU:\Software\Microsoft\TabletTip\1.7' 'EnableAutoInvoke' 0

$startupApprovedRun = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
foreach ($name in @('DingTalk', 'quark_cloud_drive', 'IDMan')) {
    Remove-ItemProperty -Path $startupApprovedRun -Name $name -ErrorAction SilentlyContinue
}
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder' -Name 'voice-input.lnk' -ErrorAction SilentlyContinue

# ---------- processes ----------
$killNames = @(
    'Widgets', 'WidgetsPlatformRuntime', 'TabTip', 'DingTalk', 'quark_cloud_drive',
    'GameBar', 'XboxGameBarWidgets', 'YourPhone', 'PhoneExperienceHost', 'Copilot',
    'QQ', 'QQEX', 'QQProtect', 'WeChat', 'Weixin', 'WeChatAppEx', 'DingTalk', 'quark_cloud_drive'
)
$killed = @()
foreach ($name in $killNames) {
    foreach ($proc in Get-Process -Name $name -ErrorAction SilentlyContinue) {
        try {
            $proc.Kill()
            $killed += $name
        } catch { }
    }
}
$log += 'processes killed=' + (($killed | Sort-Object -Unique) -join ',')

$log += 'done'
$log | Set-Content -Path $reportFile -Encoding UTF8
Add-Content -Path $runsLog -Value (([DateTime]::Now.ToString('s')) + ' ' + ($log -join ' | ')) -Encoding UTF8
