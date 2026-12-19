# Antigravity 桌面版 · 启用内置简体中文

**仅适用于 Windows 版 Antigravity 2.42.0。** 在 PowerShell 中执行一次安装命令，之后可以关闭终端，照常从原图标启动。

[打开安装命令](Install/Antigravity-2.42.0-ZH-Install.txt)　·　[打开还原命令](Restore/Antigravity-2.42.0-ZH-Restore.txt)

> [!IMPORTANT]
> 本项目是非官方社区工具。翻译来自本机 Antigravity 自带的 `zh-CN.json`。脚本会备份并修改安装目录中的 `resources/app.asar`，还会生成约 47 MiB 的本地界面文件。使用前请确认版本、阅读命令并保存工作。不要与其他汉化补丁叠加使用。

## 启用中文

1. 在 Antigravity 中确认版本为 **2.42.0**，保存工作后从系统托盘退出。如有多个安装版本，请先启动要修改的版本，再运行命令，核对“已定位”的路径后按提示退出。
2. 打开[安装命令](Install/Antigravity-2.42.0-ZH-Install.txt)，点击文件右上角的 **Copy raw file** 复制完整的一行。如果使用了下载的压缩包，直接用记事本打开该 TXT 文件并全选复制。
3. 打开 **Windows PowerShell** 或 **PowerShell 7**，粘贴并按回车。看到“中文已安装”后即可关闭终端，用原来的图标启动 Antigravity。

如果软件还在运行，脚本会显示“已定位”和安装路径，并等待你退出，最长 3 分钟。它不会强制关闭进程。

## 为什么还有英文？

内置语言包仍有部分英文词条，例如设置侧栏里的 **Voice** 和 **Keyboard Shortcuts**。套餐升级说明、模型额度和刷新倒计时还可能直接显示服务端返回的英文。若“设置”“打开文件夹”等已显示为中文，个别英文通常无需重新安装。

本项目没有添加第三方翻译，也不会修改账户套餐、可用模型或额度。

## 恢复原版

完全退出程序，打开[还原命令](Restore/Antigravity-2.42.0-ZH-Restore.txt)，复制整行并在 PowerShell 中执行。看到“已还原原版”后，用原来的图标重新启动。

还原时会核对当前文件和原始备份，恢复 `app.asar`，并将本地界面目录改名为 `agy-zh-242.disabled-…`。备份和停用的目录会留在本机，脚本不删除项目或聊天记录。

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
- 安装和还原均在本地完成，无需另外安装 Node.js，无需新增常驻服务。仓库只提供命令和说明，不分发 Antigravity 程序或语言包。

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
