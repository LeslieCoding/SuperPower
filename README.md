# SuperPower · Windows 超级省电模式

一键把 Windows 11 切到极限省电：限制 CPU 与屏幕亮度、暂停后台系统服务，只保留 Word / Excel 等办公软件的正常使用。

![界面截图](docs/screenshot.png)

## 功能

- 自定义电源方案「超级省电」：CPU 最小 5%、最大 60%（电池）/ 80%（电源），空闲 10 分钟关屏，核显与无线网卡最高节能
- 屏幕亮度切到 40%，退出时恢复原亮度
- 暂停 6 项后台系统服务：`SysMain`、`DiagTrack`、`DoSvc`、`UsoSvc`、`WSAIFabricSvc`、`TrkWks`，退出时按开启前状态恢复
- Word / Excel / PowerPoint 提升到 AboveNormal 优先级，输入与计算保持跟手
- 两个开关：主模式 + 后台服务暂停；后台开关默认开启，选择记忆在注册表
- 在控制面板或设置里切换电源方案时，界面与后台服务会自动跟随同步
- 后台服务若被 Windows 重新拉起，状态会显示实际暂停数量
- 白底红色开关 UI，适配 100% / 125% / 150% DPI

## 使用

1. 运行 `SuperPower.exe`（也可直接下载 [Releases](https://github.com/LeslieCoding/SuperPower/releases) 中的版本）
2. 打开「超级省电模式」开关
3. 第一次使用后台暂停功能需要管理员授权：右键 `Setup-BackgroundTask.ps1`，选择「使用 PowerShell 运行」，创建无触发器的计划任务 `SuperPowerBackground`

Windows 设置页是系统签名应用，无法插入第三方入口；电源方案可在「控制面板 → 电源选项」或 `powercfg.cpl` 中直接选择。

关闭主模式会恢复服务与亮度。界面误关时重新打开即可，当前状态以电源方案为准。

## 构建

需要 Windows 自带的 .NET Framework 4.x：

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

## 说明

- Windows 11 26H2（build 26300）实测
- 后台任务仅在当前用户登录时运行，无触发器、不写启动项
- 运行状态与日志位于 `%LOCALAPPDATA%\SuperPower\`
- 100k 个 `RAND` 公式在超级省电模式下计算约 510ms，平衡模式约 428ms
