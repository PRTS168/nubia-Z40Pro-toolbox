::Z40pro工具箱 界面框架(参考 BFF 1.5 的中兴家族工具箱框架)
::call framework startpre
::                theme        主题名
::                conf         配置文件名         变量名        变量值
::                logviewer    start 日志文件 / end

@ECHO OFF
set args1=%1& set args2=%2& set args3=%3& set args4=%4& set args5=%5& set args6=%6& set args7=%7& set args8=%8& set args9=%9
goto %args1%


:CONF
SETLOCAL
set logger=framework.bat-conf
call log %logger% I 将向conf\%args2%写入%args3%.值为%args4%
if not exist conf\%args2% echo.>conf\%args2%
find "set %args3%=" "conf\%args2%" 1>nul 2>nul || echo.set %args3%=%args4%|findstr "set" 1>>conf\%args2%&& goto CONF-DONE
type conf\%args2% | find "set " | find /v "set %args3%=" 1>%tmpdir%\output.txt
echo.set %args3%=%args4%|findstr "set" 1>>%tmpdir%\output.txt
move /Y %tmpdir%\output.txt conf\%args2% 1>nul || ECHOC {%c_e%}移动%tmpdir%\output.txt到conf\%args2%失败{%c_i%}{\n}&& call log %logger% F 移动%tmpdir%\output.txt到conf\%args2%失败&& goto FATAL
:CONF-DONE
ENDLOCAL
goto :eof


:THEME
set c_i=0F& set c_w=0E& set c_e=0C& set c_s=0A& set c_h=0D
if "%args2%"=="" set args2=%framework_theme%
if "%args2%"=="default" set c_i=0F& set c_w=0E& set c_e=0C& set c_s=0A& set c_h=0D& set c_a=0E& set c_we=07
if "%args2%"=="douyinhacker" set c_i=0A& set c_w=0E& set c_e=0C& set c_s=0F& set c_h=0D& set c_a=0E& set c_we=07
if "%args2%"=="ubuntu" set c_i=5F& set c_w=5E& set c_e=5C& set c_s=5A& set c_h=59& set c_a=5E& set c_we=5F
if "%args2%"=="classic" set c_i=3F& set c_w=3E& set c_e=3C& set c_s=3A& set c_h=3D& set c_a=3E& set c_we=3F
if "%args2%"=="gold" set c_i=8E& set c_w=E0& set c_e=CF& set c_s=A0& set c_h=6F& set c_a=8E& set c_we=8E
if "%args2%"=="dos" set c_i=1F& set c_w=1E& set c_e=1C& set c_s=A0& set c_h=80& set c_a=1E& set c_we=1F
if "%args2%"=="ChineseNewYear" set c_i=CF& set c_w=6F& set c_e=0F& set c_s=C0& set c_h=7C& set c_a=6F& set c_we=CF
goto :eof


:LOGVIEWER
if "%args2%"=="end" taskkill /f /im busybox-bfflogviewer.exe 1>nul 2>nul & goto :eof
@ECHO OFF
COLOR 0F
TITLE Z40pro工具箱-实时日志监控 [本窗口只监控日志, 不参与脚本运行]
ECHO.
ECHO.当前日志文件: %logfile%
ECHO.
call tool\Windows\resizecmdwindow.exe -l 0 -r 70 -t 0 -b 20 -w 500 -h 800
tool\Windows\busybox-bfflogviewer.exe tail -f %args3%
EXIT


