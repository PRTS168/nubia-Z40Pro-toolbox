param(
    [ValidateSet('menu','status','root','deploy','doctor','safe','forensics','snapshot','snapshot-diff','ota-guard','devices','connect','pair','tcpip','disconnect','usb','help')]
    [string]$Action = 'menu',
    [string]$Serial = '',
    [string]$Adb = '',
    [int]$MaxTries = 1,
    [switch]$DryRun,
    [switch]$WithManager,
    [switch]$Yes,
    [string]$File = '',
    [string]$Address = '',
    [int]$Port = 5555,
    [int]$PairPort = 0,
    [string]$Code = ''
)
# Z40pro工具箱（NX701J 临时 Root）
# 稳定基线：pc_root.ps1 / payload 不修改；本脚本只做编排、检查、诊断与安全维护。
$ErrorActionPreference = 'Continue'
$script:Root = $PSScriptRoot
$script:Adb = $Adb
$script:Serial = $Serial
$script:Manifest = $null
$script:LogFile = $null
$script:IsRoot = $false
$script:RunStamp = Get-Date -Format 'yyyyMMdd_HHmmss'

function Say([string]$msg, [string]$color = 'Gray') {
    Write-Host $msg -ForegroundColor $color
    if ($script:LogFile) {
        try { Add-Content -LiteralPath $script:LogFile -Value ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss.fff'), $msg) -Encoding UTF8 } catch { }
    }
}

function Start-ActionLog([string]$act) {
    $dir = Join-Path $script:Root 'logs'
    if (-not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
    $script:LogFile = Join-Path $dir ("z40pro_toolbox_{0}_{1}.log" -f $act, $script:RunStamp)
    Say ("=== Z40pro工具箱 / {0} / {1} ===" -f $act, (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) 'Cyan'
}

function Load-Manifest {
    $path = Join-Path $script:Root 'manifest.json'
    if (-not (Test-Path -LiteralPath $path)) { Say "[x] 缺少 manifest.json" 'Red'; return $false }
    try {
        $script:Manifest = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        Say ("[x] manifest.json 解析失败: {0}" -f $_.Exception.Message) 'Red'
        return $false
    }
    return $true
}

function Resolve-Adb {
    $candidates = @()
    if ($script:Adb) { $candidates += $script:Adb }
    $candidates += (Join-Path $script:Root 'tool\Windows\adb.exe')
    $candidates += (Join-Path $script:Root 'tool\adb.exe')
    $candidates += (Join-Path $script:Root 'tool\platform-tools\adb.exe')
    if ($env:Z40PRO_ADB) { $candidates += $env:Z40PRO_ADB }
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    if ($env:ANDROID_HOME) { $candidates += (Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe') }
    if ($env:ANDROID_SDK_ROOT) { $candidates += (Join-Path $env:ANDROID_SDK_ROOT 'platform-tools\adb.exe') }
    if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe') }
    $candidates += 'C:\Android\platform-tools\adb.exe'
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { $script:Adb = $c; return $true }
    }
    Say "[x] 找不到 adb：请确认便携包 bin\tool\adb.exe 存在，或用 -Adb 指定路径。" 'Red'
    return $false
}

function Get-Serials {
    $lines = & $script:Adb devices 2>$null
    $res = @()
    foreach ($l in $lines) {
        if ($l -match '^(\S+)\s+device(\s|$)') { $res += $Matches[1] }
    }
    return $res
}

function Test-UsbLikeSerial([string]$s) {
    return ($s -notmatch ':' -and $s -notmatch '^adb-' -and $s -notmatch '_adb-tls-connect' -and $s -notmatch '^emulator-')
}

function Select-Device([int]$waitSec = 0) {
    $deadline = (Get-Date).AddSeconds($waitSec)
    while ($true) {
        $ser = @(Get-Serials)
        if ($script:Serial) {
            if ($ser -contains $script:Serial) { return $true }
        } else {
            if ($ser.Count -eq 1) { $script:Serial = $ser[0]; return $true }
            if ($ser.Count -gt 1) {
                if ($env:Z40PRO_SERIAL -and ($ser -contains $env:Z40PRO_SERIAL)) { $script:Serial = $env:Z40PRO_SERIAL; return $true }
                # 多设备：优先选择型号为 NX701J 的设备，同型号多连接时优先 USB
                $target = @()
                foreach ($s in $ser) {
                    $m = ((& $script:Adb -s $s shell getprop ro.product.model 2>$null | Out-String).Trim())
                    if ($m -eq 'NX701J') { $target += $s }
                }
                $tusb = @($target | Where-Object { Test-UsbLikeSerial $_ })
                if ($tusb.Count -eq 1) { $script:Serial = $tusb[0]; return $true }
                if ($tusb.Count -eq 0 -and $target.Count -eq 1) { $script:Serial = $target[0]; return $true }
                $usb = @($ser | Where-Object { Test-UsbLikeSerial $_ })
                if ($usb.Count -eq 1) { $script:Serial = $usb[0]; return $true }
                Say ("[x] 发现多台设备: {0}，请用 -Serial 指定（或设置环境变量 Z40PRO_SERIAL）" -f ($ser -join ', ')) 'Red'
                return $false
            }
        }
        if ((Get-Date) -ge $deadline) { return $false }
        Start-Sleep -Milliseconds 500

    }
}
function Sh([string]$cmd) {
    $out = & $script:Adb -s $script:Serial shell $cmd 2>&1
    return (($out | Out-String).Trim())
}

function Test-Root {
    $u = Sh "su -c 'id -u' 2>/dev/null"
    $u = ($u -replace '\s+', ' ').Trim()
    $script:IsRoot = ($u -eq '0')
    return $script:IsRoot
}

function AsRoot([string]$cmd) {
    if (-not $script:IsRoot) { return (Sh $cmd) }
    $esc = $cmd.Replace("'", "'\''")
    return (Sh ("su -c '{0}' 2>&1" -f $esc))
}

function Get-UptimeSec {
    $txt = Sh 'cut -d. -f1 /proc/uptime 2>/dev/null'
    $u = 0
    [void][int]::TryParse(($txt -replace '\D', ''), [ref]$u)
    return $u
}

function Get-BatteryPct {
    $txt = Sh 'cat /sys/class/power_supply/battery/capacity 2>/dev/null'
    $b = -1
    [void][int]::TryParse(($txt -replace '\D', ''), [ref]$b)
    return $b
}

function Test-LocalPayloads {
    $bad = @()
    $script:MissingLspriv = $false
    foreach ($p in $script:Manifest.payloads) {
        $path = Join-Path (Join-Path $script:Root 'payload') $p.name
        if (-not (Test-Path -LiteralPath $path)) {
            if ($p.name -eq 'lspriv_test') { $script:MissingLspriv = $true; continue }
            $bad += ($p.name + ':missing'); continue
        }
        $md5 = (Get-FileHash -LiteralPath $path -Algorithm MD5).Hash.ToLower()
        $sha = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLower()
        if ($md5 -ne $p.md5.ToLower() -or $sha -ne $p.sha256.ToLower()) { $bad += ($p.name + ':hash') }
    }
    $rootScript = Join-Path $script:Root 'pc_root.ps1'
    if (-not (Test-Path -LiteralPath $rootScript)) { $bad += 'pc_root.ps1:missing' }
    else {
        $shaR = (Get-FileHash -LiteralPath $rootScript -Algorithm SHA256).Hash.ToLower()
        if ($shaR -ne $script:Manifest.core_files.'pc_root.ps1'.ToLower()) { $bad += 'pc_root.ps1:hash' }
    }
    return $bad
}

function Get-Facts {
    $f = @{}
    $f.model = (Sh 'getprop ro.product.model').Trim()
    $f.display = (Sh 'getprop ro.build.display.id').Trim()
    $f.fingerprint = (Sh 'getprop ro.build.fingerprint').Trim()
    $f.patch = (Sh 'getprop ro.build.version.security_patch').Trim()
    $f.release = (Sh 'getprop ro.build.version.release').Trim()
    $f.sdk = (Sh 'getprop ro.build.version.sdk').Trim()
    $f.boot = (Sh 'getprop sys.boot_completed').Trim()
    $f.kernel = (Sh 'uname -r').Trim()
    $f.uptime = Get-UptimeSec
    $f.battery = Get-BatteryPct
    return $f
}

function Invoke-Status {
    Start-ActionLog 'status'
    if (-not (Load-Manifest)) { return 1 }
    if (-not (Resolve-Adb)) { return 1 }
    if (-not (Select-Device 5)) { Say "[x] 未发现已授权的 adb 设备（USB 请检查数据线与调试授权；无线请先在 W 菜单连接）" 'Red'; return 1 }
    $f = Get-Facts
    $okKernel = ($f.kernel -eq $script:Manifest.device.kernel_release)
    $okOta = ($f.fingerprint -eq $script:Manifest.device.ota_fingerprint) -and ($f.patch -eq $script:Manifest.device.security_patch)
    $connType = if ($script:Serial -match ':') { '无线 ADB (TCP)' } else { 'USB / 本地 ADB' }
    Say ("设备: {0}  /  {1}  /  Android {2} (SDK {3})" -f $f.model, $f.display, $f.release, $f.sdk) 'White'
    Say ("连接: {0}   序列号: {1}" -f $connType, $script:Serial) 'DarkGray'
    Say ("启动完成: {0}   运行时间: {1}s   电量: {2}%" -f $f.boot, $f.uptime, $f.battery) 'Gray'
    if ($okKernel) { Say ("内核: {0}  [匹配]" -f $f.kernel) 'Green' } else { Say ("内核: {0}  [不匹配，期望 {1}]" -f $f.kernel, $script:Manifest.device.kernel_release) 'Red' }
    if ($okOta) { Say ("OTA 基线: 补丁 {0}  [匹配]" -f $f.patch) 'Green' } else { Say ("OTA 基线: 补丁 {0}  / 指纹已变化  [不匹配]" -f $f.patch) 'Yellow' }
    $rooted = Test-Root
    if ($rooted) {
        $rootdPid = (Sh 'pgrep -x rootd4 | head -1').Trim()
        $wdPid = (Sh 'pgrep -f "[w]atchdog.sh" | head -1').Trim()
        $modPid = (Sh 'pgrep -x moduled | head -1').Trim()
        $enf = (Sh 'getenforce').Trim()
        Say ("Root: 已就绪（uid=0, getenforce={0}, rootd4={1}, watchdog={2}, moduled={3}）" -f $enf, $rootdPid, $wdPid, $modPid) 'Green'
        $ml = AsRoot '/data/adb/moduled/moduled --ctl list 2>/dev/null | grep -c "^M	"'
        Say ("受管模块条目: {0}" -f $ml) 'DarkGray'
    } else {
        Say "Root: 未提权（在 Z40pro工具箱 主菜单选 2 获取临时 Root）" 'Yellow'
    }
    if (-not $okKernel) { return 2 }
    return 0
}

function Invoke-Root {
    Start-ActionLog 'root'
    if (-not (Load-Manifest)) { return 1 }
    if (-not (Resolve-Adb)) { return 1 }
    if ($MaxTries -gt 1) {
        Say "[!] 安全策略固定单次尝试（MaxTries=1）；失败或重启后请等手机稳定再手动重新运行。" 'Yellow'
    }
    $bad = @(Test-LocalPayloads)
    if ($bad.Count -gt 0) { Say ("[x] 本地负载校验失败: {0}" -f ($bad -join ', ')) 'Red'; return 1 }
    if ($script:MissingLspriv) { Say "[x] 缺少第三方负载 bin\payload\lspriv_test。请按 README 的说明从官方渠道获取并校验后放入该位置，再重新运行。" 'Red'; return 1 }
    if (-not (Select-Device 30)) { Say "[x] 未发现设备（USB 或先经 W 菜单连接无线）" 'Red'; return 1 }
    $devModel = (Sh 'getprop ro.product.model').Trim()
    if ($devModel -ne $script:Manifest.device.model) { Say ("[x] 机型不符: 当前 {0}，需要 {1}，已阻止提权" -f $devModel, $script:Manifest.device.model) 'Red'; return 1 }
    if ($script:Serial -match ':|^adb-|_adb-tls-connect') {
        Say ("[!] 当前为无线连接（{0}）：全程需保持 Wi-Fi 稳定；提权仍固定单次尝试，建议条件允许时优先 USB。" -f $script:Serial) 'Yellow'
    }
    $rootScript = Join-Path $script:Root 'pc_root.ps1'
    Say "[*] 调用单次提权脚本 pc_root.ps1 ..." 'Cyan'
    & $rootScript -MaxTries 1 -Serial $script:Serial -Adb $script:Adb
    $code = 0
    if ($null -ne $LASTEXITCODE) { $code = [int]$LASTEXITCODE }
    if ($code -eq 0) { Say "[+] 提权脚本返回成功" 'Green' } else { Say ("[x] 提权脚本返回失败（exit={0}），本地日志见 logs\\pc_root_*.log" -f $code) 'Red' }
    return $code
}

function Invoke-Deploy {
    Start-ActionLog 'deploy'
    if (-not (Load-Manifest)) { return 1 }
    if (-not (Resolve-Adb)) { return 1 }
    $bad = @(Test-LocalPayloads)
    if ($bad.Count -gt 0) { Say ("[x] 本地负载或 pc_root.ps1 校验失败: {0}" -f ($bad -join ', ')) 'Red'; return 1 }
    if ($script:MissingLspriv) { Say "[x] 缺少第三方负载 bin\payload\lspriv_test。请按 README 的说明从官方渠道获取并校验后放入该位置，再重新运行。" 'Red'; return 1 }
    Say ("[+] 本地负载校验通过（{0} 个必需文件）" -f @($script:Manifest.payloads).Count) 'Green'
    if ($DryRun) {
        Say "[i] DryRun：仅检查，不推送、不安装" 'Yellow'
        if ($WithManager) { Say ("[i] 将安装管理器: {0}" -f $script:Manifest.manager.file) 'Yellow' }
        return 0
    }
    if (-not (Select-Device 15)) { Say "[x] 未发现设备" 'Red'; return 1 }
    if ((Sh 'getprop sys.boot_completed').Trim() -ne '1') { Say "[x] 设备尚未启动完成" 'Red'; return 1 }
    $remote = Sh ("cd /data/local/tmp; md5sum " + (($script:Manifest.payloads | ForEach-Object { $_.name }) -join ' ') + " 2>/dev/null")
    $remoteMap = @{}
    foreach ($line in ($remote -split "`n")) {
        if ($line -match '^([0-9a-fA-F]{32})\s+\*?(\S+)') { $remoteMap[$Matches[2]] = $Matches[1].ToLower() }
    }
    $need = @()
    foreach ($p in $script:Manifest.payloads) {
        if ($remoteMap[$p.name] -ne $p.md5.ToLower()) { $need += $p.name }
    }
    if ($need.Count -eq 0) {
        Say "[+] 设备端负载已是最新（md5 全部匹配）" 'Green'
    } else {
        Say ("[*] 需要推送 {0} 个文件: {1}" -f $need.Count, ($need -join ', ')) 'Cyan'
        foreach ($p in $script:Manifest.payloads) {
            if ($need -notcontains $p.name) { continue }
            $local = Join-Path (Join-Path $script:Root 'payload') $p.name
            $ok = $false
            for ($k = 0; $k -lt 2; $k++) {
                & $script:Adb -s $script:Serial push $local ("/data/local/tmp/{0}" -f $p.name) 2>&1 | Out-Null
                $rm = Sh ("md5sum /data/local/tmp/{0} 2>/dev/null" -f $p.name)
                if ($rm -match $p.md5) { $ok = $true; break }
                Start-Sleep -Milliseconds 200
            }
            if (-not $ok) { Say ("[x] 推送或 md5 校验失败: {0}" -f $p.name) 'Red'; return 1 }
        }
        $chmod = Sh 'cd /data/local/tmp; chmod 755 lspriv_test ksud rootd4 su2 suinject.sh watchdog.sh restart_rootd.sh modules.sh 2>/dev/null; chmod 644 profile.bin libhookfd.so; sync; echo done'
        Say ("[+] 负载推送并校验完成（{0}）" -f $chmod) 'Green'
    }
    if ($WithManager) {
        $apk = Join-Path $script:Root $script:Manifest.manager.file
        if (-not (Test-Path -LiteralPath $apk)) { Say ("[x] 缺少管理器 APK: {0}" -f $apk) 'Red'; return 1 }
        $sha = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLower()
        if ($sha -ne $script:Manifest.manager.sha256.ToLower()) { Say "[x] 管理器 APK SHA-256 与 manifest 不匹配" 'Red'; return 1 }
        $inst = & $script:Adb -s $script:Serial install -r $apk 2>&1 | Out-String
        if ($inst -match 'Success') { Say ("[+] 管理器 v{0} 已安装/更新" -f $script:Manifest.manager.versionName) 'Green' }
        else { Say ("[x] 管理器安装失败: {0}" -f $inst.Trim()) 'Red'; return 1 }
    }
    return 0
}

function Add-Check([string]$level, [string]$name, [string]$detail) {
    if ($level -eq 'PASS') { Say ("[PASS] {0}: {1}" -f $name, $detail) 'Green' }
    elseif ($level -eq 'WARN') { Say ("[WARN] {0}: {1}" -f $name, $detail) 'Yellow' }
    elseif ($level -eq 'FAIL') { Say ("[FAIL] {0}: {1}" -f $name, $detail) 'Red' }
    else { Say ("[INFO] {0}: {1}" -f $name, $detail) 'DarkGray' }
}

function Invoke-Doctor {
    Start-ActionLog 'doctor'
    if (-not (Load-Manifest)) { return 1 }
    if (-not (Resolve-Adb)) { return 1 }
    $fail = 0; $warn = 0
    $bad = @(Test-LocalPayloads)
    if ($bad.Count -eq 0) {
        if ($script:MissingLspriv) { Add-Check 'WARN' '本地负载' '其余负载校验一致；缺少第三方 lspriv_test（请按 README 获取并放入 bin\payload 后再提权）'; $warn++ }
        else { Add-Check 'PASS' '本地负载' 'md5/sha256 与 manifest 一致' }
    } else { Add-Check 'FAIL' '本地负载' ($bad -join ', '); $fail++ }
    if (-not (Select-Device 3)) { Add-Check 'FAIL' '设备连接' '未发现已授权的 adb 设备'; return 1 }
    Add-Check 'PASS' '设备连接' $script:Serial
    $f = Get-Facts
    if ($f.boot -eq '1') { Add-Check 'PASS' '启动完成' 'sys.boot_completed=1' } else { Add-Check 'FAIL' '启动完成'; $fail++ }
    if ($f.model -eq $script:Manifest.device.model) { Add-Check 'PASS' '机型' $f.model } else { Add-Check 'FAIL' '机型' ("{0} != {1}" -f $f.model, $script:Manifest.device.model); $fail++ }
    if ($f.kernel -eq $script:Manifest.device.kernel_release) { Add-Check 'PASS' '内核' $f.kernel }
    else { Add-Check 'FAIL' '内核' ("{0} != {1}，禁止提权" -f $f.kernel, $script:Manifest.device.kernel_release); $fail++ }
    if ($f.fingerprint -eq $script:Manifest.device.ota_fingerprint) { Add-Check 'PASS' 'OTA 指纹' '与基线一致' }
    else { Add-Check 'WARN' 'OTA 指纹' '已变化，manifest 需要重新验证'; $warn++ }
    if ($f.patch -eq $script:Manifest.device.security_patch) { Add-Check 'PASS' '安全补丁' $f.patch }
    else { Add-Check 'WARN' '安全补丁' ("{0} != {1}" -f $f.patch, $script:Manifest.device.security_patch); $warn++ }
    $minBatt = [int]$script:Manifest.safety.min_battery
    if ($f.battery -lt 0) { Add-Check 'WARN' '电量' '无法读取'; $warn++ }
    elseif ($f.battery -lt $minBatt) { Add-Check 'FAIL' '电量' ("{0}% < {1}%" -f $f.battery, $minBatt); $fail++ }
    else { Add-Check 'PASS' '电量' ("{0}%" -f $f.battery) }
    if ($f.uptime -lt [int]$script:Manifest.safety.min_uptime_sec) { Add-Check 'WARN' '运行时间' ("{0}s < {1}s，提权脚本会等待" -f $f.uptime, $script:Manifest.safety.min_uptime_sec); $warn++ }
    else { Add-Check 'PASS' '运行时间' ("{0}s" -f $f.uptime) }
    $rooted = Test-Root
    if ($rooted) {
        Add-Check 'PASS' 'Root 状态' 'su -c id -u = 0'
        $suMd5 = ((Sh 'md5sum /system/bin/su 2>/dev/null') -split '\s+')[0].ToLower()
        $suExp = (@($script:Manifest.payloads) | Where-Object { $_.name -eq 'su2' } | Select-Object -First 1).md5
        if ($suMd5 -eq $suExp) { Add-Check 'PASS' 'su 注入' $suMd5 } else { Add-Check 'FAIL' 'su 注入' ("md5={0} != {1}" -f $suMd5, $suExp); $fail++ }
        $rootdPid = (Sh 'pgrep -x rootd4 | head -1').Trim()
        if ($rootdPid) { Add-Check 'PASS' 'rootd4' ("pid={0}" -f $rootdPid) } else { Add-Check 'FAIL' 'rootd4' '进程不存在'; $fail++ }
        $wdPid = (Sh 'pgrep -f "[w]atchdog.sh" | head -1').Trim()
        if ($wdPid) { Add-Check 'PASS' 'watchdog' ("pid={0}" -f $wdPid) } else { Add-Check 'FAIL' 'watchdog' '进程不存在'; $fail++ }
        $ov = (Sh "grep -c ' /system/bin ' /proc/1/mountinfo").Trim()
        if ($ov -match '^[1-9]') { Add-Check 'PASS' 'overlay 注入' "mountinfo 命中 $ov 条" } else { Add-Check 'FAIL' 'overlay 注入' '未发现 /system/bin overlay'; $fail++ }
        $enf = (Sh 'getenforce').Trim()
        if ($enf -match 'Permissive') { Add-Check 'PASS' 'SELinux' 'Permissive（临时 Root 预期）' } else { Add-Check 'WARN' 'SELinux' ("getenforce={0}" -f $enf); $warn++ }
    } else {
        Add-Check 'INFO' 'Root 状态' '未提权（可运行 root 动作）'
    }
    $modPid = (Sh 'pgrep -x moduled | head -1').Trim()
    if ($modPid) {
        $ver = (AsRoot '/data/adb/moduled/moduled --ctl version 2>/dev/null').Trim()
        Add-Check 'PASS' 'moduled' ("pid={0} / {1}" -f $modPid, $ver)
    } elseif ($rooted) {
        Add-Check 'WARN' 'moduled' '进程未运行（检查 moduled_runtime 模块）'; $warn++
    }
    if ($rooted) {
        $debug = (AsRoot 'if [ -f /data/local/tmp/rootd.debug ]; then echo 1; else echo 0; fi').Trim()
        if ($debug -eq '1') { Add-Check 'WARN' '调试日志' 'rootd.debug 已开启，访问日志会持续增长'; $warn++ }
        else { Add-Check 'PASS' '调试日志' '已关闭' }
        $acc = 0; [void][long]::TryParse((AsRoot 'stat -c %s /data/local/tmp/rootd.access.log 2>/dev/null').Trim(), [ref]$acc)
        $limit = [long]$script:Manifest.safety.log_limit_kb * 1024
        if ($acc -gt $limit) { Add-Check 'WARN' '访问日志大小' ("{0} KB > {1} KB，可运行 safe" -f [int]($acc / 1024), $script:Manifest.safety.log_limit_kb); $warn++ }
        else { Add-Check 'PASS' '访问日志大小' ("{0} B" -f $acc) }
        $dis = (AsRoot 'for d in /data/adb/modules/*; do [ -f "$d/disable" ] && basename "$d"; done').Trim()
        if ($dis) { Add-Check 'INFO' '已禁用模块' ($dis -replace "`n", ', ') }
        $hidePid = (Sh 'pgrep -x temproot-hide | head -1').Trim()
        if ($hidePid) { Add-Check 'PASS' '环境隐藏' ("temproot-hide pid={0}" -f $hidePid) }
        else { Add-Check 'WARN' '环境隐藏' '未检测到 temproot-hide 进程'; $warn++ }
    }
    Say ("诊断汇总: FAIL={0}  WARN={1}" -f $fail, $warn) 'Cyan'
    if ($fail -gt 0) { return 1 }
    if ($warn -gt 0) { return 2 }
    return 0
}

function Invoke-Safe {
    Start-ActionLog 'safe'
    if (-not (Load-Manifest)) { return 1 }
    if (-not (Resolve-Adb)) { return 1 }
    if (-not (Select-Device 5)) { Say "[x] 未发现设备" 'Red'; return 1 }
    if (-not (Test-Root)) { Say "[x] 安全维护需要 Root 在线（先运行 root）" 'Red'; return 1 }
    $limit = [long]$script:Manifest.safety.log_limit_kb * 1024
    $changed = 0
    $debug = (AsRoot 'if [ -f /data/local/tmp/rootd.debug ]; then echo 1; else echo 0; fi').Trim()
    if ($debug -eq '1') {
        if ($DryRun) { Say "[i] DryRun: 将关闭 rootd.debug" 'Yellow' }
        else { $null = AsRoot 'rm -f /data/local/tmp/rootd.debug'; Say "[+] 已关闭调试日志 rootd.debug" 'Green'; $changed++ }
    } else { Say "[=] 调试日志已是关闭状态" 'DarkGray' }

    $stale = (Sh 'pgrep -x lspriv_test | head -3').Trim()
    if ($stale) {
        if ($DryRun) { Say ("[i] DryRun: 将结束残留 lspriv_test pid={0}" -f ($stale -replace "`n", ',')) 'Yellow' }
        else { $null = Sh 'pkill -9 -x lspriv_test 2>/dev/null'; Say "[+] 已结束残留 lspriv_test 进程" 'Green'; $changed++ }
    }

    $logs = @('/data/local/tmp/rootd.access.log','/data/local/tmp/watchdog.log','/data/local/tmp/suinject.log','/data/local/tmp/modules.log','/data/adb/temproot_hide/daemon.log')
    foreach ($path in $logs) {
        $sz = 0; [void][long]::TryParse((AsRoot ("stat -c %s {0} 2>/dev/null" -f $path)).Trim(), [ref]$sz)
        if ($sz -gt $limit) {
            if ($DryRun) { Say ("[i] DryRun: 将截断 {0}（{1} B）" -f $path, $sz) 'Yellow' }
            else { $null = AsRoot (": > {0}" -f $path); Say ("[+] 已截断 {0}（{1} B → 0）" -f $path, $sz) 'Green'; $changed++ }
        }
    }
    $modLogs = (AsRoot 'ls /data/adb/moduled/logs/*.log 2>/dev/null').Trim()
    if ($modLogs) {
        foreach ($path in ($modLogs -split "`n")) {
            $path = $path.Trim()
            if (-not $path) { continue }
            $sz = 0; [void][long]::TryParse((AsRoot ("stat -c %s '{0}' 2>/dev/null" -f $path)).Trim(), [ref]$sz)
            if ($sz -gt $limit) {
                if ($DryRun) { Say ("[i] DryRun: 将截断 {0}（{1} B）" -f $path, $sz) 'Yellow' }
                else { $null = AsRoot (": > '{0}'" -f $path); Say ("[+] 已截断 {0}（{1} B → 0）" -f $path, $sz) 'Green'; $changed++ }
            }
        }
    }
    if ((Sh 'pgrep -x moduled | head -1').Trim()) {
        if ($DryRun) { Say "[i] DryRun: 将执行 moduled --ctl reload" 'Yellow' }
        else { $r = AsRoot '/data/adb/moduled/moduled --ctl reload 2>&1'; Say ("[+] moduled reload: {0}" -f $r.Trim()) 'Green' }
    }
    $accAfter = (AsRoot 'stat -c %s /data/local/tmp/rootd.access.log 2>/dev/null').Trim()
    Say ("安全维护完成: 修改 {0} 项；当前 access.log={1} B" -f $changed, $accAfter) 'Cyan'
    return 0
}

function Invoke-Forensics {
    Start-ActionLog 'forensics'
    if (-not (Resolve-Adb)) { return 1 }
    if (-not (Select-Device 5)) { Say "[x] 未发现设备" 'Red'; return 1 }
    $rooted = Test-Root
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $outDir = Join-Path $script:Root ("forensics\forensics_{0}" -f $stamp)
    $null = New-Item -ItemType Directory -Path $outDir -Force
    $commands = [ordered]@{
        'device.txt' = 'date; echo; getprop ro.product.model; getprop ro.build.display.id; getprop ro.build.fingerprint; getprop ro.build.version.release; getprop ro.build.version.sdk; getprop ro.build.version.security_patch; getprop sys.boot_completed; uname -a; echo; cat /sys/class/power_supply/battery/capacity 2>/dev/null; echo; cut -d. -f1 /proc/uptime'
        'status.txt' = 'id; echo; getenforce; echo; ps -A -o PID,UID,ARGS 2>/dev/null | grep -E "rootd4|watchdog|suinject|moduled|temproot-hide|managed|lspriv_test" | grep -v grep'
        'mounts.txt' = "grep ' /system/bin ' /proc/1/mountinfo 2>/dev/null; echo; mount 2>/dev/null | grep -E 'hosts|moduled|modules|system/bin'"
        'root_evidence.txt' = 'cat /data/local/tmp/root_evidence.txt 2>&1'
        'rootd_allow.txt' = 'cat /data/local/tmp/rootd.allow 2>&1'
        'rootd_admin.txt' = 'cat /data/local/tmp/rootd.admin 2>&1'
        'rootd_requests.txt' = 'cat /data/local/tmp/rootd.requests 2>&1'
        'hide_config.txt' = 'cat /data/adb/temproot_hide/config 2>&1'
        'hide_daemon_tail.txt' = 'tail -n 120 /data/adb/temproot_hide/daemon.log 2>&1'
        'moduled_list.txt' = '/data/adb/moduled/moduled --ctl list 2>&1'
        'moduled_daemon_tail.txt' = 'tail -n 150 /data/adb/moduled/logs/daemon.log 2>&1'
        'modules.txt' = 'for d in /data/adb/modules/*; do [ -d "$d" ] || continue; echo "==== $d ===="; cat "$d/module.prop" 2>/dev/null; echo; [ -f "$d/disable" ] && echo DISABLED; done'
        'logs_tail.txt' = 'for f in /data/local/tmp/watchdog.log /data/local/tmp/suinject.log /data/local/tmp/modules.log; do echo "==== $f ===="; tail -n 120 "$f" 2>&1; done'
        'rootd_access_tail.txt' = 'tail -n 120 /data/local/tmp/rootd.access.log 2>&1'
        'pstore.txt' = 'ls -l /sys/fs/pstore 2>&1; for f in /sys/fs/pstore/*; do [ -f "$f" ] || continue; echo "==== $f ===="; tail -n 80 "$f" 2>&1; done'
    }
    $note = "root_mode={0}`nserial={1}`n" -f $rooted, $script:Serial
    Set-Content -LiteralPath (Join-Path $outDir '00_collect_info.txt') -Value $note -Encoding UTF8
    foreach ($k in $commands.Keys) {
        $txt = ''
        if ($rooted) { $txt = AsRoot $commands[$k] } else { $txt = Sh $commands[$k] }
        Set-Content -LiteralPath (Join-Path $outDir $k) -Value $txt -Encoding UTF8
    }
    $zip = Join-Path (Join-Path $script:Root 'forensics') ("forensics_{0}.zip" -f $stamp)
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
    try {
        Compress-Archive -Path (Join-Path $outDir '*') -DestinationPath $zip -Force
        Say ("[+] 取证包已生成: {0}" -f $zip) 'Green'
        Say ("    目录: {0}" -f $outDir) 'DarkGray'
    } catch {
        Say ("[!] ZIP 打包失败，保留目录: {0}（{1}）" -f $outDir, $_.Exception.Message) 'Yellow'
    }
    return 0
}

function Get-SnapshotData {
    $f = Get-Facts
    $rooted = Test-Root
    $allowRaw = (AsRoot 'cat /data/local/tmp/rootd.allow 2>/dev/null').Trim()
    $adminRaw = (AsRoot 'cat /data/local/tmp/rootd.admin 2>/dev/null').Trim()
    $hideRaw = (AsRoot 'cat /data/adb/temproot_hide/config 2>/dev/null').Trim()
    $modsRaw = (AsRoot 'for d in /data/adb/modules/*; do [ -d "$d" ] || continue; id=""; ver=""; managed="0"; while IFS="=" read -r k v; do case "$k" in id) id="$v";; version) ver="$v";; managed) managed="$v";; esac; done < "$d/module.prop" 2>/dev/null; dis="0"; [ -f "$d/disable" ] && dis="1"; printf "%s|%s|%s|%s\n" "$(basename "$d")" "$ver" "$managed" "$dis"; done').Trim()
    $allow = @(); if ($allowRaw) { $allow = @($allowRaw -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    $hide = @(); if ($hideRaw -and $hideRaw -notmatch 'No such file') { $hide = @($hideRaw -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    $mods = @()
    if ($modsRaw) {
        foreach ($ln in ($modsRaw -split "`r?`n")) {
            $ln = $ln.Trim(); if (-not $ln) { continue }
            $p = $ln -split '\|'
            if ($p.Count -ge 4) { $mods += [pscustomobject]@{ id = $p[0]; version = $p[1]; managed = $p[2]; disabled = $p[3] } }
        }
    }
    return [pscustomobject]@{
        schema = 1
        timestamp = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        serial = $script:Serial
        model = $f.model
        build_display = $f.display
        kernel_release = $f.kernel
        ota_fingerprint = $f.fingerprint
        security_patch = $f.patch
        rooted = $rooted
        admin = $adminRaw
        whitelist = $allow
        hide_config = $hide
        modules = $mods
    }
}

function Invoke-Snapshot {
    Start-ActionLog 'snapshot'
    if (-not (Resolve-Adb)) { return 1 }
    if (-not (Select-Device 5)) { Say "[x] 未发现设备" 'Red'; return 1 }
    $dir = Join-Path $script:Root 'snapshots'
    $null = New-Item -ItemType Directory -Path $dir -Force
    $snap = Get-SnapshotData
    $path = Join-Path $dir ("snapshot_{0}.json" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
    $snap | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding UTF8
    Say ("[+] 配置快照已保存: {0}" -f $path) 'Green'
    Say ("    白名单 {0} 项 / 模块 {1} 个 / hide 配置 {2} 行 / rooted={3}" -f @($snap.whitelist).Count, @($snap.modules).Count, @($snap.hide_config).Count, $snap.rooted) 'DarkGray'
    return 0
}

function Invoke-SnapshotDiff {
    Start-ActionLog 'snapshot-diff'
    if (-not (Resolve-Adb)) { return 1 }
    if (-not (Select-Device 5)) { Say "[x] 未发现设备" 'Red'; return 1 }
    $snapPath = $File
    if (-not $snapPath) {
        $dir = Join-Path $script:Root 'snapshots'
        if (Test-Path -LiteralPath $dir) {
            $latest = Get-ChildItem -LiteralPath $dir -Filter 'snapshot_*.json' | Sort-Object Name | Select-Object -Last 1
            if ($latest) { $snapPath = $latest.FullName }
        }
    }
    if (-not $snapPath -or -not (Test-Path -LiteralPath $snapPath)) { Say "[x] 找不到快照文件，请先运行 snapshot 或用 -File 指定" 'Red'; return 1 }
    $old = Get-Content -LiteralPath $snapPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $cur = Get-SnapshotData
    $diff = 0
    Say ("[*] 对比快照: {0}" -f $snapPath) 'Cyan'
    foreach ($field in @('model','build_display','kernel_release','ota_fingerprint','security_patch','rooted','admin')) {
        $a = [string]$old.$field; $b = [string]$cur.$field
        if ($a -ne $b) { Say ("[DIFF] {0}: {1} -> {2}" -f $field, $a, $b) 'Yellow'; $diff++ }
    }
    $oldW = @($old.whitelist | ForEach-Object { [string]$_ }); $curW = @($cur.whitelist | ForEach-Object { [string]$_ })
    foreach ($w in ($curW | Where-Object { $oldW -notcontains $_ })) { Say ("[DIFF] 白名单新增: {0}" -f $w) 'Yellow'; $diff++ }
    foreach ($w in ($oldW | Where-Object { $curW -notcontains $_ })) { Say ("[DIFF] 白名单移除: {0}" -f $w) 'Yellow'; $diff++ }
    $oldH = @($old.hide_config | ForEach-Object { [string]$_ }); $curH = @($cur.hide_config | ForEach-Object { [string]$_ })
    foreach ($h in ($curH | Where-Object { $oldH -notcontains $_ })) { Say ("[DIFF] hide 配置新增: {0}" -f $h) 'Yellow'; $diff++ }
    foreach ($h in ($oldH | Where-Object { $curH -notcontains $_ })) { Say ("[DIFF] hide 配置移除: {0}" -f $h) 'Yellow'; $diff++ }
    $oldM = @{}; foreach ($m in @($old.modules)) { $oldM[[string]$m.id] = $m }
    $curM = @{}; foreach ($m in @($cur.modules)) { $curM[[string]$m.id] = $m }
    foreach ($id in $curM.Keys) {
        if (-not $oldM.ContainsKey($id)) { Say ("[DIFF] 模块新增: {0}" -f $id) 'Yellow'; $diff++ }
        else {
            foreach ($k in @('version','managed','disabled')) {
                if ([string]$oldM[$id].$k -ne [string]$curM[$id].$k) { Say ("[DIFF] 模块 {0} {1}: {2} -> {3}" -f $id, $k, $oldM[$id].$k, $curM[$id].$k) 'Yellow'; $diff++ }
            }
        }
    }
    foreach ($id in $oldM.Keys) { if (-not $curM.ContainsKey($id)) { Say ("[DIFF] 模块移除: {0}" -f $id) 'Yellow'; $diff++ } }
    if ($diff -eq 0) { Say "[+] 当前配置与快照一致" 'Green'; return 0 }
    Say ("[!] 发现 {0} 处差异" -f $diff) 'Yellow'
    return 2
}

function Invoke-OtaGuard {
    Start-ActionLog 'ota-guard'
    if (-not (Load-Manifest)) { return 2 }
    if (-not (Resolve-Adb)) { return 2 }
    if (-not (Select-Device 5)) { Say "[x] 未发现设备" 'Red'; return 2 }
    $f = Get-Facts
    $bad = 0
    $checks = @(
        @('机型', $f.model, $script:Manifest.device.model),
        @('内核', $f.kernel, $script:Manifest.device.kernel_release),
        @('安全补丁', $f.patch, $script:Manifest.device.security_patch),
        @('OTA 指纹', $f.fingerprint, $script:Manifest.device.ota_fingerprint)
    )
    foreach ($c in $checks) {
        if ($c[1] -eq $c[2]) { Say ("[PASS] {0}: {1}" -f $c[0], $c[1]) 'Green' }
        else { Say ("[FAIL] {0}: 设备={1} 基线={2}" -f $c[0], $c[1], $c[2]) 'Red'; $bad++ }
    }
    if ($bad -eq 0) { Say "[+] OTA 守卫通过：当前系统在已验证基线上" 'Green'; return 0 }
    Say "[!] OTA 守卫拦截：系统已变化，请勿直接提权；等待重新验证负载/偏移后再更新 manifest。" 'Yellow'
    return 2
}

function Resolve-Target([string]$addr, [int]$port) {
    $a = $addr.Trim()
    if ($a -match ':\d+$') { return $a }
    return ("{0}:{1}" -f $a, $port)
}

function Invoke-Devices {
    Start-ActionLog 'devices'
    if (-not (Resolve-Adb)) { return 1 }
    Say ("[*] adb: {0}" -f $script:Adb) 'DarkGray'
    $raw = (& $script:Adb devices -l 2>&1 | Out-String).Trim()
    Say $raw 'White'
    Say "[i] USB 设备通常显示为序列号；无线设备显示为 IP:端口。配对/连接/切换请用主菜单 11.无线调试。" 'DarkGray'
    return 0
}

function Invoke-Connect {
    Start-ActionLog 'connect'
    if (-not (Resolve-Adb)) { return 1 }
    if (-not $Address -or -not $Address.Trim()) { Say "[x] 缺少 -Address（如 192.168.1.20 或 192.168.1.20:5555）" 'Red'; return 1 }
    $target = Resolve-Target $Address $Port
    Say ("[*] adb connect {0}" -f $target) 'Cyan'
    $out = (& $script:Adb connect $target 2>&1 | Out-String).Trim()
    Say $out 'Gray'
    if ($out -notmatch 'connected to|already connected') {
        Say "[x] 无线连接失败：请确认手机与电脑在同一局域网、无线调试开启且端口正确。" 'Red'
        return 1
    }
    $online = $false
    for ($i = 0; $i -lt 15; $i++) {
        $ser = @(Get-Serials)
        if ($ser -contains $target) { $online = $true; break }
        Start-Sleep -Milliseconds 300
    }
    if ($online) { Say ("[+] 无线设备在线: {0}" -f $target) 'Green'; return 0 }
    Say "[!] adb connect 已执行，但目标未出现在在线设备列表；请查看手机无线调试状态或重试。" 'Yellow'
    return 1
}

function Invoke-Pair {
    Start-ActionLog 'pair'
    if (-not (Resolve-Adb)) { return 1 }
    if (-not $Address -or -not $Address.Trim()) { Say "[x] 缺少 -Address（手机 IP）" 'Red'; return 1 }
    if ($PairPort -le 0 -or $PairPort -gt 65535) { Say "[x] 缺少或无效 -PairPort（1-65535，手机无线调试的配对端口）" 'Red'; return 1 }
    if (-not $Code -or -not $Code.Trim()) { Say "[x] 缺少 -Code（6 位配对码）" 'Red'; return 1 }
    $target = Resolve-Target $Address $PairPort
    Say ("[*] adb pair {0}" -f $target) 'Cyan'
    $out = (& $script:Adb pair $target $Code.Trim() 2>&1 | Out-String).Trim()
    Say $out 'Gray'
    if ($out -match 'Successfully paired') {
        Say "[+] 配对成功。请再用【无线连接】填写手机【无线调试】页面显示的 IP:端口（连接端口，不是配对端口）。" 'Green'
        return 0
    }
    Say "[x] 无线配对失败：请检查 IP、配对端口、6 位配对码，并确认电脑与手机在同一局域网。" 'Red'
    return 1
}

function Invoke-Tcpip {
    Start-ActionLog 'tcpip'
    if (-not (Resolve-Adb)) { return 1 }
    if ($Port -lt 1 -or $Port -gt 65535) { Say ("[x] TCP 端口无效: {0}" -f $Port) 'Red'; return 1 }
    if (-not (Select-Device 5)) { Say "[x] 未发现设备（请先用 USB 连接手机）" 'Red'; return 1 }
    $orig = $script:Serial
    if ($orig -match ':') {
        Say ("[x] 当前选中的是无线设备（{0}）；请先连接 USB 再执行一键开启无线调试。" -f $orig) 'Red'
        return 1
    }
    $wasRoot = Test-Root
    $net = Sh "ip -4 addr show wlan0 2>/dev/null; ip route 2>/dev/null"
    $ip = ''
    if ($net -match 'inet (\d{1,3}(?:\.\d{1,3}){3})/') { $ip = $Matches[1] }
    elseif ($net -match 'src (\d{1,3}(?:\.\d{1,3}){3})') { $ip = $Matches[1] }
    if (-not $ip) {
        Say "[x] 无法自动读取手机 Wi-Fi IP（确认手机已连 Wi-Fi；或改用【无线连接】手动填写 IP:端口）。" 'Red'
        return 1
    }
    Say ("[*] USB 设备: {0}   Wi-Fi IP: {1}   TCP 端口: {2}" -f $orig, $ip, $Port) 'Cyan'
    $out = (& $script:Adb -s $orig tcpip $Port 2>&1 | Out-String).Trim()
    Say $out 'Gray'
    Start-Sleep -Seconds 2
    $target = ("{0}:{1}" -f $ip, $Port)
    $out2 = (& $script:Adb connect $target 2>&1 | Out-String).Trim()
    Say $out2 'Gray'
    $online = $false
    for ($i = 0; $i -lt 15; $i++) {
        $ser = @(Get-Serials)
        if ($ser -contains $target) { $online = $true; break }
        Start-Sleep -Milliseconds 300
    }
    if ($online) {
        Say ("[+] 无线调试已开启并连接: {0}" -f $target) 'Green'
        Say "[i] 需要切回 USB 请在 W 菜单选【恢复 USB 模式】，或重新插拔数据线。" 'DarkGray'
        if ($wasRoot) {
            $script:Serial = $target
            $stillRoot = Test-Root
            if ($stillRoot) {
                Say "[i] 临时 Root 守护仍在线。" 'Green'
            } else {
                Say "[!] 切换 ADB 模式会重启手机 adbd，本机实测临时 Root 守护(rootd/watchdog/moduled)已随之退出。" 'Yellow'
                Say "[!] 请回主菜单执行 2 重新提权（单次）；无线连接本身仍可用。切换 USB/无线前请留意此影响。" 'Yellow'
            }
        }
        return 0
    }
    Say "[!] 已发送 tcpip/connect，但无线设备未上线；请检查手机 Wi-Fi 与无线调试状态，必要时重新连接 USB。" 'Yellow'
    return 1
}

function Invoke-Disconnect {
    Start-ActionLog 'disconnect'
    if (-not (Resolve-Adb)) { return 1 }
    $target = ''
    if ($Address -and $Address.Trim()) { $target = $Address.Trim() }
    elseif ($script:Serial -match ':') { $target = $script:Serial }
    if ($target) {
        Say ("[*] adb disconnect {0}" -f $target) 'Cyan'
        $out = (& $script:Adb disconnect $target 2>&1 | Out-String).Trim()
    } else {
        Say "[*] adb disconnect（断开全部无线连接）" 'Cyan'
        $out = (& $script:Adb disconnect 2>&1 | Out-String).Trim()
    }
    Say $out 'Gray'
    return 0
}

function Invoke-Usb {
    Start-ActionLog 'usb'
    if (-not (Resolve-Adb)) { return 1 }
    if (-not (Select-Device 3)) { Say "[x] 未发现可操作设备（请连接 USB 或无线）" 'Red'; return 1 }
    $s = $script:Serial
    $wasRoot = Test-Root
    Say ("[*] adb -s {0} usb" -f $s) 'Cyan'
    $out = (& $script:Adb -s $s usb 2>&1 | Out-String).Trim()
    Say $out 'Gray'
    if ($s -match ':') { $script:Serial = '' }
    Start-Sleep -Seconds 2
    $raw = (& $script:Adb devices -l 2>&1 | Out-String).Trim()
    Say $raw 'Gray'
    if (Select-Device 6) {
        if ($wasRoot) {
            $stillRoot = Test-Root
            if ($stillRoot) {
                Say "[i] 临时 Root 守护仍在线。" 'Green'
            } else {
                Say "[!] 切换 ADB 模式会重启手机 adbd，本机实测临时 Root 守护已随之退出。" 'Yellow'
                Say "[!] 请回主菜单执行 2 重新提权（单次）。" 'Yellow'
            }
        }
        Say "[i] 已请求切回 USB 模式。" 'DarkGray'
        return 0
    }
    Say "[i] 已请求切回 USB 模式；未检测到在线设备，请确认 USB 线已连接并重新插拔。" 'Yellow'
    return 0
}

function Show-Help {
    Write-Host ""
    Write-Host "Z40pro工具箱 v1.2（NX701J）" -ForegroundColor Cyan
    Write-Host "  Z40pro工具箱.bat             唯一入口：主菜单 + 内置命令行 + 无线连接/USB（全部功能）"
    Write-Host "  便携设计:                     bin\\tool\\adb.exe 随包携带；所有日志/快照/取证均在工具箱目录内"
    Write-Host "  主菜单动作: status / root / doctor / safe / deploy / forensics / snapshot / snapshot-diff / ota-guard"
    Write-Host "  无线动作:   devices / pair / connect / tcpip / disconnect / usb"
    Write-Host "  命令行模式: 在主菜单选 A，输入 back 返回主菜单，输入 exit 退出工具箱"
    Write-Host "  动作参数:   -Serial <id> -Address <ip[:port]> -Port <5555> -PairPort <n> -Code <配对码> -DryRun -WithManager"
    Write-Host "  说明:       root 固定单次尝试；无线连接可选 USB 或 ADB TCP；多设备可用 -Serial 或 Z40PRO_SERIAL 指定"
    Write-Host ""
}

function Invoke-Action([string]$act) {
    switch ($act) {
        'status' { $c = Invoke-Status; return [int]$c }
        'root' { $c = Invoke-Root; return [int]$c }
        'deploy' { $c = Invoke-Deploy; return [int]$c }
        'doctor' { $c = Invoke-Doctor; return [int]$c }
        'safe' { $c = Invoke-Safe; return [int]$c }
        'forensics' { $c = Invoke-Forensics; return [int]$c }
        'snapshot' { $c = Invoke-Snapshot; return [int]$c }
        'snapshot-diff' { $c = Invoke-SnapshotDiff; return [int]$c }
        'ota-guard' { $c = Invoke-OtaGuard; return [int]$c }
        'devices' { $c = Invoke-Devices; return [int]$c }
        'connect' { $c = Invoke-Connect; return [int]$c }
        'pair' { $c = Invoke-Pair; return [int]$c }
        'tcpip' { $c = Invoke-Tcpip; return [int]$c }
        'disconnect' { $c = Invoke-Disconnect; return [int]$c }
        'usb' { $c = Invoke-Usb; return [int]$c }
        'help' { Show-Help; return 0 }
        default { return 0 }
    }
}

if ($Action -eq 'menu') {
    while ($true) {
        Write-Host ""
        Write-Host "================ Z40pro工具箱 ================" -ForegroundColor Cyan
        Write-Host "  1. 状态总览 (status)"
        Write-Host "  2. 一键提权 (root，单次尝试)"
        Write-Host "  3. 体检诊断 (doctor)"
        Write-Host "  4. 安全维护 (safe)"
        Write-Host "  5. 采集取证包 (forensics)"
        Write-Host "  6. 保存配置快照 (snapshot)"
        Write-Host "  7. 对比配置快照 (snapshot-diff)"
        Write-Host "  8. OTA 守卫检查 (ota-guard)"
        Write-Host "  9. 校验并推送负载 (deploy)"
        Write-Host "  0. 退出"
        $choice = Read-Host "请选择"
        $map = @{ '1'='status'; '2'='root'; '3'='doctor'; '4'='safe'; '5'='forensics'; '6'='snapshot'; '7'='snapshot-diff'; '8'='ota-guard'; '9'='deploy'; '0'='exit' }
        if (-not $map.ContainsKey($choice)) { Write-Host "无效选择" -ForegroundColor Yellow; continue }
        if ($map[$choice] -eq 'exit') { break }
        $script:RunStamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        $code = Invoke-Action $map[$choice]
        Write-Host ("[退出码 {0}]" -f $code) -ForegroundColor DarkGray
        if ($map[$choice] -eq 'root' -or $map[$choice] -eq 'safe') {
            Write-Host "按回车继续..." -ForegroundColor DarkGray
            $null = Read-Host
        }
    }
    exit 0
}

$rc = Invoke-Action $Action
exit $rc