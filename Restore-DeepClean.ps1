$ErrorActionPreference = 'Continue'

$backup = 'D:\Leslie\Kimi\backups\DeepClean-20261213'
$log = @()
$log += 'time=' + (Get-Date -Format 's')

$servicesBackup = Join-Path $backup 'services.json'
if (Test-Path $servicesBackup) {
    $services = Get-Content $servicesBackup -Raw | ConvertFrom-Json
    foreach ($svc in $services) {
        try {
            Set-Service -Name $svc.Name -StartupType $svc.StartType -ErrorAction Stop
        } catch { }
        if ($svc.Status -eq 'Running') {
            Start-Service -Name $svc.Name -ErrorAction SilentlyContinue
        }
    }
    $log += 'services restored=' + @($services).Count
}

$tasksBackup = Join-Path $backup 'tasks.json'
if (Test-Path $tasksBackup) {
    $tasks = Get-Content $tasksBackup -Raw | ConvertFrom-Json
    foreach ($task in $tasks) {
        if ($task.State -ne 'Disabled') {
            try {
                Enable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
            } catch { }
        }
    }
    $log += 'tasks restored=' + @($tasks).Count
}

Get-ChildItem -Path $backup -Filter '*.reg' -ErrorAction SilentlyContinue | ForEach-Object {
    & reg.exe import $_.FullName | Out-Null
}

$log += 'done'
$log | Set-Content -Path (Join-Path $backup 'restore-report.txt') -Encoding UTF8
