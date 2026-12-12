$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'

& $csc /nologo /target:winexe /optimize+ /codepage:65001 `
    /win32icon:"$root\SuperPower.ico" `
    /out:"$root\SuperPower.exe" `
    "$root\SuperPower.cs" `
    /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Management.dll /r:System.ServiceProcess.dll

if ($LASTEXITCODE -ne 0) {
    throw 'compile failed'
}
Write-Host 'Built SuperPower.exe'