:STARTPRE
if exist tool\logo.txt type tool\logo.txt
ECHO.正在准备启动...
set path=%path%;%windir%\Sysnative
for /f "tokens=2 delims=() " %%a in ('echo." %cd% "') do (if not "%%a"=="%cd%" ECHO.工具箱路径中不允许有空格或英文括号& goto FATAL)
set framework_workspace=%cd%
set path=%framework_workspace%;%framework_workspace%\tool\Windows;%path%
if not exist tool\Windows\ECHOC.exe ECHOC {%c_e%}找不到ECHOC.exe{%c_i%}{\n}& goto FATAL
ECHOC | find "Usage" 1>nul 2>nul || ECHOC {%c_e%}ECHOC.exe无法运行{%c_i%}{\n}&& goto FATAL
if not exist tool\Windows\gettime.exe ECHOC {%c_e%}找不到gettime.exe{%c_i%}{\n}& goto FATAL
gettime.exe | find "." 1>nul 2>nul || ECHOC {%c_e%}gettime.exe无法运行{%c_i%}{\n}&& goto FATAL
if not exist tmp md tmp 1>nul || ECHOC {%c_e%}创建tmp文件夹失败{%c_i%}{\n}&& goto FATAL
if not "%framework_multitmpdir%"=="y" set framework_multitmpdir=n& set tmpdir=%framework_workspace%\tmp
if "%framework_multitmpdir%"=="y" (for /f %%a in ('gettime.exe ^| find "."') do set tmpdir=%framework_workspace%\tmp\%%a)
if not exist %tmpdir% md %tmpdir% 1>nul || ECHOC {%c_e%}创建%tmpdir%文件夹失败{%c_i%}{\n}&& goto FATAL
if not exist log.bat ECHOC {%c_e%}找不到log.bat{%c_i%}{\n}& goto FATAL
if "%framework_log%"=="n" set logfile=nul& set logger=CLOSED
if "%framework_log%"=="n" goto STARTPRE-2
if not exist log md log 1>nul || ECHOC {%c_e%}创建log文件夹失败{%c_i%}{\n}&& goto FATAL
for /f %%a in ('gettime.exe ^| find "."') do set logfile=%framework_workspace%\log\%%a.log
set logger=UNKNOWN
SETLOCAL
set logger=framework.bat-startpre
call log %logger% I 系统信息:%processor_architecture%.%winver%.工作目录:%framework_workspace%
if "%framework_lognum%"=="" set framework_lognum=6
for /f %%a in ('dir /B log ^| find /C ".log"') do (if %%a LEQ %framework_lognum% goto STARTPRE-2)
for /f "tokens=1 delims=[]" %%a in ('dir /B log ^| find /N ".log"') do set /a var=%%a-%framework_lognum%
:STARTPRE-1
dir /B log | find /N ".log" | find "[%var%]" 1>nul 2>nul || goto STARTPRE-2
for /f "tokens=2 delims=[]" %%a in ('dir /B log ^| find /N ".log" ^| find "[%var%]"') do del log\%%a 1>nul
set /a var+=-1& goto STARTPRE-1
:STARTPRE-2
set psok=n
where powershell.exe >nul 2>nul && set psok=y
if not "%psok%"=="y" where pwsh.exe >nul 2>nul && set psok=y
if not "%psok%"=="y" ECHOC {%c_e%}找不到PowerShell. 请确认系统已安装Windows PowerShell或PowerShell 7.{%c_i%}{\n}& call log %logger% F 找不到PowerShell& goto FATAL
for %%f in (input.bat open.bat sel.bat chkdev.bat info.bat ztetoolbox.bat scrcpy.bat z40ext.bat pc_toolbox.ps1 pc_root.ps1 manifest.json) do if not exist %%f ECHOC {%c_e%}找不到%%f. 请检查工具是否完全解压, 脚本位置是否正确.{%c_i%}{\n}& call log %logger% F 找不到%%f& goto FATAL
for %%f in (ECHOC.exe gettime.exe strtofile.exe busybox.exe filedialog.exe adb.exe AdbWinApi.dll AdbWinUsbApi.dll Notepad3\Notepad3.exe scrcpy\scrcpy.exe resizecmdwindow.exe busybox-bfflogviewer.exe) do if not exist tool\Windows\%%f ECHOC {%c_e%}找不到tool\Windows\%%f. 请检查工具是否完全解压.{%c_i%}{\n}& call log %logger% F 找不到tool\Windows\%%f& goto FATAL
adb.exe start-server 1>>%logfile% 2>&1 || ECHO. && ECHOC {%c_e%}启动adb服务失败. 请退出其他占用ADB的软件.{%c_i%}{\n}&& call log %logger% F 启动adb服务失败&& goto FATAL
adb.exe devices | find "List of devices attached" 1>nul 2>nul || ECHOC {%c_e%}adb.exe无法运行{%c_i%}{\n}&& call log %logger% F adb.exe无法运行&& goto FATAL
call log %logger% I 启动准备工作完成
ENDLOCAL
goto :eof


:FATAL
ECHO. & if exist tool\Windows\ECHOC.exe (tool\Windows\ECHOC {%c_e%}抱歉, 脚本遇到问题, 无法继续运行. 请查看日志. {%c_h%}按任意键退出...{%c_i%}{\n}& pause>nul & EXIT) else (ECHO.抱歉, 脚本遇到问题, 无法继续运行. 按任意键退出...& pause>nul & EXIT)