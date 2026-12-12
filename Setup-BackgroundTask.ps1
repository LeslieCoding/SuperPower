$ErrorActionPreference = 'Stop'

$taskName = 'SuperPowerBackground'
$script = 'D:\SoftWare\SuperPower\SuperPowerBg.ps1'
$action = New-ScheduledTaskAction -Execute 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' `
    -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $script + '"')
$settings = New-ScheduledTaskSettingsSet -Hidden -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
$principal = New-ScheduledTaskPrincipal -UserId ($env:USERDOMAIN + '\' + $env:USERNAME) `
    -LogonType Interactive -RunLevel Highest

Register-ScheduledTask -TaskName $taskName -Action $action -Settings $settings -Principal $principal -Force | Out-Null

$task = Get-ScheduledTask -TaskName $taskName
$info = $task | Get-ScheduledTaskInfo
$result = @(
    'ok=1',
    ('name=' + $task.TaskName),
    ('state=' + $task.State),
    ('principal=' + $task.Principal.UserId),
    ('runlevel=' + $task.Principal.RunLevel)
)
Set-Content -Path 'D:\SoftWare\SuperPower\setup-ok.txt' -Value $result -Encoding ASCII
