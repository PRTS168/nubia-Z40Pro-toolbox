# Z40pro工具箱 扩展功能引擎（隐藏配置、模块管理、备份恢复、常用工具）
# 兼容 Windows PowerShell 5.1 与 PowerShell 7
param(
    [Parameter(Position = 0)]
    [string]$Cmd = '',
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest = @()
)

$ErrorActionPreference = 'Continue'
$script:Root = $PSScriptRoot
$script:Adb = ''
$script:Serial = ''
$script:LastRootRc = 1

function Write-Err([string]$msg) { Write-Host ("[x] " + $msg) }
function Write-Ok([string]$msg) { Write-Host ("[+] " + $msg) }
function Write-Note([string]$msg) { Write-Host ("[*] " + $msg) }

function Initialize-Adb {
    if ($script:Adb -and (Test-Path -LiteralPath $script:Adb)) { return $true }
    $candidates = @()
    $candidates += (Join-Path $script:Root 'tool\Windows\adb.exe')
    $candidates += (Join-Path $script:Root 'tool\adb.exe')
    if ($env:Z40PRO_ADB) { $candidates += $env:Z40PRO_ADB }
    $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c)) { $script:Adb = $c; return $true }
    }
    Write-Err '找不到便携adb.exe，请确认bin\tool\Windows\adb.exe存在。'
    return $false
}

function Get-Serials {
    $lines = & $script:Adb devices 2>$null
    $res = @()
    foreach ($l in $lines) { if ($l -match '^(\S+)\s+device(\s|$)') { $res += $Matches[1] } }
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
                Write-Err ("发现多台ADB设备: " + ($ser -join ', ') + "。请只保留一台，或设置环境变量 Z40PRO_SERIAL。")
                return $false
            }
        }
        if ((Get-Date) -ge $deadline) { return $false }
        Start-Sleep -Milliseconds 400
    }
}
function Need-Device([int]$WaitSec = 3) {
    if (-not (Initialize-Adb)) { exit 1 }
    if (-not (Select-Device $WaitSec)) {
        Write-Err '未发现已授权的ADB设备，请检查数据线、USB调试授权或无线连接。'
        exit 1
    }
}

function Invoke-AdbShell([string]$cmd) {
    $out = & $script:Adb -s $script:Serial shell $cmd 2>&1
    return (($out | Out-String).Trim())
}

function Test-RootReady {
    if (-not $script:Adb -or -not $script:Serial) { return $false }
    $u = Invoke-AdbShell "su -c 'id -u' 2>/dev/null"
    $u = ($u -replace '\s+', ' ').Trim()
    return ($u -eq '0')
}

function Assert-Root {
    if (-not (Test-RootReady)) {
        Write-Err 'Root未就绪，请先运行主菜单 1.获取Root。'
        exit 1
    }
}

function Invoke-RootScript([string]$code) {
    $tail = @'
__rc=$?
echo ""
echo "@@RC=$__rc"
exit $__rc
'@
    $full = $code + "`n" + $tail
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($full))
    $raw = & $script:Adb -s $script:Serial shell ("echo " + $b64 + " | base64 -d | su -c sh") 2>&1
    $text = (($raw | Out-String) -replace "`r`n", "`n").TrimEnd()
    $rc = -1
    $kept = @()
    foreach ($line in ($text -split "`n")) {
        if ($line -match '^@@RC=(\d+)$') { $rc = [int]$Matches[1] }
        else { $kept += $line }
    }
    if ($rc -lt 0) {
        if ($LASTEXITCODE -ne 0) { $rc = [int]$LASTEXITCODE } else { $rc = 1 }
    }
    $script:LastRootRc = $rc
    return (($kept -join "`n").Trim())
}

function Get-EngineExe {
    $p = Get-Command powershell.exe -ErrorAction SilentlyContinue
    if ($p) { return $p.Source }
    $p = Get-Command pwsh.exe -ErrorAction SilentlyContinue
    if ($p) { return $p.Source }
    $p = Get-Command pwsh -ErrorAction SilentlyContinue
    if ($p) { return $p.Source }
    Write-Err '找不到PowerShell可执行文件。'
    return ''
}

function Invoke-Engine([string]$Action, [string[]]$Extra = @(), [switch]$Localize) {
    $ps = Get-EngineExe
    if (-not $ps) { return 1 }
    $pargs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $script:Root 'pc_toolbox.ps1'), '-Action', $Action)
    if ($Extra.Count -gt 0) { $pargs += $Extra }
    $out = & $ps @pargs 2>&1
    $rc = 0
    if ($null -ne $LASTEXITCODE) { $rc = [int]$LASTEXITCODE }
    foreach ($line in @($out)) {
        $s = [string]$line
        if ($Localize) {
            if ($s -match '^=== Z40pro工具箱 / .* ===$') { continue }
            $s = $s.Replace('[PASS]', '[通过]').Replace('[FAIL]', '[失败]').Replace('[WARN]', '[警告]').Replace('[INFO]', '[提示]').Replace('[DIFF]', '[变化]')
            $s = $s.Replace('FAIL=', '失败=').Replace('WARN=', '警告=')
        }
        Write-Host $s
    }
    return $rc
}

function Get-ProcMap {
    $out = Invoke-AdbShell "ps -A -o PID,ARGS 2>/dev/null | grep -E 'rootd4|watchdog|moduled|temproot-hide' | grep -v grep"
    $map = @{ rootd4 = ''; watchdog = ''; moduled = ''; hide = '' }
    foreach ($line in ($out -split "`r?`n")) {
        if ($line -match '^\s*(\d+)\s+(.+)$') {
            $procPid = $Matches[1]
            $procArgs = $Matches[2]
            if ($procArgs -match 'rootd4') { $map.rootd4 = $procPid }
            elseif ($procArgs -match 'watchdog') { $map.watchdog = $procPid }
            elseif ($procArgs -match 'moduled') { $map.moduled = $procPid }
            elseif ($procArgs -match 'temproot-hide') { $map.hide = $procPid }
        }
    }
    return $map
}

function Format-Size([string]$text) {
    $n = 0
    [void][long]::TryParse($text.Trim(), [ref]$n)
    if ($n -ge 1048576) { return ('{0:N1} MB' -f ($n / 1048576.0)) }
    if ($n -ge 1024) { return ('{0:N1} KB' -f ($n / 1024.0)) }
    return ("$n B")
}

