# SuperPower · Windows 超级省电模式

一键把 Windows 11 切到极限省电：限制 CPU 与屏幕亮度、暂停后台系统服务、关闭用户后台程序，只保留 Word / Excel 等办公软件的正常使用。

![界面截图](docs/screenshot.png)

## 功能

- 自定义电源方案「超级省电」：CPU 最小 5%、最大 60%（电池）/ 80%（电源），空闲 10 分钟关屏，核显与无线网卡最高节能
- 屏幕亮度切到 40%，退出时恢复原亮度
- 暂停 6 项后台系统服务：`SysMain`、`DiagTrack`、`DoSvc`、`UsoSvc`、`WSAIFabricSvc`、`TrkWks`；暂停时同时把启动类型改为 Disabled，退出时恢复原启动类型和运行状态
- `DoSvc` 受 Windows 服务保护，启动类型无法修改，只能停止，可能被系统重新拉起；界面会显示实际暂停数量，重新开关模式即可再停一次
- 关闭用户后台程序：EX1 / xray / mihomo、Windhawk、语音输入（pythonw / AutoHotkey）、QQ / 微信、DingTalk、夸克网盘、IDM、Snipaste、Everything、OneDrive、Steam 等；Word / Excel / PowerPoint 不在关闭范围
- 关闭 EX1 时同步关闭系统代理，避免留下指向 10808 的死代理
- Word / Excel / PowerPoint 提升到 AboveNormal 优先级，输入与计算保持跟手
- 两个开关：主模式 + 关闭后台程序与服务；后台开关默认开启，选择记忆在注册表
- 在控制面板或设置里切换电源方案时，界面与后台服务会自动跟随同步
- 后台服务若被 Windows 重新拉起，状态会显示实际暂停数量
- 白底红色开关 UI，适配 100% / 125% / 150% DPI

## 悠悠远程（UU）24 小时运行

- UU 远程 24 小时保持运行，不再按 20:30 / 08:00 定时开关
- `GameViewerService` 为 Automatic，开机即启动；`\GameViewer` 登录任务负责启动应用
- `GameViewerKeepAlive` 每 10 分钟以最高权限保活，无条件启动服务和应用
- 原 `GameViewerNightStart` / `GameViewerDayStop` 已禁用，不再有唤醒定时器
- 超级省电模式的进程清理始终跳过 GameViewer
- 电脑关机时 UU 无法运行；UU 运行时通过“防止电脑休眠”保持系统唤醒

## 自启动

已关闭 EX1（含看门狗、TUN Worker）、Windhawk、voice-input、TranslucentTB、IDM 开机启动、Office 更新/性能任务、Xbox 存档、Store 更新扫描、DirectX DB 更新、PCR 固件更新、触摸板同步、SoftLanding、Kimi 自动更新等；保留 SecurityHealth、Realtek 音频任务、Office ClickToRun 服务监控和 UU 24 小时运行。需要用时手动打开对应软件即可。

## 使用

1. 运行 `SuperPower.exe`（也可直接下载 [Releases](https://github.com/LeslieCoding/SuperPower/releases) 中的版本）
2. 打开「超级省电模式」开关
3. 第一次使用需要管理员授权：
   - 右键 `Setup-BackgroundTask.ps1` → 使用 PowerShell 运行，创建后台服务任务
   - 右键 `Setup-Autostart.ps1` → 使用 PowerShell 运行，关闭自启动并启用 UU 24 小时运行

Windows 设置页是系统签名应用，无法插入第三方入口；电源方案可在「控制面板 → 电源选项」或 `powercfg.cpl` 中直接选择。

关闭主模式会恢复服务与亮度，已经关掉的用户程序不会自动重启，需要时手动打开。

## 深度清理（可选）

`DeepClean.ps1` 会停用一批非必要服务和 25 项计划任务，关闭 UWP 后台、Widgets、Copilot、GameDVR 与遥测，并清理自启动审批项；相机相关的 `FrameServer`、`FrameServerMonitor`、`LicenseManager`、`InstallService`、`ClipSVC` 保持 Manual 按需启动，不会被禁用。`Fix-Camera.ps1` 用于恢复相机服务，`Restore-DeepClean.ps1` 用于整体恢复。两个脚本都需要管理员权限，可通过 `SuperPowerBackground` 任务或管理员 PowerShell 运行。

保留音频、蓝牙、WLAN、打印、显示/触摸板、相机、Defender、Office 服务、Kimi 和 UU 24 小时。`DoSvc` 与 `ClipSVC` 受 Windows 保护，只能停止，不能禁用。

## 构建

需要 Windows 自带的 .NET Framework 4.x：

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

## 说明

- Windows 11 26H2（build 26300）实测
- 后台任务仅在当前用户登录时运行，无触发器、不写启动项
- 运行状态与日志位于 `%LOCALAPPDATA%\SuperPower\`
- `Setup-Autostart.ps1` 按本机路径编写（`D:\SoftWare\GameViewer`、`D:\Leslie\Kimi\backups`），换机器需要调整路径
- 100k 个 `RAND` 公式在超级省电模式下计算约 510ms，平衡模式约 428ms
