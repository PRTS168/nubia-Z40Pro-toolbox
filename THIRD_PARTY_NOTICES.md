# 第三方组件与许可声明

本仓库整体以 GNU AGPL-3.0 发布（见 [LICENSE](LICENSE)）。以下列明本仓库参考、改写或随包分发的第三方组件及其许可信息。各组件版权归其原作者所有。

## 1. BFF（中兴家族工具箱）

- **作者**：某贼（酷安 @某贼）
- **项目地址**：<https://gitee.com/mouzei/bff>
- **许可**：GNU Affero General Public License v3.0（AGPL-3.0）
- **使用方式**：本工具箱的界面框架、主题配色、输入交互、日志窗口、部分脚本与便携辅助工具参考并改写自 BFF，包括但不限于：
  - `bin/framework.bat`、`bin/input.bat`、`bin/open.bat`、`bin/log.bat`、`bin/sel.bat`、`bin/scrcpy.bat`、`bin/info.bat`、`bin/ztetoolbox.bat`
  - `bin/tool/Windows/` 中的 ECHOC、filedialog、busybox（含 bfflogviewer 版本）等辅助工具
- **源码提供**：本仓库即包含上述修改/派生脚本的完整对应源码，并随仓库以 AGPL-3.0 发布。若你需要 BFF 原版源码与许可，请访问其项目地址。
- **说明**：本仓库与 BFF 原作者无隶属或官方关联；BFF 作者不对本工具箱的修改、分发或使用承担任何责任。

## 2. Android SDK Platform-Tools（adb）

- **版权**：The Android Open Source Project
- **许可**：Apache License 2.0
- **文件**：`bin/tool/Windows/adb.exe`、`AdbWinApi.dll`、`AdbWinUsbApi.dll`，以及 `bin/tool/Windows/scrcpy/` 下随 scrcpy 附带的 adb 文件
- **许可全文**：`licenses/Apache-2.0.txt`

## 3. scrcpy

- **作者**：Genymobile 及贡献者
- **项目地址**：<https://github.com/Genymobile/scrcpy>
- **许可**：Apache License 2.0
- **文件**：`bin/tool/Windows/scrcpy/`（`scrcpy.exe`、`scrcpy-server`、相关 DLL 与脚本）
- **许可全文**：`licenses/Apache-2.0.txt`

## 4. Notepad3

- **作者**：Rizonesoft 及贡献者
- **项目地址**：<https://github.com/rizonesoft/Notepad3>
- **许可**：GNU General Public License v3.0
- **文件**：`bin/tool/Windows/Notepad3/`
- **许可全文**：`licenses/GPL-3.0.txt`

## 5. BusyBox

- **版权**：The BusyBox Project 及贡献者
- **项目地址**：<https://busybox.net/>
- **许可**：GNU General Public License v2.0
- **文件**：`bin/tool/Windows/busybox.exe`、`bin/tool/Windows/busybox-bfflogviewer.exe`
- **许可全文**：`licenses/GPL-2.0.txt`

## 6. 其他 BFF 附带辅助工具

以下文件来自或随 BFF 框架分发，版权与许可归其原作者/ BFF 项目所有；本仓库未修改其二进制：

- `bin/tool/Windows/ECHOC.exe`
- `bin/tool/Windows/filedialog.exe`
- `bin/tool/Windows/gettime.exe`
- `bin/tool/Windows/resizecmdwindow.exe`
- `bin/tool/Windows/strtofile.exe`
- `bin/tool/Windows/libwinpthread-1.dll`

如上述组件另有单独许可文件，应以其原始分发中的许可为准。

## 7. 不随本仓库分发的文件

- **`lspriv_test`**：LSPrivilege `liblsprivilege.so` 载体，因授权原因不随本仓库分发。请按 [README.md](README.md#配套仓库与前置文件) 与配套仓库 [PRTS168/nubia-Z40Pro-temproot](https://github.com/PRTS168/nubia-Z40Pro-temproot) 的说明从官方渠道获取并自行遵守其授权条款。
- 配套仓库中的厂商固件、分区镜像、厂商 APK、签名私钥等不包含在本仓库中。

## 8. 本仓库原创部分

- 本工具箱新增/改写的脚本与文档（包括 `Z40pro工具箱.bat` 的 Z40pro 适配部分、`bin/z40ext.ps1`、`bin/z40ext.bat`、`bin/pc_toolbox.ps1`、`bin/pc_root.ps1` 的公开版修改及本项目文档）：Copyright (c) 2026 PRTS168 Contributors，以 AGPL-3.0 发布。

---

最后更新：2026-12-20