function Get-ProductName {
    $p = Join-Path $script:Root 'conf\user.bat'
    if (Test-Path -LiteralPath $p) {
        $t = [IO.File]::ReadAllText($p, [Text.Encoding]::GetEncoding(936))
        if ($t -match 'set\s+product=([A-Za-z0-9_]+)') { return $Matches[1] }
    }
    return 'NX701J'
}

# ---------------- 基础状态 ----------------

function Invoke-Verify {
    Need-Device 3
    if (-not (Test-RootReady)) {
        Write-Host 'Root状态: 未提权'
        Write-Host '提示: 请在主菜单选择 1.获取Root。'
        exit 1
    }
    $p = Get-ProcMap
    $enf = (Invoke-AdbShell 'getenforce').Trim()
    Write-Host ("Root状态: 已就绪 (uid=0, getenforce=" + $enf + ")")
    Write-Host ("守护进程: rootd4=" + $(if ($p.rootd4) { $p.rootd4 } else { '未运行' }) + "  watchdog=" + $(if ($p.watchdog) { $p.watchdog } else { '未运行' }) + "  moduled=" + $(if ($p.moduled) { $p.moduled } else { '未运行' }) + "  temproot-hide=" + $(if ($p.hide) { $p.hide } else { '未运行' }))
    if (-not $p.rootd4 -or -not $p.watchdog) {
        Write-Err '核心守护进程不完整，建议重新获取Root或运行环境体检。'
        exit 1
    }
    exit 0
}

# ---------------- 环境隐藏 ----------------

function Get-HideConfig {
    $raw = Invoke-RootScript "cat /data/adb/temproot_hide/config 2>/dev/null"
    $cfg = @{
        enabled = '1'; hide_overlay = '1'; hide_selinux = '1'; hide_tmp = '1'
        poll_ms = '8'; audit_ms = '5000'; full_ms = '10000'
        skip_packages = 'org.temproot.manager'
    }
    foreach ($line in ($raw -split "`r?`n")) {
        if ($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*?)\s*$') {
            $k = $Matches[1]; $v = $Matches[2]
            if ($cfg.ContainsKey($k) -or $k -in @('hide_ctx', 'verbose')) { $cfg[$k] = $v }
            else { $cfg[$k] = $v }
        }
    }
    return $cfg
}

function Set-HideConfigValue([string]$key, [string]$value) {
    $old = Invoke-RootScript "cat /data/adb/temproot_hide/config 2>/dev/null"
    $lines = @()
    $found = $false
    foreach ($line in ($old -split "`r?`n")) {
        if ($line -match ('^\s*' + [regex]::Escape($key) + '=')) {
            if (-not $found) { $lines += ($key + '=' + $value); $found = $true }
        } elseif ($line.Trim().Length -gt 0) {
            $lines += $line.TrimEnd()
        }
    }
    if (-not $found) { $lines += ($key + '=' + $value) }
    $content = ($lines -join "`n") + "`n"
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($content))
    $code = "echo " + $b64 + " | base64 -d > /data/adb/temproot_hide/config.new`nchmod 600 /data/adb/temproot_hide/config.new`nmv -f /data/adb/temproot_hide/config.new /data/adb/temproot_hide/config`necho OK"
    $out = Invoke-RootScript $code
    if ($script:LastRootRc -ne 0 -or $out -notmatch 'OK') {
        Write-Err '写入隐藏配置失败，请检查Root状态与模块目录。'
        exit 1
    }
}

function Get-SkipList([hashtable]$cfg) {
    $list = @()
    if ($cfg.ContainsKey('skip_packages')) {
        foreach ($x in ($cfg.skip_packages -split ',')) {
            $t = $x.Trim()
            if ($t -and $t -ne 'org.temproot.manager' -and ($list -notcontains $t)) { $list += $t }
        }
    }
    return $list
}

function Is-EnabledValue([string]$v) {
    return ($v.Trim() -eq '1')
}

function Invoke-HideStatus {
    Need-Device 3
    if (-not (Test-RootReady)) {
        Write-Host 'Root状态: 未提权'
        Write-Host '提示: 环境隐藏依赖临时Root，请先运行主菜单 1.获取Root。'
        exit 1
    }
    $prop = Invoke-RootScript "cat /data/adb/modules/temproot_hide/module.prop 2>/dev/null"
    if (-not $prop) {
        Write-Host '隐藏模块: 未安装（找不到 /data/adb/modules/temproot_hide）'
        exit 1
    }
    $cfg = Get-HideConfig
    $p = Get-ProcMap
    $dis = (Invoke-RootScript "if [ -f /data/adb/modules/temproot_hide/disable ]; then echo 1; else echo 0; fi").Trim()
    $sz = (Invoke-RootScript "stat -c %s /data/adb/temproot_hide/daemon.log 2>/dev/null").Trim()
    $ver = ''
    foreach ($l in ($prop -split "`r?`n")) { if ($l -match '^version=(.+)$') { $ver = $Matches[1].Trim() } }
    $skip = Get-SkipList $cfg
    Write-Host 'Root守护: 已就绪'
    Write-Host ("隐藏模块: 已安装 (temproot_hide " + $ver + ")")
    Write-Host ("守护进程: " + $(if ($p.hide) { '运行中 (pid=' + $p.hide + ')' } else { '未运行' }))
    Write-Host ("模块状态: " + $(if ($dis -eq '1') { '已禁用(disable)' } else { '已启用' }))
    Write-Host ("隐藏开关: " + $(if (Is-EnabledValue $cfg.enabled) { '已开启' } else { '已关闭' }))
    Write-Host ("隐藏项目: su挂载=" + $(if (Is-EnabledValue $cfg.hide_overlay) { '开' } else { '关' }) + "  SELinux=" + $(if (Is-EnabledValue $cfg.hide_selinux) { '开' } else { '关' }) + "  临时目录=" + $(if (Is-EnabledValue $cfg.hide_tmp) { '开' } else { '关' }))
    $extra = if ($skip.Count -gt 0) { $skip -join ', ' } else { '无' }
    Write-Host ("白名单: 内置 org.temproot.manager / 额外: " + $extra)
    Write-Host ("日志大小: " + (Format-Size $sz))
    exit 0
}

function Invoke-HideItems {
    Need-Device 3
    Assert-Root
    $cfg = Get-HideConfig
    Write-Host ("su挂载(overlay): " + $(if (Is-EnabledValue $cfg.hide_overlay) { '开启' } else { '关闭' }))
    Write-Host ("SELinux状态: " + $(if (Is-EnabledValue $cfg.hide_selinux) { '开启' } else { '关闭' }))
    Write-Host ("临时目录文件: " + $(if (Is-EnabledValue $cfg.hide_tmp) { '开启' } else { '关闭' }))
    exit 0
}

