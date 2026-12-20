::call ztetoolbox confdevpre
::                edlsetactive  端口号      firehose完整路径(可选,不填不发送)
::                edlreadall    端口号      img存放文件夹                    firehose完整路径(可选,不填不发送)
::                chkproduct    读取的代号


@ECHO OFF
set var1=%1& set var2=%2& set var3=%3& set var4=%4& set var5=%5& set var6=%6& set var7=%7& set var8=%8& set var9=%9
goto %var1%




:CHKPRODUCT
SETLOCAL
set logger=ztetoolbox.bat-chkproduct
::接收变量
set product_read=%var2%
call log %logger% I 接收变量:product_read:%product_read%
:CHKPRODUCT-1
if "%product_read%"=="%product%" goto CHKPRODUCT-DONE
if "%product%"=="P855A01" (
    if "%product_read%"=="P855A02" goto CHKPRODUCT-DONE
    if "%product_read%"=="P855A21" goto CHKPRODUCT-DONE)
if "%product%"=="P875A02" (
    if "%product_read%"=="P875A12" goto CHKPRODUCT-DONE
    if "%product_read%"=="P875N02" goto CHKPRODUCT-DONE
    if "%product_read%"=="NX666J" goto CHKPRODUCT-DONE)
if "%product%"=="P725A12" (
    if "%product_read%"=="P725A02" goto CHKPRODUCT-DONE)
if "%product%"=="P768A02" (
    if "%product_read%"=="P768S01" goto CHKPRODUCT-DONE)
if "%product%"=="NX729J" (
    if "%product_read%"=="NX729J-UN" goto CHKPRODUCT-DONE)
if "%product%"=="PQ83A01" (
    if "%product_read%"=="NX769J" goto CHKPRODUCT-DONE)
call log %logger% W 型号不符:实际型号:%product_read%.已选型号:%product%
ECHOC {%c_w%}型号错误. 当前机型%product_read%与工具箱型号%product%不一致. 如果你确定机型无误, 请按任意键继续, 否则请不要继续.{%c_i%}{\n}
pause>nul
ENDLOCAL
goto :eof
:CHKPRODUCT-DONE
call log %logger% I 型号检查通过:实际型号:%product_read%.已选型号:%product%
ENDLOCAL
goto :eof


