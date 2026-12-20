::检查ADB设备连接, 保持中兴家族工具箱的提示语言
::call chkdev system [rechk] [等待秒数]

@ECHO OFF
set args1=%1& set args2=%2& set args3=%3
SETLOCAL
set mode=%args1%
set logger=chkdev.bat-%mode%
if "%args2%"=="rechk" (set rechk=y) else (set rechk=n)
if not "%args3%"=="" (set rechk_wait=%args3%) else (set rechk_wait=3)
if not "%mode%"=="system" ECHOC {%c_e%}当前工具箱仅支持检查系统ADB连接.{%c_i%}{\n}& goto FATAL
if "%systemroot%"=="" set systemroot=C:\Windows
call :chkadb
if "%rechk%"=="n" goto DONE
ECHO.%rechk_wait%秒后将再次检查, 请稍候...& TIMEOUT /T %rechk_wait% /NOBREAK>nul
call :chkadb
goto DONE


:chkadb
ECHOC {%c_i%}正在检查设备连接: 系统... {%c_i%}& call log %logger% I 正在检查设备连接:system
adb.exe start-server 1>>%logfile% 2>&1 || ECHO. && ECHOC {%c_e%}启动adb服务失败. 请退出其他占用ADB的软件. {%c_h%}按任意键重试...{%c_i%}{\n}&& call log %logger% E 启动adb服务失败&& pause>nul && goto chkadb
set trytimes=1
:chkadb-1
if %trytimes% GTR 30 ECHOC {%c_e%}未连接{%c_i%}{\n}& ECHOC {%c_h%}按任意键重试...{%c_i%}{\n}& call log %logger% E 设备未连接:system& pause>nul & goto chkadb
set num=0
for /f "skip=1 tokens=2" %%a in ('adb.exe devices 2^>nul') do if "%%a"=="device" set /a num+=1
if %num%==0 set /a trytimes+=1& TIMEOUT /T 1 /NOBREAK>nul& goto chkadb-1
if %num% GTR 1 ECHOC {%c_w%}检测到多台ADB设备, 后续操作将优先使用USB设备.{%c_i%}{\n}
ECHOC {%c_s%}已连接{%c_i%}{\n}& call log %logger% I 设备已连接:system
goto :eof


:DONE
ENDLOCAL & set chkdev__mode=%mode%
goto :eof


:FATAL
ECHO. & if exist tool\Windows\ECHOC.exe (tool\Windows\ECHOC {%c_e%}抱歉, 脚本遇到问题, 无法继续运行. 请查看日志. {%c_h%}按任意键退出...{%c_i%}{\n}& pause>nul & EXIT) else (ECHO.抱歉, 脚本遇到问题, 无法继续运行. 按任意键退出...& pause>nul & EXIT)