function Invoke-HideToggle([string]$key) {
    Need-Device 3
    Assert-Root
    $names = @{ enabled = '环境隐藏总开关'; hide_overlay = '隐藏su挂载(overlay)'; hide_selinux = '隐藏SELinux状态'; hide_tmp = '隐藏临时目录文件' }
    if (-not $names.ContainsKey($key)) { Write-Err '无效的隐藏配置项。'; exit 1 }
    $cfg = Get-HideConfig
    $cur = if ($cfg.ContainsKey($key)) { $cfg[$key] } else { '1' }
    $new = if (Is-EnabledValue $cur) { '0' } else { '1' }
    Set-HideConfigValue $key $new
    Start-Sleep -Milliseconds 1200
    $state = if ($new -eq '1') { '开启' } else { '关闭' }
    Write-Ok ($names[$key] + '已切换为: ' + $state)
    exit 0
}

function Invoke-HideSkipList {
    Need-Device 3
    Assert-Root
    $cfg = Get-HideConfig
    $skip = Get-SkipList $cfg
    Write-Host '内置白名单(固定): org.temproot.manager'
    if ($skip.Count -eq 0) { Write-Host '额外白名单: 无' }
    else {
        Write-Host ("额外白名单(" + $skip.Count + "):")
        foreach ($p in $skip) { Write-Host ("  " + $p) }
    }
    exit 0
}

function Invoke-HideSkipAdd([string]$raw) {
    Need-Device 3
    Assert-Root
    if (-not $raw) { Write-Err '缺少包名。'; exit 1 }
    $cfg = Get-HideConfig
    $skip = @(Get-SkipList $cfg)
    $installedRaw = Invoke-AdbShell 'pm list packages 2>/dev/null'
    $added = @(); $warn = @(); $bad = @()
    foreach ($x in ($raw -split '[,;\s]+')) {
        $pkg = $x.Trim()
        if (-not $pkg) { continue }
        if ($pkg -eq 'org.temproot.manager') { continue }
        if ($pkg -notmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$') { $bad += $pkg; continue }
        if ($skip -notcontains $pkg) { $skip += $pkg; $added += $pkg }
        if ($installedRaw -notmatch ('package:' + [regex]::Escape($pkg) + '(\s|$)')) { $warn += $pkg }
    }
    if ($bad.Count -gt 0) { Write-Err ("包名格式错误: " + ($bad -join ', ')); exit 1 }
    if ($added.Count -eq 0 -and $warn.Count -eq 0) { Write-Host '没有需要新增的白名单包。'; exit 0 }
    Set-HideConfigValue 'skip_packages' ((@('org.temproot.manager') + $skip) -join ',')
    Start-Sleep -Milliseconds 1200
    if ($added.Count -gt 0) { Write-Ok ("已加入白名单: " + ($added -join ', ')) }
    if ($warn.Count -gt 0) { Write-Host ("[!] 当前设备未检测到已安装: " + ($warn -join ', ')) }
    exit 0
}

function Invoke-HideSkipRemove([string]$pkg) {
    Need-Device 3
    Assert-Root
    $pkg = $pkg.Trim()
    if (-not $pkg) { Write-Err '缺少包名。'; exit 1 }
    if ($pkg -eq 'org.temproot.manager') { Write-Err '内置白名单 org.temproot.manager 不可移除。'; exit 2 }
    if ($pkg -notmatch '^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$') { Write-Err '包名格式错误。'; exit 1 }
    $cfg = Get-HideConfig
    $skip = @(Get-SkipList $cfg)
    if ($skip -notcontains $pkg) { Write-Err ("白名单中不存在: " + $pkg); exit 1 }
    $new = @($skip | Where-Object { $_ -ne $pkg })
    Set-HideConfigValue 'skip_packages' ((@('org.temproot.manager') + $new) -join ',')
    Start-Sleep -Milliseconds 1200
    Write-Ok ("已从白名单移除: " + $pkg)
    exit 0
}

function Invoke-HideShow {
    Need-Device 3
    Assert-Root
    $raw = Invoke-RootScript "cat /data/adb/temproot_hide/config 2>/dev/null"
    if (-not $raw) { Write-Err '读取隐藏配置失败。'; exit 1 }
    Write-Host '--- /data/adb/temproot_hide/config ---'
    Write-Host $raw
    exit 0
}

function Invoke-HideLog {
    Need-Device 3
    Assert-Root
    $raw = Invoke-RootScript "tail -n 60 /data/adb/temproot_hide/daemon.log 2>/dev/null"
    if (-not $raw) { Write-Host '隐藏日志为空。'; exit 0 }
    Write-Host $raw
    exit 0
}

function Invoke-HideRestart {
    Need-Device 3
    Assert-Root
    $p = Get-ProcMap
    $old = $p.hide
    $code = "nohup sh /data/adb/modules/temproot_hide/service.sh </dev/null >/dev/null 2>&1 &`necho STARTED"
    $null = Invoke-RootScript $code
    Start-Sleep -Milliseconds 1500
    $newp = Get-ProcMap
    if ($newp.hide) {
        Write-Ok ("隐藏服务已重启: " + $(if ($old) { $old } else { '无' }) + " -> " + $newp.hide)
        exit 0
    }
    $dis = (Invoke-RootScript "if [ -f /data/adb/modules/temproot_hide/disable ]; then echo 1; else echo 0; fi").Trim()
    if ($dis -eq '1') { Write-Host '模块处于禁用状态，隐藏服务未启动。'; exit 1 }
    Write-Err '隐藏服务重启后未检测到进程，请查看隐藏日志。'
    exit 1
}

function Invoke-HideReset {
    Need-Device 3
    Assert-Root
    $content = @'
# temproot_hide config
enabled=1
hide_overlay=1
hide_selinux=1
hide_tmp=1
poll_ms=8
audit_ms=5000
full_ms=10000
skip_packages=org.temproot.manager
'@
    $content = ($content -replace "`r`n", "`n").TrimEnd() + "`n"
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($content))
    $code = "echo " + $b64 + " | base64 -d > /data/adb/temproot_hide/config.new`nchmod 600 /data/adb/temproot_hide/config.new`nmv -f /data/adb/temproot_hide/config.new /data/adb/temproot_hide/config`necho OK"
    $out = Invoke-RootScript $code
    if ($script:LastRootRc -ne 0 -or $out -notmatch 'OK') { Write-Err '恢复默认配置失败。'; exit 1 }
    Start-Sleep -Milliseconds 1200
    Write-Ok '隐藏配置已恢复默认并热加载。'
    exit 0
}

