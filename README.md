# Z40pro工具箱

![Z40pro工具箱](assets/banner.svg)

[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg)](LICENSE)
![Platform: Windows](https://img.shields.io/badge/Platform-Windows%2010%20%2F%2011-0078D4.svg)
![Device: NX701J](https://img.shields.io/badge/Device-Nubia%20Z40%20Pro%20(NX701J)-ff6b35.svg)
![Companion Repo](https://img.shields.io/badge/Companion-nubia--Z40Pro--temproot-2ea043.svg)

适用于 **努比亚 Z40 Pro / Axon40 Ultra（NX701J）** 的 Windows 便携临时 Root 工具箱。界面与交互沿用中兴家族工具箱（BFF）风格，所有功能收敛在单个 `Z40pro工具箱.bat` 入口中，插上 USB 或通过无线 ADB 即可使用，无需安装。

> **请先阅读**：[安全红线](#安全红线与使用边界) · [免责声明](DISCLAIMER.md) · [第三方声明](THIRD_PARTY_NOTICES.md) · [测试记录](docs/TESTING.md)

---

## 目录

- [适用范围](#适用范围)
- [配套仓库与前置文件](#配套仓库与前置文件)
- [快速开始](#快速开始)
- [功能一览](#功能一览)
- [环境隐藏与模块管理](#环境隐藏与模块管理)
- [网络与授权说明](#网络与授权说明)
- [目录结构](#目录结构)
- [安全红线与使用边界](#安全红线与使用边界)
- [已验证范围](#已验证范围)
- [常见问题](#常见问题)
- [致谢与许可](#致谢与许可)

---

## 适用范围

| 项目 | 要求 |
| --- | --- |
| 机型 | 努比亚 Z40 Pro / Axon40 Ultra（型号 `NX701J`），其他机型会拒绝提权 |
| 系统基线 | `MyOS14.5.20_NX701J`（Android 14 / SDK 34） |
| 内核基线 | `5.10.226-android12-9-00047-g4968e29b7f92-ab12786767` |
| 安全补丁 | `2025-08-01` |
| 电脑系统 | Windows 10 / 11，自带 Windows PowerShell 5.1 或 PowerShell 7 |
| 连接方式 | USB 调试（推荐）或无线 ADB（Android 11+ 支持配对码） |
| 解压路径 | 建议使用短路径，不要包含空格和英文括号，例如 `D:\Z40pro工具箱\` |

本工具箱只针对上述已验证基线与配套临时 Root 方案设计。系统 OTA、内核或机型不一致时，**禁止**尝试提权；请先使用「7.备份恢复配置 → 5.OTA守卫检查」和「5.环境体检」核对。

---

## 配套仓库与前置文件

本工具箱需要配合以下仓库使用：

### [PRTS168/nubia-Z40Pro-temproot](https://github.com/PRTS168/nubia-Z40Pro-temproot)

配套仓库提供 NX701J 的 CVE-2026-43499 临时 Root 套件、内核适配资料与授权管理器。使用前请先阅读其 README、`DISCLAIMER.md` 和当前版本说明。

> **重要：第三方文件 `lspriv_test` 不随本仓库分发。**
>
> 因授权原因，`lspriv_test`（LSPrivilege `liblsprivilege.so` 载体）需要你自行从官方渠道获取，并放到：
>
> ```text
> bin\payload\lspriv_test
> ```
>
> 放置前请核对校验值（与配套仓库 README 和本包 `bin\manifest.json` 一致）：
>
> | 校验项 | 值 |
> | --- | --- |
> | 大小 | `244088` 字节 |
> | MD5 | `bcef5ced145698cbd660f7e4b13bb36a` |
> | SHA-256 | `ce56457656833d4cba6e72e3b2249f5aa7c67310957a9b31d5a10ba0550830bf` |
>
> 未放置该文件时：
>
> - 「5.环境体检」会显示一条 `[WARN] 本地负载` 提示；
> - 「1.获取Root」和「4.管理面板 → 仅推负载」会拒绝执行并提示缺少文件；
> - 其余只读检查、查看状态、抓取日志等功能不受影响。

本包同时附带构建好的管理器 APK：`bin\res\temproot-manager-v2.8.apk`（包名 `org.temproot.manager`，版本 v2.8 / versionCode 10）。管理器与临时 Root 套件的源码、内核适配及后续更新以配套仓库当前公开内容为准；若配套仓库的管理器版本与本包 APK 不同，属正常版本差，按实际文件版本使用即可。

---

## 快速开始

1. 下载本仓库的 **Release zip**（推荐）或直接克隆源码；解压到不含空格/英文括号的目录，例如 `D:\Z40pro工具箱\`。
2. 按[前置文件](#配套仓库与前置文件)说明获取 `lspriv_test`，校验后放入 `bin\payload\lspriv_test`。
3. 手机开启「开发者选项」和「USB 调试」，用数据线连接电脑，并在手机上允许 USB 调试授权。
4. 双击 `Z40pro工具箱.bat`。
5. 先运行 `5.环境体检` 确认本地负载、机型、内核、OTA 基线、电量与连接状态正常。
6. 运行 `1.获取Root`，选择「开始获取Root」。提权脚本会固定**单次尝试**并校验机型。
7. 成功后可按需使用环境隐藏、模块管理、管理面板、备份与诊断功能。

> 首次运行若弹出 Windows 防火墙或安全提示，请允许当前目录内的工具运行；本工具箱不联网上传数据，诊断日志只保存在本地。

---

## 功能一览

| 菜单 | 功能 | 说明 |
| --- | --- | --- |
| 1 | 获取Root | 单次尝试提权；强制校验 NX701J；可只读检查 Root 状态 |
| 2 | 环境隐藏 | 隐藏模块状态、总开关、三项隐藏、额外白名单增删、配置与日志、重启隐藏服务、恢复默认 |
| 3 | 模块管理 | 列出核心/受管/旧式模块；热启停、热重启、zip 安装、卸载、查看日志、核心模块保护 |
| 4 | 管理面板 | 管理器信息、Root 授权列表、安装/更新管理器、仅校验推送负载、打开管理器 |
| 5 | 环境体检 | 只读检查本地负载、设备、内核、Root 守护、su 注入、overlay、SELinux、模块运行时、隐藏守护等 |
| 6 | 安全维护 | 关闭 rootd 调试日志、清理残留进程、截断超限日志、刷新模块运行时 |
| 7 | 备份恢复配置 | 配置备份/恢复（含回读校验与回退文件）、状态快照与对比、OTA 守卫 |
| 8 | 抓取诊断日志 | 本地打包设备/内核/守护/隐藏/模块/挂载信息，不上传服务器 |
| 11 | 无线调试 | 查看连接、开启 `tcpip 5555`、连接无线设备、Android 11+ 配对、断开、恢复 USB 模式 |
| 12 | 安装APK | 文件选择 + `adb install -r` 覆盖安装 |
| 13 | adb投屏 | 调用便携 scrcpy 投屏，默认关闭音频 |
| 14 | 截图到电脑 | `adb screencap` 保存 PNG 到本地，不写入手机相册 |
| 15 | 实时日志 | 查看工具箱日志、抓取手机 logcat、打开日志目录 |
| 16 | 命令行 | 内置 `cc / sh / su / cfg / kil / mmc / cls / back` 快捷命令，也可执行自定义批处理 |
| A | 打开备份文件夹 | 打开备份输出目录 |
| B | 选择机型 | 当前仅支持 NX701J |
| C | 使用说明 | 打开随包 `使用说明.txt` |
| D | 更换主题 | 7 套主题与预览窗口，保存到配置后生效 |
| E | 关于 | 版本、声明与致谢 |

完整操作步骤、每个子菜单的细节见随包文档 [使用说明.txt](使用说明.txt)。

---

## 环境隐藏与模块管理

### 环境隐藏（`temproot_hide`）

- **模块化设计**：以独立核心模块 `temproot_hide` 形式运行，带守护进程 `temproot-hide`。
- **三项隐藏开关**（可独立开关，约 1 秒热生效）：
  1. `su` 挂载隐藏（overlay）；
  2. SELinux 状态隐藏；
  3. 临时目录相关文件隐藏。
- **白名单**：
  - 内置 `org.temproot.manager` 固定生效，不可移除，保证管理器自身始终正常；
  - 支持按包名添加额外白名单（白名单应用会看到真实 Root 状态，请只添加确有需要的应用）。
- **配置与恢复**：可查看 `/data/adb/temproot_hide/config` 原文与最近日志；支持重启隐藏服务（只重启 `temproot-hide`，不影响 `rootd4` / `watchdog` / `moduled`）与恢复默认配置。
- **边界提示**：隐藏与检测是持续对抗过程，本模块不保证通过所有 Root 检测；是否通过还取决于系统状态、检测软件版本与策略。

### 模块管理

- 区分 `[核心]`、`[受管]`、`[旧式]` 模块并显示运行状态与 PID。
- 核心模块 `temproot_hide`、`moduled_runtime` 禁止禁用、重启、卸载和覆盖安装。
- 受管模块由 `moduled` 热启停/热重启；旧式模块通过 `disable` 文件在下次获取 Root 后生效。
- **zip 安装**：
  - 要求 `module.prop` 位于 zip 根目录或单一顶层目录内；
  - 校验模块 `id` 合法性，拒绝核心模块 `id` 和已存在的同 `id` 模块；
  - 防 zip-slip 路径越界；限制压缩包 64 MB、解压后 100 MB、最多 3000 个文件；
  - 安装后设置 `0:0` 属主与合适权限，受管模块自动刷新 `moduled`。
- 卸载核心模块会被拒绝；受管模块先停止进程再删除目录并刷新 `moduled`。

---

## 网络与授权说明

- **Root 授权列表**：`/data/local/tmp/rootd.allow`，格式为 `UID 包名`，修改后 `rootd` 即时生效。
- **管理器授权**：管理器 App 内可查看并授权应用。若管理器显示「未检测到 Root」或没有弹出授权提示，可直接在管理器内授权；工具箱的「管理面板」仍可读取授权列表，也支持通过「备份恢复配置」备份/恢复。
- **不联网**：工具箱脚本与诊断采集不上传任何数据；只有你主动使用 `adb` 连接手机，或在命令行中运行自定义命令时才涉及对应操作。

---

## 目录结构

```text
Z40pro工具箱.bat            单入口主脚本
使用说明.txt               详细使用说明（随包）
README.md                  项目说明
LICENSE                    GNU AGPL-3.0 许可证全文
DISCLAIMER.md              免责声明
THIRD_PARTY_NOTICES.md     第三方组件与许可声明
assets/                    项目横幅等静态资源
docs/TESTING.md            公开测试记录
licenses/                  第三方许可证全文（Apache-2.0 / GPL-2.0 / GPL-3.0）

bin/framework.bat          界面框架（主题、日志窗口、启动检查）
bin/input.bat / sel.bat    统一输入与文件/文件夹选择
bin/chkdev.bat             设备连接检查
bin/z40ext.bat / .ps1      扩展引擎（隐藏/模块/备份/诊断等）
bin/pc_toolbox.ps1         主引擎（提权编排/体检/部署/安全维护）
bin/pc_root.ps1            单次提权脚本
bin/manifest.json          基线、负载哈希与配置清单
bin/payload/               临时 Root 负载（不含第三方 lspriv_test）
bin/res/                   管理器 APK 与备份/截图目录
bin/tool/Windows/          便携 adb、busybox、ECHOC、Notepad3、scrcpy 等
bin/conf/                  配置（机型与主题）
bin/log、logs、tmp/        运行日志与临时文件
bin/forensics、snapshots/  诊断包与配置快照
```

---

## 安全红线与使用边界

1. **不刷机、不写分区、不解锁 Bootloader**，不含 9008/EDL 刷写功能。
2. **获取 Root 固定单次尝试**：失败后禁止连续点击；请等待手机稳定 1–2 分钟，再手动重新运行。脚本内置最低电量 25%、最低运行时间 60 秒等安全检查。
3. **临时 Root 重启失效**：手机重启后需重新获取 Root。
4. **无线调试/恢复 USB 会重启 adbd**：当前临时 Root 守护会退出，切换后需重新运行「1.获取Root」。
5. **仅在已授权且属于你的 NX701J 设备上使用**；请勿用于他人设备或非法用途。
6. **环境隐藏、模块功能依赖临时 Root 存活状态**；Root 不在线时相关功能不可用。
7. **风险自担**：临时 Root、内核漏洞利用与 root 隐藏可能触发系统不稳定、数据丢失、保修失效或应用风控；使用前请自行备份重要数据并完整阅读 [DISCLAIMER.md](DISCLAIMER.md)。

---

## 已验证范围

当前版本（v2.0.0）已在真实 NX701J（Android 14 / `MyOS14.5.20_NX701J`）上完成实测与修复，覆盖：

- 单个 `Z40pro工具箱.bat` 入口与 BFF 风格界面、主题、确认/返回交互；
- `5.环境体检`、隐藏状态/开关项/白名单增删/日志/重启、模块列表/安装/卸载、配置备份恢复、快照/对比、OTA 守卫、诊断包、截图、logcat 等；
- 修复了批处理调用 PowerShell 时 `PSModulePath` 污染、返回值泄漏、配置回显粘连、多模块解析覆盖、白名单写回丢失内置管理器、无线提示菜单编号等问题。

完整记录（已脱敏）见 [docs/TESTING.md](docs/TESTING.md)。未在最终验收中重复执行的项目（例如在已 Root 状态下重复实际提权、`tcpip/usb` 切换、安装 APK、投屏、主题预览窗口、命令行交互等）也在该文档中列明。

---

## 常见问题

**1. 启动提示找不到 PowerShell？**
请确认系统存在 Windows PowerShell 5.1（`C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`）或已安装 PowerShell 7。

**2. 提示缺少 `lspriv_test`？**
本仓库不附带该第三方文件。请按[前置文件](#配套仓库与前置文件)获取并校验后放入 `bin\payload\lspriv_test`，再重新运行。

**3. 体检显示 Root 未就绪 / 隐藏未生效？**
先确认 `1.获取Root` 已成功；重启、切换 `tcpip`/`usb` 或拔插异常后需重新获取临时 Root。再查看 `2.环境隐藏` 的状态与日志。

**4. 管理器没有弹出授权 / 显示未检测到 Root？**
可直接在管理器 App 内授权；「4.管理面板」可查看授权列表，「7.备份恢复配置」可备份/恢复。该现象不影响工具箱其他功能。

**5. 模块安装失败？**
确认 zip 内 `module.prop` 位于根目录或单一顶层目录；确认模块 `id` 不与已有模块重复、不是核心模块 `id`；压缩包超过大小/数量限制也会被拒绝。

**6. 无线模式后 Root 失效？**
`tcpip` / `usb` 会重启 adbd，临时 Root 守护退出属预期行为；重新运行 `1.获取Root` 即可。

**7. 日志在哪里？**
工具箱启动日志在 `bin\log`，手机 logcat 与体检日志在 `bin\logs`，诊断包在 `bin\forensics`，截图在 `bin\res\NX701J\screenshots`，配置备份在 `bin\res\NX701J\bak`。

**8. 为什么必须用真实 CMD 窗口运行？**
主脚本依赖真实控制台的 `chcp`、`mode con` 与 `pause` 行为及 `ECHOC` 彩色输出，请直接双击 `Z40pro工具箱.bat`，不要在 PowerShell ISE 或重定向 stdin 的环境中运行。

---

## 致谢与许可

- 界面框架、主题配色、日志窗口与部分脚本/工具参考并改写自 **BFF（中兴家族工具箱）**，作者：某贼（酷安 @某贼），项目地址：[https://gitee.com/mouzei/bff](https://gitee.com/mouzei/bff)。BFF 以 **AGPL-3.0** 许可发布；本仓库包含对应的修改后源码，并整体按 AGPL-3.0 发布。
- 便携工具包含 Android SDK Platform-Tools（adb）、scrcpy、Notepad3、BusyBox、ECHOC、filedialog 等第三方组件，版权归各自作者所有；详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 `licenses/`。
- 本项目脚本、文档与打包内容：Copyright (c) 2026 PRTS168 Contributors。

本仓库以 **GNU Affero General Public License v3.0** 发布，全文见 [LICENSE](LICENSE)。如果你修改并分发本项目（包括通过网络提供服务），需按 AGPL-3.0 要求提供对应的完整源码与许可声明。

---

*本项目仅供学习、研究与已授权设备维护使用。永久免费，禁止倒卖。*