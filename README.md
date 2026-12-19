# Antigravity 桌面版 · 启用内置简体中文

**仅支持 Windows 版 Antigravity 2.42.0。** 安装一次即可关闭 PowerShell，之后照常从原图标启动。

[一键安装](#一键安装) · [一键还原](#一键还原) · [下载失败怎么办](#下载失败怎么办) · [常见问题](#常见问题)

> [!IMPORTANT]
> 这是非官方工具，使用软件自带的简体中文翻译。安装会备份并修改 `resources/app.asar`，另外生成约 47 MiB 的界面文件。请先保存工作，勿与其他汉化补丁叠加使用。
>
> **软件更新可能覆盖中文设置。** 以下命令固定用于 2.42.0，检测到其他版本会停止。请回到本页查看新版适配情况，切勿用旧备份覆盖新版文件。

## 一键安装

1. 确认版本为 **2.42.0**，保存工作，从系统托盘退出 Antigravity。
2. 点击下方代码框右上角的复制按钮，在 **Windows PowerShell** 或 **PowerShell 7** 中粘贴并按回车。命令会从本仓库下载[安装脚本](Install/Antigravity-2.42.0-ZH-Install.txt)，核对 SHA-256 后执行。
3. 看到“中文已安装”后，关闭 PowerShell，用原来的图标启动 Antigravity。

```powershell
&{$ErrorActionPreference='Stop';$s=(Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri 'https://raw.githubusercontent.com/runchaobb-ops/antigravity-zh-cn/8c501da1bee63f0fddbe9ae45d109805abf2be91/Install/Antigravity-2.42.0-ZH-Install.txt').RawContentStream;$s.Position=0;if((Get-FileHash -InputStream $s).Hash -ne '34E2718A15C044A80CE9C8A9B85C3D4601DF99DC72D837E4FF054BEAF3FFFF8B'){throw '下载文件校验失败，已停止'};$s.Position=0;& ([scriptblock]::Create([IO.StreamReader]::new($s).ReadToEnd()))}
```

如果找不到安装目录，或电脑上装了多个版本，请先启动要修改的版本，再执行命令。核对“已定位”的路径后按提示退出，脚本会等待最多 3 分钟。

## 一键还原

**只在需要恢复原版时运行。** 请确认仍在使用 2.42.0，完全退出 Antigravity，再将下面的命令粘贴到 PowerShell 并按回车。命令会下载并校验[还原脚本](Restore/Antigravity-2.42.0-ZH-Restore.txt)。看到“已还原原版”后即可重新启动。

```powershell
&{$ErrorActionPreference='Stop';$s=(Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -Uri 'https://raw.githubusercontent.com/runchaobb-ops/antigravity-zh-cn/8c501da1bee63f0fddbe9ae45d109805abf2be91/Restore/Antigravity-2.42.0-ZH-Restore.txt').RawContentStream;$s.Position=0;if((Get-FileHash -InputStream $s).Hash -ne 'F0BB40759CAD80CFA1786204BBA43A63E55E2103C103EB1484F3B1CCC68EC371'){throw '下载文件校验失败，已停止'};$s.Position=0;& ([scriptblock]::Create([IO.StreamReader]::new($s).ReadToEnd()))}
```

还原时会核对当前文件和原始备份，恢复 `app.asar`，并将本地界面目录改名为 `agy-zh-242.disabled-…`。备份和停用的目录会留在本机，脚本不删除项目或聊天记录。

## 下载失败怎么办

如果 PowerShell 提示连接超时或 SSL/TLS 错误，请用浏览器打开[安装命令 TXT](Install/Antigravity-2.42.0-ZH-Install.txt) 或[还原命令 TXT](Restore/Antigravity-2.42.0-ZH-Restore.txt)，按需选择其中一个。点击文件右上角的 **Copy raw file**，复制完整的一行，再粘贴到 PowerShell 执行。已下载压缩包的用户也可以解压后用记事本打开对应的 TXT 文件，全选复制。

## 为什么还有英文？

内置语言包仍有部分英文词条，例如设置侧栏里的 **Voice** 和 **Keyboard Shortcuts**。套餐升级说明、模型额度和刷新倒计时还可能直接显示服务端返回的英文。若“设置”“打开文件夹”等已显示为中文，个别英文通常无需重新安装。

本项目没有添加第三方翻译，也不会修改账户套餐、可用模型或额度。

## 常见问题

| 遇到的情况 | 处理方法 |
| --- | --- |
| 找不到桌面版 | 先启动 Antigravity，再执行命令，按提示从托盘退出。 |
| 提示仍在运行 | 检查系统托盘，完全退出后再执行。 |
| 提示版本、安装包或备份不匹配 | 停止操作。检查版本和其他补丁，保留原始备份，勿跳过校验。 |
| 提示已有同名目录 | 检查 `resources/agy-zh-242` 是否来自之前的安装。确定要保留时可先改名备份。 |
| 安装后黑屏或无法启动 | 完全退出后先执行还原命令。若备份校验失败，保留现有文件，使用官方安装程序修复。 |
| 软件更新后又变成英文 | 更新可能覆盖修改。新版需要重新适配，不能直接套用本版命令。 |

## 脚本做了什么？

- 在本机查找桌面程序，核对版本及文件的 SHA-256，仅处理与已验证版本一致的安装包。
- 从本机 `resources/bin/language_server.exe` 读取内置界面资源，在副本中启用简体中文，保存至 `resources/agy-zh-242`。原始 EXE 和内置翻译文件保持不变。
- 备份原始文件为 `resources/app.asar.original-2.42.0`，让本地桌面端使用 `--web_bundle_path` 和 `--locale=zh-CN` 加载中文界面。启动时若关键资源缺失、校验失败或使用 WSL，脚本不会为该服务添加这两个参数。
- 一键命令从 GitHub 的固定提交下载脚本，校验通过后在本地执行。两个 TXT 脚本本身无需联网，也无需另外安装 Node.js 或新增常驻服务。仓库只提供命令和说明，不分发 Antigravity 程序或语言包。

<details>
<summary>校验下载的 TXT 文件</summary>

在解压后的项目根目录打开 PowerShell，执行以下只读命令。请对照原始文件，重新保存或更改编码会改变校验值。

```powershell
Get-FileHash -Algorithm SHA256 -Path .\Install\*.txt, .\Restore\*.txt | Format-List Path,Hash
```

| 文件 | SHA-256 |
| --- | --- |
| 安装 | `34E2718A15C044A80CE9C8A9B85C3D4601DF99DC72D837E4FF054BEAF3FFFF8B` |
| 还原 | `F0BB40759CAD80CFA1786204BBA43A63E55E2103C103EB1484F3B1CCC68EC371` |

</details>