# ---------------- 模块管理 ----------------

function Get-ModuleInventory {
    $raw = Invoke-RootScript @'
for d in /data/adb/modules/*; do
  [ -d "$d" ] || continue
  echo "@@MOD"
  echo "DIR=$d"
  cat "$d/module.prop" 2>/dev/null
  echo "@@PROPEND"
  if [ -f "$d/disable" ]; then echo "DISABLED=1"; else echo "DISABLED=0"; fi
done
echo "@@CTL"
/data/adb/moduled/moduled --ctl list 2>&1
'@
    $items = @()
    $ctl = @{}
    $mode = 'idle'
    $cur = $null
    foreach ($line in ($raw -split "`n")) {
        $s = $line.TrimEnd()
        if ($s -eq '@@MOD') {
            if ($cur) { $items += $cur }
            $cur = New-Object psobject -Property @{
                Dir = ''; Id = ''; Name = ''; Version = ''; Description = ''
                Managed = $false; Disabled = $false; Ctl = ''; CtlPid = ''
            }
            $mode = 'mod'
            continue
        }
        if ($s -eq '@@PROPEND') { $mode = 'disabled'; continue }
        if ($s -eq '@@CTL') {
            if ($cur) { $items += $cur }
            $cur = $null
            $mode = 'ctl'
            continue
        }
        if ($mode -eq 'mod') {
            if ($s -match '^DIR=(.+)$') { $cur.Dir = $Matches[1] }
            elseif ($s -match '^([A-Za-z0-9_.-]+)=(.*)$') {
                $k = $Matches[1].ToLower(); $v = $Matches[2].Trim()
                if ($k -eq 'id') { $cur.Id = $v }
                elseif ($k -eq 'name') { $cur.Name = $v }
                elseif ($k -eq 'version') { $cur.Version = $v }
                elseif ($k -eq 'description') { $cur.Description = $v }
                elseif ($k -eq 'managed') { if ($v -eq '1') { $cur.Managed = $true } }
            }
        } elseif ($mode -eq 'disabled') {
            if ($s -match '^DISABLED=([01])$') { $cur.Disabled = ($Matches[1] -eq '1') }
        } elseif ($mode -eq 'ctl') {
            if ($s -match '^M\t([^\t]+)\t([^\t]+)\t([^\t]+)\t') {
                $ctl[$Matches[1]] = @{ State = $Matches[2]; Pid = $Matches[3] }
            }
        }
    }
    if ($cur) { $items += $cur }
    foreach ($it in $items) {
        if (-not $it.Id) {
            if ($it.Dir) { $it.Id = Split-Path -Leaf $it.Dir } else { $it.Id = 'unknown' }
        }
        if ($ctl.ContainsKey($it.Id)) {
            $it.Managed = $true
            $it.Ctl = $ctl[$it.Id].State
            $it.CtlPid = $ctl[$it.Id].Pid
        }
    }
    return $items
}

function Get-CoreIds { return @('temproot_hide', 'moduled_runtime') }

function Get-CtlStateText([string]$state) {
    switch ($state) {
        'running' { return '运行中' }
        'disabled' { return '已禁用' }
        'stopped' { return '已停止' }
        'not_running' { return '未启动' }
        'restarting' { return '重启中' }
        'queued' { return '排队中' }
        default { if ($state) { return $state } else { return '未知' } }
    }
}

function Find-ModuleRow($inv, [string]$id) {
    foreach ($it in $inv) { if ($it.Id -eq $id) { return $it } }
    return $null
}

function Is-CoreModule([string]$id) { return ((Get-CoreIds) -contains $id) }

function Invoke-ModList {
    Need-Device 3
    if (-not (Test-RootReady)) {
        Write-Host 'Root状态: 未提权，模块列表不可用。请先运行主菜单 1.获取Root。'
        exit 1
    }
    $inv = @(Get-ModuleInventory)
    $p = Get-ProcMap
    $extra = @($inv | Where-Object { -not (Is-CoreModule $_.Id) })
    $core = @($inv | Where-Object { Is-CoreModule $_.Id })
    foreach ($it in @($core + $extra)) {
        $tag = if (Is-CoreModule $it.Id) { '[核心]' } elseif ($it.Managed) { '[受管]' } else { '[旧式]' }
        $state = ''
        if ($it.Managed) { $state = Get-CtlStateText $it.Ctl; if ($it.Ctl -eq 'running' -and $it.CtlPid) { $state = $state + ' pid=' + $it.CtlPid } }
        elseif ($it.Disabled) { $state = '已禁用' }
        else {
            $state = '已启用'
            if ($it.Id -eq 'temproot_hide') {
                if ($p.hide) { $state = '已启用 守护运行中 pid=' + $p.hide } else { $state = '已启用 守护未运行' }
            }
        }
        $name = if ($it.Name) { $it.Name } else { '(未命名模块)' }
        $ver = if ($it.Version) { ' v' + $it.Version } else { '' }
        Write-Host ("  " + $tag + " " + $it.Id + $ver + "  " + $state)
        Write-Host ("        " + $name)
    }
    exit 0
}

function Invoke-ModToggle([string]$id) {
    Need-Device 3
    Assert-Root
    $id = $id.Trim()
    if (-not $id -or $id -notmatch '^[A-Za-z0-9._-]+$') { Write-Err '模块ID格式错误。'; exit 1 }
    if (Is-CoreModule $id) { Write-Err ($id + ' 是核心模块，禁止通过工具箱禁用。'); exit 2 }
    $inv = @(Get-ModuleInventory)
    $m = Find-ModuleRow $inv $id
    if (-not $m) { Write-Err ("找不到模块: " + $id); exit 1 }
    $enable = ($m.Disabled -or $m.Ctl -eq 'disabled')
    if ($m.Managed) {
        $op = if ($enable) { 'enable' } else { 'disable' }
        $out = Invoke-RootScript ("/data/adb/moduled/moduled --ctl " + $op + " " + $id + " 2>&1")
        if ($script:LastRootRc -ne 0 -or $out -notmatch '^OK') {
            Write-Err ("moduled操作失败: " + $out)
            exit 1
        }
        Write-Ok ("已热" + $(if ($enable) { '启用' } else { '禁用' }) + ("受管模块: " + $id))
    } else {
        if ($enable) {
            $out = Invoke-RootScript ("rm -f /data/adb/modules/" + $id + "/disable; echo OK")
            Write-Ok ("已启用旧式模块: " + $id + " (下次获取Root生效)")
        } else {
            $out = Invoke-RootScript ("touch /data/adb/modules/" + $id + "/disable; echo OK")
            Write-Ok ("已禁用旧式模块: " + $id + " (下次获取Root生效)")
        }
    }
    exit 0
}

function Invoke-ModRestart([string]$id) {
    Need-Device 3
    Assert-Root
    $id = $id.Trim()
    if (-not $id -or $id -notmatch '^[A-Za-z0-9._-]+$') { Write-Err '模块ID格式错误。'; exit 1 }
    if (Is-CoreModule $id) { Write-Err ($id + ' 是核心模块，不支持热重启。'); exit 2 }
    $inv = @(Get-ModuleInventory)
    $m = Find-ModuleRow $inv $id
    if (-not $m) { Write-Err ("找不到模块: " + $id); exit 1 }
    if (-not $m.Managed) { Write-Host '该模块不是受管模块，不支持热重启。'; exit 2 }
    $out = Invoke-RootScript ("/data/adb/moduled/moduled --ctl restart " + $id + " 2>&1")
    if ($out -notmatch '^OK') { Write-Err ("重启失败: " + $out); exit 1 }
    Write-Ok ("已重启受管模块: " + $id)
    exit 0
}

function Invoke-ModLog([string]$id) {
    Need-Device 3
    Assert-Root
    $id = $id.Trim()
    if (-not $id -or $id -notmatch '^[A-Za-z0-9._-]+$') { Write-Err '模块ID格式错误。'; exit 1 }
    $inv = @(Get-ModuleInventory)
    $m = Find-ModuleRow $inv $id
    if (-not $m) { Write-Err ("找不到模块: " + $id); exit 1 }
    $text = ''
    if ($m.Managed) {
        $text = Invoke-RootScript ("tail -n 80 /data/adb/moduled/logs/" + $id + ".log 2>/dev/null")
    } else {
        $text = Invoke-RootScript ("grep -i '" + $id + "' /data/local/tmp/modules.log 2>/dev/null | tail -n 60")
    }
    if (-not $text) { Write-Host '暂无该模块的独立日志。'; exit 1 }
    Write-Host $text
    exit 0
}

function Invoke-ModInstall([string]$zipPath) {
    Need-Device 3
    Assert-Root
    if (-not $zipPath -or -not (Test-Path -LiteralPath $zipPath)) { Write-Err '找不到模块压缩包。'; exit 1 }
    if ([IO.Path]::GetExtension($zipPath).ToLower() -ne '.zip') { Write-Err '请选择 .zip 格式的模块包。'; exit 1 }
    $fi = Get-Item -LiteralPath $zipPath
    if ($fi.Length -gt 67108864) { Write-Err '模块包超过64MB，已拒绝安装。'; exit 1 }
    try { Add-Type -AssemblyName System.IO.Compression.FileSystem } catch { Write-Err '当前系统不支持zip解析。'; exit 1 }
    $stage = ''
    $remote = '/data/local/tmp/z40_modstage'
    $installed = $false
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
        try {
            $entries = @($zip.Entries)
            $propEntry = $null; $prefix = ''
            foreach ($e in $entries) {
                $n = ($e.FullName -replace '\\', '/')
                if ($n -eq 'module.prop') { $propEntry = $e; $prefix = ''; break }
            }
            if (-not $propEntry) {
                $cands = @()
                foreach ($e in $entries) {
                    $n = ($e.FullName -replace '\\', '/')
                    if ($n -match '^([^/]+)/module\.prop$') { $cands += $e }
                }
                if ($cands.Count -eq 1) {
                    $propEntry = $cands[0]
                    $prefix = (($propEntry.FullName -replace '\\', '/') -replace 'module\.prop$', '')
                } elseif ($cands.Count -gt 1) {
                    throw '压缩包内存在多个 module.prop，无法确定模块根目录。'
                } else {
                    throw '压缩包根目录缺少 module.prop，不是有效的模块包。'
                }
            }
            if ($propEntry.Length -gt 65536) { throw 'module.prop 文件过大。' }
            $sr = New-Object IO.StreamReader($propEntry.Open(), [Text.Encoding]::UTF8, $true)
            try { $propText = $sr.ReadToEnd() } finally { $sr.Close() }
            $prop = @{ id = ''; name = ''; version = ''; managed = $false }
            foreach ($line in ($propText -split "`r?`n")) {
                if ($line -match '^\s*id\s*=\s*(.+?)\s*$') { $prop.id = $Matches[1] }
                elseif ($line -match '^\s*name\s*=\s*(.+?)\s*$') { $prop.name = $Matches[1] }
                elseif ($line -match '^\s*version\s*=\s*(.+?)\s*$') { $prop.version = $Matches[1] }
                elseif ($line -match '^\s*managed\s*=\s*1\s*$') { $prop.managed = $true }
            }
            $id = $prop.id
            if (-not $id -or $id -notmatch '^[A-Za-z0-9._-]{1,40}$' -or $id.StartsWith('.')) { throw 'module.prop 中缺少合法的 id。' }
            if (Is-CoreModule $id) { throw ('禁止安装覆盖核心模块: ' + $id) }
            $exists = (Invoke-RootScript ("if [ -d /data/adb/modules/" + $id + " ]; then echo 1; else echo 0; fi")).Trim()
            if ($exists -eq '1') { throw ('模块目录已存在: ' + $id + '，请先卸载旧模块。') }
            $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
            $stage = Join-Path (Join-Path $script:Root 'tmp') ('modstage_' + $id + '_' + $stamp)
            $null = New-Item -ItemType Directory -Path $stage -Force
            $stageFull = [IO.Path]::GetFullPath($stage + '\')
            $total = [long]0; $count = 0
            foreach ($e in $entries) {
                $name = ($e.FullName -replace '\\', '/')
                if ($name.EndsWith('/')) { continue }
                if ($name -match '^(__MACOSX/|\.DS_Store$)' -or $name -match '/\.DS_Store$') { continue }
                if ($prefix -and -not $name.StartsWith($prefix)) { continue }
                $rel = if ($prefix) { $name.Substring($prefix.Length) } else { $name }
                if (-not $rel) { continue }
                if ($rel.StartsWith('/') -or $rel -match '^[A-Za-z]:' -or ($rel -split '/') -contains '..') { throw ('压缩包包含非法路径: ' + $name) }
                $count += 1
                if ($count -gt 3000) { throw '模块文件数量超过3000个，已拒绝安装。' }
                $total += $e.Length
                if ($total -gt 104857600) { throw '模块解压后超过100MB，已拒绝安装。' }
                $dest = Join-Path $stage ($rel -replace '/', '\')
                $destFull = [IO.Path]::GetFullPath($dest)
                if (-not $destFull.StartsWith($stageFull, [StringComparison]::OrdinalIgnoreCase)) { throw ('压缩包路径越界: ' + $name) }
                $dir = Split-Path -Parent $destFull
                if ($dir -and -not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
                $inS = $e.Open()
                $outS = [IO.File]::Open($destFull, [IO.FileMode]::Create, [IO.FileAccess]::Write)
                try { $inS.CopyTo($outS) } finally { $outS.Close(); $inS.Close() }
            }
            if (-not (Test-Path -LiteralPath (Join-Path $stage 'module.prop'))) { throw '模块包缺少有效的 module.prop。' }
        } finally {
            $zip.Dispose()
        }
        $null = Invoke-RootScript ("rm -rf " + $remote + "; echo OK")
        $pout = & $script:Adb -s $script:Serial push $stage $remote 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { throw ('推送模块文件失败: ' + $pout.Trim()) }
        $code = @'
SRC=/data/local/tmp/z40_modstage
DST=/data/adb/modules/__ID__
if [ -d "$DST" ]; then echo EXISTS; exit 3; fi
mkdir -p /data/adb/modules
cp -r "$SRC" "$DST"
chown -R 0:0 "$DST"
chmod -R 755 "$DST"
chmod 644 "$DST/module.prop"
rm -rf "$SRC"
echo INSTALLED
'@.Replace('__ID__', $id)
        $iout = Invoke-RootScript $code
        if ($script:LastRootRc -ne 0 -or $iout -notmatch 'INSTALLED') { throw ('写入模块目录失败: ' + $iout) }
        $installed = $true
        $showName = if ($prop.name) { $prop.name } else { $id }
        Write-Ok ("模块安装完成: " + $id + " (" + $showName + " v" + $prop.version + ")")
        if ($prop.managed) {
            $null = Invoke-RootScript "/data/adb/moduled/moduled --ctl reload 2>&1"
            Start-Sleep -Milliseconds 800
            $st = Invoke-RootScript ("/data/adb/moduled/moduled --ctl status " + $id + " 2>&1")
            Write-Host ("moduled状态: " + $st.Trim())
        } else {
            Write-Host '提示: 旧式脚本模块已安装并启用，将在下次获取Root时生效。'
        }
    } catch {
        Write-Err $_.Exception.Message
        if (-not $installed) {
            $null = Invoke-RootScript ("rm -rf " + $remote + "; echo OK")
        }
    } finally {
        if ($stage -and (Test-Path -LiteralPath $stage)) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
    }
    if ($installed) { exit 0 } else { exit 1 }
}

function Invoke-ModUninstall([string]$id) {
    Need-Device 3
    Assert-Root
    $id = $id.Trim()
    if (-not $id -or $id -notmatch '^[A-Za-z0-9._-]+$') { Write-Err '模块ID格式错误。'; exit 1 }
    if (Is-CoreModule $id) { Write-Err ($id + ' 是核心模块，禁止卸载。'); exit 2 }
    $inv = @(Get-ModuleInventory)
    $m = Find-ModuleRow $inv $id
    if (-not $m) { Write-Err ("找不到模块: " + $id); exit 1 }
    if ($m.Managed) {
        $null = Invoke-RootScript ("/data/adb/moduled/moduled --ctl stop " + $id + " 2>&1")
    }
    $out = Invoke-RootScript ("rm -rf /data/adb/modules/" + $id + "`n/data/adb/moduled/moduled --ctl reload >/dev/null 2>&1`necho OK")
    $chk = (Invoke-RootScript ("if [ -d /data/adb/modules/" + $id + " ]; then echo 1; else echo 0; fi")).Trim()
    if ($chk -eq '1') { Write-Err '卸载失败，模块目录仍然存在。'; exit 1 }
    Write-Ok ("已卸载模块: " + $id)
    if (-not $m.Managed) { Write-Host '提示: 旧式模块若仍有后台脚本在运行，重新获取Root或重启后彻底退出。' }
    exit 0
}

# ---------------- 管理器 / 常用工具 ----------------

function Invoke-ManagerInfo {
    Need-Device 3
    $pkg = Invoke-AdbShell "pm list packages 2>/dev/null | grep '^package:org.temproot.manager$'"
    if (-not $pkg) {
        Write-Host '管理器: 未安装'
    } else {
        $dump = Invoke-AdbShell "dumpsys package org.temproot.manager 2>/dev/null | grep -E 'versionName|versionCode' | head -3"
        $ver = ''; $code = ''
        foreach ($l in ($dump -split "`r?`n")) {
            if ($l -match 'versionName=([^\s]+)') { $ver = $Matches[1] }
            if ($l -match 'versionCode=(\d+)') { $code = $Matches[1] }
        }
        Write-Host ("管理器: 已安装 v" + $ver + " (versionCode=" + $code + ")")
    }
    if (Test-RootReady) {
        $allow = Invoke-RootScript "cat /data/local/tmp/rootd.allow 2>/dev/null"
        $lines = @($allow -split "`r?`n" | Where-Object { $_.Trim().Length -gt 0 })
        Write-Host ("Root授权应用(" + $lines.Count + "):")
        if ($lines.Count -eq 0) { Write-Host '  无' }
        else { foreach ($l in $lines) { Write-Host ("  " + $l.Trim()) } }
    } else {
        Write-Host 'Root授权应用: Root未就绪，无法读取。'
    }
    exit 0
}

function Invoke-ManagerOpen {
    Need-Device 3
    $pkg = Invoke-AdbShell "pm list packages 2>/dev/null | grep '^package:org.temproot.manager$'"
    if (-not $pkg) { Write-Err '手机上尚未安装管理器，请先执行安装/更新管理面板。'; exit 1 }
    $out = Invoke-AdbShell "am start -n org.temproot.manager/.MainActivity 2>&1"
    if ($out -match 'Error|Exception') { Write-Err ("启动管理器失败: " + $out); exit 1 }
    Write-Ok '已在手机上打开临时Root管理器。'
    exit 0
}

function Invoke-InstallApk([string]$path) {
    Need-Device 3
    if (-not $path -or -not (Test-Path -LiteralPath $path)) { Write-Err '找不到APK文件。'; exit 1 }
    if ([IO.Path]::GetExtension($path).ToLower() -ne '.apk') { Write-Err '请选择 .apk 文件。'; exit 1 }
    $out = & $script:Adb -s $script:Serial install -r $path 2>&1 | Out-String
    $rc = $LASTEXITCODE
    Write-Host $out.Trim()
    if ($rc -ne 0 -or $out -notmatch 'Success') { Write-Err 'APK安装失败。'; exit 1 }
    Write-Ok 'APK安装完成。'
    exit 0
}

function Invoke-Screenshot {
    Need-Device 3
    $rem = '/sdcard/z40pro_shot_tmp.png'
    $null = Invoke-AdbShell ("rm -f " + $rem)
    $r = & $script:Adb -s $script:Serial shell screencap -p $rem 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { Write-Err ("截图失败: " + $r.Trim()); exit 1 }
    $dir = Join-Path $script:Root 'res\NX701J\screenshots'
    if (-not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $local = Join-Path $dir ('screenshot_' + $stamp + '.png')
    $p = & $script:Adb -s $script:Serial pull $rem $local 2>&1 | Out-String
    $null = Invoke-AdbShell ("rm -f " + $rem)
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $local) -or ((Get-Item -LiteralPath $local).Length -lt 1000)) {
        Write-Err ("截图文件拉取失败: " + $p.Trim())
        exit 1
    }
    Write-Ok ("截图已保存: " + $local)
    exit 0
}

function Invoke-Logcat {
    Need-Device 3
    $dir = Join-Path $script:Root 'logs'
    if (-not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $path = Join-Path $dir ('logcat_' + $stamp + '.log')
    $out = & $script:Adb -s $script:Serial logcat -d -v threadtime -t 400 2>&1 | Out-String
    [IO.File]::WriteAllText($path, $out, (New-Object Text.UTF8Encoding($false)))
    if (-not (Test-Path -LiteralPath $path)) { Write-Err '保存logcat失败。'; exit 1 }
    Write-Ok ("手机logcat已保存: " + $path)
    exit 0
}

# ---------------- 配置备份与恢复 ----------------

function Invoke-ConfigBackup {
    Need-Device 3
    Assert-Root
    $product = Get-ProductName
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $dst = Join-Path $script:Root ("res\" + $product + "\bak\config_" + $stamp)
    $null = New-Item -ItemType Directory -Path $dst -Force
    $cfg = Invoke-RootScript "cat /data/adb/temproot_hide/config 2>/dev/null"
    if (-not $cfg.Trim()) { Write-Err '读取隐藏配置失败，未创建备份。'; exit 1 }
    $allow = Invoke-RootScript "cat /data/local/tmp/rootd.allow 2>/dev/null"
    $prop = Invoke-RootScript "cat /data/adb/modules/temproot_hide/module.prop 2>/dev/null"
    $utf8 = New-Object Text.UTF8Encoding($false)
    [IO.File]::WriteAllText((Join-Path $dst 'temproot_hide_config.txt'), (($cfg -replace "`r`n", "`n").TrimEnd() + "`n"), $utf8)
    [IO.File]::WriteAllText((Join-Path $dst 'rootd.allow'), (($allow -replace "`r`n", "`n").TrimEnd() + $(if ($allow.Trim()) { "`n" } else { '' })), $utf8)
    $meta = @()
    $meta += 'Z40pro工具箱 配置备份'
    $meta += ('时间: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
    $meta += ('机型: ' + $product)
    $meta += ('隐藏配置: temproot_hide_config.txt')
    $meta += ('Root授权表: rootd.allow')
    $meta += ('说明: 可在工具箱 7.备份恢复配置 -> 2.恢复配置 中选择本文件夹恢复')
    [IO.File]::WriteAllText((Join-Path $dst 'backup_info.txt'), (($meta -join "`r`n") + "`r`n"), $utf8)
    if ($prop.Trim()) { [IO.File]::WriteAllText((Join-Path $dst 'temproot_hide_module.prop.txt'), $prop, $utf8) }
    $count = 0
    foreach ($x in ($allow -split "`r?`n")) { if ($x.Trim()) { $count += 1 } }
    Write-Ok ("配置已备份到: " + $dst)
    Write-Host ("备份内容: 隐藏配置 + Root授权表(" + $count + "项)")
    exit 0
}

function Invoke-ConfigRestore([string]$folder) {
    Need-Device 3
    Assert-Root
    if (-not $folder -or -not (Test-Path -LiteralPath $folder -PathType Container)) { Write-Err '找不到备份文件夹。'; exit 1 }
    $cfgPath = Join-Path $folder 'temproot_hide_config.txt'
    $allowPath = Join-Path $folder 'rootd.allow'
    if (-not (Test-Path -LiteralPath $cfgPath) -and -not (Test-Path -LiteralPath $allowPath)) {
        Write-Err '所选文件夹不是有效的配置备份（缺少 temproot_hide_config.txt / rootd.allow）。'
        exit 1
    }
    $utf8 = New-Object Text.UTF8Encoding($false)
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    try {
        if (Test-Path -LiteralPath $cfgPath) {
            $allowed = @('enabled', 'hide_overlay', 'hide_selinux', 'hide_tmp', 'hide_ctx', 'poll_ms', 'audit_ms', 'full_ms', 'verbose', 'skip_packages')
            $numKeys = @('enabled', 'hide_overlay', 'hide_selinux', 'hide_tmp', 'hide_ctx', 'poll_ms', 'audit_ms', 'full_ms', 'verbose')
            $lines = @()
            $hasEnabled = $false
            $curCfg = Invoke-RootScript "cat /data/adb/temproot_hide/config 2>/dev/null"
            [IO.File]::WriteAllText((Join-Path $folder ('pre_restore_' + $stamp + '_hide_config.txt')), $curCfg, $utf8)
            foreach ($line in ([IO.File]::ReadAllLines($cfgPath, [Text.Encoding]::UTF8))) {
                $t = $line.Trim()
                if (-not $t -or $t.StartsWith('#')) { continue }
                if ($t -notmatch '^([a-z_]+)=(.*)$') { throw ('隐藏配置格式错误: ' + $t) }
                $k = $Matches[1]; $v = $Matches[2].Trim()
                if ($allowed -notcontains $k) { throw ('隐藏配置包含不支持的项: ' + $k) }
                if ($numKeys -contains $k -and $v -notmatch '^\d+$') { throw ('隐藏配置项不是数字: ' + $k) }
                if ($k -eq 'skip_packages' -and $v -notmatch '^[A-Za-z0-9_.,-]*$') { throw 'skip_packages 含有非法字符。' }
                if ($k -eq 'enabled') { $hasEnabled = $true }
                $lines += ($k + '=' + $v)
            }
            if (-not $hasEnabled) { throw '隐藏配置缺少 enabled 项。' }
            $cfgText = ($lines -join "`n") + "`n"
            $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($cfgText))
            $code = "echo " + $b64 + " | base64 -d > /data/adb/temproot_hide/config.new`nchmod 600 /data/adb/temproot_hide/config.new`nmv -f /data/adb/temproot_hide/config.new /data/adb/temproot_hide/config`necho OK"
            $out = Invoke-RootScript $code
            if ($script:LastRootRc -ne 0 -or $out -notmatch 'OK') { throw '写入隐藏配置失败。' }
            $chk = Invoke-RootScript "cat /data/adb/temproot_hide/config 2>/dev/null"
            if ((($chk -replace "`r`n", "`n").Trim()) -ne (($cfgText -replace "`r`n", "`n").Trim())) { throw '隐藏配置回读校验失败。' }
            Write-Ok '环境隐藏配置已恢复，约1秒后自动热加载。'
        }
        if (Test-Path -LiteralPath $allowPath) {
            $curAllow = Invoke-RootScript "cat /data/local/tmp/rootd.allow 2>/dev/null"
            [IO.File]::WriteAllText((Join-Path $folder ('pre_restore_' + $stamp + '_rootd.allow')), $curAllow, $utf8)
            $lines = @()
            foreach ($line in ([IO.File]::ReadAllLines($allowPath, [Text.Encoding]::UTF8))) {
                $t = $line.Trim()
                if (-not $t) { continue }
                if ($t -notmatch '^(\d+)\s+([A-Za-z0-9_.:-]+)$') { throw ('Root授权表格式错误: ' + $t) }
                $lines += ($Matches[1] + ' ' + $Matches[2])
            }
            $allowText = if ($lines.Count -gt 0) { ($lines -join "`n") + "`n" } else { '' }
            $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($allowText))
            $code = "echo " + $b64 + " | base64 -d > /data/local/tmp/rootd.allow.new`nchmod 644 /data/local/tmp/rootd.allow.new`nmv -f /data/local/tmp/rootd.allow.new /data/local/tmp/rootd.allow`necho OK"
            $out = Invoke-RootScript $code
            if ($script:LastRootRc -ne 0 -or $out -notmatch 'OK') { throw '写入Root授权表失败。' }
            $chk = Invoke-RootScript "cat /data/local/tmp/rootd.allow 2>/dev/null"
            if ((($chk -replace "`r`n", "`n").Trim()) -ne (($allowText -replace "`r`n", "`n").Trim())) { throw 'Root授权表回读校验失败。' }
            Write-Ok ("Root授权表已恢复(" + $lines.Count + "项)，rootd即时生效。")
        }
    } catch {
        Write-Err ('恢复配置失败: ' + $_.Exception.Message)
        exit 1
    }
    exit 0
}

# ---------------- 主分发 ----------------

try {
    switch ($Cmd.ToLower()) {
        'root' { exit (Invoke-Engine 'root') }
        'verify' { Invoke-Verify }
        'doctor' { exit (Invoke-Engine 'doctor' -Localize) }
        'safe' { exit (Invoke-Engine 'safe' -Localize) }
        'snapshot' { exit (Invoke-Engine 'snapshot' -Localize) }
        'snapshot-diff' { exit (Invoke-Engine 'snapshot-diff' -Localize) }
        'ota-guard' { exit (Invoke-Engine 'ota-guard' -Localize) }
        'forensics' { exit (Invoke-Engine 'forensics' -Localize) }
        'deploy' { exit (Invoke-Engine 'deploy' -Localize) }
        'deploy-manager' { exit (Invoke-Engine 'deploy' @('-WithManager') -Localize) }
        'devices' { exit (Invoke-Engine 'devices') }
        'connect' {
            if ($Rest.Count -lt 1) { Write-Err '缺少无线地址。'; exit 1 }
            exit (Invoke-Engine 'connect' @('-Address', $Rest[0]))
        }
        'pair' {
            if ($Rest.Count -lt 3) { Write-Err '参数不足：需要 IP、配对端口、配对码。'; exit 1 }
            exit (Invoke-Engine 'pair' @('-Address', $Rest[0], '-PairPort', $Rest[1], '-Code', $Rest[2]))
        }
        'tcpip' {
            $p = if ($Rest.Count -ge 1 -and $Rest[0]) { $Rest[0] } else { '5555' }
            exit (Invoke-Engine 'tcpip' @('-Port', $p))
        }
        'disconnect' {
            if ($Rest.Count -ge 1 -and $Rest[0]) { exit (Invoke-Engine 'disconnect' @('-Address', $Rest[0])) }
            exit (Invoke-Engine 'disconnect')
        }
        'usb' { exit (Invoke-Engine 'usb') }
        'hide-status' { Invoke-HideStatus }
        'hide-items' { Invoke-HideItems }
        'hide-toggle' {
            $k = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-HideToggle $k
        }
        'hide-skip-list' { Invoke-HideSkipList }
        'hide-skip-add' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-HideSkipAdd $r
        }
        'hide-skip-remove' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-HideSkipRemove $r
        }
        'hide-show' { Invoke-HideShow }
        'hide-log' { Invoke-HideLog }
        'hide-restart' { Invoke-HideRestart }
        'hide-reset' { Invoke-HideReset }
        'mod-list' { Invoke-ModList }
        'mod-toggle' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-ModToggle $r
        }
        'mod-restart' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-ModRestart $r
        }
        'mod-log' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-ModLog $r
        }
        'mod-install' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-ModInstall $r
        }
        'mod-uninstall' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-ModUninstall $r
        }
        'manager-info' { Invoke-ManagerInfo }
        'manager-open' { Invoke-ManagerOpen }
        'install-apk' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-InstallApk $r
        }
        'screenshot' { Invoke-Screenshot }
        'logcat' { Invoke-Logcat }
        'config-backup' { Invoke-ConfigBackup }
        'config-restore' {
            $r = if ($Rest.Count -ge 1) { $Rest[0] } else { '' }
            Invoke-ConfigRestore $r
        }
        default {
            Write-Err ('未知命令: ' + $Cmd)
            exit 1
        }
    }
} catch {
    Write-Err ('执行出错: ' + $_.Exception.Message)
    exit 1
}