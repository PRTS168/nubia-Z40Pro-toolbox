::Z40pro工具箱 主脚本
::界面语言、颜色宏、菜单与交互参考中兴家族工具箱(BFF)
::常规准备,请勿改动

@ECHO OFF
chcp 936>nul
cd /d %~dp0
if not exist bin (ECHO.找不到bin文件夹. 请确认工具箱已完整解压. & pause>nul & EXIT)
cd bin

::加载配置
if not exist conf\fixed.bat (ECHO.找不到conf\fixed.bat. 请确认工具箱已完整解压. & pause>nul & EXIT)
call conf\fixed.bat
if exist conf\user.bat call conf\user.bat
if not "%product%"=="" if exist conf\dev-%product%.bat call conf\dev-%product%.bat

::加载主题
if "%framework_theme%"=="" set framework_theme=default
call framework theme %framework_theme%
COLOR %c_i%

::窗口与启动
TITLE 工具启动中...
mode con cols=71
call framework startpre

::完成启动
TITLE [未选择机型] Z40pro工具箱 %prog_ver% [永久免费 禁止倒卖]
CLS
if "%product%"=="" goto SELDEV
if not exist conf\dev-%product%.bat goto SELDEV
goto MENU


:MENU
TITLE [%model%] Z40pro工具箱 %prog_ver% [永久免费 禁止倒卖]
if not exist res\%product%\bak md res\%product%\bak 1>nul 2>nul
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.                         Z40pro工具箱 %prog_ver%
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.
ECHOC {%c_w%}[%model%]{%c_i%} %cpu%{%c_i%}{\n}
ECHOC {%c_we%}若机型不正确请先使用"选择机型"功能{%c_i%}{\n}
ECHO.
ECHO.
ECHO.^< 警告: 临时Root每次只尝试一次, 失败后请等手机稳定再手动重试! ^>
ECHO.^< 警告: 禁止刷机/写分区/解锁BL等高危操作, 禁止连续刷点提权! ^>
ECHO.
ECHO.1.获取Root           2.环境隐藏
ECHO.3.模块管理           4.管理面板
ECHO.5.环境体检           6.安全维护
ECHO.7.备份恢复配置       8.抓取诊断日志
ECHO.
ECHO.11.无线调试          12.安装APK
ECHO.13.adb投屏           14.截图到电脑
ECHO.15.实时日志          16.命令行
ECHO.
ECHO.A.打开备份文件夹
ECHO.B.选择机型
ECHO.C.使用说明
ECHO.D.更换主题
ECHO.E.关于Z40pro工具箱
ECHO.
call input choice [1][2][3][4][5][6][7][8][11][12][13][14][15][16][A][B][C][D][E]
if "%choice%"=="1" goto ROOT
if "%choice%"=="2" goto HIDE
if "%choice%"=="3" goto MODULES
if "%choice%"=="4" goto MANAGER
if "%choice%"=="5" goto DOCTOR
if "%choice%"=="6" goto SAFE
if "%choice%"=="7" goto BACKUP
if "%choice%"=="8" goto FORENSICS
if "%choice%"=="11" goto WIRELESS
if "%choice%"=="12" goto INSTALLAPK
if "%choice%"=="13" goto SCRCPY
if "%choice%"=="14" goto SCREENSHOT
if "%choice%"=="15" goto LOGS
if "%choice%"=="16" goto CONSOLE
if "%choice%"=="A" goto OPENBAK
if "%choice%"=="B" goto SELDEV
if "%choice%"=="C" goto HELP
if "%choice%"=="D" goto THEME
if "%choice%"=="E" goto ABOUT
goto MENU


