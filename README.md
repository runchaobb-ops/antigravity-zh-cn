# Antigravity 桌面版 · 启用内置简体中文

**Windows 版 Antigravity，动态适配当前版本。** 安装一次即可关闭 PowerShell，之后照常从原图标启动，界面就是官方内置的简体中文。

一键安装 · 一键还原 · 软件更新后怎么办 · 为什么还有英文 · 常见问题

> [!IMPORTANT]
> 这是非官方工具，使用软件自带的简体中文翻译，不添加第三方翻译。安装会备份并修改 `resources/app.asar`，另外生成一份本地中文界面文件。请先保存工作，勿与其他汉化补丁叠加使用。

## 一键安装

1. 保存工作，从系统托盘退出 Antigravity。
2. 点击下方代码框右上角的复制按钮，在 **Windows PowerShell** 或 **PowerShell 7** 中粘贴并按回车。命令会从本仓库下载适配脚本，核对 SHA-256 后执行。
3. 看到“中文已安装”后，关闭 PowerShell，用原来的图标启动 Antigravity。

```
&{$ErrorActionPreference='Stop';$f=Join-Path $env:TEMP 'Antigravity-ZH.ps1';Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri 'https://raw.githubusercontent.com/runchaobb-ops/antigravity-zh-cn/main/Antigravity-ZH.ps1' -OutFile $f;if((Get-FileHash $f).Hash -ne '6062BD0A7049D93556E0A4826AE5CB3223ECAEE342948A76EDFE990E2D83DF9C'){throw '下载文件校验失败，已停止'};powershell -NoProfile -ExecutionPolicy Bypass -File $f -Action Install}
```

脚本会自动定位安装目录、识别当前版本号、读取该版本内置的简体中文语言包并启用。找不到安装目录，或电脑上装了多个版本时，请先启动要修改的版本，再执行命令；核对“已定位”的路径后按提示退出，脚本会等待最多 3 分钟。

## 软件更新后怎么办

更新可能覆盖中文设置，界面变回英文。**重新执行上面同一条安装命令即可**，命令长期不变：脚本会按新版本自带的语言包重新适配，备份对应版本的原始文件。

如果新版本的结构变化太大、脚本无法确认安全，它会停下来不修改，并说明原因——不会硬改。遇到这种情况请到本仓库查看适配情况，切勿用旧版本的备份覆盖新版文件。

## 一键还原

**只在需要恢复原版时运行。** 完全退出 Antigravity，再将下面的命令粘贴到 PowerShell 并按回车。看到“已还原原版”后即可重新启动。

```
&{$ErrorActionPreference='Stop';$f=Join-Path $env:TEMP 'Antigravity-ZH.ps1';Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri 'https://raw.githubusercontent.com/runchaobb-ops/antigravity-zh-cn/main/Antigravity-ZH.ps1' -OutFile $f;if((Get-FileHash $f).Hash -ne '6062BD0A7049D93556E0A4826AE5CB3223ECAEE342948A76EDFE990E2D83DF9C'){throw '下载文件校验失败，已停止'};powershell -NoProfile -ExecutionPolicy Bypass -File $f -Action Restore}
```

还原只处理当前版本自己的备份：核对当前文件和原始备份后恢复 `app.asar`，并将本地中文界面目录改名停用。备份和停用的目录会留在本机，脚本不删除项目或聊天记录。

## 为什么还有英文？

内置语言包仍有部分英文词条，例如设置侧栏里的 **Voice** 和 **Keyboard Shortcuts**。套餐升级说明、模型额度和刷新倒计时还可能直接显示服务端返回的英文。若“设置”“打开文件夹”等已显示为中文，个别英文通常无需重新安装。

语言包由官方随版本更新，词条会逐步补齐；本项目只启用官方已有翻译，不修改账户套餐、可用模型或额度。

## 常见问题

| 遇到的情况 | 处理方法 |
| --- | --- |
| 找不到桌面版 | 先启动 Antigravity，再执行命令，按提示从托盘退出。 |
| 提示仍在运行 | 检查系统托盘，完全退出后再执行。 |
| 提示版本、安装包或备份不匹配 | 停止操作。检查版本和其他补丁，保留原始备份，勿跳过校验。 |
| 提示已有同名目录 | 脚本不会覆盖来路不明的目录。确认该目录来自之前的安装后，可先改名备份再重试。 |
| 安装后黑屏或无法启动 | 完全退出后先执行还原命令。若备份校验失败，保留现有文件，使用官方安装程序修复。 |
| 软件更新后又变成英文 | 重新执行同一条安装命令，按新版本重新适配。 |
| 下载失败 | 检查网络后重试；也可以打开仓库里的 `Install/Antigravity-ZH-Install.txt`，复制其中完整的一行执行。 |

## 脚本做了什么？

- 在本机查找桌面程序，识别版本号；从本机 `resources/bin/language_server.exe` 读取当前版本内置的界面资源，在副本中启用简体中文，保存到 `resources/agy-zh-<版本>`（2.42.0 为 `agy-zh-242`）。原始 EXE 和内置翻译文件保持不变。
- 备份原始文件为 `resources/app.asar.original-<版本>`，并写入安装记录；让本地桌面端使用 `--web_bundle_path` 和 `--locale=zh-CN` 加载中文界面。启动时若关键资源缺失、校验失败或使用 WSL，脚本不会为该服务添加这两个参数。
- 结构无法确认、语言包缺失、备份对不上时一律停止修改。重复执行安装不会重复改动，已安装时会直接提示无需重复执行。
- 一键命令从 GitHub 下载 `Antigravity-ZH.ps1`，校验 SHA-256 通过后在本地执行；脚本本身不下载资源、不创建计划任务或常驻进程，也无需另外安装 Node.js。仓库只提供命令和说明，不分发 Antigravity 程序或语言包。

**校验脚本文件**

`Antigravity-ZH.ps1` 的 SHA-256：

```
6062BD0A7049D93556E0A4826AE5CB3223ECAEE342948A76EDFE990E2D83DF9C
```

## 旧版说明

`Install/Antigravity-2.42.0-ZH-Install.txt` 与 `Restore/Antigravity-2.42.0-ZH-Restore.txt` 是只适配 2.42.0 的第一版命令，保留给已用旧版安装的用户；新安装请用上面的动态适配命令。已用旧版装好的 2.42.0 可直接用新命令检查、还原或重装，无需先卸载。