:EDLREADALL
SETLOCAL
set logger=ztetoolbox.bat-edlreadall
::接收变量
set port=%var2%& set imgpath=%var3%& set fh=%var4%
call log %logger% I 接收变量:port:%port%.imgpath:%imgpath%.fh:%fh%
:EDLREADALL-1
::检查img存放目录和firehose是否存在
if not exist %imgpath% ECHOC {%c_e%}找不到%imgpath%{%c_i%}{\n}& call log %logger% F 找不到%imgpath%& goto FATAL
if not "%fh%"=="" (if not exist %fh% ECHOC {%c_e%}找不到%fh%{%c_i%}{\n}& call log %logger% F 找不到%fh%& goto FATAL)
::如果端口号为auto或空则自动检查端口
if not "%port%"=="auto" (if not "%port%"=="" goto EDLREADALL-2)
call chkdev qcedl 1>nul
set port=%chkdev__port__qcedl%
:EDLREADALL-2
::发送引导
if not "%fh%"=="" call write qcedlsendfh %port% %fh%
::读取设备信息
call info qcedl %port%
::创建目录
if not exist %imgpath%\gpt_and_xml md %imgpath%\gpt_and_xml 1>>%logfile% 2>&1
if not exist %imgpath%\gpt_and_xml\orig md %imgpath%\gpt_and_xml\orig 1>>%logfile% 2>&1
if not exist %imgpath%\gpt_and_xml\create md %imgpath%\gpt_and_xml\create 1>>%logfile% 2>&1
::回读, 解析分区表文件
::    生成partition.xml表头
echo.^<?xml version="1.0" ?^>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.^<configuration^>>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.^<parser_instructions^>>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.WRITE_PROTECT_BOUNDARY_IN_KB=0|find "=" 1>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.SECTOR_SIZE_IN_BYTES = %info__qcedl__secsize%|find "=" 1>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.GROW_LAST_PARTITION_TO_FILL_DISK=true>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.^</parser_instructions^>>>%imgpath%\gpt_and_xml\orig\partition.xml
set xmls=
set num=0
:EDLREADALL-3
::    所有lun解析完成, 继续下一步
if "%num%"=="%info__qcedl__lunnum%" goto EDLREADALL-5
echo.^<?xml version="1.0" ?^>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml& echo.^<data^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
call partable qcedl readgpt %port% %info__qcedl__memtype% %num% main %imgpath%\gpt_and_xml\orig\gpt_main%num%.bin notice
call partable qcedl readgpt %port% %info__qcedl__memtype% %num% backup %imgpath%\gpt_and_xml\orig\gpt_backup%num%.bin notice
call log %logger% I 解析分区表%num%
ptanalyzer.exe -f %imgpath%\gpt_and_xml\orig\gpt_main%num%.bin -m %info__qcedl__memtype% -t gptmain -o normal_clear 1>%tmpdir%\output.txt 2>&1 || type %tmpdir%\output.txt>>%logfile% && ECHOC {%c_e%}解析分区表%num%失败{%c_e%}&& call log %logger% F 解析分区表%num%失败&& goto FATAL
type %tmpdir%\output.txt>>%logfile%
::    将目标lun分区信息写入partition.xml
echo.^<physical_partition^>>>%imgpath%\gpt_and_xml\orig\partition.xml
ptanalyzer.exe -f %imgpath%\gpt_and_xml\orig\gpt_main%num%.bin -m %info__qcedl__memtype% -t gptmain -o xml_partition | find "partition label=" 1>>%imgpath%\gpt_and_xml\orig\partition.xml
echo.^</physical_partition^>>>%imgpath%\gpt_and_xml\orig\partition.xml
::    生成edlreadall-parlist.txt, 请求用户确认要回读的分区
echo.请确认分区表%num%中要回读的分区. 删掉[]代表不回读该分区. 关闭并保存文档代表确认...>%tmpdir%\edlreadall-parlist.txt
for /f "tokens=2,5 delims= " %%a in ('type "%tmpdir%\output.txt" ^| find /v "[Total]" ^| find "["') do echo.[%%a]          %%b >>%tmpdir%\edlreadall-parlist.txt
busybox.exe sed -i "s/\[userdata\]/userdata/g;s/\[last_parti\]/last_parti/g" %tmpdir%\edlreadall-parlist.txt
::ECHOC {%c_h%}等待确认分区表%num%回读分区...{%c_i%}{\n}& start /wait tool\Windows\Notepad3\Notepad3.exe %tmpdir%\edlreadall-parlist.txt
::ECHO.继续...
set num2=1
:EDLREADALL-4
set parname=& set parsizesec=
for /f "tokens=2,3,5 delims= " %%a in ('type %tmpdir%\output.txt ^| find "[%num2%]"') do set parname=%%a& set parstartsec=%%b& set parsizesec=%%c
::    分区名为空代表已读完目标lun分区. 继续读下一个lun
if "%parname%"=="" (
    if "%info__qcedl__memtype%"=="ufs" (
        echo.^<program filename="gpt_main%num%.bin" label="PrimaryGPT" physical_partition_number="%num%" start_sector="0" num_partition_sectors="6" SECTOR_SIZE_IN_BYTES="%info__qcedl__secsize%"/^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
        echo.^<program filename="gpt_backup%num%.bin" label="BackupGPT" physical_partition_number="%num%" start_sector="NUM_DISK_SECTORS-5." num_partition_sectors="5" SECTOR_SIZE_IN_BYTES="%info__qcedl__secsize%"/^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
        echo.^</data^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml)
    if not "%info__qcedl__memtype%"=="ufs" (
        echo.^<program filename="gpt_main%num%.bin" label="PrimaryGPT" physical_partition_number="%num%" start_sector="0" num_partition_sectors="34" SECTOR_SIZE_IN_BYTES="%info__qcedl__secsize%"/^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
        echo.^<program filename="gpt_backup%num%.bin" label="BackupGPT" physical_partition_number="%num%" start_sector="NUM_DISK_SECTORS-33." num_partition_sectors="33" SECTOR_SIZE_IN_BYTES="%info__qcedl__secsize%"/^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
        echo.^</data^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml)
    set xmls=%xmls%/%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
    set /a num+=1& goto EDLREADALL-3)
