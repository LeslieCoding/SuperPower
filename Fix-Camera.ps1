$ErrorActionPreference = 'Continue'
$log = @()

$manualServices = @('FrameServer', 'FrameServerMonitor', 'LicenseManager', 'InstallService', 'ClipSVC')
foreach ($name in $manualServices) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) { continue }
    try {
        Set-Service -Name $name -StartupType Manual -ErrorAction Stop
        $log += ($name + ' startType=Manual')
    }
    catch {
        $log += ($name + ' set failed: ' + $_.Exception.Message)
    }
}

$startServices = @('LicenseManager', 'InstallService', 'FrameServer', 'FrameServerMonitor', 'camsvc')
foreach ($name in $startServices) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) { continue }
    if ($svc.Status -ne 'Running') {
        try {
            Start-Service -Name $name -ErrorAction Stop
            $log += ($name + ' started')
        }
        catch {
            $log += ($name + ' start failed: ' + $_.Exception.Message)
        }
    }
    else {
        $log += ($name + ' already running')
    }
}

$consentPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam\NonPackaged'
)
foreach ($path in $consentPaths) {
    if (Test-Path $path) {
        Set-ItemProperty -Path $path -Name Value -Value Allow -ErrorAction SilentlyContinue
        $log += ($path + ' Value=Allow')
    }
}

Start-Sleep -Seconds 2
foreach ($name in @('FrameServer', 'FrameServerMonitor', 'LicenseManager', 'InstallService', 'ClipSVC', 'camsvc')) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if ($svc) {
        $log += ($name + ' final=' + $svc.Status + '/' + $svc.StartType)
    }
}

$log | Set-Content -Path 'D:\Leslie\Kimi\backups\DeepClean-20261213\camera-fix.txt' -Encoding UTF8
