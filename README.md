# Z40pro工具箱

适用于**努比亚 Z40 Pro / Axon40 Ultra（NX701J）**的 Windows 便携临时 Root 工具箱。功能集中在单个 `Z40pro工具箱.bat`，支持 USB 或无线 ADB，无需安装。

## 适用范围

- 机型：NX701J（其他机型会拒绝提权）
- 系统基线：`MyOS14.5.20_NX701J` / Android 14 / 内核 `5.10.226-android12-9-00047-g4968e29b7f92-ab12786767` / 安全补丁 `2025-08-01`
- 电脑：Windows 10/11，Windows PowerShell 5.1 或 PowerShell 7

仅支持上述已验证基线；其他系统版本或 OTA 禁止提权，可先用「OTA守卫检查」和「环境体检」核对。

## 前置文件

需要配合配套仓库 [PRTS168/nubia-Z40Pro-temproot](https://github.com/PRTS168/nubia-Z40Pro-temproot) 使用。

第三方文件 `lspriv_test` 因授权原因不随本仓库分发，请按配套仓库 README 从官方渠道获取，放到 `bin\payload\lspriv_test`，并核对：

- 大小：`244088` 字节
- MD5：`bcef5ced145698cbd660f7e4b13bb36a`
- SHA-256：`ce56457656833d4cba6e72e3b2249f5aa7c67310957a9b31d5a10ba0550830bf`

未放置时，「环境体检」会提示 `[WARN]`，「获取Root」和「仅推负载」会拒绝执行。本包附带管理器 APK v2.8；管理器源码与更新以配套仓库当前公开内容为准。

## 快速开始

1. 下载 Release zip 并解压到不含空格/英文括号的目录，例如 `D:\Z40pro工具箱\`。
2. 按上方说明放置并校验 `bin\payload\lspriv_test`。
3. 手机开启 USB 调试并连接电脑，允许调试授权。
4. 双击 `Z40pro工具箱.bat`，先运行「5.环境体检」，再运行「1.获取Root」。

## 功能

- **获取Root**：固定单次尝试、强制校验 NX701J、成功后校验守护进程
- **环境隐藏**：`temproot_hide` 核心模块，三项隐藏开关、白名单、热生效、日志与重启
- **模块管理**：核心/受管/旧式模块列表，热启停、zip 安装校验、卸载、日志、核心模块保护
- **管理面板**：管理器信息、Root 授权列表、安装/更新管理器、仅推负载
- **体检维护**：环境体检、安全维护、配置备份/恢复、状态快照、OTA 守卫、诊断日志包
- **其他工具**：无线调试、安装 APK、scrcpy 投屏、截图、实时日志/logcat、命令行、主题

## 安全红线

- 不刷机、不写分区、不解锁 BL，不含 9008/EDL 功能。
- 获取 Root 固定单次尝试；失败后不要连点，等待 1–2 分钟再手动重试。
- 临时 Root 重启后失效；`tcpip`/`usb` 会重启 `adbd` 使 Root 守护退出，需重新获取 Root。
- 仅用于你本人拥有或已获授权的设备；使用前请阅读 [DISCLAIMER.md](DISCLAIMER.md)。

## 文档

- [使用说明.txt](使用说明.txt)：完整菜单操作说明
- [docs/TESTING.md](docs/TESTING.md)：公开测试记录与未实测范围
- [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)：第三方组件与许可声明

## 许可与致谢

本项目整体按 **AGPL-3.0** 发布，见 [LICENSE](LICENSE)。界面框架、主题与部分脚本/工具参考并改写自 **BFF（中兴家族工具箱）**（作者：酷安 @某贼，<https://gitee.com/mouzei/bff>，AGPL-3.0）；随包包含 adb、scrcpy、Notepad3、BusyBox 等第三方组件，详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。