if "%parsizesec%"=="" ECHOC {%c_e%}分区%parname%有错误{%c_e%}& call log %logger% F 分区%parname%有错误& goto FATAL
::找到目标分区, 写入分区数据
find "[%parname%]" "%tmpdir%\edlreadall-parlist.txt" 1>nul 2>nul || goto EDLREADALL-6
goto EDLREADALL-7
:EDLREADALL-6
echo.^<program filename="" label="%parname%" physical_partition_number="%num%" start_sector="%parstartsec%" num_partition_sectors="%parsizesec%" SECTOR_SIZE_IN_BYTES="%info__qcedl__secsize%"/^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
call log %logger% I 跳过9008回读%parname%.lun:%num%.分区编号:%num2%.起始扇区:%parstartsec%.扇区数目:%parsizesec%
goto EDLREADALL-8
:EDLREADALL-7
echo.^<program filename="%parname%.img" label="%parname%" physical_partition_number="%num%" start_sector="%parstartsec%" num_partition_sectors="%parsizesec%" SECTOR_SIZE_IN_BYTES="%info__qcedl__secsize%"/^>>>%imgpath%\gpt_and_xml\orig\rawprogram%num%.xml
goto EDLREADALL-8
:EDLREADALL-8
set /a num2+=1& goto EDLREADALL-4
:EDLREADALL-5
echo.^</configuration^>>>%imgpath%\gpt_and_xml\orig\partition.xml
::ECHO.开始生成分区表和xml文件...
::call log %logger% I 开始生成分区表和xml文件
::ptool.exe -x %imgpath%\gpt_and_xml\orig\partition.xml -t %imgpath%\gpt_and_xml\create 1>>%logfile% 2>&1
::call log %logger% I 生成分区表和xml文件完成
::开始回读
call read qcedlxml %port% %info__qcedl__memtype% %imgpath% %xmls%
call log %logger% I 9008回读全分区完成
ENDLOCAL
goto :eof


:EDLSETACTIVE
SETLOCAL
set logger=ztetoolbox.bat-edlsetactive
set port=%var2%& set fh=%var3%
call log %logger% I 接收变量:port:%port%.fh:%fh%
:EDLSETACTIVE-1
::检查firehose是否存在
if not "%fh%"=="" (if not exist %fh% ECHOC {%c_e%}找不到%fh%{%c_i%}{\n}& call log %logger% F 找不到%fh%& goto FATAL)
::发送引导
if not "%fh%"=="" call write qcedlsendfh %port% %fh%
::读取存储信息
call info qcedl %port%
::开始刷机
if "%info__qcedl__memtype%"=="emmc" (set var=0) else (set var=1)
call log %logger% I 正在9008发送命令setactivepartition
fh_loader.exe --port=\\.\COM%port% --memoryname=%info__qcedl__memtype% --setactivepartition=%var% --noprompt 1>>%logfile% 2>&1 || ECHOC {%c_e%}9008发送命令setactivepartition失败. {%c_h%}按任意键重试...{%c_i%}{\n}&& call log %logger% E 9008发送命令setactivepartition失败&& move /Y port_trace.txt log 1>>%logfile% 2>&1 && pause>nul && ECHO.重试... && goto EDLSETACTIVE-1
call log %logger% I 9008发送命令setactivepartition完成
call log %logger% I 正在9008发送命令setbootablestoragedrive
echo.^<?xml version="1.0" ?^>^<data^>^<setbootablestoragedrive value="%var%" /^>^</data^>>%tmpdir%\setbootablestoragedrive.xml
fh_loader.exe --port=\\.\COM%port% --memoryname=%info__qcedl__memtype% --sendxml=%tmpdir%\setbootablestoragedrive.xml --noprompt 1>>%logfile% 2>&1 || ECHOC {%c_e%}9008发送命令setbootablestoragedrive失败.{%c_h%}按任意键重试...{%c_i%}{\n}&& call log %logger% E 9008发送命令setbootablestoragedrive失败&& move /Y port_trace.txt log 1>>%logfile% 2>&1 && pause>nul && ECHO.重试... && goto EDLSETACTIVE-1
move /Y port_trace.txt log 1>>%logfile% 2>&1
call log %logger% I 9008发送命令setbootablestoragedrive完成
ENDLOCAL
goto :eof


:CONFDEVPRE
SETLOCAL
set logger=ztetoolbox.bat-confdevpre
set num=2
:CONFDEVPRE-1
if %num% GTR 31 ECHOC {%c_e%}配置项目过多, 超出可容纳范围. 请QQ联系1330250642报告此问题.{%c_i%}{\n}& goto FATAL
for /f "tokens=%num% delims=[]," %%i in ('find "[product]" "conf\dev.csv"') do set name=%%i
if "%name%"=="done" goto CONFDEVPRE-2
for /f "tokens=%num% delims=," %%i in ('find "[%product%]" "conf\dev.csv"') do set value=%%i
call framework conf dev-%product%.bat %name% %value%
set /a num+=1
goto CONFDEVPRE-1
:CONFDEVPRE-2
ENDLOCAL
call conf\dev-%product%.bat
goto :eof










:FATAL
ECHO. & if exist tool\Windows\ECHOC.exe (tool\Windows\ECHOC {%c_e%}抱歉, 脚本遇到问题, 无法继续运行. 请查看日志. {%c_h%}按任意键退出...{%c_i%}{\n}& pause>nul & EXIT) else (ECHO.抱歉, 脚本遇到问题, 无法继续运行. 按任意键退出...& pause>nul & EXIT)