:ROOT
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.获取Root
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. Root方案: 内核漏洞临时Root(免解锁, 重启失效)
ECHO.
ECHO.-注意事项
ECHO. 本功能不刷入boot, 不修改系统分区, 仅在内核内存中获取临时Root
ECHO. 请开机并开启USB调试, 建议先运行"环境体检"确认系统在基线内
ECHO. 提权固定只尝试一次. 失败后禁止连续刷点, 请等手机稳定再手动重试
ECHO. 获取成功后不要拔线重启; 切换USB/无线调试或重启手机会使Root失效
ECHO.
ECHO.1.开始获取Root   2.仅检查Root状态   3.返回主菜单
ECHO.
call input choice [1][2]#[3]
ECHO.
if "%choice%"=="3" goto MENU
if "%choice%"=="2" goto ROOT-STATUS
if not "%choice%"=="1" goto ROOT
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
ECHO.读取设备信息...& call info adb
if /i not "%info__adb__product%"=="%product%" goto ROOT-WRONG
ECHOC {%c_i%}设备代号: %info__adb__product%    安卓版本: %info__adb__androidver%{%c_i%}{\n}
ECHO.
ECHOC {%c_h%}按任意键开始获取Root...{%c_i%}{\n}& pause>nul
start framework logviewer start %logfile%
ECHO.正在校验负载并提权, 请勿操作手机...
call z40ext root
set "rootrc=%errorlevel%"
if not "%rootrc%"=="0" goto ROOT-FAIL
ECHO.验证Root状态...& call z40ext verify
if errorlevel 1 goto ROOT-VERIFY-FAIL
call framework logviewer end
ECHO.
ECHOC {%c_s%}完成. Root已就绪(临时Root, 重启后失效). {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU
:ROOT-STATUS
call z40ext verify
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU
:ROOT-WRONG
ECHOC {%c_e%}型号错误. 当前机型%info__adb__product%与工具箱型号%product%不一致.{%c_i%}{\n}
ECHOC {%c_we%}为保证设备安全, 已阻止继续获取Root.{%c_i%}{\n}
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU
:ROOT-FAIL
call framework logviewer end
ECHOC {%c_e%}获取Root失败.{%c_i%}{\n}
ECHOC {%c_we%}请保持手机稳定, 不要连续重试; 等待1-2分钟后回本页手动再试一次.{%c_i%}{\n}
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU
:ROOT-VERIFY-FAIL
call framework logviewer end
ECHOC {%c_e%}提权命令已执行, 但Root状态校验未通过.{%c_i%}{\n}
ECHOC {%c_we%}请运行 5.环境体检 查看具体失败项. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU


:HIDE
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.环境隐藏
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 隐藏模块: temproot_hide (独立守护 + 配置热加载)
ECHO.
ECHO.-注意事项
ECHO. 本功能依赖临时Root与temproot_hide模块, 请先获取Root
ECHO. 隐藏只作用于非白名单应用; 管理器、Root守护与授权应用保持可见
ECHO. 修改配置后约1秒自动热生效, 不需要重启手机
ECHO. 关闭隐藏或移除白名单前, 请确认仍能正常打开需要的应用
ECHO.
call z40ext hide-status
ECHO.
ECHO.1.开启/关闭环境隐藏   2.隐藏项目开关
ECHO.3.管理白名单应用       4.隐藏配置详情
ECHO.5.查看隐藏日志         6.重启隐藏服务
ECHO.7.恢复默认配置         A.返回主菜单
ECHO.
call input choice [1][2][3][4][5][6][7]#[A]
if "%choice%"=="1" goto HIDE-TOGGLE
if "%choice%"=="2" goto HIDE-ITEMS
if "%choice%"=="3" goto HIDE-SKIP
if "%choice%"=="4" goto HIDE-SHOW
if "%choice%"=="5" goto HIDE-LOG
if "%choice%"=="6" goto HIDE-RESTART
if "%choice%"=="7" goto HIDE-RESET
if "%choice%"=="A" goto MENU
goto HIDE
:HIDE-TOGGLE
set "retlabel=HIDE"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.开启/关闭环境隐藏
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 即将切换环境隐藏总开关, 约1秒热生效.
ECHO. 当前状态在上一页"隐藏开关"一行显示.
ECHO.
ECHOC {%c_h%}按任意键继续, 或关闭窗口取消...{%c_i%}{\n}& pause>nul
call z40ext hide-toggle enabled
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:HIDE-ITEMS
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.隐藏项目开关
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 隐藏总开关关闭时, 以下单项开关不会生效
ECHO. 建议保持三项全部开启; 如遇某应用异常可单独排查
ECHO.
call z40ext hide-items
ECHO.
ECHO.1.su挂载(overlay)  2.SELinux状态
ECHO.3.临时目录文件      A.返回
ECHO.
call input choice [1][2][3]#[A]
if "%choice%"=="1" set "hidekey=hide_overlay"& goto HIDE-ITEM-DO
if "%choice%"=="2" set "hidekey=hide_selinux"& goto HIDE-ITEM-DO
if "%choice%"=="3" set "hidekey=hide_tmp"& goto HIDE-ITEM-DO
if "%choice%"=="A" goto HIDE
goto HIDE-ITEMS
:HIDE-ITEM-DO
set "retlabel=HIDE-ITEMS"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.切换隐藏项目
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 即将切换: %hidekey% (约1秒热生效)
ECHO.
ECHOC {%c_h%}按任意键继续...{%c_i%}{\n}& pause>nul
call z40ext hide-toggle %hidekey%
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:HIDE-SKIP
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.管理白名单应用
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 白名单内的应用会看到真实Root环境; 适合拒绝启动或需要登录的软件
ECHO. org.temproot.manager 为内置白名单, 固定生效且不可移除
ECHO. 支持一次输入多个包名, 用逗号分隔, 例如:
ECHO. com.tencent.mm,com.eg.android.AlipayGphone
ECHO.
call z40ext hide-skip-list
ECHO.
ECHO.1.添加白名单应用   2.移除白名单应用   A.返回
ECHO.
call input choice [1][2]#[A]
if "%choice%"=="A" goto HIDE
if "%choice%"=="1" goto HIDE-SKIP-ADD
if "%choice%"=="2" goto HIDE-SKIP-REMOVE
goto HIDE-SKIP
:HIDE-SKIP-ADD
ECHO.
set "pkgs="
set /p "pkgs=请输入要加入白名单的包名(多个用逗号分隔): "
if not defined pkgs goto HIDE-SKIP
set "retlabel=HIDE-SKIP"
call z40ext hide-skip-add "%pkgs%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:HIDE-SKIP-REMOVE
ECHO.
set "pkg="
set /p "pkg=请输入要移出白名单的包名: "
if not defined pkg goto HIDE-SKIP
set "retlabel=HIDE-SKIP"
call z40ext hide-skip-remove "%pkg%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:HIDE-SHOW
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.隐藏配置详情
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
call z40ext hide-show
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto HIDE
:HIDE-LOG
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.隐藏日志(最近60行)
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
call z40ext hide-log
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto HIDE
:HIDE-RESTART
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.重启隐藏服务
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 重启过程中环境隐藏会短暂失效约1-2秒, 不要在此期间启动检测软件
ECHO. 重启只影响 temproot_hide 守护, 不会影响 rootd/watchdog/moduled
ECHO.
ECHO.1.确认重启   2.取消
ECHO.
call input choice [1]#[2]
if not "%choice%"=="1" goto HIDE
set "retlabel=HIDE"
call z40ext hide-restart
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:HIDE-RESET
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.恢复默认配置
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 将隐藏总开关与三项隐藏全部恢复为开启, 白名单恢复为仅内置管理器
ECHO. 该操作会覆盖当前白名单应用, 请确认后继续
ECHO.
ECHO.1.确认恢复默认   2.取消
ECHO.
call input choice [1]#[2]
if not "%choice%"=="1" goto HIDE
set "retlabel=HIDE"
call z40ext hide-reset
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:MODULES
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.模块管理
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 模块目录: /data/adb/modules; 核心模块 temproot_hide/moduled_runtime 禁止操作
ECHO. 受管模块支持热启用/禁用/重启; 旧式脚本模块下次获取Root生效
ECHO. 安装模块前请确认来源可信, 工具箱只做格式检查, 不保证模块本身安全
ECHO. 卸载旧式模块后, 仍在运行的旧脚本需重新获取Root或重启手机才会退出
ECHO.
call z40ext mod-list
ECHO.
ECHO.1.启用/禁用模块   2.重启模块
ECHO.3.安装模块(zip)   4.卸载模块
ECHO.5.查看模块日志    A.返回主菜单
ECHO.
call input choice [1][2][3][4][5]#[A]
if "%choice%"=="1" goto MOD-TOGGLE
if "%choice%"=="2" goto MOD-RESTART
if "%choice%"=="3" goto MOD-INSTALL
if "%choice%"=="4" goto MOD-UNINSTALL
if "%choice%"=="5" goto MOD-LOG
if "%choice%"=="A" goto MENU
goto MODULES
:MOD-TOGGLE
ECHO.
set "modid="
set /p "modid=请输入要启用/禁用的模块ID(例如 demo_hello): "
if not defined modid goto MODULES
set "retlabel=MODULES"
call z40ext mod-toggle "%modid%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:MOD-RESTART
ECHO.
set "modid="
set /p "modid=请输入要重启的受管模块ID: "
if not defined modid goto MODULES
set "retlabel=MODULES"
call z40ext mod-restart "%modid%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:MOD-LOG
ECHO.
set "modid="
set /p "modid=请输入要查看日志的模块ID: "
if not defined modid goto MODULES
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.模块日志
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
call z40ext mod-log "%modid%"
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MODULES
:MOD-INSTALL
set "retlabel=MODULES"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.安装模块
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 请选择标准模块zip(根目录或单层目录内含module.prop)
ECHO. 只会安装到 /data/adb/modules/<模块id>, 已存在同ID模块时拒绝覆盖
ECHO. 受管模块安装后自动载入moduled; 旧式模块下次获取Root生效
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
ECHO.请选择模块zip压缩包...
call sel file s %framework_workspace% [zip]
ECHO.正在校验并安装模块, 请勿关闭窗口...
call z40ext mod-install "%sel__file_path%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:MOD-UNINSTALL
ECHO.
set "modid="
set /p "modid=请输入要卸载的模块ID: "
if not defined modid goto MODULES
ECHO.确认卸载模块 %modid% 吗? 核心模块会被拒绝.
ECHO.1.确认卸载   2.取消
call input choice [1]#[2]
if not "%choice%"=="1" goto MODULES
set "retlabel=MODULES"
call z40ext mod-uninstall "%modid%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:MANAGER
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.管理面板
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 管理面板: org.temproot.manager v2.8
ECHO.
ECHO.-注意事项
ECHO. 安装/更新管理面板会校验并推送当前负载, 再安装res目录中的管理器APK
ECHO. 管理器负责手机端的Root授权、应用列表与环境隐藏状态查看
ECHO. 请优先在管理器界面内修改Root授权, 不要手工编辑rootd.allow
ECHO.
call z40ext manager-info
ECHO.
ECHO.1.安装/更新管理面板(含负载校验)
ECHO.2.仅校验/推送负载(不安装管理器)
ECHO.3.打开手机上的管理器
ECHO.A.返回主菜单
ECHO.
call input choice [1][2][3]#[A]
if "%choice%"=="1" goto MANAGER-DEPLOY
if "%choice%"=="2" goto MANAGER-DEPLOY-ONLY
if "%choice%"=="3" goto MANAGER-OPEN
if "%choice%"=="A" goto MENU
goto MANAGER
:MANAGER-DEPLOY
set "retlabel=MANAGER"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.安装/更新管理面板
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 将先校验并推送负载, 然后安装/更新管理器v2.8(保留数据)
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
start framework logviewer start %logfile%
ECHO.正在校验负载并安装管理器, 请勿操作手机...
call z40ext deploy-manager
set "rc=%errorlevel%"
call framework logviewer end
if not "%rc%"=="0" goto OP-FAIL
goto OP-DONE
:MANAGER-DEPLOY-ONLY
set "retlabel=MANAGER"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.校验/推送负载
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 仅校验并推送负载文件, 不安装管理器, 不执行提权
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
start framework logviewer start %logfile%
call z40ext deploy
set "rc=%errorlevel%"
call framework logviewer end
if not "%rc%"=="0" goto OP-FAIL
goto OP-DONE
:MANAGER-OPEN
set "retlabel=MANAGER"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.打开管理器
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
call z40ext manager-open
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:DOCTOR
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.环境体检
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 本功能只读检查: 负载完整性、机型/内核/OTA基线、Root守护、模块与隐藏状态
ECHO. 不会修改设备或配置; 体检结果可用于排查提权与环境隐藏问题
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
ECHO.
call z40ext doctor
set "rc=%errorlevel%"
ECHO.
if not "%rc%"=="0" goto DOCTOR-WARN
ECHOC {%c_s%}体检通过, 未发现失败项. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU
:DOCTOR-WARN
ECHOC {%c_we%}体检发现异常项, 请查看上方诊断信息. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU


:SAFE
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.安全维护
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 本功能关闭rootd调试日志, 清理残留测试进程, 截断超限日志并刷新模块运行时
ECHO. 不会结束rootd4/watchdog/moduled/temproot-hide核心守护
ECHO. 不会修改系统分区, 模块配置与Root授权
ECHO.
ECHO.1.开始安全维护   2.返回主菜单
ECHO.
call input choice [1]#[2]
if not "%choice%"=="1" goto MENU
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.安全维护
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
set "retlabel=MENU"
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext safe
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:BACKUP
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.备份恢复配置
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 配置备份包含隐藏配置、Root授权表与备份说明, 保存在res\机型\bak目录
ECHO. 恢复配置会覆盖隐藏配置与Root授权表, 请确认备份来源可信
ECHO. 状态快照与OTA守卫为只读检查, 不会修改设备
ECHO.
ECHO.1.备份当前配置
ECHO.2.恢复配置(从备份文件夹选择)
ECHO.3.保存状态快照
ECHO.4.对比状态快照
ECHO.5.OTA守卫检查
ECHO.A.返回主菜单
ECHO.
call input choice [1][2][3][4][5]#[A]
if "%choice%"=="1" goto BACKUP-DO
if "%choice%"=="2" goto RESTORE
if "%choice%"=="3" goto SNAPSHOT
if "%choice%"=="4" goto SNAPSHOT-DIFF
if "%choice%"=="5" goto OTAGUARD
if "%choice%"=="A" goto MENU
goto BACKUP
:BACKUP-DO
set "retlabel=BACKUP"
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext config-backup
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:RESTORE
set "retlabel=BACKUP"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.恢复配置
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 请选择之前备份的 config_日期时间 文件夹
ECHO. 恢复前会把当前配置另存为 pre_restore_时间_* 文件, 便于回退
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
ECHO.请选择配置备份文件夹...
call sel folder s %framework_workspace%\res\%product%\bak
ECHO.
ECHO.已选择: %sel__folder_path%
ECHO.1.确认恢复   2.取消
call input choice [1]#[2]
if not "%choice%"=="1" goto BACKUP
call z40ext config-restore "%sel__folder_path%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:SNAPSHOT
set "retlabel=BACKUP"
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext snapshot
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:SNAPSHOT-DIFF
set "retlabel=BACKUP"
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext snapshot-diff
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:OTAGUARD
set "retlabel=BACKUP"
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext ota-guard
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:FORENSICS
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.抓取诊断日志
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 本功能采集只读诊断信息并打包到bin\forensics目录, 不上传任何服务器
ECHO. 诊断包包含设备状态/内核/Root守护/隐藏配置/模块列表/日志尾部
ECHO. 日志中可能包含应用包名与UID, 分享前请自行确认
ECHO.
ECHO.1.抓取诊断日志包   2.打开诊断包文件夹   A.返回主菜单
ECHO.
call input choice [1][2]#[A]
if "%choice%"=="1" goto FORENSICS-DO
if "%choice%"=="2" goto FORENSICS-OPEN
if "%choice%"=="A" goto MENU
goto FORENSICS
:FORENSICS-DO
set "retlabel=FORENSICS"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.抓取诊断日志
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext forensics
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:FORENSICS-OPEN
call open folder %framework_workspace%\forensics
goto FORENSICS


:WIRELESS
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.无线调试(USB/无线模式)
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 本功能使用便携ADB, 支持USB数据线与同一Wi-Fi下的无线调试
ECHO. 开启无线调试(tcpip)或恢复USB模式会重启手机adbd
ECHO. 实测这会使当前临时Root守护退出, 切换后需重新运行"获取Root"
ECHO. 无线调试要求手机与电脑在同一局域网; Android 11+配对需配对端口和配对码
ECHO.
ECHO.1.检查ADB连接
ECHO.2.开启无线调试(tcpip 5555, 需USB连接)
ECHO.3.连接无线设备
ECHO.4.配对无线调试(Android 11+)
ECHO.5.断开无线连接
ECHO.6.恢复USB模式
ECHO.A.返回主菜单
ECHO.
call input choice [1][2][3][4][5][6]#[A]
if "%choice%"=="1" goto WIFI-CC
if "%choice%"=="2" goto WIFI-TCPIP
if "%choice%"=="3" goto WIFI-CONNECT
if "%choice%"=="4" goto WIFI-PAIR
if "%choice%"=="5" goto WIFI-DISCONNECT
if "%choice%"=="6" goto WIFI-USB
if "%choice%"=="A" goto MENU
goto WIRELESS
:WIFI-CC
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.检查ADB连接
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
call z40ext devices
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto WIRELESS
:WIFI-TCPIP
set "retlabel=WIRELESS"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.开启无线调试
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 需要先用USB连接手机; 开启后会自动连接 手机IP:5555
ECHO. 实测切换ADB模式会使临时Root守护退出, 需要重新运行"获取Root"
ECHO. 如手机未连Wi-Fi会自动失败, 请先连Wi-Fi后再试
ECHO.
ECHO.1.确认开启   2.取消
ECHO.
call input choice [1]#[2]
if not "%choice%"=="1" goto WIRELESS
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext tcpip 5555
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:WIFI-CONNECT
set "retlabel=WIRELESS"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.连接无线设备
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 请输入手机无线调试页面显示的 IP 或 IP:端口(回车默认端口5555)
ECHO.
set "addr="
set /p "addr=请输入无线地址: "
if not defined addr goto WIRELESS
call z40ext connect "%addr%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:WIFI-PAIR
set "retlabel=WIRELESS"
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.配对无线调试
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 在手机 无线调试->使用配对码配对设备 中查看 IP、配对端口和6位配对码
ECHO.
set "ip="
set /p "ip=请输入手机IP: "
if not defined ip goto WIRELESS
set "pport="
set /p "pport=请输入配对端口: "
if not defined pport goto WIRELESS
set "pcode="
set /p "pcode=请输入6位配对码: "
if not defined pcode goto WIRELESS
call z40ext pair "%ip%" "%pport%" "%pcode%"
if errorlevel 1 goto OP-FAIL
goto OP-DONE
:WIFI-DISCONNECT
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.断开无线连接
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. 请输入要断开的 IP:端口; 直接回车则断开全部无线连接
ECHO.
set "addr="
set /p "addr=无线地址(可留空): "
if defined addr (call z40ext disconnect "%addr%") else (call z40ext disconnect)
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto WIRELESS
:WIFI-USB
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.恢复USB模式
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 将执行 adb usb 重启adbd; 临时Root守护可能退出, 之后需重新获取Root
ECHO.
ECHO.1.确认恢复   2.取消
ECHO.
call input choice [1]#[2]
if not "%choice%"=="1" goto WIRELESS
set "retlabel=WIRELESS"
call z40ext usb
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:INSTALLAPK
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.安装APK
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 通过ADB安装到手机, 使用覆盖安装(-r)保留应用数据
ECHO. 请选择路径中不含空格/英文括号的apk文件
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
ECHO.请选择要安装的APK文件...
call sel file s %framework_workspace% [apk]
ECHO.正在安装APK, 请勿断开数据线...
call z40ext install-apk "%sel__file_path%"
ECHO.
if errorlevel 1 goto INSTALLAPK-FAIL
ECHOC {%c_s%}完成. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU
:INSTALLAPK-FAIL
ECHOC {%c_e%}安装失败. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU


:SCRCPY
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.adb投屏
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 将启动scrcpy窗口显示手机画面, 支持鼠标键盘操作手机
ECHO. 投屏使用便携scrcpy, 画面音频默认关闭; 请保持USB或无线ADB连接
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
ECHO.正在启动adb投屏...
call scrcpy Z40pro工具箱-adb投屏
ECHO.
ECHO.已启动投屏窗口. 如未出现请查看 bin\log\scrcpy.log
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU


:SCREENSHOT
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.截图到电脑
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO.-注意事项
ECHO. 截图保存到 bin\res\机型\screenshots 目录(不是保存到手机相册)
ECHO. 截图时会短暂写入 /sdcard/z40pro_shot_tmp.png 并在完成后删除
ECHO.
set "retlabel=MENU"
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext screenshot
if errorlevel 1 goto OP-FAIL
goto OP-DONE


:LOGS
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.实时日志
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]
ECHO. 当前工具箱日志: %logfile%
ECHO.
ECHO.1.打开实时日志监控窗口
ECHO.2.抓取手机logcat到日志文件
ECHO.3.打开工具箱日志文件夹
ECHO.A.返回主菜单
ECHO.
call input choice [1][2][3]#[A]
if "%choice%"=="1" goto LOGS-VIEW
if "%choice%"=="2" goto LOGS-LOGCAT
if "%choice%"=="3" goto LOGS-OPEN
if "%choice%"=="A" goto MENU
goto LOGS
:LOGS-VIEW
if "%logfile%"=="nul" goto LOGS-NOLOG
start framework logviewer start %logfile%
ECHO.已打开实时日志窗口. 关闭日志窗口不会影响主脚本.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto LOGS
:LOGS-NOLOG
ECHO.当前日志功能已关闭, 无法打开实时日志窗口.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto LOGS
:LOGS-LOGCAT
ECHO.
ECHOC {%c_h%}请开机连接电脑, 并开启USB调试...{%c_i%}{\n}& call chkdev system rechk 1
call z40ext logcat
if errorlevel 1 goto OP-FAIL-LOGS
ECHO.
ECHOC {%c_s%}完成. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto LOGS
:OP-FAIL-LOGS
ECHOC {%c_e%}操作未完成. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto LOGS
:LOGS-OPEN
call open folder %framework_workspace%\log
goto LOGS


:CONSOLE
CLS
ECHOC {%c_a%}=--------------------------------------------------------------------={%c_i%}{\n}
ECHO.
ECHO.                           Z40pro工具箱-命令行
ECHO.
ECHOC {%c_a%}=--------------------------------------------------------------------={%c_i%}{\n}
ECHO.
ECHOC {%c_a%} 已配置ADB环境. 请输入命令, 按Enter执行. 下面是一些预置命令.{%c_i%}{\n}
ECHO.
ECHOC {%c_a%} cc{%c_i%}  检查ADB连接      {%c_a%}sh{%c_i%} 进入ADB Shell   {%c_a%}su{%c_i%} 进入Root Shell{%c_i%}{\n}
ECHOC {%c_a%} cfg{%c_i%} 显示配置信息     {%c_a%}kil{%c_i%} 结束ADB进程   {%c_a%}mmc{%c_i%} 启动设备管理器{%c_i%}{\n}
ECHOC {%c_a%} cls{%c_i%} 清空屏幕         {%c_a%}back{%c_i%} 返回主菜单{%c_i%}{\n}
ECHO.
:CONSOLE-CONTINUE
ECHOC {%c_a%}=--------------------------------------------------------------------={%c_i%}{\n}
ECHOC {%c_a%}[命令]{%c_i%} & call strtofile.exe %framework_workspace%\tmp\cmd.bat
set "cmd="
for /f "usebackq delims=" %%a in ("%framework_workspace%\tmp\cmd.bat") do if not defined cmd set "cmd=%%a"
if not defined cmd ECHOC {%c_e%}                                                        [没有输入命令]{%c_i%}{\n}& goto CONSOLE-CONTINUE
if /i "%cmd%"=="back" goto MENU
if /i "%cmd%"=="exit" goto MENU
if /i "%cmd%"=="cls" goto CONSOLE
if /i "%cmd%"=="cc" goto CONSOLE-CC
if /i "%cmd%"=="sh" goto CONSOLE-SH
if /i "%cmd%"=="su" goto CONSOLE-SU
if /i "%cmd%"=="mmc" goto CONSOLE-MMC
if /i "%cmd%"=="kil" goto CONSOLE-KIL
if /i "%cmd%"=="cfg" goto CONSOLE-CFG
call "%framework_workspace%\tmp\cmd.bat" || ECHOC {%c_e%}                                                          [好像出错了]{%c_i%}{\n}
goto CONSOLE-CONTINUE
:CONSOLE-CC
ECHO.检查ADB连接...& adb.exe devices | findstr /v "attached"
goto CONSOLE-CONTINUE
:CONSOLE-SH
adb.exe shell
goto CONSOLE-CONTINUE
:CONSOLE-SU
adb.exe shell su
goto CONSOLE-CONTINUE
:CONSOLE-MMC
tasklist | find "mmc.exe" 1>nul 2>nul && ECHOC {%c_s%}设备管理器已在运行!{%c_i%}{\n}&& goto CONSOLE-CONTINUE
start %windir%\system32\devmgmt.msc & goto CONSOLE-CONTINUE
:CONSOLE-KIL
tasklist | find "adb.exe" 1>nul 2>nul && taskkill /f /im adb.exe 1>nul
tasklist | find "adb.exe" 1>nul 2>nul || ECHO.ADB进程已结束.
goto CONSOLE-CONTINUE
:CONSOLE-CFG
ECHOC {%c_i%}固定配置:{%c_we%}{\n}& @ECHO ON & prompt $_& call %framework_workspace%\conf\fixed|findstr "set" & prompt & @ECHO OFF
ECHOC {%c_i%}用户配置:{%c_we%}{\n}& @ECHO ON & prompt $_& call %framework_workspace%\conf\user|findstr "set" & prompt & @ECHO OFF
ECHOC {%c_i%}工作目录: %framework_workspace%{%c_i%}{\n}
goto CONSOLE-CONTINUE


:SELDEV
type conf\dev.csv | find /v "[product]" | find "[" | find /N "]" 1>%tmpdir%\dev.txt
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.选择\更换机型
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.当前工具箱仅适配 NX701J (Z40Pro / Axon40Ultra), 其他机型请勿使用.
ECHO.
for /f "tokens=1,3,4 delims=[]," %%a in (%tmpdir%\dev.txt) do (ECHO.[%%a] %%c  %%b& ECHO.)
ECHO.
call input choice [1]#[1]
if "%choice%"=="" goto SELDEV
find "[%choice%][" "%tmpdir%\dev.txt" 1>nul 2>nul || goto SELDEV
ECHO.切换机型中. 请勿关闭窗口...
for /f "tokens=2 delims=[]," %%a in ('type %tmpdir%\dev.txt ^| find "[%choice%]["') do set product=%%a
call framework conf user.bat product %product%
call conf\dev-%product%.bat
goto MENU


:THEME
CLS
ECHOC {%c_a%}=--------------------------------------------------------------------={%c_i%}{\n}
ECHO.
ECHO.更改脚本主题
ECHO.
ECHOC {%c_a%}=--------------------------------------------------------------------={%c_i%}{\n}
ECHO.
ECHO.
ECHO.注意: 请勿在脚本运行时更换主题. 主题更换后重新打开脚本生效.
ECHO.
ECHO.
ECHO.1.默认
ECHO.2.经典
ECHO.3.乌班图
ECHO.4.抖音黑客
ECHO.5.流金
ECHO.6.DOS
ECHO.7.过年好
ECHO.
call input choice [1][2][3][4][5][6][7]
if "%choice%"=="1" set target=default
if "%choice%"=="2" set target=classic
if "%choice%"=="3" set target=ubuntu
if "%choice%"=="4" set target=douyinhacker
if "%choice%"=="5" set target=gold
if "%choice%"=="6" set target=dos
if "%choice%"=="7" set target=ChineseNewYear
call framework theme %target%
echo.@ECHO OFF>%tmpdir%\theme.bat
echo.mode con cols=50 lines=17 >>%tmpdir%\theme.bat
echo.cd ..>>%tmpdir%\theme.bat
echo.set path=%framework_workspace%;%framework_workspace%\tool\Windows;%framework_workspace%\tool\Android;%path% >>%tmpdir%\theme.bat
echo.COLOR %c_i% >>%tmpdir%\theme.bat
echo.TITLE 主题预览: %target% >>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_i%}普通信息{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_w%}警告信息{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_e%}错误信息{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_s%}成功信息{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_h%}手动操作提示{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_a%}强调色{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.ECHOC {%c_we%}弱化色{%c_i%}{\n}>>%tmpdir%\theme.bat
echo.ECHO. >>%tmpdir%\theme.bat
echo.pause^>nul>>%tmpdir%\theme.bat
echo.EXIT>>%tmpdir%\theme.bat
call framework theme
start %tmpdir%\theme.bat
ECHO.
ECHO.已加载预览. 是否使用该主题
ECHO.1.使用   2.不使用
call input choice #[1][2]
if "%choice%"=="1" call framework conf user.bat framework_theme %target%& ECHOC {%c_i%}已更换主题, 重新打开脚本生效. {%c_h%}按任意键关闭脚本...{%c_i%}{\n}& call log %logger% I 更换主题为%target%& pause>nul & EXIT
if "%choice%"=="2" goto THEME


:HELP
call open txt ..\使用说明.txt
goto MENU


:ABOUT
CLS
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO.关于Z40pro工具箱
ECHO.
ECHO.=--------------------------------------------------------------------=
ECHO.
ECHO. [%model%]   %cpu%
ECHO.
ECHO. Z40pro工具箱 %prog_ver%
ECHO. 适用机型: NX701J (Z40Pro / Axon40Ultra), 基于内核漏洞临时Root方案
ECHO.
ECHO.-功能列表
ECHO. 临时Root / 环境隐藏 / 模块管理 / 管理器安装 / 环境体检 / 安全维护
ECHO. 配置备份恢复 / 诊断日志 / USB与无线调试 / 安装APK / adb投屏 / 截图 / 命令行
ECHO.
ECHO.-声明
ECHO. 本工具箱仅供个人学习与已授权设备维护使用, 永久免费, 禁止倒卖
ECHO. 界面语言与交互框架参考中兴家族工具箱(BFF, gitee.com/mouzei/bff)
ECHO. 本工具箱不含解锁BL、刷机、写分区等高危功能
ECHO.
ECHOC {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto MENU


:OPENBAK
call open folder res\%product%\bak
goto MENU


:OP-DONE
ECHO.
ECHOC {%c_s%}完成. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto %retlabel%


:OP-FAIL
ECHO.
ECHOC {%c_e%}操作未完成. {%c_h%}按任意键返回...{%c_i%}{\n}& pause>nul& goto %retlabel%


:FATAL
ECHO. & if exist tool\Windows\ECHOC.exe (tool\Windows\ECHOC {%c_e%}抱歉, 脚本遇到问题, 无法继续运行. 请查看日志. {%c_h%}按任意键退出...{%c_i%}{\n}& pause>nul & EXIT) else (ECHO.抱歉, 脚本遇到问题, 无法继续运行. 按任意键退出...& pause>nul & EXIT)