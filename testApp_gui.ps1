$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

[System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
[System.Threading.Thread]::CurrentThread.CurrentUICulture = [System.Globalization.CultureInfo]::InvariantCulture

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type -AssemblyName System.Windows.Forms

# 注入 Windows 原生深色窗口标题栏 (DWM) 与独立任务栏 AppID
$dwmCode = @"
using System;
using System.Runtime.InteropServices;
public class DwmTheme {
    [DllImport("dwmapi.dll", PreserveSig = true)]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    [DllImport("shell32.dll", SetLastError = true)]
    public static extern void SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string AppID);

    public static void EnableDark(IntPtr hwnd) {
        try {
            int dark = 1;
            DwmSetWindowAttribute(hwnd, 20, ref dark, sizeof(int));
            DwmSetWindowAttribute(hwnd, 19, ref dark, sizeof(int));

            // 标题栏背景 = 主窗口背景 #141419 (COLORREF 0x00191914)
            int caption = 0x00191914;
            DwmSetWindowAttribute(hwnd, 35, ref caption, sizeof(int));

            // 标题栏文字 = 暖白主文字 #F4F4EE
            int text = 0x00EEF4F4;
            DwmSetWindowAttribute(hwnd, 36, ref text, sizeof(int));

            // 标题栏边框 = 卡片边框色 #232329 (COLORREF 0x00292323)
            int border = 0x00292323;
            DwmSetWindowAttribute(hwnd, 34, ref border, sizeof(int));
        } catch {}
    }
}
"@
Add-Type -TypeDefinition $dwmCode -ErrorAction SilentlyContinue
$dwmCustomCode = @"
using System;
using System.Runtime.InteropServices;
public class DwmThemeCustom {
    [DllImport("dwmapi.dll", PreserveSig = true)]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    public static void SetTheme(IntPtr hwnd, bool isDark) {
        try {
            int dark = isDark ? 1 : 0;
            DwmSetWindowAttribute(hwnd, 20, ref dark, sizeof(int));
            DwmSetWindowAttribute(hwnd, 19, ref dark, sizeof(int));

            int caption = isDark ? 0x00141914 : 0x00EEF3F5;
            DwmSetWindowAttribute(hwnd, 35, ref caption, sizeof(int));

            int text = isDark ? 0x00EEF4F4 : 0x0020241D;
            DwmSetWindowAttribute(hwnd, 36, ref text, sizeof(int));

            int border = isDark ? 0x00292323 : 0x00D4DDD8;
            DwmSetWindowAttribute(hwnd, 34, ref border, sizeof(int));
        } catch {}
    }
}
"@
Add-Type -TypeDefinition $dwmCustomCode -ErrorAction SilentlyContinue

try {
    [DwmTheme]::SetCurrentProcessExplicitAppUserModelID("Android.Debug.Studio.Pro")
} catch {}

# 初始化应用专属图标 (PhoneApp.ico / PhoneApp.png)
$global:AppIconBitmap = $null
$iconCandidates = @(
    (Join-Path $PSScriptRoot "PhoneApp.ico"),
    (Join-Path $PSScriptRoot "PhoneApp.png"),
    "C:\Users\Administrator\Desktop\PhoneApp.ico",
    "C:\Users\Administrator\Desktop\PhoneApp.png"
)
foreach ($iconCandidate in $iconCandidates) {
    if ($iconCandidate -and (Test-Path $iconCandidate)) {
        try {
            $global:AppIconBitmap = [System.Windows.Media.Imaging.BitmapFrame]::Create([System.Uri]::new($iconCandidate))
            if ($global:AppIconBitmap) { break }
        } catch {}
    }
}


$script:DefaultLogDir = 'E:\workspace\data\log'
$script:DefaultPresets = @(
    'com.one.bp_tracker',
    'com.smartreader.simple.pdf',
    'com.smartbar.qrcreator',
    'com.quickscan.qrcode',
    'com.simplescan.qrcode.purple',
    'com.easy.gallery.management'
)

function Get-DroidOpsConfig {
    $path = Join-Path $PSScriptRoot 'testApp_gui.config.json'
    $defaults = @{
        logDir  = $script:DefaultLogDir
        presets = @($script:DefaultPresets)
    }
    if (-not (Test-Path -LiteralPath $path)) {
        @{ logDir = $defaults.logDir; presets = @($defaults.presets) } | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8
        return $defaults
    }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        $logDir = $script:DefaultLogDir
        if ($obj.logDir) { $logDir = [string]$obj.logDir }
        $presets = New-Object System.Collections.Generic.List[string]
        if ($obj.presets) {
            foreach ($item in @($obj.presets)) {
                if ($item) { $presets.Add([string]$item) }
            }
        }
        for ($i = $presets.Count; $i -lt 6; $i++) { $presets.Add($script:DefaultPresets[$i]) }
        return @{ logDir = $logDir; presets = @($presets | Select-Object -First 6) }
    } catch {
        return $defaults
    }
}

$script:AppConfig = Get-DroidOpsConfig
$script:LogDir = [string]$script:AppConfig.logDir
$preset1 = [string]$script:AppConfig.presets[0]
$preset2 = [string]$script:AppConfig.presets[1]
$preset3 = [string]$script:AppConfig.presets[2]
$preset4 = [string]$script:AppConfig.presets[3]
$preset5 = [string]$script:AppConfig.presets[4]
$preset6 = [string]$script:AppConfig.presets[5]
$playStorePackage = 'com.android.vending'

# 文件管理器列表类型列矢量图标几何 (WPF Path mini-language, 24 viewBox, 见 visual-spec §7)
$script:IcoGeoFolder = 'M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z'
$script:IcoGeoFile = 'M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6 M16 13H8 M16 17H8 M10 9H8'
$script:IcoGeoLink = 'M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71 M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71'
$script:IcoGeoImage = 'M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z M8.5 11a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3z M21 15l-5-5L5 21'

function ConvertTo-ShQuoted([string]$text) {
    "'" + ($text -replace "'", "'\''") + "'"
}

function ConvertTo-CmdQuoted([string]$text) {
    '"' + ($text -replace '"', '""') + '"'
}

function ConvertTo-ProcessArg([string]$text) {
    if ($null -eq $text -or $text.Length -eq 0) { return '""' }
    if ($text -notmatch '[\s"]') { return $text }
    $escaped = $text -replace '(\\*)"', '$1$1\"'
    $escaped = $escaped -replace '(\\+)$', '$1$1'
    return '"' + $escaped + '"'
}

function Join-ProcessArguments([string[]]$ArgumentList) {
    ($ArgumentList | ForEach-Object { ConvertTo-ProcessArg ([string]$_) }) -join ' '
}

function Get-AdbExePath {
    if ($PSScriptRoot) {
        $bundled = Join-Path $PSScriptRoot 'scrcpy\adb.exe'
        if (Test-Path -LiteralPath $bundled) { return $bundled }
    }
    $cmd = Get-Command 'adb.exe' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return 'adb.exe'
}

function Get-TimeWaitStats {
    $total = 0
    $adb5037 = 0
    try {
        $conns = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpConnections()
        foreach ($c in $conns) {
            if ($c.State -eq [System.Net.NetworkInformation.TcpState]::TimeWait) {
                $total++
                if ($c.RemoteEndPoint -and $c.RemoteEndPoint.Port -eq 5037) {
                    $adb5037++
                }
            }
        }
    } catch {}
    return [pscustomobject]@{
        TotalTimeWait   = $total
        Adb5037TimeWait = $adb5037
    }
}

function Get-ActiveTrackedAdbPids {
    $keep = New-Object 'System.Collections.Generic.HashSet[int]'
    if ($script:deviceMonitorStats -and $script:deviceMonitorStats.AdbPid -gt 0) {
        [void]$keep.Add([int]$script:deviceMonitorStats.AdbPid)
    }
    if ($script:logSessions) {
        foreach ($k in @($script:logSessions.Keys)) {
            $s = $script:logSessions[$k]
            if ($s -and $s.Stats) {
                if ($s.Stats.ProbePid -gt 0) { [void]$keep.Add([int]$s.Stats.ProbePid) }
                if ($s.Stats.LogcatPid -gt 0) { [void]$keep.Add([int]$s.Stats.LogcatPid) }
            }
        }
    }
    return $keep
}

function Clear-IdleAdbClients {
    $cleaned = 0
    $keep = Get-ActiveTrackedAdbPids
    try {
        $procs = Get-CimInstance Win32_Process -Filter "Name='adb.exe'" -ErrorAction SilentlyContinue
        foreach ($p in @($procs)) {
            $procId = [int]$p.ProcessId
            if ($procId -le 0 -or $keep.Contains($procId)) { continue }
            $cmdLine = [string]$p.CommandLine
            # 保留 adb 服务端守护进程，仅清理空闲/残留的 adb 客户端短连接进程
            if ($cmdLine -match '(?i)\b(?:fork-server|nodaemon|server)\b') { continue }
            try {
                Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
                $cleaned++
            } catch {}
        }
    } catch {}
    return $cleaned
}

function Ensure-AdbServerReady {
    $null = Clear-IdleAdbClients
    $ret = Invoke-Adb -ArgumentList @('start-server') -TimeoutMs 5000
    if ($ret.ExitCode -ne 0 -and $ret.Output -match '(?i)10055|缓冲区空间不足|队列已满') {
        $tw = Get-TimeWaitStats
        Log ('检测到本机端口池拥塞 (10055，5037 TIME_WAIT: ' + $tw.Adb5037TimeWait + ' / 总 TIME_WAIT: ' + $tw.TotalTimeWait + ')，正在清理残留客户端并等待端口释放...')
        $null = Clear-IdleAdbClients
        Start-Sleep -Milliseconds 1500
        $null = Invoke-Adb -ArgumentList @('start-server') -TimeoutMs 5000
    }
}

function Start-AdbProcess([string[]]$ArgumentList) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = Get-AdbExePath
    $psi.Arguments = Join-ProcessArguments $ArgumentList
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    return [System.Diagnostics.Process]::Start($psi)
}

function Read-AdbProcess($Process, [int]$TimeoutMs = 0) {
    if ($Process -isnot [System.Diagnostics.Process]) { return $Process }
    # 先异步读取 stdout/stderr 再等待退出，避免输出超过 4KB 时发生管道缓冲区死锁
    $outTask = $Process.StandardOutput.ReadToEndAsync()
    $errTask = $Process.StandardError.ReadToEndAsync()
    if ($TimeoutMs -gt 0) {
        if (-not $Process.WaitForExit($TimeoutMs)) {
            try { $Process.Kill() } catch {}
            try { $Process.Dispose() } catch {}
            return @{ ExitCode = 1; Output = 'adb command timeout' }
        }
    } else {
        $Process.WaitForExit()
    }
    try { [void][System.Threading.Tasks.Task]::WaitAll(@([System.Threading.Tasks.Task]$outTask, [System.Threading.Tasks.Task]$errTask), 2000) } catch {}
    $out = ''
    $err = ''
    try { $out = $outTask.Result } catch {}
    try { $err = $errTask.Result } catch {}
    $code = $Process.ExitCode
    $Process.Dispose()
    return @{ ExitCode = $code; Output = (($out + $err).Trim()) }
}

function Invoke-Adb {
    param(
        [Parameter(Mandatory = $true)][string[]]$ArgumentList,
        [int]$TimeoutMs = 0
    )
    try {
        $done = Read-AdbProcess (Start-AdbProcess $ArgumentList) $TimeoutMs
        return [pscustomobject]@{ ExitCode = $done.ExitCode; Output = $done.Output }
    } catch {
        return [pscustomobject]@{ ExitCode = 1; Output = $_.Exception.Message }
    }
}

function Get-LogDirectory {
    $logDir = if ($script:LogDir) { $script:LogDir } else { $script:DefaultLogDir }
    if (-not (Test-Path -LiteralPath $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    return $logDir
}

function ConvertTo-SortableOsVersion([string]$osText) {
    if ($osText -and $osText -match '^(\d+(?:\.\d+)*)') {
        $parts = $matches[1].Split('.')
        $nums = @(0, 0, 0, 0)
        for ($i = 0; $i -lt [Math]::Min($parts.Count, 4); $i++) {
            $n = 0
            if ([int]::TryParse($parts[$i], [ref]$n) -and $n -ge 0) {
                $nums[$i] = $n
            }
        }
        return [System.Version]::new($nums[0], $nums[1], $nums[2], $nums[3])
    }
    return [System.Version]::new(0, 0, 0, 0)
}

function New-DeviceObject([string]$serial, [string]$model, [string]$os) {
    if (-not $model) { $model = 'unknown' }
    if (-not $os) { $os = 'unknown' }
    $isWifi = ($serial -match '^\d+\.\d+\.\d+\.\d+:\d+$')
    $typeStr = if ($isWifi) { '无线' } else { '有线' }
    $displayName = $model + ' [' + $serial + '] (' + $typeStr + ')'

    $obj = New-Object PSObject
    Add-Member -InputObject $obj -NotePropertyName Serial -NotePropertyValue $serial
    Add-Member -InputObject $obj -NotePropertyName Model -NotePropertyValue $model
    Add-Member -InputObject $obj -NotePropertyName OS -NotePropertyValue $os
    Add-Member -InputObject $obj -NotePropertyName TypeStr -NotePropertyValue $typeStr
    Add-Member -InputObject $obj -NotePropertyName DisplayName -NotePropertyValue $displayName
    Add-Member -InputObject $obj -MemberType ScriptMethod -Name ToString -Value { return $this.DisplayName } -Force
    return $obj
}

function Sort-DeviceObjects([object[]]$items) {
    $arr = @($items)
    if ($arr.Count -gt 1) {
        $arr = @($arr | Sort-Object `
            @{ Expression = { ConvertTo-SortableOsVersion $_.OS }; Descending = $true }, `
            @{ Expression = { $_.Model }; Descending = $false }, `
            @{ Expression = { $_.DisplayName }; Descending = $false })
    }
    return ,$arr
}

function Parse-AdbDeviceEntries([string]$rawOutput) {
    $entries = @()
    if (-not $rawOutput) { return ,$entries }
    foreach ($rawLine in ($rawOutput -split '\r?\n')) {
        $line = $rawLine.Trim()
        if (-not $line -or $line.StartsWith('*') -or $line -like 'List of devices*') { continue }
        if ($line -match '^(\S+)\s+(device|unauthorized|offline|recovery|sideload)$') {
            $entries += [pscustomobject]@{
                Serial = $matches[1]
                State  = $matches[2]
            }
        }
    }
    return ,$entries
}

function Get-AdbEntriesSignature([object[]]$entries) {
    $arr = @($entries)
    if ($arr.Count -eq 0) { return '' }
    return (($arr | Sort-Object { $_.Serial } | ForEach-Object { $_.Serial + '|' + $_.State }) -join ';')
}

function Get-DeviceSnapshot {
    $devRet = Invoke-Adb -ArgumentList @('devices') -TimeoutMs 3000
    $entries = Parse-AdbDeviceEntries $devRet.Output
    $sig = Get-AdbEntriesSignature $entries
    $result = @()
    foreach ($entry in $entries) {
        if ($entry.State -eq 'device') {
            $serial = $entry.Serial
            $mRet = Invoke-Adb -ArgumentList @('-s', $serial, 'shell', 'getprop', 'ro.product.model') -TimeoutMs 2000
            $oRet = Invoke-Adb -ArgumentList @('-s', $serial, 'shell', 'getprop', 'ro.build.version.release') -TimeoutMs 2000
            $model = if ($mRet.ExitCode -eq 0) { $mRet.Output.Trim() } else { '' }
            $os = if ($oRet.ExitCode -eq 0) { $oRet.Output.Trim() } else { '' }
            $result += (New-DeviceObject -serial $serial -model $model -os $os)
        }
    }
    $sorted = Sort-DeviceObjects $result
    return [pscustomobject]@{
        Devices = $sorted
        Entries = $entries
        Sig     = $sig
    }
}

function Get-Devices {
    $snap = Get-DeviceSnapshot
    return ,$snap.Devices
}

function Get-ForegroundPackage([string]$serial) {
    $lines = if ($serial) { adb -s $serial shell dumpsys window 2>$null } else { adb shell dumpsys window 2>$null }
    foreach ($line in $lines) {
        if ($line -match 'mFocusedApp.*?\s([\w\.]+)/') {
            return $matches[1]
        }
    }
    $lines = if ($serial) { adb -s $serial shell dumpsys activity top 2>$null } else { adb shell dumpsys activity top 2>$null }
    foreach ($line in $lines) {
        if ($line -match '^\s*ACTIVITY\s+([^/\s]+)/') {
            return $matches[1]
        }
    }
    return $null
}

function Get-AppVersion([string]$serial, [string]$pkg) {
    $lines = adb -s $serial shell dumpsys package $pkg 2>$null
    foreach ($line in $lines) {
        if ($line -match 'versionName=(.+)$') {
            return $matches[1].Trim()
        }
    }
    return 'unknown'
}

function Get-WirelessEndpointFromSerial([string]$serial) {
    if ($serial -match '^(\d+\.\d+\.\d+\.\d+):(\d+)$') {
        return [pscustomobject]@{
            Ip   = $matches[1]
            Port = [int]$matches[2]
        }
    }
    return $null
}

function Test-ValidIPv4([string]$ipText) {
    if (-not $ipText -or $ipText -notmatch '^\d{1,3}(?:\.\d{1,3}){3}$') {
        return $false
    }
    $parsedIp = $null
    if (-not [System.Net.IPAddress]::TryParse($ipText, [ref]$parsedIp)) {
        return $false
    }
    return ($parsedIp.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork)
}

function Get-DeviceAllIps([string]$serial) {
    $ips = @()
    if (-not $serial) { return ,$ips }

    $lines = adb -s $serial shell "ip -o -4 addr show" 2>$null
    foreach ($line in $lines) {
        if ($line -match '\s(wlan\d*|eth\d*|ap\d*)\s+inet\s+(\d+\.\d+\.\d+\.\d+)/') {
            $addr = $matches[2]
            if ($addr -notin $ips) { $ips += $addr }
        }
    }
    if ($ips.Count -gt 0) { return ,$ips }

    $ifconfigLines = adb -s $serial shell "ifconfig wlan0" 2>$null
    foreach ($line in $ifconfigLines) {
        if ($line -match 'inet\s+addr:\s*(\d+\.\d+\.\d+\.\d+)' -or $line -match 'inet\s+(\d+\.\d+\.\d+\.\d+)') {
            $addr = $matches[1]
            if ($addr -notin $ips) { $ips += $addr }
        }
    }
    if ($ips.Count -gt 0) { return ,$ips }

    $routeLines = adb -s $serial shell "ip route" 2>$null
    foreach ($line in $routeLines) {
        if ($line -match 'dev\s+(?:wlan\d*|eth\d*)\s+.*src\s+(\d+\.\d+\.\d+\.\d+)') {
            $addr = $matches[1]
            if ($addr -notin $ips) { $ips += $addr }
        }
        if ($line -match 'src\s+(\d+\.\d+\.\d+\.\d+)\s+dev\s+(?:wlan\d*|eth\d*)') {
            $addr = $matches[1]
            if ($addr -notin $ips) { $ips += $addr }
        }
    }
    return ,$ips
}

function Get-DeviceIp([string]$serial) {
    $ips = Get-DeviceAllIps $serial
    if ($ips.Count -gt 0) { return $ips[0] }
    return $null
}

function Get-ScrcpyPath {
    $scriptDir = $PSScriptRoot
    if (-not $scriptDir) {
        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
    }

    $candidates = @(
        (Join-Path $scriptDir 'scrcpy\scrcpy.exe'),
        (Join-Path $scriptDir 'scrcpy.exe'),
        'scrcpy.exe'
    )
    foreach ($cand in $candidates) {
        if ($cand -eq 'scrcpy.exe') {
            $cmd = Get-Command $cand -ErrorAction SilentlyContinue
            if ($cmd) { return $cmd.Source }
        } elseif (Test-Path $cand) {
            return $cand
        }
    }
    return $null
}

function Init-ScrcpyEnv {
    $scrcpyExe = Get-ScrcpyPath
    if (-not $scrcpyExe) { return }

    $baseDir = Split-Path -Parent $scrcpyExe

    $serverPath = Join-Path $baseDir 'scrcpy-server'
    if (Test-Path $serverPath) {
        $env:SCRCPY_SERVER_PATH = $serverPath
    }

    $iconPath = Join-Path $baseDir 'scrcpy.png'
    if (Test-Path $iconPath) {
        $env:SCRCPY_ICON_DIR = $baseDir
    }
}

function Test-IsProcessElevated {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Start-ScrcpyWindowProcess {
    param(
        [Parameter(Mandatory = $true)][string]$ScrcpyPath,
        [Parameter(Mandatory = $true)][string]$Serial,
        [string]$WindowTitle = ''
    )

    $baseDir = Split-Path -Parent $ScrcpyPath
    $safeSerial = $Serial -replace '"', '' -replace '[\r\n]', ' '
    if (-not $WindowTitle) { $WindowTitle = $Serial }
    $safeTitle = $WindowTitle -replace '"', '' -replace '[\r\n]', ' '
    $argLine = '--serial="' + $safeSerial + '" --window-title="' + $safeTitle + '"'

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $ScrcpyPath
    $psi.Arguments = $argLine
    $psi.WorkingDirectory = $baseDir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $isElevated = Test-IsProcessElevated
    $fallbackReason = ''
    if ($isElevated) {
        # Windows UIPI 禁止普通 Explorer 向管理员窗口拖放文件。
        # 通过 Explorer 直接启动 scrcpy 快捷方式，使其与资源管理器处于同一标准权限层。
        # 快捷方式无需中转 PowerShell，因此不会出现命令行黑框。
        try {
            $vbsLauncher = Join-Path $baseDir 'scrcpy-noconsole.vbs'
            if (-not (Test-Path -LiteralPath $vbsLauncher)) {
                throw '缺少 scrcpy-noconsole.vbs'
            }

            $existing = @(Get-Process -Name scrcpy -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Id)
            $shortcutPath = Join-Path $env:TEMP 'DroidOps-Scrcpy-Mirror.lnk'
            $wsh = New-Object -ComObject WScript.Shell
            $shortcut = $wsh.CreateShortcut($shortcutPath)
            $shortcut.TargetPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
            $shortcut.Arguments = '"' + $vbsLauncher + '" "--serial=' + $safeSerial + '" "--window-title=' + $safeTitle + '"'
            $shortcut.WorkingDirectory = $baseDir
            $shortcut.IconLocation = $ScrcpyPath + ',0'
            $shortcut.WindowStyle = 1
            $shortcut.Save()

            Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('"' + $shortcutPath + '"') | Out-Null

            if ($script:scrcpyPoll) { $script:scrcpyPoll.Stop() }
            $poll = New-Object System.Windows.Threading.DispatcherTimer
            $poll.Interval = [TimeSpan]::FromMilliseconds(100)
            $poll.Tag = @{
                Existing = @($existing)
                Deadline = (Get-Date).AddSeconds(3)
                Psi = $psi
                Title = $safeTitle
            }
            $poll.Add_Tick({
                param($sender, $e)
                Finish-ScrcpyPoll $sender
            })
            $script:scrcpyPoll = $poll
            $poll.Start()
            return [pscustomobject]@{
                Success = $true
                Mode = 'pending'
                Message = '正在通过标准桌面权限启动镜像窗口...'
            }
        } catch {
            $fallbackReason = $_.Exception.Message
        }
    }

    try {
        [System.Diagnostics.Process]::Start($psi) | Out-Null
        $mode = if ($isElevated) { 'elevated-fallback' } else { 'standard' }
        $message = if ($isElevated) {
            '镜像窗口已启动，但自动降权未成功；Windows 可能禁止拖入 APK。建议普通权限启动 testApp_gui.bat。诊断: ' + $fallbackReason
        } else {
            '镜像窗口已启动，可直接拖入 APK 安装。'
        }
        return [pscustomobject]@{ Success = $true; Mode = $mode; Message = $message }
    } catch {
        return [pscustomobject]@{ Success = $false; Mode = 'failed'; Message = $_.Exception.Message }
    }
}

function Finish-ScrcpyPoll($sender) {
    $h = $sender.Tag
    $started = Get-Process -Name scrcpy -ErrorAction SilentlyContinue |
        Where-Object { $_.Id -notin $h.Existing -and $_.MainWindowHandle -ne 0 } |
        Select-Object -First 1
    if (-not $started -and (Get-Date) -lt $h.Deadline) { return }
    $sender.Stop()
    if ($script:isWindowClosing) { return }
    if ($started) {
        Log ('手机镜像窗口已启动 (设备: ' + $h.Title + ')')
        Log '镜像窗口已通过标准桌面权限启动，可直接拖入 APK 安装。'
        return
    }
    try {
        [System.Diagnostics.Process]::Start($h.Psi) | Out-Null
        Log ('手机镜像窗口已启动 (设备: ' + $h.Title + ')')
        Log '镜像窗口已启动，但自动降权未成功；Windows 可能禁止拖入 APK。建议普通权限启动 testApp_gui.bat。诊断: 快捷方式未能拉起 scrcpy'
    } catch {
        Log ('启动镜像失败: ' + $_.Exception.Message)
    }
}

$script:turnOffScreenProcs = @{}

function Stop-HeadlessTurnOffScrcpy([string]$serial) {
    $stoppedAny = $false
    if ($script:turnOffScreenProcs.ContainsKey($serial)) {
        $oldProc = $script:turnOffScreenProcs[$serial]
        $script:turnOffScreenProcs.Remove($serial)
        if ($oldProc) {
            try {
                if (-not $oldProc.HasExited) {
                    $oldProc.Kill()
                    $oldProc.WaitForExit(800) | Out-Null
                    $stoppedAny = $true
                }
            } catch {}
            try { $oldProc.Dispose() } catch {}
        }
    }

    try {
        $needleSerial = '--serial="' + $serial + '"'
        $procs = Get-CimInstance Win32_Process -Filter "Name='scrcpy.exe'" -ErrorAction SilentlyContinue
        foreach ($p in @($procs)) {
            $cmdLine = [string]$p.CommandLine
            if ($cmdLine -and $cmdLine.Contains('--no-window') -and $cmdLine.Contains('--turn-screen-off') -and $cmdLine.Contains($needleSerial)) {
                try {
                    Stop-Process -Id ([int]$p.ProcessId) -Force -ErrorAction SilentlyContinue
                    $stoppedAny = $true
                } catch {}
            }
        }
    } catch {}

    return $stoppedAny
}

function TurnOff-DeviceScreen([string]$serial) {
    $scrcpy = Get-ScrcpyPath
    if (-not $scrcpy) {
        return @{ Success = $false; Message = '未找到 scrcpy 执行程序' }
    }

    Init-ScrcpyEnv
    $null = Stop-HeadlessTurnOffScrcpy $serial

    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $scrcpy
        $psi.Arguments = '--serial="' + $serial + '" --no-window --no-video --no-audio --turn-screen-off'
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true

        $proc = [System.Diagnostics.Process]::Start($psi)
        $script:turnOffScreenProcs[$serial] = $proc

        $readyPattern = '(?:Renderer:|Texture:|\[server\]\s+INFO:\s+Device:|Device display turned off)'
        $sw = [System.Diagnostics.Stopwatch]::StartNew()

        while ($sw.ElapsedMilliseconds -lt 6000 -and -not $proc.HasExited) {
            $line = $proc.StandardOutput.ReadLine()
            if ($line -and ($line -match $readyPattern)) {
                break
            }
        }

        return @{ Success = $true; Message = 'scrcpy --turn-screen-off 已下发' }
    } catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function TurnOn-DeviceScreen([string]$serial) {
    try {
        $hadTurnOffProc = Stop-HeadlessTurnOffScrcpy $serial
        if ($hadTurnOffProc) {
            Start-Sleep -Milliseconds 300
        }
        $ret = Invoke-Adb -ArgumentList @('-s', $serial, 'shell', 'input', 'keyevent', '224') -TimeoutMs 3000
        if ($ret.ExitCode -eq 0) {
            return @{ Success = $true; Message = '已发送唤醒指令点亮屏幕' }
        }
        $errMsg = if ($ret.Output) { $ret.Output } else { 'ADB 唤醒失败 (ExitCode: ' + $ret.ExitCode + ')' }
        return @{ Success = $false; Message = $errMsg }
    } catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Set-DeviceTime([string]$serial, [string]$year, [string]$month, [string]$day, [string]$hour, [string]$minute) {
    if ($hour -match '^[0-9]$') { $hour = '0' + $hour }
    try {
        $dt = [DateTime]::ParseExact(($year + '-' + $month + '-' + $day + ' ' + $hour + ':' + $minute + ':00'), 'yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture)
    } catch {
        return @{ Success = $false; Message = '时间解析错误' }
    }

    # 方式1：原生系统级 cmd time_detector suggest_network_time (全安卓版本通用，免Root免Shizuku)
    try {
        adb -s $serial shell "cmd time_detector set_auto_detection_enabled true" 2>$null
        adb -s $serial shell "settings put global auto_time 1" 2>$null

        $uptimeStr = (adb -s $serial shell "cat /proc/uptime" 2>$null | Out-String).Trim()
        if ($uptimeStr) {
            $uptimeSec = $uptimeStr.Split(' ')[0]
            $elapsedMillis = [int64]([double]$uptimeSec * 1000)
            $targetEpochMs = [int64](([DateTimeOffset]::new($dt)).ToUnixTimeMilliseconds())

            $res = (adb -s $serial shell "cmd time_detector suggest_network_time --elapsed_realtime $elapsedMillis --unix_epoch_time $targetEpochMs --uncertainty_millis 10" 2>&1 | Out-String).Trim()
            
            adb -s $serial shell "cmd time_detector set_auto_detection_enabled false" 2>$null
            adb -s $serial shell "settings put global auto_time 0" 2>$null

            if ($res -match 'injected') {
                $curDate = (adb -s $serial shell date 2>$null | Out-String).Trim()
                return @{ Success = $true; Message = "时间已成功修改为: $curDate" }
            }
        }
    } catch {}

    # 方式2：Shizuku 广播注入 (备用)
    try {
        $timestampMs = [int64](([DateTimeOffset]::new($dt)).ToUnixTimeSeconds() * 1000)
        adb -s $serial shell "am broadcast -a moe.shizuku.privileged.api.ALARM_SET_TIME --ei time $timestampMs" | Out-Null
        if ($LASTEXITCODE -eq 0) {
            return @{ Success = $true; Message = '时间已通过 Shizuku 成功设置。' }
        }
    } catch {}

    # 方式3：su date 提权 (备用)
    $arg = $month + $day + $hour + $minute + $year + '.00'
    $ret = Invoke-Adb @('-s', $serial, 'shell', ('su -c ' + (ConvertTo-ShQuoted ('date ' + $arg))))
    if ($ret.ExitCode -eq 0) {
        return @{ Success = $true; Message = '时间已通过 root su 设置。' }
    }

    return @{ Success = $false; Message = '设置时间失败，请检查设备是否支持 time_detector 或具备 root/Shizuku 权限。' }
}

function Parse-LsOutput($rawLines) {
    $items = @()
    foreach ($line in $rawLines) {
        $line = $line.Trim()
        if (-not $line -or $line -like "total *") { continue }
        if ($line -match "^([dlcbsp-][rwxstST-]{9}|\?[?]{9})\s+(\d+|\?)\s+(\S+)\s+(\S+)\s+(\d+|\?)\s+(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}|\S+\s+\d+\s+\d+:?\d*)\s+(.+)$") {
            $perms = $matches[1]
            $sizeRaw = $matches[5]
            $date = $matches[6]
            $rawName = $matches[7]

            if ($rawName -eq "." -or $rawName -eq "..") { continue }

            $isDir = $perms.StartsWith("d")
            $isLink = $perms.StartsWith("l")

            $displayName = $rawName
            $targetName = $rawName
            if ($isLink -and $rawName -match "^(.*?)\s*->\s*(.*)$") {
                $displayName = $matches[1] + " ➔ " + $matches[2]
                $targetName = $matches[1]
            }

            $sizeStr = "<文件夹>"
            if (-not $isDir) {
                if ($sizeRaw -match "^\d+$") {
                    $b = [int64]$sizeRaw
                    if ($b -lt 1024) { $sizeStr = "$b B" }
                    elseif ($b -lt 1048576) { $sizeStr = [string]::Format("{0:N1} KB", $b / 1024.0) }
                    elseif ($b -lt 1073741824) { $sizeStr = [string]::Format("{0:N2} MB", $b / 1048576.0) }
                    else { $sizeStr = [string]::Format("{0:N2} GB", $b / 1073741824.0) }
                } else {
                    $sizeStr = $sizeRaw
                }
            }

            $icon = if ($isDir) { $script:IcoGeoFolder } elseif ($isLink) { $script:IcoGeoLink } elseif ($rawName -match '\.(png|jpe?g|gif|bmp|webp|heic)$') { $script:IcoGeoImage } else { $script:IcoGeoFile }
            $items += [pscustomobject]@{
                Icon = $icon
                DisplayName = $displayName
                Name = $targetName
                Size = $sizeStr
                Time = $date
                Perms = $perms
                IsDir = $isDir
                IsLink = $isLink
            }
        }
    }
    return $items
}

$script:fmDevice = $null
$script:fmPath = "/storage/emulated/0/"
$script:fmItems = @()
$script:fmTxtPath = $null
$script:fmListView = $null
$script:fmStatusBar = $null

function Escape-ShellPath([string]$p) {
    return ($p -replace "([ \t&()\[\]{}*?~<>|;`$])", "\`$1")
}

function Start-PushProcess([string]$serial, [string]$localPath, [string]$remoteDir) {
    if (-not (Test-Path -LiteralPath $localPath)) { return @{ ExitCode = 1; Output = '本地文件不存在' } }
    $cleanDir = $remoteDir.TrimEnd('.', '/').Trim()
    if (-not $cleanDir) { $cleanDir = '/' }
    $name = (Get-Item -LiteralPath $localPath).Name
    $remoteDest = if ($cleanDir -eq '/') { '/' + $name } else { $cleanDir + '/' + $name }
    return Start-AdbProcess @('-s', $serial, 'push', $localPath, $remoteDest)
}

function Push-DeviceFile([string]$serial, [string]$localPath, [string]$remoteDir) {
    return Read-AdbProcess (Start-PushProcess $serial $localPath $remoteDir)
}

function Start-PullProcess([string]$serial, [string]$remotePath, [string]$localDestDir) {
    return Start-AdbProcess @('-s', $serial, 'pull', $remotePath, $localDestDir)
}

function Pull-DeviceFile([string]$serial, [string]$remotePath, [string]$localDestDir) {
    return Read-AdbProcess (Start-PullProcess $serial $remotePath $localDestDir)
}

function Start-UiWork([scriptblock]$Work, [object[]]$ArgumentList, [scriptblock]$OnUi) {
    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($Work)
    foreach ($arg in @($ArgumentList)) { [void]$ps.AddArgument($arg) }
    $async = $ps.BeginInvoke()
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $timer.Tag = @{ Async = $async; PowerShell = $ps; Runspace = $rs; OnUi = $OnUi }
    if (-not $script:uiTimers) { $script:uiTimers = New-Object System.Collections.ArrayList }
    [void]$script:uiTimers.Add($timer)
    $timer.Add_Tick({
        param($sender, $e)
        Receive-OffThreadWait $sender
    })
    $timer.Start()
}

function Receive-OffThreadWait($sender) {
    $bag = $sender.Tag
    if (-not $bag.Async.IsCompleted) { return }
    $sender.Stop()
    if ($script:uiTimers) { [void]$script:uiTimers.Remove($sender) }
    $result = $null
    $errText = $null
    try {
        $items = @($bag.PowerShell.EndInvoke($bag.Async))
        if ($items.Count -gt 0) { $result = $items[-1] }
    } catch {
        $errText = $_.Exception.Message
    }
    $bag.PowerShell.Dispose()
    $bag.Runspace.Close()
    $bag.Runspace.Dispose()
    if ($script:isWindowClosing) { return }
    if ($errText) {
        & $bag.OnUi ([pscustomobject]@{ ExitCode = 1; Output = $errText })
    } else {
        & $bag.OnUi $result
    }
}

function Start-OffThreadWait($Process, [scriptblock]$OnUi) {
    Start-UiWork -Work {
        param($p)
        $p.WaitForExit()
        $err = $p.StandardError.ReadToEnd()
        $out = $p.StandardOutput.ReadToEnd()
        $code = $p.ExitCode
        $p.Dispose()
        [pscustomobject]@{ ExitCode = $code; Output = (($out + $err).Trim()) }
    } -ArgumentList @($Process) -OnUi $OnUi
}

function Continue-Transfer {
    $st = $script:transferState
    if (-not $st -or $script:isWindowClosing) { return }
    if ($st.Index -ge @($st.Jobs).Count) {
        $ok = $st.Ok
        $fail = $st.Fail
        $last = $st.Last
        $hint = $st.Hint
        $done = $st.OnFinished
        $script:transferState = $null
        & $done $ok $fail $last $hint
        return
    }
    $job = @($st.Jobs)[$st.Index]
    $st.Hint = $job.Hint
    if ($st.StatusBar -and $st.StatusBar.IsLoaded) { $st.StatusBar.Text = [string]$job.Busy }
    try {
        if ($job.Kind -eq 'push') {
            $started = Start-PushProcess $job.Serial $job.Local $job.Remote
        } else {
            $started = Start-PullProcess $job.Serial $job.Remote $job.LocalDir
        }
    } catch {
        $started = @{ ExitCode = 1; Output = $_.Exception.Message }
    }
    $after = {
        param($res)
        $st2 = $script:transferState
        if (-not $st2) { return }
        if (-not $res -or $res.ExitCode -ne 0) { $st2.Fail++ } else { $st2.Ok++ }
        $st2.Last = $res
        $st2.Index++
        Continue-Transfer
    }
    if ($started -isnot [System.Diagnostics.Process]) {
        & $after $started
        return
    }
    Start-OffThreadWait -Process $started -OnUi $after
}

function Start-TransferJobs($jobs, $statusBar, [scriptblock]$OnFinished) {
    if ($script:transferState) {
        if ($statusBar -and $statusBar.IsLoaded) { $statusBar.Text = '已有文件传输在进行，请稍候。' }
        return
    }
    $script:transferState = @{
        Jobs = @($jobs)
        Index = 0
        Ok = 0
        Fail = 0
        Last = $null
        Hint = $null
        StatusBar = $statusBar
        OnFinished = $OnFinished
    }
    Continue-Transfer
}

function Load-FMDirectory([string]$targetPath) {
    if (-not $script:fmDevice) { return }
    $targetPath = $targetPath.Trim()
    if (-not $targetPath.StartsWith('/')) { $targetPath = '/' + $targetPath }
    if ($targetPath.Length -gt 1 -and -not $targetPath.EndsWith('/')) { $targetPath += '/' }

    if ($script:fmStatusBar) { $script:fmStatusBar.Text = "正在读取: $targetPath ..." }

    $queryPath = if ($targetPath -eq '/') { '/.' } else { $targetPath + '.' }
    $escaped = Escape-ShellPath $queryPath
    $rawLines = adb -s $script:fmDevice.Serial shell ls -la $escaped 2>&1

    $items = Parse-LsOutput $rawLines
    $sorted = $items | Sort-Object @{Expression={ if ($_.IsDir) { 0 } elseif ($_.IsLink) { 1 } else { 2 } }}, Name

    $script:fmPath = $targetPath
    $script:fmItems = $sorted

    if ($script:fmTxtPath) { $script:fmTxtPath.Text = $targetPath }
    if ($script:fmListView) { $script:fmListView.ItemsSource = $sorted }

    $dirCount = ($sorted | Where-Object { $_.IsDir }).Count
    $fileCount = $sorted.Count - $dirCount
    if ($script:fmStatusBar) {
        $script:fmStatusBar.Text = "共 $($sorted.Count) 项 ($dirCount 文件夹, $fileCount 文件) | 当前路径: $targetPath"
    }
}

function Import-DroppedFiles($fileList) {
    if (-not $script:fmDevice) { return }
    $files = @($fileList)
    if ($files.Count -eq 0) { return }
    $jobs = New-Object System.Collections.Generic.List[object]
    $idx = 0
    foreach ($file in $files) {
        $idx++
        $jobs.Add(@{
            Kind = 'push'
            Serial = $script:fmDevice.Serial
            Local = [string]$file
            Remote = $script:fmPath
            Busy = ('正在导入 (' + $idx + '/' + $files.Count + '): ' + [System.IO.Path]::GetFileName([string]$file))
        })
    }
    Start-TransferJobs $jobs $script:fmStatusBar {
        param($ok, $fail, $last, $hint)
        if ($script:fmStatusBar -and $script:fmStatusBar.IsLoaded) {
            Load-FMDirectory $script:fmPath
            $script:fmStatusBar.Text = "拖放导入完成！成功 $ok 个，失败 $fail 个"
        }
    }
}

# 危险操作确认弹窗 (规范见 layout-spec §4.3：标题「确认操作」，主按钮 danger 样式 + 动作文案，取消默认聚焦/回车=取消)
function Show-ConfirmDialog([string]$message, [string]$actionText, $owner = $null) {
    $dlgXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="确认操作" SizeToContent="WidthAndHeight" ResizeMode="NoResize"
        WindowStartupLocation="CenterOwner" Background="{DynamicResource BrushPanelBg}" MinWidth="400"
        FontFamily="Segoe UI, Microsoft YaHei">
    <Window.Resources>
        <!-- 默认动态画刷（如果未继承主窗口则使用默认值） -->
        <SolidColorBrush x:Key="BrushPanelBg" Color="#141419"/>
        <SolidColorBrush x:Key="BrushBtnBg" Color="#1C1C22"/>
        <SolidColorBrush x:Key="BrushBorderSoft" Color="#232329"/>
        <SolidColorBrush x:Key="BrushBorderStrong" Color="#34343E"/>
        <SolidColorBrush x:Key="BrushTextPrimary" Color="#F4F4EE"/>
        <SolidColorBrush x:Key="BrushTextSecondary" Color="#A8A89E"/>
        <SolidColorBrush x:Key="BrushSignal" Color="#FF6B2C"/>
        <SolidColorBrush x:Key="BrushDangerBg" Color="#B32331"/>

        <Style TargetType="Button">
            <Setter Property="MinWidth" Value="88"/>
            <Setter Property="Height" Value="32"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1" CornerRadius="5" Padding="12,0,12,0">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{Binding Tag, RelativeSource={RelativeSource AncestorType=Button}}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.88"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    <Grid Margin="20">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,10">
            <TextBlock Text="⚠" FontSize="13" Foreground="{DynamicResource BrushSignal}" Margin="0,0,8,0" VerticalAlignment="Center"/>
            <TextBlock Text="确认操作" FontFamily="Consolas" FontSize="12" FontWeight="Bold" Foreground="{DynamicResource BrushTextPrimary}" VerticalAlignment="Center"/>
        </StackPanel>
        <TextBlock Grid.Row="1" Name="TxtMsg" FontSize="12" Foreground="{DynamicResource BrushTextSecondary}" TextWrapping="Wrap" MaxWidth="420" Margin="0,0,0,20"/>
        <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button Name="BtnAction" Tag="#D92A3C" Background="{DynamicResource BrushDangerBg}" Foreground="#FFFFFF" BorderBrush="{DynamicResource BrushDangerBg}" Margin="0,0,8,0"/>
            <Button Name="BtnCancel" Tag="{DynamicResource BrushBorderStrong}" Content="取消" IsDefault="True" IsCancel="True" Background="{DynamicResource BrushBtnBg}" Foreground="{DynamicResource BrushTextPrimary}" BorderBrush="{DynamicResource BrushBorderSoft}"/>
        </StackPanel>
    </Grid>
</Window>
'@
    $dlgReader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($dlgXaml))
    $dlg = [System.Windows.Markup.XamlReader]::Load($dlgReader)
    if ($script:CurrentTheme -and $script:ThemePalette -and $script:ThemePalette.ContainsKey($script:CurrentTheme)) {
        $pal = $script:ThemePalette[$script:CurrentTheme]
        foreach ($k in $pal.Keys) {
            $c = [System.Windows.Media.ColorConverter]::ConvertFromString($pal[$k])
            $b = New-Object System.Windows.Media.SolidColorBrush($c)
            $b.Freeze()
            $dlg.Resources.Remove($k)
            $dlg.Resources.Add($k, $b)
        }
    }
    if ($owner) { $dlg.Owner = $owner }
    $dlg.FindName('TxtMsg').Text = $message
    $btnAction = $dlg.FindName('BtnAction')
    $btnAction.Content = $actionText
    $btnAction.Add_Click({ $dlg.DialogResult = $true; $dlg.Close() })
    $result = $dlg.ShowDialog()
    return ($result -eq $true)
}

function Show-FileManagerWindow($dev) {
    if (-not $dev) {
        Log "请先选择设备！"
        return
    }

    $script:fmDevice = $dev
    $script:fmPath = "/storage/emulated/0/"

    $explorerXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$($dev.Model) · 远程文件管理器 [$($dev.TypeStr)]" Height="720" Width="1040"
        MinWidth="920" MinHeight="560"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BrushWindowBg}"
        FontFamily="Segoe UI, Microsoft YaHei">
    <Window.Resources>
        <!-- 动态画刷定义 -->
        <SolidColorBrush x:Key="BrushWindowBg" Color="#0B0B0E"/>
        <SolidColorBrush x:Key="BrushPanelBg" Color="#141419"/>
        <SolidColorBrush x:Key="BrushInputBg" Color="#1C1C22"/>
        <SolidColorBrush x:Key="BrushBorderSoft" Color="#232329"/>
        <SolidColorBrush x:Key="BrushBorderStrong" Color="#34343E"/>
        <SolidColorBrush x:Key="BrushTextPrimary" Color="#F4F4EE"/>
        <SolidColorBrush x:Key="BrushTextSecondary" Color="#A8A89E"/>
        <SolidColorBrush x:Key="BrushTextMuted" Color="#6E6E66"/>
        <SolidColorBrush x:Key="BrushBtnBg" Color="#1C1C22"/>
        <SolidColorBrush x:Key="BrushBtnHoverBg" Color="#24242D"/>
        <SolidColorBrush x:Key="BrushSignal" Color="#FF6B2C"/>
        <SolidColorBrush x:Key="BrushSignalHover" Color="#FF8552"/>
        <SolidColorBrush x:Key="BrushSignalText" Color="#1A0D06"/>
        <SolidColorBrush x:Key="BrushGoBg" Color="#0F7B54"/>
        <SolidColorBrush x:Key="BrushGoHover" Color="#12A06C"/>
        <SolidColorBrush x:Key="BrushDangerBg" Color="#B32331"/>
        <SolidColorBrush x:Key="BrushDangerHover" Color="#D92A3C"/>
        <SolidColorBrush x:Key="BrushItemHoverBg" Color="#2A1A12"/>
        <SolidColorBrush x:Key="BrushItemHoverText" Color="#FFB08A"/>
        <SolidColorBrush x:Key="BrushTerminalBg" Color="#08080A"/>
        <SolidColorBrush x:Key="BrushTerminalText" Color="#D8D8CE"/>

        <!-- FIELD DECK 图标几何 -->
        <Geometry x:Key="IcoBack">M19 12H5 M12 19l-7-7 7-7</Geometry>
        <Geometry x:Key="IcoRefresh">M23 4v6h-6 M1 20v-6h6 M3.51 9a9 9 0 0 1 14.85-3.36L23 10 M1 14l4.64 4.36A9 9 0 0 0 20.49 15</Geometry>
        <Geometry x:Key="IcoHome">M3 10.5L12 3l9 7.5V20a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z M9 22V12h6v10</Geometry>
        <Geometry x:Key="IcoFileText">M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6 M16 13H8 M16 17H8 M10 9H8</Geometry>
        <Geometry x:Key="IcoDownloadDir">M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z M12 10v6 M9 13.5l3 3 3-3</Geometry>
        <Geometry x:Key="IcoCamera">M4 7h3l2-3h6l2 3h3a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V8a1 1 0 0 1 1-1z M12 17a4 4 0 1 0 0-8 4 4 0 0 0 0 8z</Geometry>
        <Geometry x:Key="IcoImage">M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z M8.5 11a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3z M21 15l-5-5L5 21</Geometry>
        <Geometry x:Key="IcoRoot">M22 12H2 M5.45 5.11L2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z M6 16h.01 M10 16h.01</Geometry>
        <Geometry x:Key="IcoGo">M5 12h14 M12 5l7 7-7 7</Geometry>
        <Geometry x:Key="IcoUpload">M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4 M17 8l-5-5-5 5 M12 3v12</Geometry>
        <Geometry x:Key="IcoDownload">M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4 M7 10l5 5 5-5 M12 15V3</Geometry>
        <Geometry x:Key="IcoFolderPlus">M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z M12 10v6 M9 13h6</Geometry>
        <Geometry x:Key="IcoPencil">M17 3a2.83 2.83 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5z</Geometry>
        <Geometry x:Key="IcoLink">M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71 M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71</Geometry>
        <Geometry x:Key="IcoTrash">M3 6h18 M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2 M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6 M10 11v6 M14 11v6</Geometry>

        <Style x:Key="SilkLabel" TargetType="TextBlock">
            <Setter Property="FontFamily" Value="Consolas"/>
            <Setter Property="FontSize" Value="9"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextMuted}"/>
        </Style>

        <Style x:Key="IcoPath" TargetType="Path">
            <Setter Property="Fill" Value="Transparent"/>
            <Setter Property="Stroke" Value="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}"/>
            <Setter Property="StrokeThickness" Value="2"/>
            <Setter Property="StrokeStartLineCap" Value="Round"/>
            <Setter Property="StrokeEndLineCap" Value="Round"/>
            <Setter Property="StrokeLineJoin" Value="Round"/>
        </Style>

        <!-- 方形图标按钮 -->
        <Style x:Key="IconSquare" TargetType="Button">
            <Setter Property="Width" Value="32"/>
            <Setter Property="Height" Value="32"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextSecondary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Places 目录轨按钮 -->
        <Style x:Key="PlaceButton" TargetType="Button">
            <Setter Property="Height" Value="34"/>
            <Setter Property="Margin" Value="0,1,0,1"/>
            <Setter Property="Padding" Value="12,0"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextSecondary}"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}" Margin="6,0,6,0">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 抬升工具按钮 -->
        <Style x:Key="RaisedButton" TargetType="Button">
            <Setter Property="Height" Value="32"/>
            <Setter Property="Padding" Value="12,0"/>
            <Setter Property="Margin" Value="0,0,6,0"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 信号橙主按钮 -->
        <Style x:Key="SignalButton" TargetType="Button" BasedOn="{StaticResource RaisedButton}">
            <Setter Property="Background" Value="{DynamicResource BrushSignal}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushSignalText}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushSignalHover}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 薄荷绿成功按钮 -->
        <Style x:Key="GoButton" TargetType="Button" BasedOn="{StaticResource RaisedButton}">
            <Setter Property="Background" Value="{DynamicResource BrushGoBg}"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushGoBg}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushGoHover}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 胭脂红危险按钮 -->
        <Style x:Key="DangerButton" TargetType="Button" BasedOn="{StaticResource RaisedButton}">
            <Setter Property="Background" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerHover}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 嵌入输入框 -->
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="{DynamicResource BrushInputBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CaretBrush" Value="{DynamicResource BrushSignal}"/>
            <Setter Property="Padding" Value="10,0"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="SelectionBrush" Value="{DynamicResource BrushBorderStrong}"/>
        </Style>

        <Style TargetType="{x:Type GridViewColumnHeader}">
            <Setter Property="Background" Value="{DynamicResource BrushPanelBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextMuted}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="0,0,1,1"/>
            <Setter Property="Padding" Value="8,6"/>
            <Setter Property="FontFamily" Value="Consolas"/>
            <Setter Property="FontSize" Value="9"/>
            <Setter Property="FontWeight" Value="Bold"/>
        </Style>
    </Window.Resources>

    <Grid Margin="14">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- 地址栏 -->
        <Border Grid.Row="0" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="6" Padding="8" Margin="0,0,0,10">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Button Grid.Column="0" Name="NavUp" Style="{StaticResource IconSquare}" ToolTip="返回上级目录">
                    <Viewbox Width="15" Height="15"><Path Data="{StaticResource IcoBack}" Style="{StaticResource IcoPath}"/></Viewbox>
                </Button>
                <Button Grid.Column="1" Name="NavRefresh" Style="{StaticResource IconSquare}" Margin="6,0,0,0" ToolTip="重新读取当前目录">
                    <Viewbox Width="15" Height="15"><Path Data="{StaticResource IcoRefresh}" Style="{StaticResource IcoPath}"/></Viewbox>
                </Button>
                <TextBox Grid.Column="2" Name="TxtCurrentPath" Height="32" Margin="10,0" VerticalContentAlignment="Center" FontFamily="Consolas" FontSize="12.5" ToolTip="当前远程路径，编辑后回车前往"/>
                <Button Grid.Column="3" Name="BtnGoPath" Style="{StaticResource SignalButton}" Width="70" Height="32" Margin="0,0,10,0" ToolTip="前往输入的路径">
                    <StackPanel Orientation="Horizontal">
                        <Viewbox Width="14" Height="14" Margin="0,0,5,0"><Path Data="{StaticResource IcoGo}" Style="{StaticResource IcoPath}"/></Viewbox>
                        <TextBlock Text="前往"/>
                    </StackPanel>
                </Button>
                <TextBox Grid.Column="4" Name="TxtSearch" Width="180" Height="32" VerticalContentAlignment="Center" FontSize="12" ToolTip="输入关键字实时筛选当前目录"/>
            </Grid>
        </Border>

        <!-- 主体：Places 轨 + 文件列表 -->
        <Grid Grid.Row="1">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="176"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <Border Grid.Column="0" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="6">
                <StackPanel Margin="0,8">
                    <TextBlock Text="PLACES" Style="{StaticResource SilkLabel}" Margin="18,4,0,8"/>
                    <Button Name="NavSdcard" Style="{StaticResource PlaceButton}">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="15" Height="15" Margin="0,0,9,0"><Path Data="{StaticResource IcoHome}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="内部存储"/>
                        </StackPanel>
                    </Button>
                    <Button Name="NavDocuments" Style="{StaticResource PlaceButton}">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="15" Height="15" Margin="0,0,9,0"><Path Data="{StaticResource IcoFileText}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="文档 Documents"/>
                        </StackPanel>
                    </Button>
                    <Button Name="NavDownload" Style="{StaticResource PlaceButton}">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="15" Height="15" Margin="0,0,9,0"><Path Data="{StaticResource IcoDownloadDir}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="下载 Download"/>
                        </StackPanel>
                    </Button>
                    <Button Name="NavDCIM" Style="{StaticResource PlaceButton}">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="15" Height="15" Margin="0,0,9,0"><Path Data="{StaticResource IcoCamera}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="相册 DCIM"/>
                        </StackPanel>
                    </Button>
                    <Button Name="NavPictures" Style="{StaticResource PlaceButton}">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="15" Height="15" Margin="0,0,9,0"><Path Data="{StaticResource IcoImage}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="图片 Pictures"/>
                        </StackPanel>
                    </Button>
                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="14,12,14,10"/>
                    <Button Name="NavRoot" Style="{StaticResource PlaceButton}" ToolTip="跳转系统根目录（需设备权限）">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="15" Height="15" Margin="0,0,9,0"><Path Data="{StaticResource IcoRoot}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="系统根目录 /"/>
                        </StackPanel>
                    </Button>
                </StackPanel>
            </Border>

            <Border Grid.Column="1" Background="{DynamicResource BrushTerminalBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="6" Margin="10,0,0,0">
                <ListView Name="ListViewFiles" Background="Transparent" BorderThickness="0" FontSize="12" Foreground="{DynamicResource BrushTerminalText}" SelectionMode="Extended" AllowDrop="True">
                    <ListView.ItemContainerStyle>
                        <Style TargetType="{x:Type ListViewItem}">
                            <Setter Property="Foreground" Value="{DynamicResource BrushTerminalText}"/>
                            <Setter Property="Background" Value="Transparent"/>
                            <Setter Property="Padding" Value="6,4"/>
                            <Setter Property="BorderThickness" Value="0"/>
                            <Style.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter Property="Background" Value="{DynamicResource BrushItemHoverBg}"/>
                                </Trigger>
                                <Trigger Property="IsSelected" Value="True">
                                    <Setter Property="Background" Value="{DynamicResource BrushItemSelectedBg}"/>
                                    <Setter Property="Foreground" Value="{DynamicResource BrushItemSelectedText}"/>
                                </Trigger>
                            </Style.Triggers>
                        </Style>
                    </ListView.ItemContainerStyle>
                    <ListView.View>
                        <GridView>
                            <GridViewColumn Width="44">
                                <GridViewColumn.CellTemplate>
                                    <DataTemplate>
                                        <Viewbox Width="15" Height="15" HorizontalAlignment="Center">
                                            <Path Data="{Binding Icon}" Fill="Transparent" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=ListViewItem}}" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"/>
                                        </Viewbox>
                                    </DataTemplate>
                                </GridViewColumn.CellTemplate>
                            </GridViewColumn>
                            <GridViewColumn Header="名称" Width="380" DisplayMemberBinding="{Binding DisplayName}"/>
                            <GridViewColumn Header="大小" Width="110" DisplayMemberBinding="{Binding Size}"/>
                            <GridViewColumn Header="修改时间" Width="160" DisplayMemberBinding="{Binding Time}"/>
                            <GridViewColumn Header="权限" Width="140" DisplayMemberBinding="{Binding Perms}"/>
                        </GridView>
                    </ListView.View>
                </ListView>
            </Border>
        </Grid>

        <!-- 操作栏 -->
        <Border Grid.Row="2" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="6" Padding="8,6" Margin="0,10,0,0">
            <DockPanel LastChildFill="False">
                <Button DockPanel.Dock="Right" Name="BtnDelete" Style="{StaticResource DangerButton}" Margin="6,0,0,0" ToolTip="删除选中的文件或文件夹（不可恢复）">
                    <StackPanel Orientation="Horizontal">
                        <Viewbox Width="14" Height="14" Margin="0,0,6,0"><Path Data="{StaticResource IcoTrash}" Style="{StaticResource IcoPath}"/></Viewbox>
                        <TextBlock Text="删除选中项"/>
                    </StackPanel>
                </Button>
                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                    <Button Name="BtnUpload" Style="{StaticResource GoButton}" ToolTip="选择电脑文件上传到当前目录（多选）">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,6,0"><Path Data="{StaticResource IcoUpload}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="上传到设备"/>
                        </StackPanel>
                    </Button>
                    <Button Name="BtnDownload" Style="{StaticResource SignalButton}" ToolTip="批量导出选中项到电脑">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,6,0"><Path Data="{StaticResource IcoDownload}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="导出到电脑"/>
                        </StackPanel>
                    </Button>
                    <Border Width="1" Height="18" Background="{DynamicResource BrushBorderSoft}" Margin="6,0,12,0" VerticalAlignment="Center"/>
                    <Button Name="BtnNewFolder" Style="{StaticResource RaisedButton}" ToolTip="在当前目录新建文件夹">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,6,0"><Path Data="{StaticResource IcoFolderPlus}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="新建文件夹"/>
                        </StackPanel>
                    </Button>
                    <Button Name="BtnRename" Style="{StaticResource RaisedButton}" ToolTip="重命名选中项">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,6,0"><Path Data="{StaticResource IcoPencil}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="重命名"/>
                        </StackPanel>
                    </Button>
                    <Button Name="BtnCopyPath" Style="{StaticResource RaisedButton}" ToolTip="复制选中项（或当前目录）的完整路径">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,6,0"><Path Data="{StaticResource IcoLink}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="复制路径"/>
                        </StackPanel>
                    </Button>
                    <TextBlock Text="拖放文件即导入 · 列表多选可批量导出" FontSize="11" Foreground="{DynamicResource BrushTextMuted}" VerticalAlignment="Center" Margin="10,0,0,0"/>
                </StackPanel>
            </DockPanel>
        </Border>

        <!-- 状态栏 -->
        <Border Grid.Row="3" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="0,1,0,0" Margin="0,10,0,0" Padding="4,6">
            <TextBlock Name="TxtStatusBar" Text="正在读取目录..." FontFamily="Consolas" FontSize="10" Foreground="{DynamicResource BrushTextSecondary}" VerticalAlignment="Center"/>
        </Border>
    </Grid>
</Window>
"@

    $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($explorerXaml))
    $explorerWin = [System.Windows.Markup.XamlReader]::Load($reader)
    if ($script:CurrentTheme -and $script:ThemePalette -and $script:ThemePalette.ContainsKey($script:CurrentTheme)) {
        $palFm = $script:ThemePalette[$script:CurrentTheme]
        foreach ($k in $palFm.Keys) {
            $c = [System.Windows.Media.ColorConverter]::ConvertFromString($palFm[$k])
            $b = New-Object System.Windows.Media.SolidColorBrush($c)
            $b.Freeze()
            $explorerWin.Resources.Remove($k)
            $explorerWin.Resources.Add($k, $b)
        }
    }

    if ($global:AppIconBitmap) {
        try { $explorerWin.Icon = $global:AppIconBitmap } catch {}
    }

    $explorerWin.Add_SourceInitialized({
        try {
            $helper = New-Object System.Windows.Interop.WindowInteropHelper($explorerWin)
            [DwmTheme]::EnableDark($helper.Handle)
        } catch {}
    })


    $navUp = $explorerWin.FindName('NavUp')
    $navRefresh = $explorerWin.FindName('NavRefresh')
    $navSdcard = $explorerWin.FindName('NavSdcard')
    $navDocuments = $explorerWin.FindName('NavDocuments')
    $navDownload = $explorerWin.FindName('NavDownload')
    $navDCIM = $explorerWin.FindName('NavDCIM')
    $navPictures = $explorerWin.FindName('NavPictures')
    $navRoot = $explorerWin.FindName('NavRoot')

    $btnGoPath = $explorerWin.FindName('BtnGoPath')
    $txtSearch = $explorerWin.FindName('TxtSearch')

    $btnUpload = $explorerWin.FindName('BtnUpload')
    $btnDownload = $explorerWin.FindName('BtnDownload')
    $btnNewFolder = $explorerWin.FindName('BtnNewFolder')
    $btnRename = $explorerWin.FindName('BtnRename')
    $btnDelete = $explorerWin.FindName('BtnDelete')
    $btnCopyPath = $explorerWin.FindName('BtnCopyPath')

    $script:fmTxtPath = $explorerWin.FindName('TxtCurrentPath')
    $script:fmListView = $explorerWin.FindName('ListViewFiles')
    $script:fmStatusBar = $explorerWin.FindName('TxtStatusBar')

    $navUp.Add_Click({
        if ($script:fmPath -eq '/' -or $script:fmPath -eq '') { return }
        $trimmed = $script:fmPath.TrimEnd('/')
        $idx = $trimmed.LastIndexOf('/')
        $parent = if ($idx -le 0) { '/' } else { $trimmed.Substring(0, $idx + 1) }
        Load-FMDirectory $parent
    })

    $navRefresh.Add_Click({
        Load-FMDirectory $script:fmPath
    })

    $navSdcard.Add_Click({ Load-FMDirectory "/storage/emulated/0/" })
    $navDocuments.Add_Click({ Load-FMDirectory "/storage/emulated/0/Documents/" })
    $navDownload.Add_Click({ Load-FMDirectory "/storage/emulated/0/Download/" })
    $navDCIM.Add_Click({ Load-FMDirectory "/storage/emulated/0/DCIM/" })
    $navPictures.Add_Click({ Load-FMDirectory "/storage/emulated/0/Pictures/" })
    $navRoot.Add_Click({ Load-FMDirectory "/" })

    $btnGoPath.Add_Click({
        Load-FMDirectory $script:fmTxtPath.Text
    })

    $script:fmTxtPath.Add_KeyDown({
        param($s, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::Enter) {
            Load-FMDirectory $script:fmTxtPath.Text
        }
    })

    $txtSearch.Add_TextChanged({
        $q = $txtSearch.Text.Trim()
        if (-not $q) {
            $script:fmListView.ItemsSource = $script:fmItems
        } else {
            $filtered = $script:fmItems | Where-Object { $_.Name -like "*$q*" -or $_.DisplayName -like "*$q*" }
            $script:fmListView.ItemsSource = $filtered
        }
    })

    # 支持 Ctrl+A 全选
    $script:fmListView.Add_KeyDown({
        param($s, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::A -and [System.Windows.Input.Keyboard]::Modifiers -eq [System.Windows.Input.ModifierKeys]::Control) {
            $script:fmListView.SelectAll()
        }
    })

    # 处理电脑文件拖放导入
    $script:fmListView.Add_DragOver({
        param($s, $e)
        if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
            $e.Effects = [System.Windows.DragDropEffects]::Copy
            $e.Handled = $true
        }
    })

    $script:fmListView.Add_Drop({
        param($s, $e)
        if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
            $files = $e.Data.GetData([System.Windows.DataFormats]::FileDrop)
            Import-DroppedFiles $files
        }
    })

    $explorerWin.AllowDrop = $true
    $explorerWin.Add_DragOver({
        param($s, $e)
        if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
            $e.Effects = [System.Windows.DragDropEffects]::Copy
            $e.Handled = $true
        }
    })
    $explorerWin.Add_Drop({
        param($s, $e)
        if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
            $files = $e.Data.GetData([System.Windows.DataFormats]::FileDrop)
            Import-DroppedFiles $files
        }
    })

    # 支持从手机文件列表拖拽导出到电脑
    $script:dragStartPos = $null
    $script:fmListView.Add_PreviewMouseLeftButtonDown({
        param($s, $e)
        $script:dragStartPos = $e.GetPosition($null)
    })

    $script:fmListView.Add_MouseMove({
        param($s, $e)
        if ($e.LeftButton -eq [System.Windows.Input.MouseButtonState]::Pressed -and $script:dragStartPos) {
            $pos = $e.GetPosition($null)
            $diff = $script:dragStartPos - $pos
            if ([Math]::Abs($diff.X) -gt 6 -or [Math]::Abs($diff.Y) -gt 6) {
                $selected = @($script:fmListView.SelectedItems)
                if ($selected.Count -gt 0) {
                    $script:dragStartPos = $null
                    $cacheDir = Join-Path $env:TEMP ('adb_drag_' + [Guid]::NewGuid().ToString('N').Substring(0,8))
                    New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
                    $pulledFiles = @()
                    $script:fmStatusBar.Text = "正在准备拖拽导出 $($selected.Count) 项..."
                    [System.Windows.Forms.Application]::DoEvents()
                    # ponytail: DoDragDrop needs the pulled file on disk first; this wait stays on the UI thread.
                    foreach ($sel in $selected) {
                        $cleanDir = $script:fmPath.TrimEnd('.', '/').Trim()
                        if (-not $cleanDir) { $cleanDir = '/' }
                        $remoteP = if ($cleanDir -eq '/') { '/' + $sel.Name } else { $cleanDir + '/' + $sel.Name }
                        $res = Pull-DeviceFile $script:fmDevice.Serial $remoteP $cacheDir
                        $localTarget = Join-Path $cacheDir $sel.Name
                        if (Test-Path -LiteralPath $localTarget) {
                            $pulledFiles += $localTarget
                        }
                    }
                    if ($pulledFiles.Count -gt 0) {
                        $script:fmStatusBar.Text = "请拖放到桌面或电脑文件夹松开完成导出..."
                        $dataObj = New-Object System.Windows.DataObject
                        $dataObj.SetData([System.Windows.DataFormats]::FileDrop, [string[]]$pulledFiles)
                        [System.Windows.DragDrop]::DoDragDrop($script:fmListView, $dataObj, [System.Windows.DragDropEffects]::Copy) | Out-Null
                        $script:fmStatusBar.Text = "拖拽导出完成 (共 $($pulledFiles.Count) 项)"
                    }
                }
            }
        }
    })

    $script:fmListView.Add_MouseDoubleClick({
        $sel = $script:fmListView.SelectedItem
        if (-not $sel) { return }
        if ($sel.IsDir -or $sel.IsLink) {
            $sub = if ($script:fmPath -eq '/') { '/' + $sel.Name + '/' } else { $script:fmPath.TrimEnd('/') + '/' + $sel.Name + '/' }
            Load-FMDirectory $sub
        } else {
            $cleanDir = $script:fmPath.TrimEnd('.', '/').Trim()
            if (-not $cleanDir) { $cleanDir = '/' }
            $remoteFile = if ($cleanDir -eq '/') { '/' + $sel.Name } else { $cleanDir + '/' + $sel.Name }
            $tempDir = Join-Path $env:TEMP 'adb_preview'
            if (-not (Test-Path $tempDir)) { New-Item -ItemType Directory -Path $tempDir -Force | Out-Null }
            $localFile = Join-Path $tempDir $sel.Name
            $job = @{
                Kind = 'pull'
                Serial = $script:fmDevice.Serial
                Remote = $remoteFile
                LocalDir = $tempDir
                Hint = $localFile
                Busy = ('正在下载预览: ' + $sel.Name)
            }
            Start-TransferJobs @($job) $script:fmStatusBar {
                param($ok, $fail, $last, $hint)
                if (-not $script:fmStatusBar -or -not $script:fmStatusBar.IsLoaded) { return }
                if ($last -and $last.ExitCode -eq 0 -and (Test-Path -LiteralPath $hint)) {
                    Start-Process $hint
                    $script:fmStatusBar.Text = "已打开文件预览: $([System.IO.Path]::GetFileName($hint))"
                } else {
                    $script:fmStatusBar.Text = '下载文件失败。'
                }
            }
        }
    })

    $btnUpload.Add_Click({
        $ofd = New-Object Microsoft.Win32.OpenFileDialog
        $ofd.Multiselect = $true
        $ofd.Title = "选择要上传到手机的文件 (支持按住 Ctrl/Shift 多选)"
        if ($ofd.ShowDialog() -eq $true) {
            $files = @($ofd.FileNames)
            $jobs = New-Object System.Collections.Generic.List[object]
            $idx = 0
            foreach ($fn in $files) {
                $idx++
                $jobs.Add(@{
                    Kind = 'push'
                    Serial = $script:fmDevice.Serial
                    Local = [string]$fn
                    Remote = $script:fmPath
                    Busy = ('上传中 (' + $idx + '/' + $files.Count + '): ' + [System.IO.Path]::GetFileName([string]$fn))
                })
            }
            Start-TransferJobs $jobs $script:fmStatusBar {
                param($ok, $fail, $last, $hint)
                if ($script:fmStatusBar -and $script:fmStatusBar.IsLoaded) {
                    Load-FMDirectory $script:fmPath
                    $script:fmStatusBar.Text = "上传完成！成功 $ok 个，失败 $fail 个"
                }
            }
        }
    })

    $btnDownload.Add_Click({
        $selectedItems = @($script:fmListView.SelectedItems)
        if ($selectedItems.Count -eq 0) {
            [System.Windows.MessageBox]::Show("请先在列表中选择要导出的文件或文件夹（支持按住 Ctrl / Shift 多选）！", "提示", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information)
            return
        }

        $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
        $fbd.Description = "选择导出到电脑的目标文件夹 (共 $($selectedItems.Count) 项)"
        if ($fbd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $destDir = $fbd.SelectedPath
            $jobs = New-Object System.Collections.Generic.List[object]
            $idx = 0
            foreach ($sel in $selectedItems) {
                $idx++
                $cleanDir = $script:fmPath.TrimEnd('.', '/').Trim()
                if (-not $cleanDir) { $cleanDir = '/' }
                $remotePath = if ($cleanDir -eq '/') { '/' + $sel.Name } else { $cleanDir + '/' + $sel.Name }
                $jobs.Add(@{
                    Kind = 'pull'
                    Serial = $script:fmDevice.Serial
                    Remote = $remotePath
                    LocalDir = $destDir
                    Hint = $destDir
                    Busy = ('导出进度: ' + $idx + '/' + $selectedItems.Count + ' (' + $sel.Name + ')')
                })
            }
            Start-TransferJobs $jobs $script:fmStatusBar {
                param($ok, $fail, $last, $hint)
                $msg = "导出完成！成功: $ok, 失败: $fail`r`n保存路径: $hint"
                if ($script:fmStatusBar -and $script:fmStatusBar.IsLoaded) { $script:fmStatusBar.Text = $msg }
                [System.Windows.MessageBox]::Show($msg, "导出结果", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information)
            }
        }
    })

    $btnNewFolder.Add_Click({
        $name = [Microsoft.VisualBasic.Interaction]::InputBox("请输入新文件夹名称：", "新建文件夹", "新建文件夹")
        $name = $name.Trim()
        if ($name) {
            $newPath = if ($script:fmPath -eq '/') { '/' + $name } else { $script:fmPath.TrimEnd('/') + '/' + $name }
            $ret = Invoke-Adb @('-s', $script:fmDevice.Serial, 'shell', 'mkdir', '-p', (Escape-ShellPath $newPath))
            if ($ret.ExitCode -ne 0) {
                $script:fmStatusBar.Text = '新建文件夹失败: ' + $ret.Output
            } else {
                Load-FMDirectory $script:fmPath
            }
        }
    })

    $btnRename.Add_Click({
        $sel = $script:fmListView.SelectedItem
        if (-not $sel) {
            [System.Windows.MessageBox]::Show("请先选择要重命名的项！", "提示", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information)
            return
        }
        $newName = [Microsoft.VisualBasic.Interaction]::InputBox("请输入新名称：", "重命名", $sel.Name)
        $newName = $newName.Trim()
        if ($newName -and $newName -ne $sel.Name) {
            $oldP = if ($script:fmPath -eq '/') { '/' + $sel.Name } else { $script:fmPath.TrimEnd('/') + '/' + $sel.Name }
            $newP = if ($script:fmPath -eq '/') { '/' + $newName } else { $script:fmPath.TrimEnd('/') + '/' + $newName }
            $ret = Invoke-Adb @('-s', $script:fmDevice.Serial, 'shell', 'mv', (Escape-ShellPath $oldP), (Escape-ShellPath $newP))
            Load-FMDirectory $script:fmPath
            if ($ret.ExitCode -ne 0) { $script:fmStatusBar.Text = '重命名失败: ' + $ret.Output }
        }
    })

    $btnDelete.Add_Click({
        $selected = @($script:fmListView.SelectedItems)
        if ($selected.Count -eq 0) {
            [System.Windows.MessageBox]::Show("请先选择要删除的项！", "提示", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Information)
            return
        }
        $names = ($selected | Select-Object -First 3 | ForEach-Object { $_.Name }) -join '、'
        $msg = "将删除 $($selected.Count) 项: $names"
        if ($selected.Count -gt 3) { $msg += " 等" }
        $msg += "`n此操作不可恢复！"
        if (Show-ConfirmDialog -message $msg -actionText ('删除 ' + $selected.Count + ' 项') -owner $explorerWin) {
            $fail = 0
            $detail = ''
            foreach ($sel in $selected) {
                $targetP = if ($script:fmPath -eq '/') { '/' + $sel.Name } else { $script:fmPath.TrimEnd('/') + '/' + $sel.Name }
                $ret = Invoke-Adb @('-s', $script:fmDevice.Serial, 'shell', 'rm', '-rf', (Escape-ShellPath $targetP))
                if ($ret.ExitCode -ne 0) { $fail++; $detail = $ret.Output }
            }
            Load-FMDirectory $script:fmPath
            if ($fail -gt 0) { $script:fmStatusBar.Text = "删除失败 $fail 项: $detail" }
        }
    })

    $btnCopyPath.Add_Click({
        $sel = $script:fmListView.SelectedItem
        $p = if (-not $sel) { $script:fmPath } else { if ($script:fmPath -eq '/') { '/' + $sel.Name } else { $script:fmPath.TrimEnd('/') + '/' + $sel.Name } }
        [System.Windows.Clipboard]::SetText($p)
        $script:fmStatusBar.Text = "已复制路径: $p"
    })

    Load-FMDirectory "/storage/emulated/0/"
    $explorerWin.Show()
}

if ($args -contains '-SelfCheck') {
    $quoted = ConvertTo-ShQuoted "a'b"
    if ($quoted -ne "'a'\''b'") { Write-Output 'SELF_CHECK_FAIL quote'; exit 1 }
    $joined = Join-ProcessArguments @('-s', 'serial with space', 'push', 'C:\a b.apk')
    if ($joined -ne '-s "serial with space" push "C:\a b.apk"') { Write-Output ('SELF_CHECK_FAIL join ' + $joined); exit 1 }
    if ($script:LogDir -ne 'E:\workspace\data\log') { Write-Output 'SELF_CHECK_FAIL logdir'; exit 1 }
    if ($preset1 -ne 'com.one.bp_tracker' -or $preset6 -ne 'com.easy.gallery.management') { Write-Output 'SELF_CHECK_FAIL preset'; exit 1 }
    Write-Output 'SELF_CHECK_OK'
    exit 0
}

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="DroidOps · Android 调试工作台" Height="900" Width="1440" MinHeight="820" MinWidth="1280"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BrushWindowBg}"
        FontFamily="Microsoft YaHei UI, Segoe UI" UseLayoutRounding="True" SnapsToDevicePixels="True">
    <Window.Resources>
        <!-- 浅色工业精密风：暖灰表面、墨绿文字、单一工业橙强调色 -->
        <SolidColorBrush x:Key="BrushWindowBg" Color="#F2F3EF"/>
        <SolidColorBrush x:Key="BrushPanelBg" Color="#FBFCF9"/>
        <SolidColorBrush x:Key="BrushPanelHeaderBg" Color="#F5F6F2"/>
        <SolidColorBrush x:Key="BrushInputBg" Color="#FDFEFB"/>
        <SolidColorBrush x:Key="BrushInputHoverBg" Color="#F0F2EC"/>
        <SolidColorBrush x:Key="BrushDropdownBg" Color="#FDFEFB"/>
        <SolidColorBrush x:Key="BrushBorderSoft" Color="#D8DDD4"/>
        <SolidColorBrush x:Key="BrushBorderStrong" Color="#B8C1B4"/>
        <SolidColorBrush x:Key="BrushTextPrimary" Color="#20261F"/>
        <SolidColorBrush x:Key="BrushTextSecondary" Color="#4E5A4C"/>
        <SolidColorBrush x:Key="BrushTextMuted" Color="#6E786A"/>
        <SolidColorBrush x:Key="BrushBtnBg" Color="#F4F6F1"/>
        <SolidColorBrush x:Key="BrushBtnHoverBg" Color="#E9EDE5"/>
        <SolidColorBrush x:Key="BrushSignal" Color="#B84A24"/>
        <SolidColorBrush x:Key="BrushSignalHover" Color="#963B1C"/>
        <SolidColorBrush x:Key="BrushSignalText" Color="#FFFDF8"/>
        <SolidColorBrush x:Key="BrushGoBg" Color="#276A4D"/>
        <SolidColorBrush x:Key="BrushGoHover" Color="#1E563D"/>
        <SolidColorBrush x:Key="BrushDangerBg" Color="#A63B36"/>
        <SolidColorBrush x:Key="BrushDangerHover" Color="#87302C"/>
        <SolidColorBrush x:Key="BrushItemHoverBg" Color="#F6E8DF"/>
        <SolidColorBrush x:Key="BrushItemHoverText" Color="#8E371B"/>
        <SolidColorBrush x:Key="BrushItemSelectedBg" Color="#EFDCCF"/>
        <SolidColorBrush x:Key="BrushItemSelectedText" Color="#853316"/>
        <SolidColorBrush x:Key="BrushTerminalBg" Color="#20261F"/>
        <SolidColorBrush x:Key="BrushTerminalText" Color="#E6EADF"/>

        <!-- 矢量图标几何集合（24 网格） -->
        <Geometry x:Key="IcoRefresh">M23 4v6h-6 M1 20v-6h6 M3.51 9a9 9 0 0 1 14.85-3.36L23 10 M1 14l4.64 4.36A9 9 0 0 0 20.49 15</Geometry>
        <Geometry x:Key="IcoCrosshair">M12 7a5 5 0 1 1 0 10 5 5 0 1 1 0-10 M12 2v3 M12 19v3 M2 12h3 M19 12h3</Geometry>
        <Geometry x:Key="IcoLaunch">M7 17L17 7 M8 7h9v9</Geometry>
        <Geometry x:Key="IcoEraser">M7 21L2.7 16.7a2.4 2.4 0 0 1 0-3.4l9.6-9.6a2.4 2.4 0 0 1 3.4 0l5.6 5.6a2.4 2.4 0 0 1 0 3.4L13 21 M22 21H7 M5 11l9 9</Geometry>
        <Geometry x:Key="IcoFlame">M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.07-2.14-.22-4.05 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.15.43-2.29 1-3a2.5 2.5 0 0 0 2.5 2.5z</Geometry>
        <Geometry x:Key="IcoSnow">M12 2v20 M3.34 7l17.32 10 M20.66 7L3.34 17</Geometry>
        <Geometry x:Key="IcoStopOct">M7.86 2h8.28L22 7.86v8.28L15.86 22H7.86L2 15.86V7.86z M9.5 9.5h5v5h-5z</Geometry>
        <Geometry x:Key="IcoTrash">M3 6h18 M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2 M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6 M10 11v6 M14 11v6</Geometry>
        <Geometry x:Key="IcoFolder">M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z</Geometry>
        <Geometry x:Key="IcoMonitor">M4 4h16a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z M8 20h8 M12 16v4</Geometry>
        <Geometry x:Key="IcoMoon">M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z</Geometry>
        <Geometry x:Key="IcoWifi">M5 12.55a11 11 0 0 1 14.08 0 M1.42 9a16 16 0 0 1 21.16 0 M8.53 16.11a6 6 0 0 1 6.95 0 M12 20h.01</Geometry>
        <Geometry x:Key="IcoClockReset">M3 3v5h5 M3.05 13A9 9 0 1 0 6 5.3L3 8 M12 7v5l4 2</Geometry>
        <Geometry x:Key="IcoClock">M12 22a10 10 0 1 1 0-20 10 10 0 0 1 0 20z M12 6v6l4 2</Geometry>
        <Geometry x:Key="IcoCalendar">M8 2v4 M16 2v4 M3 8h18 M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z</Geometry>
        <Geometry x:Key="IcoFileText">M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z M14 2v6h6 M16 13H8 M16 17H8 M10 9H8</Geometry>
        <Geometry x:Key="IcoGlobe">M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20 M2 12h20 M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z</Geometry>
        <Geometry x:Key="IcoBag">M6 2L3 6v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6l-3-4z M3 6h18 M16 10a4 4 0 0 1-8 0</Geometry>
        <Geometry x:Key="IcoDatabase">M12 8c4.97 0 9-1.34 9-3s-4.03-3-9-3-9 1.34-9 3 4.03 3 9 3z M21 12c0 1.66-4.03 3-9 3s-9-1.34-9-3 M3 5v14c0 1.66 4.03 3 9 3s9-1.34 9-3V5</Geometry>
        <Geometry x:Key="IcoLink">M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71 M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71</Geometry>
        <Geometry x:Key="IcoAlert">M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z M12 9v4 M12 17h.01</Geometry>
        <Geometry x:Key="IcoCopy">M9 9h11a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H9a1 1 0 0 1-1-1V10a1 1 0 0 1 1-1z M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1</Geometry>
        <Geometry x:Key="IcoClear">M4 17l6-6-6-6 M12 19h8</Geometry>
        <Geometry x:Key="IcoSun">M12 2v2 M12 20v2 M4.93 4.93l1.41 1.41 M17.66 17.66l1.41 1.41 M2 12h2 M20 12h2 M6.34 17.66l-1.41 1.41 M19.07 4.93l-1.41 1.41 M12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10z</Geometry>
        <Geometry x:Key="IcoMoonTheme">M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z</Geometry>
        <Geometry x:Key="IcoInstall">M12 2v13 M7 9.5l5 5.5 5-5.5 M4 20h16</Geometry>

        <!-- 工业丝印标签：只用于分区与字段说明，不用于正文 -->
        <Style x:Key="SilkLabel" TargetType="TextBlock">
            <Setter Property="FontFamily" Value="Segoe UI"/>
            <Setter Property="FontSize" Value="9.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextMuted}"/>
        </Style>

        <Style x:Key="FieldLabel" TargetType="TextBlock">
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextSecondary}"/>
            <Setter Property="Margin" Value="1,0,0,5"/>
        </Style>

        <Style x:Key="SectionTitle" TargetType="TextBlock">
            <Setter Property="FontSize" Value="13.5"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="VerticalAlignment" Value="Center"/>
        </Style>

        <Style x:Key="SectionHint" TargetType="TextBlock">
            <Setter Property="FontSize" Value="10"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextMuted}"/>
            <Setter Property="TextWrapping" Value="Wrap"/>
        </Style>

        <!-- 图标 Path 统一绑定 -->
        <Style x:Key="IcoPath" TargetType="Path">
            <Setter Property="Fill" Value="Transparent"/>
            <Setter Property="Stroke" Value="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}"/>
            <Setter Property="StrokeThickness" Value="2"/>
            <Setter Property="StrokeStartLineCap" Value="Round"/>
            <Setter Property="StrokeEndLineCap" Value="Round"/>
            <Setter Property="StrokeLineJoin" Value="Round"/>
        </Style>

        <!-- ═════════ 彻底防反白的 ComboBox 控件模板 ═════════ -->
        <ControlTemplate x:Key="FlatComboBoxToggleButton" TargetType="{x:Type ToggleButton}">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition />
                    <ColumnDefinition Width="28" />
                </Grid.ColumnDefinitions>
                <Border x:Name="Border" Grid.ColumnSpan="2" CornerRadius="5"
                        Background="{DynamicResource BrushInputBg}"
                        BorderBrush="{DynamicResource BrushBorderSoft}"
                        BorderThickness="1" />
                <Path x:Name="Arrow" Grid.Column="1" Fill="{DynamicResource BrushTextSecondary}"
                      HorizontalAlignment="Center" VerticalAlignment="Center"
                      Data="M 0 0 L 4 4 L 8 0 Z"/>
            </Grid>
            <ControlTemplate.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter TargetName="Border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                    <Setter TargetName="Border" Property="Background" Value="{DynamicResource BrushInputHoverBg}"/>
                    <Setter TargetName="Arrow" Property="Fill" Value="{DynamicResource BrushSignal}"/>
                </Trigger>
                <Trigger Property="IsChecked" Value="True">
                    <Setter TargetName="Border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                </Trigger>
            </ControlTemplate.Triggers>
        </ControlTemplate>

        <Style TargetType="{x:Type ComboBox}">
            <Setter Property="Height" Value="34"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="Background" Value="{DynamicResource BrushInputBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="SnapsToDevicePixels" Value="True"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type ComboBox}">
                        <Grid>
                            <ToggleButton x:Name="ToggleButton" Template="{StaticResource FlatComboBoxToggleButton}"
                                          Focusable="False"
                                          IsChecked="{Binding Path=IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          ClickMode="Press"/>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              ContentTemplateSelector="{TemplateBinding ItemTemplateSelector}"
                                              ContentStringFormat="{TemplateBinding SelectionBoxItemStringFormat}"
                                              ClipToBounds="True"
                                              Margin="10,0,30,0" VerticalAlignment="Center" HorizontalAlignment="Left">
                                <TextBlock.Foreground>
                                    <DynamicResource ResourceKey="BrushTextPrimary"/>
                                </TextBlock.Foreground>
                            </ContentPresenter>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                                   AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
                                <Grid x:Name="DropDown" SnapsToDevicePixels="True" MinWidth="{TemplateBinding ActualWidth}" MaxHeight="300">
                                    <Border x:Name="DropDownBorder" Background="{DynamicResource BrushDropdownBg}"
                                            BorderBrush="{DynamicResource BrushBorderStrong}" BorderThickness="1" CornerRadius="6"
                                            Margin="0,4,0,6">
                                        <ScrollViewer Margin="4,4,4,4" SnapsToDevicePixels="True">
                                            <StackPanel IsItemsHost="True" />
                                        </ScrollViewer>
                                    </Border>
                                </Grid>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="{x:Type ComboBoxItem}">
            <Setter Property="Padding" Value="10,6"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type ComboBoxItem}">
                        <Border x:Name="ItemBorder" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}" CornerRadius="4" Margin="2,1">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="ItemBorder" Property="Background" Value="{DynamicResource BrushItemHoverBg}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushItemHoverText}"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="ItemBorder" Property="Background" Value="{DynamicResource BrushItemSelectedBg}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushItemSelectedText}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 输入框：字段标签始终位于输入框上方，键盘焦点清晰可见 -->
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="{DynamicResource BrushInputBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CaretBrush" Value="{DynamicResource BrushSignal}"/>
            <Setter Property="Padding" Value="10,0"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="SelectionBrush" Value="{DynamicResource BrushBorderStrong}"/>
            <Style.Triggers>
                <Trigger Property="IsKeyboardFocused" Value="True">
                    <Setter Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                </Trigger>
                <Trigger Property="IsEnabled" Value="False">
                    <Setter Property="Opacity" Value="0.5"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <!-- 方形小图标按钮 -->
        <Style x:Key="IconSquare" TargetType="Button">
            <Setter Property="Width" Value="34"/>
            <Setter Property="Height" Value="34"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextSecondary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 顶部皮肤切换按钮 -->
        <Style x:Key="HeaderThemeButton" TargetType="Button">
            <Setter Property="Height" Value="34"/>
            <Setter Property="Padding" Value="12,0"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 信号橙主按钮 -->
        <Style x:Key="SignalButton" TargetType="Button">
            <Setter Property="Height" Value="34"/>
            <Setter Property="Padding" Value="14,0"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Background" Value="{DynamicResource BrushSignal}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushSignalText}"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushSignalHover}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushSignalHover}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushTextPrimary}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 绿色高亮主打按键 -->
        <Style x:Key="HighlightGoButton" TargetType="Button">
            <Setter Property="Height" Value="36"/>
            <Setter Property="Margin" Value="0,2,0,3"/>
            <Setter Property="Padding" Value="10,0"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Background" Value="{DynamicResource BrushGoBg}"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushGoHover}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.88"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushTextPrimary}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 橙色高亮主打按键 -->
        <Style x:Key="HighlightSignalButton" TargetType="Button">
            <Setter Property="Height" Value="36"/>
            <Setter Property="Margin" Value="0,2,0,3"/>
            <Setter Property="Padding" Value="10,0"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Background" Value="{DynamicResource BrushSignal}"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushSignalText}"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushSignalHover}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.88"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushTextPrimary}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 模块操作行按钮（扁平微抬升） -->
        <Style x:Key="FlatCmdButton" TargetType="Button">
            <Setter Property="Height" Value="34"/>
            <Setter Property="Margin" Value="0,2,0,2"/>
            <Setter Property="Padding" Value="10,0"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 危险操作行按钮（暗红/浅红警示） -->
        <Style x:Key="DangerCmdButton" TargetType="Button" BasedOn="{StaticResource FlatCmdButton}">
            <Setter Property="Foreground" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter Property="Foreground" Value="#FFFDF8"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushDangerBg}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 日志采集中按钮（对应停止操作） -->
        <Style x:Key="FlatStopCmdButton" TargetType="Button" BasedOn="{StaticResource FlatCmdButton}">
            <Setter Property="Background" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="Foreground" Value="#FFFDF8"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushDangerHover}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushTextPrimary}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 预设目标按钮（双行展示） -->
        <Style x:Key="PresetButton" TargetType="Button">
            <Setter Property="Height" Value="40"/>
            <Setter Property="Margin" Value="0,2,0,2"/>
            <Setter Property="Padding" Value="8,0"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextPrimary}"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Stretch" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 预设卡片右侧快捷操作按钮（打开 / 抓包） -->
        <Style x:Key="PresetActionButton" TargetType="Button" BasedOn="{StaticResource PresetButton}">
            <Setter Property="Margin" Value="4,0,0,0"/>
            <Setter Property="Padding" Value="6,0"/>
            <Setter Property="FontSize" Value="10.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextSecondary}"/>
            <Setter Property="HorizontalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 预设卡片左侧卸载按钮（红色字体警示） -->
        <Style x:Key="PresetDangerActionButton" TargetType="Button" BasedOn="{StaticResource PresetActionButton}">
            <Setter Property="Margin" Value="0,0,4,0"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter Property="Foreground" Value="#FFFDF8"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushPanelBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushDangerBg}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 预设抓包运行中切换为“停止抓包”按钮 -->
        <Style x:Key="PresetStopActionButton" TargetType="Button" BasedOn="{StaticResource PresetActionButton}">
            <Setter Property="Background" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushDangerBg}"/>
            <Setter Property="Foreground" Value="#FFFDF8"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushDangerHover}"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerBg}"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushTextPrimary}"/>
                                <Setter TargetName="border" Property="BorderThickness" Value="2"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 日志区 Tab 控件与关闭按钮 -->
        <Style x:Key="TabCloseButton" TargetType="Button">
            <Setter Property="Width" Value="16"/>
            <Setter Property="Height" Value="16"/>
            <Setter Property="Margin" Value="6,0,-2,0"/>
            <Setter Property="FontSize" Value="11"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource BrushTextMuted}"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Name="border" Background="{TemplateBinding Background}" CornerRadius="3">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,-1,0,0"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushDangerHover}"/>
                                <Setter Property="Foreground" Value="#FFFDF8"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="{x:Type TabControl}">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="0"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type TabControl}">
                        <Grid KeyboardNavigation.TabNavigation="Local">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <WrapPanel Grid.Row="0" IsItemsHost="True" Margin="0,0,0,6"/>
                            <ContentPresenter Grid.Row="1" ContentSource="SelectedContent" SnapsToDevicePixels="{TemplateBinding SnapsToDevicePixels}"/>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="{x:Type TabItem}">
            <Setter Property="Foreground" Value="{DynamicResource BrushTextSecondary}"/>
            <Setter Property="Background" Value="{DynamicResource BrushBtnBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrushBorderSoft}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,4"/>
            <Setter Property="Margin" Value="0,0,6,2"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type TabItem}">
                        <Border Name="border" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="5" Padding="{TemplateBinding Padding}">
                            <ContentPresenter x:Name="ContentSite" ContentSource="Header" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushBtnHoverBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushSignal}"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="border" Property="Background" Value="{DynamicResource BrushItemSelectedBg}"/>
                                <Setter TargetName="border" Property="BorderBrush" Value="{DynamicResource BrushSignal}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BrushItemSelectedText}"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- 日志区分割条 -->
        <Style TargetType="GridSplitter">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Height" Value="6"/>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="{DynamicResource BrushSignal}"/>
                </Trigger>
            </Style.Triggers>
        </Style>
    </Window.Resources>

    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*" MinHeight="390"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="200" MinHeight="150"/>
        </Grid.RowDefinitions>

        <!-- Row 0: 品牌、设备与目标。所有常用上下文始终可见。 -->
        <Border Grid.Row="0" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="0,0,0,1" Padding="20,0">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="64"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" LastChildFill="True">
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                        <Border Background="{DynamicResource BrushItemSelectedBg}" CornerRadius="4" Padding="8,4" Margin="0,0,12,0">
                            <TextBlock Text="LOCAL / ADB" Style="{StaticResource SilkLabel}" Foreground="{DynamicResource BrushItemSelectedText}"/>
                        </Border>
                        <Button Name="BtnToggleTheme" Style="{StaticResource HeaderThemeButton}" ToolTip="切换浅色 / 深色主题">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="14" Height="14" Margin="0,0,7,0" VerticalAlignment="Center">
                                    <Grid Width="24" Height="24"><Path Name="IcoThemePath" Data="{StaticResource IcoMoonTheme}" Style="{StaticResource IcoPath}"/></Grid>
                                </Viewbox>
                                <TextBlock Name="TxtThemeBtn" Text="深色模式" VerticalAlignment="Center"/>
                            </StackPanel>
                        </Button>
                    </StackPanel>
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Width="36" Height="36" Background="{DynamicResource BrushSignal}" CornerRadius="7">
                            <TextBlock Text="D" FontFamily="Segoe UI" FontSize="19" FontWeight="Bold" Foreground="{DynamicResource BrushSignalText}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <StackPanel Margin="12,0,0,0" VerticalAlignment="Center">
                            <TextBlock Text="DroidOps" FontFamily="Segoe UI" FontSize="20" FontWeight="Bold" Foreground="{DynamicResource BrushTextPrimary}"/>
                            <TextBlock Text="ANDROID DEBUG WORKSPACE" Style="{StaticResource SilkLabel}" Margin="0,1,0,0"/>
                        </StackPanel>
                        <Border Width="1" Height="26" Background="{DynamicResource BrushBorderSoft}" Margin="18,0"/>
                        <TextBlock Text="调试工作台" FontSize="12.5" Foreground="{DynamicResource BrushTextSecondary}" VerticalAlignment="Center"/>
                    </StackPanel>
                </DockPanel>

                <Grid Grid.Row="1" Margin="0,4,0,16">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="36"/>
                    </Grid.RowDefinitions>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="1.08*"/>
                        <ColumnDefinition Width="1.22*"/>
                        <ColumnDefinition Width="150"/>
                    </Grid.ColumnDefinitions>

                    <DockPanel Grid.Row="0" Grid.Column="0" Margin="0,0,16,6">
                        <TextBlock Text="01  连接设备" Style="{StaticResource FieldLabel}" Margin="1,0,0,0" VerticalAlignment="Center"/>
                        <TextBlock Name="TxtDeviceStatus" Text="正在检测…" Style="{StaticResource SilkLabel}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </DockPanel>
                    <TextBlock Grid.Row="0" Grid.Column="1" Text="02  目标应用包名" Style="{StaticResource FieldLabel}" Margin="1,0,16,6" VerticalAlignment="Center"/>
                    <TextBlock Grid.Row="0" Grid.Column="2" Text="03  快捷操作" Style="{StaticResource FieldLabel}" Margin="1,0,0,6" VerticalAlignment="Center"/>

                    <Grid Grid.Row="1" Grid.Column="0" Margin="0,0,16,0">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <ComboBox Name="CmbDevices" Grid.Column="0" Height="36" VerticalAlignment="Center" DisplayMemberPath="DisplayName" ToolTip="选择已连接的 ADB 设备"/>
                        <Button Name="BtnRefreshDevices" Grid.Column="1" Style="{StaticResource IconSquare}" Width="36" Height="36" Margin="8,0,0,0" VerticalAlignment="Center" ToolTip="刷新设备列表" AutomationProperties.Name="刷新设备列表">
                            <Viewbox Width="15" Height="15" VerticalAlignment="Center" HorizontalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoRefresh}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                        </Button>
                    </Grid>

                    <Grid Grid.Row="1" Grid.Column="1" Margin="0,0,16,0">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <TextBox Name="TxtPackage" Grid.Column="0" Height="36" VerticalAlignment="Center" VerticalContentAlignment="Center" ToolTip="输入应用包名，按 Enter 直接打开"/>
                        <Button Name="BtnRefreshForeground" Grid.Column="1" Style="{StaticResource IconSquare}" Width="36" Height="36" Margin="8,0,0,0" VerticalAlignment="Center" ToolTip="获取当前前台应用包名" AutomationProperties.Name="获取前台应用包名">
                            <Viewbox Width="15" Height="15" VerticalAlignment="Center" HorizontalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoCrosshair}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                        </Button>
                    </Grid>

                    <Button Grid.Row="1" Grid.Column="2" Name="BtnOpenApp" Style="{StaticResource SignalButton}" Height="36" VerticalAlignment="Center" HorizontalContentAlignment="Center" ToolTip="在所选设备上打开目标应用">
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center">
                            <Viewbox Width="14" Height="14" Margin="0,0,7,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoLaunch}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                            <TextBlock Text="打开应用" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                </Grid>
            </Grid>
        </Border>

        <!-- Row 1: 全功能平铺看板。无选项卡、折叠面板或二级菜单。 -->
        <Grid Grid.Row="1" Margin="20,14,20,14">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- 列 1: 应用管理；危险操作集中隔离。 -->
            <Border Grid.Column="0" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,6,0">
                <StackPanel>
                    <DockPanel Margin="1,0,1,4">
                        <Border Background="{DynamicResource BrushSignal}" CornerRadius="3" Padding="6,2" Margin="0,0,9,0">
                            <TextBlock Text="01" FontFamily="Consolas" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource BrushSignalText}"/>
                        </Border>
                        <TextBlock Text="应用管理" Style="{StaticResource SectionTitle}"/>
                        <TextBlock Text="APP" Style="{StaticResource SilkLabel}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </DockPanel>
                    <TextBlock Text="安装、统计调试与进程控制" Style="{StaticResource SectionHint}" Margin="1,0,0,10"/>
                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="0,0,0,10"/>

                    <Button Name="BtnInstallApk" Style="{StaticResource HighlightGoButton}" ToolTip="选择一个或多个 APK / XAPK 安装包">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0"><Path Data="{StaticResource IcoInstall}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="安装 APK / XAPK"/>
                        </StackPanel>
                    </Button>
                    <Grid Margin="0,1,0,1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnEnableFirebase" Style="{StaticResource FlatCmdButton}" Margin="0,2,3,2" ToolTip="开启 Firebase Analytics 统计调试">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,6,0"><Path Data="{StaticResource IcoFlame}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="开启统计调试"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnDisableFirebase" Style="{StaticResource FlatCmdButton}" Margin="3,2,0,2" ToolTip="关闭 Firebase Analytics 统计调试">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,6,0"><Path Data="{StaticResource IcoSnow}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="关闭统计调试"/>
                            </StackPanel>
                        </Button>
                    </Grid>

                    <DockPanel Margin="1,16,1,6">
                        <TextBlock Text="危险操作" FontSize="10.5" FontWeight="SemiBold" Foreground="{DynamicResource BrushDangerBg}"/>
                        <TextBlock Text="执行前需确认" Style="{StaticResource SilkLabel}" HorizontalAlignment="Right"/>
                    </DockPanel>
                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="0,0,0,7"/>

                    <Button Name="BtnClearApp" Style="{StaticResource DangerCmdButton}" ToolTip="清空目标应用的全部数据，执行前需要确认">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0"><Path Data="{StaticResource IcoEraser}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="清空应用数据"/>
                        </StackPanel>
                    </Button>
                    <Grid Margin="0,1,0,1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnKillApp" Style="{StaticResource DangerCmdButton}" Margin="0,2,3,2" ToolTip="强制结束目标应用进程">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,6,0"><Path Data="{StaticResource IcoStopOct}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="结束进程"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnUninstallApp" Style="{StaticResource DangerCmdButton}" Margin="3,2,0,2" ToolTip="卸载目标应用及其数据">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,6,0"><Path Data="{StaticResource IcoTrash}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="卸载应用"/>
                            </StackPanel>
                        </Button>
                    </Grid>
                </StackPanel>
            </Border>

            <!-- 列 2: 预设直接平铺，左侧可卸载，单击卡片填入包名，右侧可直接打开或实时抓包。 -->
            <Border Grid.Column="1" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="8" Padding="14" Margin="6,0">
                <StackPanel>
                    <DockPanel Margin="1,0,1,4">
                        <Border Background="{DynamicResource BrushSignal}" CornerRadius="3" Padding="6,2" Margin="0,0,9,0">
                            <TextBlock Text="02" FontFamily="Consolas" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource BrushSignalText}"/>
                        </Border>
                        <TextBlock Text="应用预设" Style="{StaticResource SectionTitle}"/>
                        <TextBlock Text="PRESETS" Style="{StaticResource SilkLabel}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </DockPanel>
                    <TextBlock Text="左侧卸载，单击填入目标，右侧直开或抓包" Style="{StaticResource SectionHint}" Margin="1,0,0,8"/>
                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="0,0,0,7"/>

                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnPresetUninstall1" Style="{StaticResource PresetDangerActionButton}" ToolTip="卸载 com.one.bp_tracker">
                            <TextBlock Text="卸载"/>
                        </Button>
                        <Button Grid.Column="1" Name="BtnPreset1" Style="{StaticResource PresetButton}" Margin="0" ToolTip="填入 com.one.bp_tracker">
                            <StackPanel>
                                <TextBlock Name="TxtPresetTitle1" Text="血压计" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                <TextBlock Name="TxtPresetPkg1" Text="com.one.bp_tracker" FontFamily="Consolas" FontSize="9" Foreground="{DynamicResource BrushTextMuted}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="2" Name="BtnPresetOpen1" Style="{StaticResource PresetActionButton}" ToolTip="切换并打开应用">
                            <TextBlock Text="打开"/>
                        </Button>
                        <Button Grid.Column="3" Name="BtnPresetLog1" Style="{StaticResource PresetActionButton}" ToolTip="切换并开启应用日志抓包">
                            <TextBlock Name="TxtPresetLog1" Text="抓包"/>
                        </Button>
                    </Grid>

                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnPresetUninstall2" Style="{StaticResource PresetDangerActionButton}" ToolTip="卸载 com.smartreader.simple.pdf">
                            <TextBlock Text="卸载"/>
                        </Button>
                        <Button Grid.Column="1" Name="BtnPreset2" Style="{StaticResource PresetButton}" Margin="0" ToolTip="填入 com.smartreader.simple.pdf">
                            <StackPanel>
                                <TextBlock Name="TxtPresetTitle2" Text="PDF 阅读器" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                <TextBlock Name="TxtPresetPkg2" Text="com.smartreader.simple.pdf" FontFamily="Consolas" FontSize="9" Foreground="{DynamicResource BrushTextMuted}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="2" Name="BtnPresetOpen2" Style="{StaticResource PresetActionButton}" ToolTip="切换并打开应用">
                            <TextBlock Text="打开"/>
                        </Button>
                        <Button Grid.Column="3" Name="BtnPresetLog2" Style="{StaticResource PresetActionButton}" ToolTip="切换并开启应用日志抓包">
                            <TextBlock Name="TxtPresetLog2" Text="抓包"/>
                        </Button>
                    </Grid>

                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnPresetUninstall3" Style="{StaticResource PresetDangerActionButton}" ToolTip="卸载 com.smartbar.qrcreator">
                            <TextBlock Text="卸载"/>
                        </Button>
                        <Button Grid.Column="1" Name="BtnPreset3" Style="{StaticResource PresetButton}" Margin="0" ToolTip="填入 com.smartbar.qrcreator">
                            <StackPanel>
                                <TextBlock Name="TxtPresetTitle3" Text="橙色 QR" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                <TextBlock Name="TxtPresetPkg3" Text="com.smartbar.qrcreator" FontFamily="Consolas" FontSize="9" Foreground="{DynamicResource BrushTextMuted}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="2" Name="BtnPresetOpen3" Style="{StaticResource PresetActionButton}" ToolTip="切换并打开应用">
                            <TextBlock Text="打开"/>
                        </Button>
                        <Button Grid.Column="3" Name="BtnPresetLog3" Style="{StaticResource PresetActionButton}" ToolTip="切换并开启应用日志抓包">
                            <TextBlock Name="TxtPresetLog3" Text="抓包"/>
                        </Button>
                    </Grid>

                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnPresetUninstall4" Style="{StaticResource PresetDangerActionButton}" ToolTip="卸载 com.quickscan.qrcode">
                            <TextBlock Text="卸载"/>
                        </Button>
                        <Button Grid.Column="1" Name="BtnPreset4" Style="{StaticResource PresetButton}" Margin="0" ToolTip="填入 com.quickscan.qrcode">
                            <StackPanel>
                                <TextBlock Name="TxtPresetTitle4" Text="绿色 QR" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                <TextBlock Name="TxtPresetPkg4" Text="com.quickscan.qrcode" FontFamily="Consolas" FontSize="9" Foreground="{DynamicResource BrushTextMuted}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="2" Name="BtnPresetOpen4" Style="{StaticResource PresetActionButton}" ToolTip="切换并打开应用">
                            <TextBlock Text="打开"/>
                        </Button>
                        <Button Grid.Column="3" Name="BtnPresetLog4" Style="{StaticResource PresetActionButton}" ToolTip="切换并开启应用日志抓包">
                            <TextBlock Name="TxtPresetLog4" Text="抓包"/>
                        </Button>
                    </Grid>

                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnPresetUninstall5" Style="{StaticResource PresetDangerActionButton}" ToolTip="卸载 com.simplescan.qrcode.purple">
                            <TextBlock Text="卸载"/>
                        </Button>
                        <Button Grid.Column="1" Name="BtnPreset5" Style="{StaticResource PresetButton}" Margin="0" ToolTip="填入 com.simplescan.qrcode.purple">
                            <StackPanel>
                                <TextBlock Name="TxtPresetTitle5" Text="紫色 QR" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                <TextBlock Name="TxtPresetPkg5" Text="com.simplescan.qrcode.purple" FontFamily="Consolas" FontSize="9" Foreground="{DynamicResource BrushTextMuted}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="2" Name="BtnPresetOpen5" Style="{StaticResource PresetActionButton}" ToolTip="切换并打开应用">
                            <TextBlock Text="打开"/>
                        </Button>
                        <Button Grid.Column="3" Name="BtnPresetLog5" Style="{StaticResource PresetActionButton}" ToolTip="切换并开启应用日志抓包">
                            <TextBlock Name="TxtPresetLog5" Text="抓包"/>
                        </Button>
                    </Grid>

                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnPresetUninstall6" Style="{StaticResource PresetDangerActionButton}" ToolTip="卸载 com.easy.gallery.management">
                            <TextBlock Text="卸载"/>
                        </Button>
                        <Button Grid.Column="1" Name="BtnPreset6" Style="{StaticResource PresetButton}" Margin="0" ToolTip="填入 com.easy.gallery.management">
                            <StackPanel>
                                <TextBlock Name="TxtPresetTitle6" Text="图库" FontSize="11.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                <TextBlock Name="TxtPresetPkg6" Text="com.easy.gallery.management" FontFamily="Consolas" FontSize="9" Foreground="{DynamicResource BrushTextMuted}" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="2" Name="BtnPresetOpen6" Style="{StaticResource PresetActionButton}" ToolTip="切换并打开应用">
                            <TextBlock Text="打开"/>
                        </Button>
                        <Button Grid.Column="3" Name="BtnPresetLog6" Style="{StaticResource PresetActionButton}" ToolTip="切换并开启应用日志抓包">
                            <TextBlock Name="TxtPresetLog6" Text="抓包"/>
                        </Button>
                    </Grid>

                    <TextBlock Text="包名可在顶部继续编辑，回车即可打开。" Style="{StaticResource SectionHint}" Margin="2,8,0,0"/>
                </StackPanel>
            </Border>

            <!-- 列 3: 屏幕、文件与无线连接参数全部直接可见。 -->
            <Border Grid.Column="2" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="8" Padding="14" Margin="6,0">
                <StackPanel>
                    <DockPanel Margin="1,0,1,4">
                        <Border Background="{DynamicResource BrushSignal}" CornerRadius="3" Padding="6,2" Margin="0,0,9,0">
                            <TextBlock Text="03" FontFamily="Consolas" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource BrushSignalText}"/>
                        </Border>
                        <TextBlock Text="设备与连接" Style="{StaticResource SectionTitle}"/>
                        <TextBlock Text="DEVICE" Style="{StaticResource SilkLabel}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </DockPanel>
                    <TextBlock Text="文件、镜像、屏幕与无线调试" Style="{StaticResource SectionHint}" Margin="1,0,0,10"/>
                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="0,0,0,10"/>

                    <Button Name="BtnOpenFileManager" Style="{StaticResource HighlightGoButton}" ToolTip="打开远程文件管理器，支持拖放导入与批量导出">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoFolder}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                            <TextBlock Text="远程文件管理" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Button Name="BtnStartMirror" Style="{StaticResource HighlightSignalButton}" ToolTip="通过 Scrcpy 启动屏幕镜像；可直接拖入 .apk 文件安装">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoMonitor}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                            <TextBlock Text="启动屏幕镜像" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnTurnOffCurrent" Style="{StaticResource FlatCmdButton}" Padding="9,0" Margin="0,2,5,2" ToolTip="熄灭当前设备屏幕并保持调试控制">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoMoon}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                                <TextBlock Text="熄灭当前屏幕" VerticalAlignment="Center"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnTurnOffAll" Style="{StaticResource FlatCmdButton}" Padding="9,0" Margin="5,2,0,2" ToolTip="熄灭所有已连接设备的屏幕">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoMoon}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                                <TextBlock Text="熄灭所有屏幕" VerticalAlignment="Center"/>
                            </StackPanel>
                        </Button>
                    </Grid>
                    <Grid Margin="0,2,0,2">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnTurnOnCurrent" Style="{StaticResource FlatCmdButton}" Padding="9,0" Margin="0,2,5,2" ToolTip="唤醒并点亮当前设备屏幕">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoSun}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                                <TextBlock Text="点亮当前屏幕" VerticalAlignment="Center"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnTurnOnAll" Style="{StaticResource FlatCmdButton}" Padding="9,0" Margin="5,2,0,2" ToolTip="唤醒并点亮所有已连接设备的屏幕">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoSun}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                                <TextBlock Text="点亮所有屏幕" VerticalAlignment="Center"/>
                            </StackPanel>
                        </Button>
                    </Grid>

                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="0,8,0,8"/>
                    <Grid Margin="0,0,0,7">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="2*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,5,0">
                            <TextBlock Text="无线 IP（自动刷新 / 手动输入）" Style="{StaticResource FieldLabel}"/>
                            <TextBox Name="TxtWirelessIp" Height="34" VerticalContentAlignment="Center" ToolTip="切换设备时自动刷新 IP；无设备连接时可手动输入 IP（支持 IP:端口）"/>
                        </StackPanel>
                        <StackPanel Grid.Column="1" Margin="5,0,0,0">
                            <TextBlock Text="端口" Style="{StaticResource FieldLabel}"/>
                            <TextBox Name="TxtWirelessPort" Text="5555" Height="34" VerticalContentAlignment="Center" ToolTip="无线调试端口，默认 5555"/>
                        </StackPanel>
                    </Grid>
                    <Button Name="BtnEnableWireless" Style="{StaticResource FlatCmdButton}" Padding="9,0" ToolTip="已连接设备时先开启无线端口再连接；无设备连接时直接按 IP 和端口连接">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0" VerticalAlignment="Center"><Grid Width="24" Height="24"><Path Data="{StaticResource IcoWifi}" Style="{StaticResource IcoPath}"/></Grid></Viewbox>
                            <TextBlock Name="TxtEnableWirelessBtn" Text="开启并连接无线调试" VerticalAlignment="Center"/>
                        </StackPanel>
                    </Button>
                </StackPanel>
            </Border>

            <!-- 列 4: 日期、时间、日志、商店和网址均无需弹窗输入。 -->
            <Border Grid.Column="3" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="8" Padding="14" Margin="6,0,0,0">
                <StackPanel>
                    <DockPanel Margin="1,0,1,4">
                        <Border Background="{DynamicResource BrushSignal}" CornerRadius="3" Padding="6,2" Margin="0,0,9,0">
                            <TextBlock Text="04" FontFamily="Consolas" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource BrushSignalText}"/>
                        </Border>
                        <TextBlock Text="时间与工具" Style="{StaticResource SectionTitle}"/>
                        <TextBlock Text="TOOLS" Style="{StaticResource SilkLabel}" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </DockPanel>
                    <TextBlock Text="时间校准、日志、商店与网页" Style="{StaticResource SectionHint}" Margin="1,0,0,10"/>
                    <Border Height="1" Background="{DynamicResource BrushBorderSoft}" Margin="0,0,0,9"/>

                    <Button Name="BtnRestoreAutoTime" Style="{StaticResource FlatCmdButton}" ToolTip="恢复网络自动时间并对齐主机时间">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0"><Path Data="{StaticResource IcoClockReset}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="恢复网络自动时间"/>
                        </StackPanel>
                    </Button>

                    <Grid Margin="0,6,0,5">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" Margin="0,0,3,0">
                            <TextBlock Text="日期（YYYY-MM-DD）" Style="{StaticResource FieldLabel}"/>
                            <TextBox Name="TxtDeviceDate" Height="32" VerticalContentAlignment="Center" FontFamily="Consolas" ToolTip="完整日期，用于修改设备完整时间"/>
                        </StackPanel>
                        <StackPanel Grid.Column="1" Margin="3,0,0,0">
                            <TextBlock Text="时间（HH:mm）" Style="{StaticResource FieldLabel}"/>
                            <TextBox Name="TxtDeviceTime" Height="32" VerticalContentAlignment="Center" FontFamily="Consolas" ToolTip="24 小时制时间，例如 14:30；小时输入 0-9 时自动按 00-09 处理"/>
                        </StackPanel>
                    </Grid>
                    <Grid Margin="0,1,0,1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnSetTodayTime" Style="{StaticResource FlatCmdButton}" Margin="0,2,3,2" ToolTip="保留设备当前日期，仅修改为上方时间">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoClock}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="修改当天时间"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnSetFullTime" Style="{StaticResource FlatCmdButton}" Margin="3,2,0,2" ToolTip="按上方日期和时间修改设备完整时间">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoCalendar}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="修改完整时间"/>
                            </StackPanel>
                        </Button>
                    </Grid>

                    <Grid Margin="0,1,0,1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnAppLog" Style="{StaticResource FlatCmdButton}" Margin="0,2,3,2" ToolTip="采集目标应用的 PID 专属日志（无弹窗，状态输出至运行日志）">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoFileText}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Name="TxtAppLogBtn" Text="应用日志"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnGlobalLog" Style="{StaticResource FlatCmdButton}" Margin="3,2,0,2" ToolTip="采集系统全局 Logcat 日志（无弹窗，状态输出至运行日志）">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoGlobe}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Name="TxtGlobalLogBtn" Text="全局日志"/>
                            </StackPanel>
                        </Button>
                    </Grid>

                    <Grid Margin="0,1,0,1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Button Grid.Column="0" Name="BtnOpenPlayStore" Style="{StaticResource FlatCmdButton}" Margin="0,2,3,2" ToolTip="在设备上打开 Play 商店">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoBag}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="打开 Play"/>
                            </StackPanel>
                        </Button>
                        <Button Grid.Column="1" Name="BtnClearPlayCache" Style="{StaticResource FlatCmdButton}" Margin="3,2,0,2" ToolTip="清除 Play 商店缓存">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoDatabase}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="清 Play 缓存"/>
                            </StackPanel>
                        </Button>
                    </Grid>
                    <Button Name="BtnClearPlayData" Style="{StaticResource DangerCmdButton}" ToolTip="清除 Play 商店全部应用数据，执行前需要确认">
                        <StackPanel Orientation="Horizontal">
                            <Viewbox Width="14" Height="14" Margin="0,0,8,0"><Path Data="{StaticResource IcoAlert}" Style="{StaticResource IcoPath}"/></Viewbox>
                            <TextBlock Text="清除 Play 商店数据"/>
                        </StackPanel>
                    </Button>

                    <TextBlock Text="网页链接" Style="{StaticResource FieldLabel}" Margin="1,7,0,5"/>
                    <Grid Margin="0,0,0,0">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <TextBox Grid.Column="0" Name="TxtBrowserUrl" Height="34" VerticalContentAlignment="Center" ToolTip="输入要在设备浏览器中打开的网址（留空时自动读取剪贴板中的网页链接）"/>
                        <Button Grid.Column="1" Name="BtnOpenBrowserUrl" Style="{StaticResource FlatCmdButton}" Height="34" Margin="6,0,0,0" ToolTip="在设备默认浏览器中打开上方链接">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,5,0"><Path Data="{StaticResource IcoLink}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="打开链接"/>
                            </StackPanel>
                        </Button>
                    </Grid>
                </StackPanel>
            </Border>
        </Grid>

        <!-- ═══════════════ Row 2: 可拖拽分割条 ═══════════════ -->
        <GridSplitter Grid.Row="2" HorizontalAlignment="Stretch" ResizeDirection="Rows"/>

        <!-- Row 3: 集中反馈区，所有命令结果统一显示。 -->
        <Border Grid.Row="3" Background="{DynamicResource BrushPanelBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="0,1,0,0">
            <Grid Margin="20,9,20,14">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                </Grid.RowDefinitions>
                <DockPanel Grid.Row="0" Margin="0,0,0,8" LastChildFill="True">
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                        <Button Name="BtnCopyLog" Style="{StaticResource HeaderThemeButton}" Height="30" Margin="0,0,8,0" ToolTip="复制全部运行日志">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,6,0"><Path Data="{StaticResource IcoCopy}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="复制日志"/>
                            </StackPanel>
                        </Button>
                        <Button Name="BtnClearLog" Style="{StaticResource HeaderThemeButton}" Height="30" ToolTip="清空当前日志显示">
                            <StackPanel Orientation="Horizontal">
                                <Viewbox Width="13" Height="13" Margin="0,0,6,0"><Path Data="{StaticResource IcoClear}" Style="{StaticResource IcoPath}"/></Viewbox>
                                <TextBlock Text="清空日志"/>
                            </StackPanel>
                        </Button>
                    </StackPanel>
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Left" VerticalAlignment="Center">
                        <Border Width="4" Height="16" Background="{DynamicResource BrushSignal}" CornerRadius="2" Margin="0,0,8,0"/>
                        <TextBlock Text="运行日志" FontSize="12.5" FontWeight="SemiBold" Foreground="{DynamicResource BrushTextPrimary}" VerticalAlignment="Center"/>
                    </StackPanel>
                    <TextBlock Name="TxtLogHint" Text="操作结果与错误信息集中反馈" Style="{StaticResource SectionHint}" Margin="12,0,12,0" VerticalAlignment="Center" TextWrapping="NoWrap" TextTrimming="CharacterEllipsis"/>
                </DockPanel>
                <TabControl Name="TabLogs" Grid.Row="1">
                    <TabItem Name="TabMainLog" Header="主日志">
                        <Border Background="{DynamicResource BrushTerminalBg}" BorderBrush="{DynamicResource BrushBorderSoft}" BorderThickness="1" CornerRadius="6">
                            <TextBox Name="TxtLog" Background="Transparent" Foreground="{DynamicResource BrushTerminalText}"
                                     FontFamily="Cascadia Mono, Consolas" FontSize="11.5"
                                     BorderThickness="0" Padding="12,9" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                                     IsReadOnly="True" AutomationProperties.Name="主日志输出"/>
                        </Border>
                    </TabItem>
                </TabControl>
            </Grid>
        </Border>
    </Grid>
</Window>
'@

$reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($xaml.OuterXml))
$window = [System.Windows.Markup.XamlReader]::Load($reader)

# 设置主窗口及任务栏图标
if ($global:AppIconBitmap) {
    try { $window.Icon = $global:AppIconBitmap } catch {}
}

# 主窗口默认使用浅色原生标题栏，主题切换时同步更新
$window.Add_SourceInitialized({
    try {
        $helper = New-Object System.Windows.Interop.WindowInteropHelper($window)
        [DwmThemeCustom]::SetTheme($helper.Handle, $false)
    } catch {}
})


# 获取 UI 控件
$cmbDevices = $window.FindName('CmbDevices')
$btnRefreshDevices = $window.FindName('BtnRefreshDevices')
$txtPackage = $window.FindName('TxtPackage')
$btnRefreshForeground = $window.FindName('BtnRefreshForeground')
$btnOpenApp = $window.FindName('BtnOpenApp')
$txtLog = $window.FindName('TxtLog')
$btnClearLog = $window.FindName('BtnClearLog')

$btnInstallApk = $window.FindName('BtnInstallApk')
$btnClearApp = $window.FindName('BtnClearApp')
$btnKillApp = $window.FindName('BtnKillApp')
$btnUninstallApp = $window.FindName('BtnUninstallApp')

$btnOpenFileManager = $window.FindName('BtnOpenFileManager')
$btnStartMirror = $window.FindName('BtnStartMirror')
$btnTurnOffCurrent = $window.FindName('BtnTurnOffCurrent')
$btnTurnOffAll = $window.FindName('BtnTurnOffAll')
$btnTurnOnCurrent = $window.FindName('BtnTurnOnCurrent')
$btnTurnOnAll = $window.FindName('BtnTurnOnAll')
$btnEnableWireless = $window.FindName('BtnEnableWireless')
$btnEnableFirebase = $window.FindName('BtnEnableFirebase')
$btnDisableFirebase = $window.FindName('BtnDisableFirebase')

$btnAppLog = $window.FindName('BtnAppLog')
$btnGlobalLog = $window.FindName('BtnGlobalLog')
$btnSetTodayTime = $window.FindName('BtnSetTodayTime')
$btnSetFullTime = $window.FindName('BtnSetFullTime')
$btnRestoreAutoTime = $window.FindName('BtnRestoreAutoTime')
$btnOpenPlayStore = $window.FindName('BtnOpenPlayStore')
$btnClearPlayCache = $window.FindName('BtnClearPlayCache')
$btnClearPlayData = $window.FindName('BtnClearPlayData')
$btnOpenBrowserUrl = $window.FindName('BtnOpenBrowserUrl')

# 平铺参数控件：所有输入直接位于主窗口，不再依赖二级输入弹窗
$txtDeviceStatus = $window.FindName('TxtDeviceStatus')
$txtWirelessIp = $window.FindName('TxtWirelessIp')
$txtWirelessPort = $window.FindName('TxtWirelessPort')
$txtEnableWirelessBtn = $window.FindName('TxtEnableWirelessBtn')
$txtDeviceDate = $window.FindName('TxtDeviceDate')
$txtDeviceTime = $window.FindName('TxtDeviceTime')
$txtBrowserUrl = $window.FindName('TxtBrowserUrl')
$txtAppLogBtn = $window.FindName('TxtAppLogBtn')
$txtGlobalLogBtn = $window.FindName('TxtGlobalLogBtn')
$txtLogHint = $window.FindName('TxtLogHint')
$tabLogs = $window.FindName('TabLogs')
$tabMainLog = $window.FindName('TabMainLog')
if ($tabMainLog) {
    $tabMainLog.Tag = @{ Key = 'Main'; TextBox = $txtLog }
}
$txtDeviceDate.Text = (Get-Date).ToString('yyyy-MM-dd')
$txtDeviceTime.Text = (Get-Date).ToString('HH:mm')
$script:isRefreshingDevices = $false
$script:isWaitingAppLaunch = $false
$script:isWindowClosing = $false
$script:closeFlag = [hashtable]::Synchronized(@{ Value = $false })
$script:logSessions = @{}
$script:logTabs = @{}
$script:lastAdbDevicesSig = $null
$script:knownDeviceEntries = @{}
$script:deviceMonitorTimer = $null
$script:deviceMonitorStats = [hashtable]::Synchronized(@{ AdbPid = 0 })
$script:deviceMonitorStopFlag = $null
$script:deviceMonitorQueue = $null
$script:deviceMonitorSession = $null
$script:pendingDeviceSnapshot = $null
$script:lastManualRefreshUtc = [datetime]::MinValue
$window.Add_Closing({
    $script:isWindowClosing = $true
    $script:closeFlag.Value = $true
    if ($script:scrcpyPoll) { $script:scrcpyPoll.Stop() }
    if ($script:wirelessDelay) { $script:wirelessDelay.Stop() }
    if (Get-Command Stop-DeviceMonitor -ErrorAction SilentlyContinue) {
        Stop-DeviceMonitor
    } elseif ($script:deviceMonitorTimer) {
        $script:deviceMonitorTimer.Stop()
    }
    if ($script:uiTimers) {
        foreach ($timer in @($script:uiTimers)) { $timer.Stop() }
    }
    if ($script:logSessions -and (Get-Command Stop-AllLogSessionsOnClose -ErrorAction SilentlyContinue)) {
        Stop-AllLogSessionsOnClose
    }
})

function Log([string]$msg) {
    $time = (Get-Date).ToString('HH:mm:ss')
    $txtLog.AppendText('[' + $time + '] ' + $msg + [Environment]::NewLine)
    $txtLog.ScrollToEnd()
}

function Get-CurrentSelectedDevice {
    return $cmbDevices.SelectedItem
}

function Update-WirelessButtonState([bool]$hasDevice) {
    if (-not $txtEnableWirelessBtn) { return }
    if ($hasDevice) {
        $txtEnableWirelessBtn.Text = '开启并连接无线调试'
    } else {
        $txtEnableWirelessBtn.Text = '连接无线设备'
    }
}

function Resolve-DeviceWirelessIp($dev) {
    if (-not $dev) { return $null }
    $ep = Get-WirelessEndpointFromSerial $dev.Serial
    if ($ep -and $ep.Ip -ne '127.0.0.1') {
        return $ep.Ip
    }
    return (Get-DeviceIp $dev.Serial)
}

function Refresh-WirelessIp($dev) {
    if (-not $dev) { return }
    $ip = Resolve-DeviceWirelessIp $dev
    if ($ip) {
        $txtWirelessIp.Text = $ip
        Log ('已刷新设备无线 IP: ' + $ip)
    } else {
        $txtWirelessIp.Text = ''
        Log '未能自动获取当前设备无线 IP（可能未连接 Wi-Fi），已清空 IP 输入框。'
    }
}

function Format-DeviceStatusText([int]$onlineCount, [object[]]$entries) {
    $unauthCount = 0
    $offlineCount = 0
    foreach ($e in @($entries)) {
        if ($e.State -eq 'unauthorized') { $unauthCount++ }
        elseif ($e.State -eq 'offline') { $offlineCount++ }
    }

    $pendingParts = @()
    if ($unauthCount -gt 0) { $pendingParts += ($unauthCount.ToString() + ' 台待授权') }
    if ($offlineCount -gt 0) { $pendingParts += ($offlineCount.ToString() + ' 台离线') }

    if ($onlineCount -gt 0) {
        if ($pendingParts.Count -gt 0) {
            return ($onlineCount.ToString() + ' 台在线 · ' + ($pendingParts -join ' · '))
        }
        return ($onlineCount.ToString() + ' 台设备在线')
    }
    if ($unauthCount -gt 0) {
        return ($unauthCount.ToString() + ' 台待授权（请在手机确认）')
    }
    if ($offlineCount -gt 0) {
        return ($offlineCount.ToString() + ' 台设备离线')
    }
    return '未检测到设备'
}

function Apply-DeviceSnapshot($devices, [object[]]$entries, [string]$sig, [string]$PreferredSerial = $null, [switch]$FromMonitor) {
    $previousSerial = if ($cmbDevices.SelectedItem) { $cmbDevices.SelectedItem.Serial } else { $null }
    $targetSerial = if ($PreferredSerial) { $PreferredSerial } else { $previousSerial }
    $deviceArr = @($devices)
    $entryArr = @($entries)

    if ($FromMonitor) {
        $newOnlineMap = @{}
        foreach ($d in $deviceArr) { $newOnlineMap[$d.Serial] = $d }
        $newEntryMap = @{}
        foreach ($e in $entryArr) { $newEntryMap[$e.Serial] = $e }

        foreach ($d in $deviceArr) {
            $old = $script:knownDeviceEntries[$d.Serial]
            if (-not $old -or $old.State -ne 'device') {
                Log ('检测到设备上线: ' + $d.DisplayName)
            }
        }
        foreach ($oldKey in @($script:knownDeviceEntries.Keys)) {
            $old = $script:knownDeviceEntries[$oldKey]
            $curEntry = $newEntryMap[$oldKey]
            if ($old.State -eq 'device' -and (-not $curEntry -or $curEntry.State -ne 'device')) {
                if ($curEntry -and $curEntry.State -eq 'unauthorized') {
                    Log ('设备已失去调试授权 [' + $oldKey + '] (unauthorized)，请在手机确认授权。')
                } elseif ($curEntry -and $curEntry.State -eq 'offline') {
                    Log ('设备已离线 [' + $oldKey + '] (offline)。')
                } else {
                    $label = if ($old.DisplayName) { $old.DisplayName } else { $oldKey }
                    Log ('设备已断开连接: ' + $label)
                }
            }
        }
        foreach ($e in $entryArr) {
            if ($e.State -eq 'device') { continue }
            $old = $script:knownDeviceEntries[$e.Serial]
            if (-not $old -or $old.State -ne $e.State) {
                if ($e.State -eq 'unauthorized') {
                    Log ('检测到未授权设备 [' + $e.Serial + ']，请在手机上点击“允许 USB 调试”。')
                } elseif ($e.State -eq 'offline') {
                    Log ('检测到离线设备 [' + $e.Serial + ']。')
                }
            }
        }
    }

    $nextKnown = @{}
    $onlineBySerial = @{}
    foreach ($d in $deviceArr) { $onlineBySerial[$d.Serial] = $d }
    foreach ($e in $entryArr) {
        $devObj = $onlineBySerial[$e.Serial]
        $nextKnown[$e.Serial] = @{
            Serial      = $e.Serial
            State       = $e.State
            DisplayName = if ($devObj) { $devObj.DisplayName } else { $e.Serial }
        }
    }
    $script:knownDeviceEntries = $nextKnown
    $script:lastAdbDevicesSig = $sig

    $found = $null
    if ($deviceArr.Count -gt 0) {
        if ($targetSerial) {
            $found = $deviceArr | Where-Object { $_.Serial -eq $targetSerial } | Select-Object -First 1
        }
        if (-not $found -and $PreferredSerial -and $previousSerial) {
            $found = $deviceArr | Where-Object { $_.Serial -eq $previousSerial } | Select-Object -First 1
        }
    }

    $preserveSelectionSilently = ($FromMonitor -and $previousSerial -and $found -and $found.Serial -eq $previousSerial)

    if ($deviceArr.Count -gt 0) {
        $script:isRefreshingDevices = $true
        $cmbDevices.DisplayMemberPath = 'DisplayName'
        $cmbDevices.ItemsSource = $deviceArr
        if ($preserveSelectionSilently) {
            $cmbDevices.SelectedItem = $found
            $script:isRefreshingDevices = $false
        } else {
            $cmbDevices.SelectedIndex = -1
            $script:isRefreshingDevices = $false
            if ($found) {
                $cmbDevices.SelectedItem = $found
            } else {
                $cmbDevices.SelectedIndex = 0
            }
        }
        Update-WirelessButtonState $true
        $txtDeviceStatus.Text = (Format-DeviceStatusText -onlineCount $deviceArr.Count -entries $entryArr)
        if (-not $FromMonitor) {
            Log ('已检测到 ' + $deviceArr.Count + ' 台设备。')
        }
    } else {
        $script:isRefreshingDevices = $true
        $cmbDevices.DisplayMemberPath = 'DisplayName'
        $cmbDevices.ItemsSource = $deviceArr
        $cmbDevices.SelectedIndex = -1
        $script:isRefreshingDevices = $false

        if ($previousSerial) {
            $txtWirelessIp.Text = ''
        }
        Update-WirelessButtonState $false
        $txtDeviceStatus.Text = (Format-DeviceStatusText -onlineCount 0 -entries $entryArr)
        $window.Title = 'DroidOps · Android 调试工作台'
        if (-not $FromMonitor) {
            Log '未检测到已连接的 ADB 设备。'
        }
    }
}

function Refresh-DeviceList([string]$PreferredSerial = $null) {
    $script:pendingDeviceSnapshot = $null
    $script:lastManualRefreshUtc = [datetime]::UtcNow
    $snap = Get-DeviceSnapshot
    Apply-DeviceSnapshot -devices $snap.Devices -entries $snap.Entries -sig $snap.Sig -PreferredSerial $PreferredSerial
}

$script:DeviceTrackWorkerScript = {
    param($adbPath, $initialSig, $initialProps, $stopFlag, $closeFlag, $eventQueue, $monitorStats)

    function Invoke-MonAdb([string]$exe, [string]$argStr, [int]$timeoutMs) {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exe
        $psi.Arguments = $argStr
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        try {
            $p = [System.Diagnostics.Process]::Start($psi)
            $outTask = $p.StandardOutput.ReadToEndAsync()
            $errTask = $p.StandardError.ReadToEndAsync()
            if (-not $p.WaitForExit($timeoutMs)) {
                try { $p.Kill() } catch {}
                try { $p.Dispose() } catch {}
                return @{ Ok = $false; Out = ''; Err = 'timeout' }
            }
            try { [void][System.Threading.Tasks.Task]::WaitAll(@([System.Threading.Tasks.Task]$outTask, [System.Threading.Tasks.Task]$errTask), 500) } catch {}
            $out = ''
            $err = ''
            try { $out = $outTask.Result } catch {}
            try { $err = $errTask.Result } catch {}
            $code = $p.ExitCode
            $p.Dispose()
            return @{
                Ok  = ($code -eq 0)
                Out = $(if ($out) { $out } else { '' })
                Err = $(if ($err) { $err.Trim() } else { '' })
            }
        } catch {
            return @{ Ok = $false; Out = ''; Err = $_.Exception.Message }
        }
    }

    function Read-TrackExactBytes($stream, [int]$count, $proc, $stopFlag, $closeFlag) {
        if ($count -eq 0) { return [byte[]]@() }
        $buf = New-Object byte[] $count
        $offset = 0
        while ($offset -lt $count) {
            if ($stopFlag.Value -or $closeFlag.Value) { return $null }
            $task = $stream.ReadAsync($buf, $offset, ($count - $offset))
            while (-not $task.Wait(150)) {
                if ($stopFlag.Value -or $closeFlag.Value) { return $null }
                if ($proc.HasExited) {
                    if ($task.Wait(50)) { break }
                    return $null
                }
            }
            $n = 0
            try { $n = $task.Result } catch { return $null }
            if ($n -le 0) { return $null }
            $offset += $n
        }
        return $buf
    }

    $propCache = @{}
    if ($initialProps) {
        foreach ($k in $initialProps.Keys) {
            $propCache[$k] = $initialProps[$k]
        }
    }

    $lastSig = $initialSig
    $errStreak = 0

    while (-not $stopFlag.Value -and -not $closeFlag.Value) {
        $proc = $null
        $errTask = $null
        $protocolErr = ''
        $startedAt = [datetime]::UtcNow

        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $adbPath
            $psi.Arguments = 'track-devices'
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true

            $proc = [System.Diagnostics.Process]::Start($psi)
            $monitorStats.AdbPid = $proc.Id
            $errTask = $proc.StandardError.ReadToEndAsync()
            $baseStream = $proc.StandardOutput.BaseStream

            while (-not $stopFlag.Value -and -not $closeFlag.Value) {
                $hdrBytes = Read-TrackExactBytes $baseStream 4 $proc $stopFlag $closeFlag
                if ($null -eq $hdrBytes) { break }

                $hdrStr = [System.Text.Encoding]::ASCII.GetString($hdrBytes)
                if ($hdrStr -notmatch '^[0-9a-fA-F]{4}$') {
                    $protocolErr = ('unexpected track-devices header: ' + $hdrStr)
                    break
                }

                $payloadLen = [Convert]::ToInt32($hdrStr, 16)
                $payload = ''
                if ($payloadLen -gt 0) {
                    $payBytes = Read-TrackExactBytes $baseStream $payloadLen $proc $stopFlag $closeFlag
                    if ($null -eq $payBytes) { break }
                    $payload = [System.Text.Encoding]::UTF8.GetString($payBytes)
                }

                $frameUtc = [datetime]::UtcNow
                $entries = @()
                foreach ($rawLine in ($payload -split '\r?\n')) {
                    $line = $rawLine.Trim()
                    if (-not $line) { continue }
                    if ($line -match '^(\S+)\s+(device|unauthorized|offline|recovery|sideload|authorizing|no permissions)$') {
                        $entries += [pscustomobject]@{
                            Serial = $matches[1]
                            State  = $matches[2]
                        }
                    }
                }

                $sig = if ($entries.Count -gt 0) {
                    (($entries | Sort-Object { $_.Serial } | ForEach-Object { $_.Serial + '|' + $_.State }) -join ';')
                } else { '' }

                if ($null -ne $lastSig -and $sig -eq $lastSig) {
                    $errStreak = 0
                    continue
                }
                $lastSig = $sig

                $onlineSerials = @{}
                foreach ($e in $entries) {
                    if ($e.State -eq 'device') { $onlineSerials[$e.Serial] = $true }
                }
                foreach ($cachedKey in @($propCache.Keys)) {
                    if (-not $onlineSerials.ContainsKey($cachedKey)) {
                        $propCache.Remove($cachedKey)
                    }
                }

                $onlineRaw = @()
                $portErrDuringProp = ''
                foreach ($e in $entries) {
                    if ($stopFlag.Value -or $closeFlag.Value) { break }
                    if ($e.State -ne 'device') { continue }

                    $s = $e.Serial
                    if ($propCache.ContainsKey($s)) {
                        $cached = $propCache[$s]
                        $onlineRaw += [pscustomobject]@{
                            Serial = $s
                            Model  = $cached.Model
                            OS     = $cached.OS
                        }
                        continue
                    }

                    $qArg = if ($s -match '[\s"]') { '"' + ($s -replace '"', '\"') + '"' } else { $s }
                    $propRes = Invoke-MonAdb $adbPath ('-s ' + $qArg + ' shell "getprop ro.product.model; echo __DroidOps_SEP__; getprop ro.build.version.release"') 2500
                    $model = ''
                    $os = ''
                    if ($propRes.Ok) {
                        $parts = $propRes.Out -split '__DroidOps_SEP__', 2
                        if ($parts.Count -ge 1 -and $parts[0]) { $model = $parts[0].Trim() }
                        if ($parts.Count -ge 2 -and $parts[1]) { $os = $parts[1].Trim() }
                        $propCache[$s] = @{ Model = $model; OS = $os }
                    } elseif ($propRes.Err -match '10055|缓冲区空间不足|队列已满|cannot connect to 127\.0\.0\.1:5037|cannot connect to daemon') {
                        $portErrDuringProp = $propRes.Err
                    }

                    $onlineRaw += [pscustomobject]@{
                        Serial = $s
                        Model  = $model
                        OS     = $os
                    }
                }

                if ($stopFlag.Value -or $closeFlag.Value) { break }

                if ($portErrDuringProp) {
                    $eventQueue.Enqueue(@{
                        Type            = 'TrackError'
                        IsPortExhausted = $true
                        ErrText         = $portErrDuringProp
                        Notify          = $true
                    })
                }

                $errStreak = 0
                $eventQueue.Enqueue(@{
                    Type      = 'Snapshot'
                    Sig       = $sig
                    FrameUtc  = $frameUtc
                    Entries   = $entries
                    OnlineRaw = $onlineRaw
                })
            }
        } catch {
            if (-not $protocolErr) { $protocolErr = $_.Exception.Message }
        } finally {
            $monitorStats.AdbPid = 0
            $errText = $protocolErr
            if ($errTask) {
                try {
                    if ($errTask.Wait(300) -and $errTask.Result) {
                        $stderrTrim = $errTask.Result.Trim()
                        if ($stderrTrim) {
                            $errText = if ($errText) { $errText + ' | ' + $stderrTrim } else { $stderrTrim }
                        }
                    }
                } catch {}
            }
            if ($proc) {
                try { if (-not $proc.HasExited) { $proc.Kill() } } catch {}
                try { $proc.Dispose() } catch {}
            }
        }

        if ($stopFlag.Value -or $closeFlag.Value) { break }

        $lastSig = $null
        $errStreak++
        $isPortExhausted = ($errText -match '10055|缓冲区空间不足|队列已满|cannot connect to 127\.0\.0\.1:5037|cannot connect to daemon')
        $uptimeMs = ([datetime]::UtcNow - $startedAt).TotalMilliseconds
        $notifyNow = ($errStreak -eq 1 -or ($errStreak % 5) -eq 0 -or ($isPortExhausted -and ($errStreak % 3) -eq 1))
        if ($uptimeMs -gt 3000 -and -not $isPortExhausted -and -not $errText) {
            $notifyNow = $false
        }

        $eventQueue.Enqueue(@{
            Type            = 'TrackError'
            IsPortExhausted = $isPortExhausted
            ErrText         = $errText
            Notify          = $notifyNow
        })

        $waitMs = if ($isPortExhausted) { 4000 } else { [Math]::Min(4000, 800 * [Math]::Min($errStreak, 5)) }
        $waited = 0
        while ($waited -lt $waitMs -and -not $stopFlag.Value -and -not $closeFlag.Value) {
            [System.Threading.Thread]::Sleep(150)
            $waited += 150
        }
    }
}

function Stop-DeviceMonitor {
    if ($script:deviceMonitorTimer) {
        try { $script:deviceMonitorTimer.Stop() } catch {}
        $script:deviceMonitorTimer = $null
    }
    if ($script:deviceMonitorStopFlag) {
        $script:deviceMonitorStopFlag.Value = $true
    }
    $monPid = 0
    if ($script:deviceMonitorStats -and $script:deviceMonitorStats.AdbPid) {
        $monPid = [int]$script:deviceMonitorStats.AdbPid
        $script:deviceMonitorStats.AdbPid = 0
    }
    if ($monPid -gt 0) {
        try {
            $p = [System.Diagnostics.Process]::GetProcessById($monPid)
            if ($p -and -not $p.HasExited) { $p.Kill() }
            if ($p) { $p.Dispose() }
        } catch {}
    }
    $sess = $script:deviceMonitorSession
    $script:deviceMonitorSession = $null
    if ($sess) {
        try { $null = $sess.Handle.AsyncWaitHandle.WaitOne(1200) } catch {}
        try { $sess.PS.EndInvoke($sess.Handle) } catch {}
        try { $sess.PS.Dispose() } catch {}
        try { $sess.Runspace.Close() } catch {}
        try { $sess.Runspace.Dispose() } catch {}
    }
    $script:pendingDeviceSnapshot = $null
}

function Start-DeviceMonitor {
    if ($script:deviceMonitorSession -or $script:isWindowClosing) { return }

    $adbExe = Get-AdbExePath
    $initialProps = @{}
    if ($cmbDevices.ItemsSource) {
        foreach ($d in @($cmbDevices.ItemsSource)) {
            if ($d -and $d.Serial) {
                $initialProps[$d.Serial] = @{ Model = $d.Model; OS = $d.OS }
            }
        }
    }

    $stopFlag = [hashtable]::Synchronized(@{ Value = $false })
    $queue = [System.Collections.Concurrent.ConcurrentQueue[hashtable]]::new()
    $script:deviceMonitorStats.AdbPid = 0
    $script:deviceMonitorStopFlag = $stopFlag
    $script:deviceMonitorQueue = $queue

    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = [System.Threading.ApartmentState]::MTA
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($script:DeviceTrackWorkerScript)
    [void]$ps.AddArgument($adbExe)
    [void]$ps.AddArgument($script:lastAdbDevicesSig)
    [void]$ps.AddArgument($initialProps)
    [void]$ps.AddArgument($stopFlag)
    [void]$ps.AddArgument($script:closeFlag)
    [void]$ps.AddArgument($queue)
    [void]$ps.AddArgument($script:deviceMonitorStats)
    $handle = $ps.BeginInvoke()

    $script:deviceMonitorSession = @{
        Runspace = $rs
        PS       = $ps
        Handle   = $handle
    }

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    if (-not $script:uiTimers) { $script:uiTimers = New-Object System.Collections.ArrayList }
    [void]$script:uiTimers.Add($timer)
    $timer.Add_Tick({
        if ($script:isWindowClosing -or -not $script:deviceMonitorQueue) { return }

        $item = $null
        $latestSnap = $null
        while ($script:deviceMonitorQueue.TryDequeue([ref]$item)) {
            if (-not $item) { continue }
            if ($item.Type -eq 'TrackError') {
                if ($item.IsPortExhausted -or $item.Notify) {
                    $killed = Clear-IdleAdbClients
                    if ($item.Notify) {
                        $tw = Get-TimeWaitStats
                        if ($item.IsPortExhausted) {
                            Log ('[设备监听] ADB 端口 5037 连接受限 (TIME_WAIT: ' + $tw.Adb5037TimeWait + ' / 总计: ' + $tw.TotalTimeWait + ')，已清理空闲 adb 客户端 ' + $killed + ' 个，4 秒后自动重连。')
                        } elseif ($item.ErrText) {
                            Log ('[设备监听] track-devices 连接中断，已清理空闲 adb 客户端 ' + $killed + ' 个，正在自动重连：' + $item.ErrText)
                        }
                    }
                }
            } elseif ($item.Type -eq 'Snapshot') {
                if ($item.FrameUtc -ge $script:lastManualRefreshUtc) {
                    $latestSnap = $item
                }
            }
        }

        if ($latestSnap) {
            $script:pendingDeviceSnapshot = $latestSnap
        }
        if ($script:pendingDeviceSnapshot -and -not $cmbDevices.IsDropDownOpen) {
            $snapToApply = $script:pendingDeviceSnapshot
            $script:pendingDeviceSnapshot = $null
            if ($null -eq $script:lastAdbDevicesSig -or $snapToApply.Sig -ne $script:lastAdbDevicesSig) {
                $built = @()
                foreach ($r in @($snapToApply.OnlineRaw)) {
                    $built += (New-DeviceObject -serial $r.Serial -model $r.Model -os $r.OS)
                }
                $sorted = Sort-DeviceObjects $built
                Apply-DeviceSnapshot -devices $sorted -entries @($snapToApply.Entries) -sig $snapToApply.Sig -FromMonitor
            }
        }
    })
    $script:deviceMonitorTimer = $timer
    $timer.Start()
}

function Refresh-ForegroundApp {
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) {
        Log '请先选择设备！'
        return
    }
    $pkg = Get-ForegroundPackage $dev.Serial
    if ($pkg) {
        $txtPackage.Text = $pkg
        $ver = Get-AppVersion $dev.Serial $pkg
        Log ('已获取前台包名: ' + $pkg + ' (版本: ' + $ver + ')')
    } else {
        Log '未能获取当前设备前台包名。'
    }
}

# 绑定事件
function Get-ActiveLogTextBox {
    if ($tabLogs -and $tabLogs.SelectedItem -and $tabLogs.SelectedItem.Tag -and $tabLogs.SelectedItem.Tag.TextBox) {
        return $tabLogs.SelectedItem.Tag.TextBox
    }
    return $txtLog
}

$btnClearLog.Add_Click({
    $box = Get-ActiveLogTextBox
    if ($box) { $box.Clear() }
})

$btnCopyLog = $window.FindName('BtnCopyLog')
if ($btnCopyLog) {
    $btnCopyLog.Add_Click({
        $box = Get-ActiveLogTextBox
        if ($box -and $box.Text) {
            [System.Windows.Clipboard]::SetText($box.Text)
            Log '当前标签页日志已复制到系统剪贴板。'
        }
    })
}


$btnRefreshDevices.Add_Click({
    Refresh-DeviceList
})

$cmbDevices.Add_SelectionChanged({
    if ($script:isRefreshingDevices) { return }
    $dev = Get-CurrentSelectedDevice
    if ($dev) {
        Update-WirelessButtonState $true
        $window.Title = $dev.Model + ' · ' + $dev.TypeStr + ' | DroidOps'
        $txtDeviceStatus.Text = $dev.TypeStr + ' · 已连接'
        Refresh-WirelessIp $dev
        Refresh-ForegroundApp
    } else {
        Update-WirelessButtonState $false
    }
})

$btnRefreshForeground.Add_Click({
    Refresh-ForegroundApp
})

# 包名输入框回车等效点击「打开应用」
$txtPackage.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Enter) {
        $btnOpenApp.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent))
    }
})

function Select-PresetPackage([string]$pkg) {
    $txtPackage.Text = $pkg
    Log ('切换为预设: ' + $pkg)
}

function Start-TargetApp([string]$TargetPackage = '') {
    $dev = Get-CurrentSelectedDevice
    $pkg = if ($TargetPackage) { $TargetPackage.Trim() } else { $txtPackage.Text.Trim() }
    if (-not $dev -or -not $pkg) {
        Log '请确保已选设备和有效包名！'
        return $false
    }
    $ret = Invoke-Adb -ArgumentList @('-s', $dev.Serial, 'shell', 'monkey', '-p', (ConvertTo-ShQuoted $pkg), '-c', 'android.intent.category.LAUNCHER', '1') -TimeoutMs 5000
    Log ('打开应用 ' + $pkg + ' -> ' + $ret.Output)
    if ($ret.ExitCode -ne 0 -or $ret.Output -match 'monkey aborted|No activities found') {
        return $false
    }
    return $true
}

function Find-PidFromAmsAndPs([string]$outputText, [string]$pkg, [string]$preferredPid = '') {
    if (-not $outputText) { return $null }
    $pids = New-Object System.Collections.Generic.List[string]
    $escPkg = [regex]::Escape($pkg)
    $inPs = $false
    foreach ($rawLine in ($outputText -split '\r?\n')) {
        $line = $rawLine.Trim()
        if (-not $line) { continue }
        if ($line -eq '===PS===') { $inPs = $true; continue }
        if (-not $inPs) {
            if ($line -match ('(?:\s|^)(\d+):' + $escPkg + '(?:/|\s|$)')) {
                if (-not $pids.Contains($matches[1])) { $pids.Add($matches[1]) }
            }
        } else {
            $tokens = $line -split '\s+'
            if ($tokens.Count -ge 2 -and $tokens[-1] -eq $pkg) {
                $candidate = if ($tokens[0] -match '^\d+$') { $tokens[0] } elseif ($tokens[1] -match '^\d+$') { $tokens[1] } else { $null }
                if ($candidate -and -not $pids.Contains($candidate)) { $pids.Add($candidate) }
            }
        }
    }
    if ($pids.Count -eq 0) { return $null }
    if ($preferredPid -and $pids.Contains($preferredPid)) { return $preferredPid }
    return $pids[0]
}

function Get-AppRunningPid([string]$serial, [string]$pkg) {
    $ret = Invoke-Adb -ArgumentList @('-s', $serial, 'shell', 'pidof', (ConvertTo-ShQuoted $pkg)) -TimeoutMs 3000
    if ($ret.Output -and $ret.Output -notmatch '(?im)^(?:error:|adb(?:\.exe)?:|\*\s*daemon)') {
        foreach ($rawLine in ($ret.Output -split '\r?\n')) {
            $line = $rawLine.Trim()
            if ($line -match '^[\d\s]+$') {
                $nums = @([regex]::Matches($line, '\b\d+\b') | ForEach-Object { $_.Value })
                if ($nums.Count -gt 0) { return $nums[0] }
            }
        }
    }
    $fallbackCmd = "dumpsys activity lru 2>/dev/null; echo '===PS==='; (ps -A -o PID=,NAME= 2>/dev/null || ps -A 2>/dev/null || ps 2>/dev/null)"
    $ret2 = Invoke-Adb -ArgumentList @('-s', $serial, 'shell', $fallbackCmd) -TimeoutMs 3000
    return (Find-PidFromAmsAndPs $ret2.Output $pkg)
}

function New-AppLogFileInfo($dev, [string]$pkg, [switch]$Global) {
    $timestamp = Get-Date -Format 'yyyyMMddHHmmss'
    $logDir = Get-LogDirectory
    $ver = if ($pkg) { Get-AppVersion $dev.Serial $pkg } else { 'unknown' }
    $suffix = if ($Global) { '-logcat.txt' } else { '.txt' }
    $fileName = $dev.Model + '-' + $dev.OS + '-' + $pkg + '-' + $ver + '-' + $timestamp + $suffix
    return (Join-Path $logDir $fileName)
}

function Append-RawLogLine([string]$formattedLine, $targetBox = $null) {
    if (-not $formattedLine) { return }
    $box = if ($targetBox) { $targetBox } else { $txtLog }
    if (-not $box) { return }
    $box.AppendText($formattedLine + [Environment]::NewLine)
    $box.ScrollToEnd()
}

function Set-ScriptTabStatusDot([string]$sessionKey, [string]$brushKey) {
    if (-not $script:logTabs -or -not $script:logTabs.ContainsKey($sessionKey)) { return }
    $entry = $script:logTabs[$sessionKey]
    if ($entry -and $entry.Dot) {
        $entry.Dot.SetResourceReference([System.Windows.Shapes.Shape]::FillProperty, $brushKey)
    }
}

function Close-ScriptLogTab([string]$sessionKey) {
    if ($script:logSessions -and $script:logSessions.ContainsKey($sessionKey)) {
        $script:logSessions[$sessionKey].RemoveTabOnComplete = $true
        Stop-LogSession -SessionKey $sessionKey
        return
    }
    if ($script:logTabs -and $script:logTabs.ContainsKey($sessionKey)) {
        $entry = $script:logTabs[$sessionKey]
        $script:logTabs.Remove($sessionKey)
        if ($tabLogs -and $entry.Tab) {
            [void]$tabLogs.Items.Remove($entry.Tab)
            if (-not $tabLogs.SelectedItem -and $tabMainLog) {
                $tabLogs.SelectedItem = $tabMainLog
            }
        }
    }
}

function Ensure-ScriptLogTab([string]$sessionKey, [string]$tabTitle) {
    if ($script:logTabs.ContainsKey($sessionKey)) {
        $existing = $script:logTabs[$sessionKey]
        if ($existing.TitleBlock) { $existing.TitleBlock.Text = $tabTitle }
        Set-ScriptTabStatusDot -sessionKey $sessionKey -brushKey 'BrushGoBg'
        if ($existing.TextBox -and $existing.TextBox.Text) {
            Append-RawLogLine ('[' + (Get-Date -Format 'HH:mm:ss') + '] ────────── 开始新一轮日志采集 ──────────') $existing.TextBox
        }
        if ($tabLogs) { $tabLogs.SelectedItem = $existing.Tab }
        return $existing
    }

    $tab = New-Object System.Windows.Controls.TabItem
    $headerPanel = New-Object System.Windows.Controls.StackPanel
    $headerPanel.Orientation = [System.Windows.Controls.Orientation]::Horizontal

    $dot = New-Object System.Windows.Shapes.Ellipse
    $dot.Width = 7
    $dot.Height = 7
    $dot.Margin = [System.Windows.Thickness]::new(0, 0, 6, 0)
    $dot.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
    $dot.SetResourceReference([System.Windows.Shapes.Shape]::FillProperty, 'BrushGoBg')

    $titleTb = New-Object System.Windows.Controls.TextBlock
    $titleTb.Text = $tabTitle
    $titleTb.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

    $closeBtn = New-Object System.Windows.Controls.Button
    $closeBtn.Content = '×'
    $closeBtn.Tag = $sessionKey
    $closeBtn.ToolTip = '关闭此日志标签页（若仍在运行则先停止）'
    $closeStyle = $window.TryFindResource('TabCloseButton')
    if ($closeStyle) { $closeBtn.Style = $closeStyle }
    $closeBtn.Add_Click({
        param($s, $e)
        $e.Handled = $true
        Close-ScriptLogTab ([string]$s.Tag)
    })

    [void]$headerPanel.Children.Add($dot)
    [void]$headerPanel.Children.Add($titleTb)
    [void]$headerPanel.Children.Add($closeBtn)
    $tab.Header = $headerPanel

    $border = New-Object System.Windows.Controls.Border
    $border.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'BrushTerminalBg')
    $border.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, 'BrushBorderSoft')
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.CornerRadius = [System.Windows.CornerRadius]::new(6)

    $box = New-Object System.Windows.Controls.TextBox
    $box.Background = [System.Windows.Media.Brushes]::Transparent
    $box.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'BrushTerminalText')
    $box.FontFamily = [System.Windows.Media.FontFamily]::new('Cascadia Mono, Consolas')
    $box.FontSize = 11.5
    $box.BorderThickness = [System.Windows.Thickness]::new(0)
    $box.Padding = [System.Windows.Thickness]::new(12, 9, 12, 9)
    $box.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $box.VerticalScrollBarVisibility = [System.Windows.Controls.ScrollBarVisibility]::Auto
    $box.IsReadOnly = $true
    $border.Child = $box
    $tab.Content = $border

    $entry = @{
        Key        = $sessionKey
        Tab        = $tab
        TextBox    = $box
        Dot        = $dot
        TitleBlock = $titleTb
        CloseBtn   = $closeBtn
    }
    $tab.Tag = $entry
    $script:logTabs[$sessionKey] = $entry
    if ($tabLogs) {
        [void]$tabLogs.Items.Add($tab)
        $tabLogs.SelectedItem = $tab
    }
    return $entry
}

function Drain-SessionLogQueue($session) {
    if (-not $session -or -not $session.LogQueue) { return }
    $targetBox = if ($session.TextBox) { $session.TextBox } else { $txtLog }
    $msg = ''
    while ($session.LogQueue.TryDequeue([ref]$msg)) {
        Append-RawLogLine $msg $targetBox
    }
}

function Update-LogHeaderHint {
    if (-not $txtLogHint) { return }
    if (-not $script:logSessions -or $script:logSessions.Count -eq 0) {
        $txtLogHint.Text = '操作结果与错误信息集中反馈'
        return
    }
    $parts = @()
    foreach ($key in @($script:logSessions.Keys | Sort-Object)) {
        $s = $script:logSessions[$key]
        if (-not $s) { continue }
        $lines = [int]$s.Stats.Lines
        if ($s.Stats.AdbOffline) {
            Set-ScriptTabStatusDot -sessionKey $key -brushKey 'BrushSignal'
            $stateDesc = 'ADB重连中 · 已写入 ' + $lines + ' 行'
        } else {
            Set-ScriptTabStatusDot -sessionKey $key -brushKey 'BrushGoBg'
            if ($s.Mode -eq 'Global') {
                $stateDesc = '全局 · 已写入 ' + $lines + ' 行'
            } elseif ($s.Stats.CurrentPid) {
                $stateDesc = 'PID ' + $s.Stats.CurrentPid + ' · 已写入 ' + $lines + ' 行'
            } else {
                $stateDesc = '等待启动 · 已写入 ' + $lines + ' 行'
            }
        }
        $parts += ($s.TabTitle + ' (' + $stateDesc + ')')
    }
    $txtLogHint.Text = if ($parts.Count -gt 0) { '后台抓包中: ' + ($parts -join ' | ') } else { '操作结果与错误信息集中反馈' }
}

function Set-LogSessionButtonState([string]$sessionKey, [string]$targetLabel, [bool]$isCapturing, [string]$logPath = '', [bool]$enabled = $true) {
    if ($sessionKey -match '^Preset(\d+)$') {
        $idx = [int]$matches[1]
        $btnLog = $window.FindName('BtnPresetLog' + $idx)
        $txtLogBtn = $window.FindName('TxtPresetLog' + $idx)
        if ($txtLogBtn) {
            $txtLogBtn.Text = if ($isCapturing) { '停止抓包' } else { '抓包' }
        }
        if ($btnLog) {
            $btnLog.IsEnabled = $enabled
            $styleKey = if ($isCapturing) { 'PresetStopActionButton' } else { 'PresetActionButton' }
            $styleObj = $window.TryFindResource($styleKey)
            if ($styleObj) { $btnLog.Style = $styleObj }
            $btnLog.ToolTip = if ($isCapturing) {
                '点击停止抓包（日志: ' + $logPath + '）'
            } else {
                '切换为 ' + $targetLabel + ' 并开启后台实时抓包（支持重启续抓，无弹窗）'
            }
        }
        return
    }

    if ($sessionKey -eq 'AppLog') {
        if ($txtAppLogBtn) { $txtAppLogBtn.Text = if ($isCapturing) { '停止应用日志' } else { '应用日志' } }
        if ($btnAppLog) {
            $btnAppLog.IsEnabled = $enabled
            $styleObj = $window.TryFindResource($(if ($isCapturing) { 'FlatStopCmdButton' } else { 'FlatCmdButton' }))
            if ($styleObj) { $btnAppLog.Style = $styleObj }
            $btnAppLog.ToolTip = if ($isCapturing) { '停止采集应用日志（日志: ' + $logPath + '）' } else { '采集目标应用的 PID 专属日志（无弹窗，状态输出至运行日志）' }
        }
        return
    }

    if ($sessionKey -eq 'GlobalLog') {
        if ($txtGlobalLogBtn) { $txtGlobalLogBtn.Text = if ($isCapturing) { '停止全局日志' } else { '全局日志' } }
        if ($btnGlobalLog) {
            $btnGlobalLog.IsEnabled = $enabled
            $styleObj = $window.TryFindResource($(if ($isCapturing) { 'FlatStopCmdButton' } else { 'FlatCmdButton' }))
            if ($styleObj) { $btnGlobalLog.Style = $styleObj }
            $btnGlobalLog.ToolTip = if ($isCapturing) { '停止采集全局日志（日志: ' + $logPath + '）' } else { '采集系统全局 Logcat 日志（无弹窗，状态输出至运行日志）' }
        }
    }
}

function Set-PresetLogButtonState([int]$presetIndex, [string]$pkg, [bool]$isCapturing, [string]$logPath = '') {
    Set-LogSessionButtonState -sessionKey ('Preset' + $presetIndex) -targetLabel $pkg -isCapturing $isCapturing -logPath $logPath
}

function Complete-LogSession([string]$SessionKey, [switch]$Silent) {
    if (-not $script:logSessions -or -not $script:logSessions.ContainsKey($SessionKey)) { return }
    $session = $script:logSessions[$SessionKey]
    $script:logSessions.Remove($SessionKey)

    if ($session.Timer) {
        try { $session.Timer.Stop() } catch {}
        if ($script:uiTimers) { [void]$script:uiTimers.Remove($session.Timer) }
    }
    if (-not $script:isWindowClosing) {
        Drain-SessionLogQueue $session
    }
    if ($session.PowerShell) {
        try {
            if ($session.Async -and $session.Async.IsCompleted) {
                $null = $session.PowerShell.EndInvoke($session.Async)
            }
        } catch {}
        try { $session.PowerShell.Dispose() } catch {}
    }
    if ($session.Runspace) {
        try { $session.Runspace.Close() } catch {}
        try { $session.Runspace.Dispose() } catch {}
    }

    if (-not $script:isWindowClosing) {
        Set-LogSessionButtonState -sessionKey $SessionKey -targetLabel $session.TargetLabel -isCapturing $false
        Set-ScriptTabStatusDot -sessionKey $SessionKey -brushKey 'BrushTextMuted'
        Update-LogHeaderHint
        if (-not $Silent) {
            $doneMsg = '已停止' + $session.ActionLabel + ' [' + $session.TargetLabel + ']（共写入 ' + $session.Stats.Lines + ' 行），日志已保存至: ' + $session.LogPath
            if ($session.TextBox) {
                Append-RawLogLine ('[' + (Get-Date -Format 'HH:mm:ss') + '] ' + $doneMsg) $session.TextBox
            }
            Log $doneMsg
        }
        if ($session.RemoveTabOnComplete) {
            Close-ScriptLogTab $SessionKey
        }
    }
}

function Stop-LogSession([string]$SessionKey, [switch]$WaitForExit, [switch]$Silent) {
    if (-not $script:logSessions -or -not $script:logSessions.ContainsKey($SessionKey)) { return }
    $session = $script:logSessions[$SessionKey]
    $session.StopFlag.Value = $true
    if (-not $WaitForExit -and -not $script:isWindowClosing) {
        Set-LogSessionButtonState -sessionKey $SessionKey -targetLabel $session.TargetLabel -isCapturing $true -logPath $session.LogPath -enabled $false
        return
    }

    if ($session.Stats) {
        foreach ($pidKey in @('ProbePid', 'LogcatPid')) {
            $childPid = 0
            try { $childPid = [int]$session.Stats[$pidKey] } catch { $childPid = 0 }
            if ($childPid -gt 0) {
                try {
                    $cp = [System.Diagnostics.Process]::GetProcessById($childPid)
                    if ($cp -and -not $cp.HasExited) { $cp.Kill() }
                    if ($cp) { $cp.Dispose() }
                } catch {}
                $session.Stats[$pidKey] = 0
            }
        }
    }

    if ($session.Async) {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not $session.Async.IsCompleted -and $sw.ElapsedMilliseconds -lt 1000) {
            Start-Sleep -Milliseconds 25
        }
    }
    Complete-LogSession -SessionKey $SessionKey -Silent:$Silent
}

function Stop-AllLogSessionsOnClose {
    if (-not $script:logSessions -or $script:logSessions.Count -eq 0) { return }
    foreach ($k in @($script:logSessions.Keys)) {
        $s = $script:logSessions[$k]
        if ($s -and $s.StopFlag) { $s.StopFlag.Value = $true }
    }
    foreach ($k in @($script:logSessions.Keys)) {
        Stop-LogSession -SessionKey $k -WaitForExit -Silent
    }
}

$script:BackgroundLogWorkerScript = {
    param($adbExe, $serial, $pkg, $logPath, $initialPid, $hwSerial, $mode, $tagLabel, $stopFlag, $closeFlag, $logQueue, $stats)

    function Should-Stop { return ($stopFlag.Value -or $closeFlag.Value) }
    function Emit-Log([string]$msg) {
        if ($logQueue) {
            $logQueue.Enqueue('[' + (Get-Date -Format 'HH:mm:ss') + '] ' + $msg)
        }
    }
    function Quote-Sh([string]$t) { "'" + ($t -replace "'", "'\''") + "'" }
    function Quote-Arg([string]$t) {
        if ($null -eq $t -or $t.Length -eq 0) { return '""' }
        if ($t -notmatch '[\s"]') { return $t }
        $e = $t -replace '(\\*)"', '$1$1\"'
        $e = $e -replace '(\\+)$', '$1$1'
        return '"' + $e + '"'
    }
    function Join-Args([string[]]$arr) { ($arr | ForEach-Object { Quote-Arg $_ }) -join ' ' }

    function Test-PortExhaustedText([string]$text) {
        if (-not $text) { return $false }
        return ($text -match '10055|缓冲区空间不足|队列已满|cannot connect to 127\.0\.0\.1:5037|cannot connect to daemon')
    }

    function Get-Bg5037TimeWaitCount {
        try {
            $conns = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpConnections()
            $total = 0
            $p5037 = 0
            foreach ($c in $conns) {
                if ($c.State -eq [System.Net.NetworkInformation.TcpState]::TimeWait) {
                    $total++
                    if ($c.RemoteEndPoint.Port -eq 5037 -or $c.LocalEndPoint.Port -eq 5037) { $p5037++ }
                }
            }
            return @{ Total = $total; Port5037 = $p5037 }
        } catch {
            return @{ Total = 0; Port5037 = 0 }
        }
    }

    function Invoke-BgAdbQuick([string[]]$adbArgs) {
        if (Should-Stop) { return @{ Status = 'Stopped'; Out = '' } }
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $adbExe
        $psi.Arguments = Join-Args $adbArgs
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        try {
            $p = [System.Diagnostics.Process]::Start($psi)
            $outTask = $p.StandardOutput.ReadToEndAsync()
            $errTask = $p.StandardError.ReadToEndAsync()
            $exited = $false
            for ($w = 0; $w -lt 30; $w++) {
                if (Should-Stop) {
                    try { $p.Kill() } catch {}
                    try { $p.Dispose() } catch {}
                    return @{ Status = 'Stopped'; Out = '' }
                }
                if ($p.WaitForExit(100)) {
                    $exited = $true
                    break
                }
            }
            if (-not $exited) {
                try { $p.Kill() } catch {}
                try { $p.Dispose() } catch {}
                return @{ Status = 'AdbError'; Error = 'adb 超时'; Out = '' }
            }
            try { [void][System.Threading.Tasks.Task]::WaitAll(@([System.Threading.Tasks.Task]$outTask, [System.Threading.Tasks.Task]$errTask), 1000) } catch {}
            $out = ''
            $err = ''
            try { $out = $outTask.Result } catch {}
            try { $err = $errTask.Result } catch {}
            $code = $p.ExitCode
            $p.Dispose()
            $outText = if ($out) { $out.Trim() } else { '' }
            $errText = if ($err) { $err.Trim() } else { '' }
            if ($errText -or $outText -match '(?im)^(?:error:|adb(?:\.exe)?:|\*\s*daemon|closed$|device\s+(?:offline|unauthorized|not found))') {
                return @{ Status = 'AdbError'; Error = $(if ($errText) { $errText } else { $outText }); Out = $outText }
            }
            return @{ Status = 'Ok'; ExitCode = $code; Out = $outText }
        } catch {
            return @{ Status = 'AdbError'; Error = $_.Exception.Message; Out = '' }
        }
    }

    function Build-PidProbeShellCmd([string]$targetPkg, [string]$lastKnownPid) {
        $qPkg = Quote-Sh $targetPkg
        $escRegexPkg = $targetPkg -replace '([\\.^$|?*+(){}\[\]])', '\$1'
        $escSedPkg = $escRegexPkg -replace '[/&]', '\\$&'
        $qEscPkg = Quote-Sh $escSedPkg
        $qLast = Quote-Sh $(if ($lastKnownPid -match '^\d+$') { $lastKnownPid } else { '' })
        return (
            "set -f; PKG=$qPkg; EPKG=$qEscPkg; last=$qLast; tick=0; " +
            'while true; do ' +
            'p=$(pidof "$PKG" 2>/dev/null); ' +
            'if [ -z "$p" ] && [ -n "$last" ] && [ -r "/proc/$last/cmdline" ]; then ' +
            'st=$(cat "/proc/$last/stat" 2>/dev/null); ' +
            'if [ -n "$st" ]; then case "$st" in *") Z "*) ;; *) ' +
            'cmd=$(tr ''\0'' '' '' <"/proc/$last/cmdline" 2>/dev/null || cat "/proc/$last/cmdline" 2>/dev/null); ' +
            'case " $cmd " in *" $PKG "*) p="$last" ;; esac ;; esac; fi; fi; ' +
            'if [ -z "$p" ]; then ' +
            'p=$( (ps -A -o PID=,NAME= 2>/dev/null || ps -A 2>/dev/null || ps 2>/dev/null) | while read -r line; do ' +
            'lasttok=""; for tok in $line; do lasttok="$tok"; done; ' +
            'if [ "$lasttok" = "$PKG" ]; then set -- $line; pid=""; ' +
            'case "$1" in ''''|*[!0-9]*) case "$2" in ''''|*[!0-9]*) ;; *) pid="$2" ;; esac ;; *) pid="$1" ;; esac; ' +
            'if [ -n "$pid" ]; then echo "$pid"; fi; fi; done); fi; ' +
            'if [ -z "$p" ] && [ "$tick" -eq 0 ]; then ' +
            'p=$(dumpsys activity lru 2>/dev/null | sed -n -e "s/.* \([0-9][0-9]*\):${EPKG}[/ ].*/\1/p" -e "s/^\([0-9][0-9]*\):${EPKG}[/ ].*/\1/p" -e "s/.* \([0-9][0-9]*\):${EPKG}\$/\1/p" | head -n 1); fi; ' +
            'sel=""; if [ -n "$p" ]; then for cand in $p; do case "$cand" in ''''|*[!0-9]*) ;; *) ' +
            'if [ "$cand" = "$last" ]; then sel="$cand"; break; fi; ' +
            'if [ -z "$sel" ]; then sel="$cand"; fi ;; esac; done; fi; ' +
            'last="$sel"; tick=$(( (tick + 1) % 4 )); ' +
            'echo "PID:$last" || exit 0; ' +
            '(sleep 0.4 2>/dev/null || sleep 1) || exit 0; ' +
            'done'
        )
    }

    function Start-TrackedAdbProc([string[]]$adbArgs, [string]$statKey) {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $adbExe
        $psi.Arguments = Join-Args $adbArgs
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
        $p = [System.Diagnostics.Process]::Start($psi)
        $stats[$statKey] = $p.Id
        $errTask = $p.StandardError.ReadToEndAsync()
        return @{
            Proc    = $p
            ErrTask = $errTask
        }
    }

    function Stop-TrackedAdbProc($wrap, [string]$statKey) {
        $stats[$statKey] = 0
        if (-not $wrap) { return '' }
        $proc = $wrap.Proc
        $errTask = $wrap.ErrTask
        if ($proc) {
            try {
                if (-not $proc.HasExited) { $proc.Kill() }
                $proc.WaitForExit(1000) | Out-Null
            } catch {}
        }
        $errText = ''
        if ($errTask) {
            try {
                if ($errTask.Wait(300) -and $errTask.Result) {
                    $errText = $errTask.Result.Trim()
                }
            } catch {}
        }
        if ($proc) {
            try { $proc.Dispose() } catch {}
        }
        return $errText
    }

    function Start-LogcatProc([string]$targetPid) {
        $adbArgs = if ($mode -eq 'Global') {
            @('-s', $serial, 'logcat', '-v', 'time')
        } else {
            @('-s', $serial, 'logcat', ('--pid=' + $targetPid), '-v', 'time')
        }
        return (Start-TrackedAdbProc $adbArgs 'LogcatPid')
    }

    function Start-PidProbeProc([string]$lastKnownPid) {
        $shCmd = Build-PidProbeShellCmd $pkg $lastKnownPid
        return (Start-TrackedAdbProc @('-s', $serial, 'shell', $shCmd) 'ProbePid')
    }

    function Try-RecoverAdbConnection {
        if (Should-Stop) { return @{ Ok = $false; PortExhausted = $false; Error = '' } }
        if ($serial -match '^\d+\.\d+\.\d+\.\d+:\d+$') {
            $cRes = Invoke-BgAdbQuick @('connect', $serial)
            if ($cRes.Status -eq 'AdbError' -and (Test-PortExhaustedText $cRes.Error)) {
                return @{ Ok = $false; PortExhausted = $true; Error = $cRes.Error }
            }
        }
        $devRes = Invoke-BgAdbQuick @('devices')
        if ($devRes.Status -ne 'Ok' -or -not $devRes.Out) {
            $isPe = ($devRes.Status -eq 'AdbError' -and (Test-PortExhaustedText $devRes.Error))
            return @{ Ok = $false; PortExhausted = $isPe; Error = $(if ($devRes.Error) { $devRes.Error } else { '' }) }
        }

        $onlineSerials = New-Object System.Collections.Generic.List[string]
        foreach ($rawLine in ($devRes.Out -split '\r?\n')) {
            if ($rawLine.Trim() -match '^(\S+)\s+device$') {
                $onlineSerials.Add($matches[1])
            }
        }
        if ($onlineSerials.Contains($serial)) {
            return @{ Ok = $true; PortExhausted = $false; Error = '' }
        }

        if ($hwSerial) {
            foreach ($cand in $onlineSerials) {
                if (Should-Stop) { return @{ Ok = $false; PortExhausted = $false; Error = '' } }
                $hwCheck = Invoke-BgAdbQuick @('-s', $cand, 'shell', 'getprop', 'ro.serialno')
                if ($hwCheck.Status -eq 'Ok' -and $hwCheck.Out.Trim() -eq $hwSerial) {
                    $script:serial = $cand
                    Emit-Log ('检测到同一设备通过新通道重连 (' + $script:serial + ')，继续抓包...')
                    return @{ Ok = $true; PortExhausted = $false; Error = '' }
                } elseif ($hwCheck.Status -eq 'AdbError' -and (Test-PortExhaustedText $hwCheck.Error)) {
                    return @{ Ok = $false; PortExhausted = $true; Error = $hwCheck.Error }
                }
            }
        }
        return @{ Ok = $false; PortExhausted = $false; Error = '' }
    }

    $logDir = Split-Path -Parent $logPath
    if ($logDir -and -not (Test-Path -LiteralPath $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }

    $fs = $null
    $writer = $null
    $logWrap = $null
    $readTask = $null
    $probeWrap = $null
    $probeReadTask = $null

    try {
        $fs = New-Object System.IO.FileStream($logPath, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
        $writer = New-Object System.IO.StreamWriter($fs, ([System.Text.UTF8Encoding]::new($false)))
        $writer.AutoFlush = $true

        $currentPid = if ($initialPid -match '^\d+$') { $initialPid } else { $null }
        $hasCapturedOnce = [bool]$currentPid
        $missCount = 0
        $adbOfflineNotified = $false
        $adbWasOffline = $false
        $adbPortExhausted = $false
        $lineCount = 0
        $recoverySw = [System.Diagnostics.Stopwatch]::StartNew()
        $logcatRetrySw = [System.Diagnostics.Stopwatch]::StartNew()
        $logcatWaitMs = 0

        if ($mode -eq 'Global') {
            Emit-Log ('全局日志开始写入: ' + $logPath)
            Emit-Log ('监测设备: ' + $serial)
            $logWrap = Start-LogcatProc ''
            $readTask = $logWrap.Proc.StandardOutput.ReadLineAsync()
        } else {
            $probeWrap = Start-PidProbeProc $(if ($currentPid) { $currentPid } else { '' })
            $probeReadTask = $probeWrap.Proc.StandardOutput.ReadLineAsync()
            if ($currentPid) {
                $stats.CurrentPid = $currentPid
                Emit-Log ('日志文件路径: ' + $logPath)
                Emit-Log ('监测目标: ' + $pkg + ' (设备: ' + $serial + ')')
                Emit-Log ('已捕获初始 PID: ' + $currentPid + '，开始写入日志...')
                $logWrap = Start-LogcatProc $currentPid
                $readTask = $logWrap.Proc.StandardOutput.ReadLineAsync()
            } else {
                Emit-Log ('日志文件路径: ' + $logPath)
                Emit-Log ('监测目标: ' + $pkg + ' (设备: ' + $serial + ')')
                Emit-Log '等待应用启动以获取 PID...'
            }
        }

        while (-not (Should-Stop)) {
            $waitTasks = New-Object System.Collections.Generic.List[System.Threading.Tasks.Task]
            if ($readTask) { [void]$waitTasks.Add([System.Threading.Tasks.Task]$readTask) }
            if ($probeReadTask) { [void]$waitTasks.Add([System.Threading.Tasks.Task]$probeReadTask) }
            if ($waitTasks.Count -gt 0) {
                try { [void][System.Threading.Tasks.Task]::WaitAny($waitTasks.ToArray(), 100) } catch {}
            } else {
                Start-Sleep -Milliseconds 100
            }

            if ($readTask -and $readTask.IsCompleted) {
                try {
                    $batchCount = 0
                    while ($readTask -and $readTask.IsCompleted -and $batchCount -lt 200 -and -not (Should-Stop)) {
                        $line = $readTask.Result
                        if ($null -eq $line) {
                            $readTask = $null
                            break
                        }
                        $writer.WriteLine($line)
                        $lineCount++
                        $stats.Lines = $lineCount
                        $batchCount++
                        $readTask = $logWrap.Proc.StandardOutput.ReadLineAsync()
                    }
                } catch {
                    $readTask = $null
                }
            }

            if (Should-Stop) { break }

            if ($mode -eq 'Global') {
                if (-not $logWrap -or -not $readTask -or $logWrap.Proc.HasExited) {
                    if ($logWrap) {
                        $logErr = Stop-TrackedAdbProc $logWrap 'LogcatPid'
                        $logWrap = $null
                        $readTask = $null
                        if (Test-PortExhaustedText $logErr) {
                            $adbPortExhausted = $true
                            $stats.NeedsIdleCleanup = $true
                        }
                    }
                    $stats.AdbOffline = $true
                    $retryWaitMs = if ($adbPortExhausted) { 4000 } else { 1500 }
                    if (-not $adbOfflineNotified) {
                        if ($adbPortExhausted) {
                            $tw = Get-Bg5037TimeWaitCount
                            Emit-Log ('ADB 端口 5037 连接受限 (TIME_WAIT: ' + $tw.Port5037 + ' / 总计: ' + $tw.Total + ')，暂停 4 秒等待端口释放并清理空闲客户端...')
                        } else {
                            Emit-Log 'ADB 连接断开，等待重连...'
                        }
                        $adbOfflineNotified = $true
                        $recoverySw.Restart()
                    } elseif ($recoverySw.ElapsedMilliseconds -ge $retryWaitMs) {
                        $recoverySw.Restart()
                        $rec = Try-RecoverAdbConnection
                        if ($rec.Ok) {
                            $stats.AdbOffline = $false
                            $adbOfflineNotified = $false
                            $adbPortExhausted = $false
                            Emit-Log 'ADB 已重连，继续写入原全局日志文件...'
                            $logWrap = Start-LogcatProc ''
                            $readTask = $logWrap.Proc.StandardOutput.ReadLineAsync()
                        } elseif ($rec.PortExhausted) {
                            $adbPortExhausted = $true
                            $stats.NeedsIdleCleanup = $true
                        }
                    }
                }
                continue
            }

            $gotProbeUpdate = $false
            $probedPid = $null
            $probeEnded = $false
            if ($probeReadTask -and $probeReadTask.IsCompleted) {
                try {
                    $pBatch = 0
                    while ($probeReadTask -and $probeReadTask.IsCompleted -and $pBatch -lt 50 -and -not (Should-Stop)) {
                        $pLine = $probeReadTask.Result
                        if ($null -eq $pLine) {
                            $probeReadTask = $null
                            $probeEnded = $true
                            break
                        }
                        $trimmedP = $pLine.Trim()
                        if ($trimmedP.StartsWith('PID:')) {
                            $rawPid = $trimmedP.Substring(4).Trim()
                            $probedPid = if ($rawPid -match '^\d+$') { $rawPid } else { $null }
                            $gotProbeUpdate = $true
                        }
                        $pBatch++
                        $probeReadTask = $probeWrap.Proc.StandardOutput.ReadLineAsync()
                    }
                } catch {
                    $probeReadTask = $null
                    $probeEnded = $true
                }
            }

            if (-not $probeWrap -or $probeEnded -or -not $probeReadTask -or $probeWrap.Proc.HasExited) {
                $probeErr = ''
                if ($probeWrap) {
                    $probeErr = Stop-TrackedAdbProc $probeWrap 'ProbePid'
                    $probeWrap = $null
                    $probeReadTask = $null
                }
                $logErr = ''
                if ($logWrap) {
                    $logErr = Stop-TrackedAdbProc $logWrap 'LogcatPid'
                    $logWrap = $null
                    $readTask = $null
                }
                $combinedErr = if ($probeErr) { $probeErr } else { $logErr }
                if (Test-PortExhaustedText $combinedErr) {
                    $adbPortExhausted = $true
                    $stats.NeedsIdleCleanup = $true
                }
                $adbWasOffline = $true
                $stats.AdbOffline = $true
                $retryWaitMs = if ($adbPortExhausted) { 4000 } else { 1500 }
                if (-not $adbOfflineNotified) {
                    if ($adbPortExhausted) {
                        $tw = Get-Bg5037TimeWaitCount
                        Emit-Log ('ADB 端口 5037 连接受限 (TIME_WAIT: ' + $tw.Port5037 + ' / 总计: ' + $tw.Total + ')，暂停 4 秒等待端口释放并清理空闲客户端...')
                    } else {
                        $errLabel = if ($combinedErr) { $combinedErr } else { 'ADB 监听通道已关闭' }
                        Emit-Log ('ADB 连接异常/断开 (' + $errLabel + ')，等待重连...')
                    }
                    $adbOfflineNotified = $true
                    $recoverySw.Restart()
                } elseif ($recoverySw.ElapsedMilliseconds -ge $retryWaitMs) {
                    $recoverySw.Restart()
                    $rec = Try-RecoverAdbConnection
                    if ($rec.Ok) {
                        $adbPortExhausted = $false
                        $probeWrap = Start-PidProbeProc $(if ($currentPid) { $currentPid } else { '' })
                        $probeReadTask = $probeWrap.Proc.StandardOutput.ReadLineAsync()
                    } elseif ($rec.PortExhausted) {
                        $adbPortExhausted = $true
                        $stats.NeedsIdleCleanup = $true
                    }
                }
                continue
            }

            if ($logWrap -and (-not $readTask -or $logWrap.Proc.HasExited)) {
                $lErr = Stop-TrackedAdbProc $logWrap 'LogcatPid'
                $logWrap = $null
                $readTask = $null
                if (Test-PortExhaustedText $lErr) {
                    $stats.NeedsIdleCleanup = $true
                    $logcatWaitMs = 4000
                    $logcatRetrySw.Restart()
                    $tw = Get-Bg5037TimeWaitCount
                    Emit-Log ('logcat 端口 5037 连接受限 (TIME_WAIT: ' + $tw.Port5037 + ' / 总计: ' + $tw.Total + ')，4 秒后自动恢复...')
                } else {
                    $logcatWaitMs = 1000
                    $logcatRetrySw.Restart()
                }
            }

            if (-not $gotProbeUpdate) { continue }

            $justReconnected = $adbWasOffline
            $adbWasOffline = $false
            $adbOfflineNotified = $false
            $stats.AdbOffline = $false

            if ($null -eq $probedPid) {
                if ($justReconnected -and -not $currentPid) {
                    Emit-Log 'ADB 已重连，当前目标应用未运行，等待启动...'
                }
                if ($currentPid) {
                    $missCount++
                    if ($missCount -ge 3) {
                        Emit-Log ('检测到进程已退出 (原 PID: ' + $currentPid + ')，等待应用重启...')
                        $currentPid = $null
                        $stats.CurrentPid = $null
                        $missCount = 0
                        if ($logWrap) {
                            $null = Stop-TrackedAdbProc $logWrap 'LogcatPid'
                            $logWrap = $null
                            $readTask = $null
                        }
                    }
                }
                continue
            }

            $missCount = 0
            if ($probedPid -ne $currentPid) {
                if ($logWrap) {
                    $null = Stop-TrackedAdbProc $logWrap 'LogcatPid'
                    $logWrap = $null
                    $readTask = $null
                }
                $currentPid = $probedPid
                $stats.CurrentPid = $currentPid
                if ($hasCapturedOnce) {
                    $prefix = if ($justReconnected) { 'ADB 已重连并检测到应用新进程 (新 PID: ' } else { '检测到应用重新启动 (新 PID: ' }
                    Emit-Log ($prefix + $currentPid + ')，继续写入原日志文件...')
                } else {
                    Emit-Log ('检测到应用已启动 (PID: ' + $currentPid + ')，开始写入日志...')
                    $hasCapturedOnce = $true
                }
                $logWrap = Start-LogcatProc $currentPid
                $readTask = $logWrap.Proc.StandardOutput.ReadLineAsync()
                $logcatWaitMs = 0
            } elseif (-not $logWrap -and $logcatRetrySw.ElapsedMilliseconds -ge $logcatWaitMs) {
                $msg = if ($justReconnected) {
                    'ADB 已重连，恢复日志抓包 (PID: ' + $currentPid + ')，继续写入原日志文件...'
                } else {
                    '日志连接已恢复 (PID: ' + $currentPid + ')，继续写入原日志文件...'
                }
                Emit-Log $msg
                $logWrap = Start-LogcatProc $currentPid
                $readTask = $logWrap.Proc.StandardOutput.ReadLineAsync()
                $logcatWaitMs = 0
            }
        }
    } finally {
        $null = Stop-TrackedAdbProc $logWrap 'LogcatPid'
        $null = Stop-TrackedAdbProc $probeWrap 'ProbePid'
        try { if ($writer) { $writer.Flush(); $writer.Dispose() } } catch {}
        try { if ($fs) { $fs.Dispose() } } catch {}
    }
}

function Start-BackgroundLogSession {
    param(
        [Parameter(Mandatory = $true)][string]$SessionKey,
        [Parameter(Mandatory = $true)][ValidateSet('AppMonitor', 'Global')][string]$Mode,
        [Parameter(Mandatory = $true)]$Device,
        [string]$Pkg = '',
        [string]$InitialPid = '',
        [Parameter(Mandatory = $true)][string]$LogPath,
        [Parameter(Mandatory = $true)][string]$TabTitle,
        [Parameter(Mandatory = $true)][string]$ActionLabel,
        [Parameter(Mandatory = $true)][string]$TargetLabel
    )

    $adbExe = Get-AdbExePath
    $hwRes = Invoke-Adb -ArgumentList @('-s', $Device.Serial, 'shell', 'getprop', 'ro.serialno') -TimeoutMs 2000
    $hwSerial = if ($hwRes.ExitCode -eq 0 -and $hwRes.Output) { $hwRes.Output.Trim() } else { '' }
    $tabEntry = Ensure-ScriptLogTab -sessionKey $SessionKey -tabTitle $TabTitle

    $stopFlag = [hashtable]::Synchronized(@{ Value = $false })
    $logQueue = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
    $stats = [hashtable]::Synchronized(@{
        Lines            = 0
        CurrentPid       = $InitialPid
        AdbOffline       = $false
        ProbePid         = 0
        LogcatPid        = 0
        NeedsIdleCleanup = $false
    })

    $rs = [runspacefactory]::CreateRunspace()
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($script:BackgroundLogWorkerScript)
    foreach ($arg in @($adbExe, $Device.Serial, $Pkg, $LogPath, $InitialPid, $hwSerial, $Mode, $TabTitle, $stopFlag, $script:closeFlag, $logQueue, $stats)) {
        [void]$ps.AddArgument($arg)
    }
    $async = $ps.BeginInvoke()

    $watchTimer = New-Object System.Windows.Threading.DispatcherTimer
    $watchTimer.Interval = [TimeSpan]::FromMilliseconds(100)
    $watchTimer.Tag = $SessionKey
    if (-not $script:uiTimers) { $script:uiTimers = New-Object System.Collections.ArrayList }
    [void]$script:uiTimers.Add($watchTimer)
    $watchTimer.Add_Tick({
        param($sender, $e)
        $key = [string]$sender.Tag
        $sess = $script:logSessions[$key]
        if (-not $sess) {
            $sender.Stop()
            if ($script:uiTimers) { [void]$script:uiTimers.Remove($sender) }
            return
        }
        if ($sess.Stats -and $sess.Stats.NeedsIdleCleanup) {
            $sess.Stats.NeedsIdleCleanup = $false
            $killed = Clear-IdleAdbClients
            if ($killed -gt 0 -and $sess.LogQueue) {
                $sess.LogQueue.Enqueue('[' + (Get-Date -Format 'HH:mm:ss') + '] 已清理空闲 adb 客户端进程 ' + $killed + ' 个以释放端口资源。')
            }
        }
        Drain-SessionLogQueue $sess
        Update-LogHeaderHint
        if ($sess.Async.IsCompleted) {
            Complete-LogSession -SessionKey $key
        }
    })
    $watchTimer.Start()

    $script:logSessions[$SessionKey] = @{
        SessionKey          = $SessionKey
        Mode                = $Mode
        TabTitle            = $TabTitle
        ActionLabel         = $ActionLabel
        TargetLabel         = $TargetLabel
        LogPath             = $LogPath
        TextBox             = $tabEntry.TextBox
        StopFlag            = $stopFlag
        LogQueue            = $logQueue
        Stats               = $stats
        Runspace            = $rs
        PowerShell          = $ps
        Async               = $async
        Timer               = $watchTimer
        RemoveTabOnComplete = $false
    }

    Set-LogSessionButtonState -sessionKey $SessionKey -targetLabel $TargetLabel -isCapturing $true -logPath $LogPath
    Update-LogHeaderHint
    Log ('已开启' + $ActionLabel + ' [' + $TargetLabel + ']，请在「' + $TabTitle + '」标签页查看状态。')
}

function Start-PresetLogMonitor([int]$PresetIndex, [string]$Pkg) {
    $sessionKey = 'Preset' + $PresetIndex
    if ($script:logSessions.ContainsKey($sessionKey)) {
        Stop-LogSession -SessionKey $sessionKey
        return
    }

    Select-PresetPackage $Pkg
    $dev = Get-CurrentSelectedDevice
    $targetPkg = if ($Pkg) { $Pkg.Trim() } else { '' }
    if (-not $dev -or -not $targetPkg) {
        Log '请确保已选设备和有效包名！'
        return
    }

    $initialPid = Get-AppRunningPid $dev.Serial $targetPkg
    # 无论当前是否已运行，都在拉起/启动抓包前清空旧缓存，避免遗漏重启或启动日志
    Invoke-Adb -ArgumentList @('-s', $dev.Serial, 'logcat', '-c') -TimeoutMs 3000 | Out-Null

    if (-not $initialPid) {
        Log ('应用 ' + $targetPkg + ' 当前未运行，正在打开应用并启动实时抓包监测...')
        if (-not (Start-TargetApp $targetPkg)) {
            Log ('启动应用 ' + $targetPkg + ' 失败，已取消抓包。')
            return
        }
        $initialPid = Get-AppRunningPid $dev.Serial $targetPkg
    }

    $titleCtrl = $window.FindName('TxtPresetTitle' + $PresetIndex)
    $presetTitle = if ($titleCtrl -and $titleCtrl.Text) { $titleCtrl.Text.Trim() } else { $targetPkg }
    $logPath = New-AppLogFileInfo $dev $targetPkg
    Start-BackgroundLogSession -SessionKey $sessionKey -Mode 'AppMonitor' -Device $dev -Pkg $targetPkg -InitialPid ([string]$initialPid) -LogPath $logPath -TabTitle ('抓包 · ' + $presetTitle) -ActionLabel '抓包' -TargetLabel $targetPkg
}

function Start-ToolbarAppLog {
    $sessionKey = 'AppLog'
    if ($script:logSessions.ContainsKey($sessionKey)) {
        Stop-LogSession -SessionKey $sessionKey
        return
    }

    $dev = Get-CurrentSelectedDevice
    $pkg = $txtPackage.Text.Trim()
    if (-not $dev -or -not $pkg) {
        Log '请确保已选设备和有效包名！'
        return
    }

    $pidResult = Get-AppRunningPid $dev.Serial $pkg
    if (-not $pidResult) {
        Log '获取应用PID失败，请确保该应用正在运行！'
        return
    }

    Invoke-Adb -ArgumentList @('-s', $dev.Serial, 'logcat', '-c') -TimeoutMs 3000 | Out-Null
    $logPath = New-AppLogFileInfo $dev $pkg
    Start-BackgroundLogSession -SessionKey $sessionKey -Mode 'AppMonitor' -Device $dev -Pkg $pkg -InitialPid $pidResult -LogPath $logPath -TabTitle ('应用日志 · ' + $pkg) -ActionLabel '应用日志' -TargetLabel $pkg
}

function Start-ToolbarGlobalLog {
    $sessionKey = 'GlobalLog'
    if ($script:logSessions.ContainsKey($sessionKey)) {
        Stop-LogSession -SessionKey $sessionKey
        return
    }

    $dev = Get-CurrentSelectedDevice
    if (-not $dev) {
        Log '请先选择设备！'
        return
    }

    $pkg = $txtPackage.Text.Trim()
    Invoke-Adb -ArgumentList @('-s', $dev.Serial, 'logcat', '-c') -TimeoutMs 3000 | Out-Null
    $logPath = New-AppLogFileInfo $dev $pkg -Global
    Start-BackgroundLogSession -SessionKey $sessionKey -Mode 'Global' -Device $dev -Pkg $pkg -InitialPid '' -LogPath $logPath -TabTitle ('全局日志 · ' + $dev.Model) -ActionLabel '全局日志' -TargetLabel $dev.Model
}

function Invoke-UninstallPackage([string]$TargetPackage = '') {
    $dev = Get-CurrentSelectedDevice
    $pkg = if ($TargetPackage) { $TargetPackage.Trim() } else { $txtPackage.Text.Trim() }
    if (-not $dev -or -not $pkg) { Log '请确保已选设备和有效包名！'; return }
    if (Show-ConfirmDialog -message ('将从设备 ' + $dev.Model + ' 卸载「' + $pkg + '」，应用及其数据将被移除。') -actionText '确认卸载' -owner $window) {
        $ret = Invoke-Adb @('-s', $dev.Serial, 'uninstall', $pkg)
        Log ('卸载应用 [' + $pkg + '] -> ' + $ret.Output)
    }
}

$btnOpenApp.Add_Click({
    Start-TargetApp | Out-Null
})

# ═══ 本地应用安装 (OpenFileDialog 多选 + ADB install) ═══
if ($btnInstallApk) {
    $btnInstallApk.Add_Click({
        $dev = Get-CurrentSelectedDevice
        if (-not $dev) {
            Log '请先选择设备！'
            return
        }

        $ofd = New-Object Microsoft.Win32.OpenFileDialog
        $ofd.Title = '选择要安装到设备的 APK (支持多选)'
        $ofd.Filter = 'Android APK (*.apk)|*.apk|所有文件 (*.*)|*.*'
        $ofd.Multiselect = $true

        if ($ofd.ShowDialog() -eq $true) {
            $files = $ofd.FileNames
            $total = $files.Count
            Log ('开始执行安装任务 (共 ' + $total + ' 个文件)...')

            foreach ($file in $files) {
                $baseName = [System.IO.Path]::GetFileName($file)
                $ext = [System.IO.Path]::GetExtension($file)
                if ($ext -notmatch '(?i)^\.apk$') {
                    Log ('不支持该安装包: ' + $baseName + '。只安装单个 APK，不支持 ' + $(if ($ext) { $ext } else { '该类型' }) + '。')
                    continue
                }
                Log ('正在向设备 [' + $dev.Model + '] 安装: ' + $baseName + ' ...')
                [System.Windows.Forms.Application]::DoEvents()

                $ret = Invoke-Adb @('-s', $dev.Serial, 'install', '-r', '-d', '-t', $file)
                if ($ret.ExitCode -eq 0 -and ($ret.Output -match 'Success')) {
                    Log ('[安装成功] ' + $baseName)
                } else {
                    Log ('[安装反馈] ' + $baseName + ' -> ' + $ret.Output)
                }
            }
            Log '全部安装任务处理完毕。'
            Refresh-ForegroundApp
        }
    })
}

$btnClearApp.Add_Click({
    $dev = Get-CurrentSelectedDevice
    $pkg = $txtPackage.Text.Trim()
    if (-not $dev -or -not $pkg) { Log '请确保已选设备和有效包名！'; return }
    if (-not (Show-ConfirmDialog -message ('清空「' + $pkg + '」的全部应用数据，应用将恢复初始状态。') -actionText '清空数据' -owner $window)) { return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'pm', 'clear', (ConvertTo-ShQuoted $pkg))
    Log ('清空应用数据 -> ' + $ret.Output)
})

$btnKillApp.Add_Click({
    $dev = Get-CurrentSelectedDevice
    $pkg = $txtPackage.Text.Trim()
    if (-not $dev -or -not $pkg) { Log '请确保已选设备和有效包名！'; return }
    if (-not (Show-ConfirmDialog -message ('将强制结束「' + $pkg + '」的进程，应用未保存数据将丢失。') -actionText '结束进程' -owner $window)) { return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'am', 'force-stop', (ConvertTo-ShQuoted $pkg))
    Log ('杀死应用 -> ' + $ret.Output)
})

$btnUninstallApp.Add_Click({
    Invoke-UninstallPackage
})

$presetPackages = @($preset1, $preset2, $preset3, $preset4, $preset5, $preset6)
for ($i = 0; $i -lt $presetPackages.Count; $i++) {
    $pkg = $presetPackages[$i]
    $idx = $i + 1
    $btnUninstall = $window.FindName('BtnPresetUninstall' + $idx)
    $btnSelect    = $window.FindName('BtnPreset' + $idx)
    $txtPkg       = $window.FindName('TxtPresetPkg' + $idx)
    $btnOpen      = $window.FindName('BtnPresetOpen' + $idx)
    $btnLog       = $window.FindName('BtnPresetLog' + $idx)

    if ($txtPkg) { $txtPkg.Text = $pkg }
    if ($btnUninstall) {
        $btnUninstall.Tag = $pkg
        $btnUninstall.ToolTip = '卸载 ' + $pkg
        $btnUninstall.Add_Click({
            param($s, $e)
            Invoke-UninstallPackage $s.Tag
        })
    }
    if ($btnSelect) {
        $btnSelect.Tag = $pkg
        $btnSelect.ToolTip = '填入 ' + $pkg
        $btnSelect.Add_Click({
            param($s, $e)
            Select-PresetPackage $s.Tag
        })
    }
    if ($btnOpen) {
        $btnOpen.Tag = $pkg
        $btnOpen.ToolTip = '切换为 ' + $pkg + ' 并直接打开应用'
        $btnOpen.Add_Click({
            param($s, $e)
            Select-PresetPackage $s.Tag
            Start-TargetApp $s.Tag | Out-Null
        })
    }
    if ($btnLog) {
        $btnLog.Tag = @{ Index = $idx; Pkg = $pkg }
        Set-PresetLogButtonState -presetIndex $idx -pkg $pkg -isCapturing $false
        $btnLog.Add_Click({
            param($s, $e)
            Start-PresetLogMonitor -PresetIndex $s.Tag.Index -Pkg $s.Tag.Pkg
        })
    }
}

$btnOpenFileManager.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log "请先选择设备！"; return }
    Log ("正在打开文件管理器: " + $dev.DisplayName)
    Show-FileManagerWindow $dev
})

$btnStartMirror.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    if ($script:scrcpyPoll -and $script:scrcpyPoll.IsEnabled) {
        Log '镜像窗口正在启动，请稍候。'
        return
    }
    $scrcpy = Get-ScrcpyPath
    if (-not $scrcpy) { Log '未找到 scrcpy 执行文件！'; return }
    Init-ScrcpyEnv
    $title = if ($dev.Model -and $dev.Model -ne 'unknown') { $dev.Model } else { $dev.Serial }
    $launch = Start-ScrcpyWindowProcess -ScrcpyPath $scrcpy -Serial $dev.Serial -WindowTitle $title
    if ($launch.Mode -eq 'pending') {
        Log $launch.Message
    } elseif ($launch.Success) {
        Log ('手机镜像窗口已启动 (设备: ' + $title + ')')
        Log $launch.Message
    } else {
        Log ('启动镜像失败: ' + $launch.Message)
    }
})

function Invoke-ScreenAction([ValidateSet('Off', 'On')][string]$Mode, [switch]$AllDevices) {
    $isTurnOn = ($Mode -eq 'On')
    if ($AllDevices) {
        $devices = Get-Devices
        if ($devices.Count -eq 0) { Log '未检测到已连接的设备！'; return }
        foreach ($d in $devices) {
            $res = if ($isTurnOn) { TurnOn-DeviceScreen $d.Serial } else { TurnOff-DeviceScreen $d.Serial }
            $okText = if ($isTurnOn) { '已点亮屏幕' } else { '已熄屏保持控制' }
            $statusStr = if ($res.Success) { $okText } else { '失败 - ' + $res.Message }
            Log ('[' + $d.Serial + ']: ' + $statusStr)
        }
        return
    }

    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $res = if ($isTurnOn) { TurnOn-DeviceScreen $dev.Serial } else { TurnOff-DeviceScreen $dev.Serial }
    if ($res.Success) {
        $msg = if ($isTurnOn) { '已点亮设备屏幕: ' } else { '已熄灭设备屏幕 (保持调试控制): ' }
        Log ($msg + $dev.DisplayName)
    } else {
        $prefix = if ($isTurnOn) { '亮屏失败: ' } else { '熄屏失败: ' }
        Log ($prefix + $res.Message)
    }
}

$btnTurnOffCurrent.Add_Click({ Invoke-ScreenAction -Mode Off })
$btnTurnOffAll.Add_Click({ Invoke-ScreenAction -Mode Off -AllDevices })
$btnTurnOnCurrent.Add_Click({ Invoke-ScreenAction -Mode On })
$btnTurnOnAll.Add_Click({ Invoke-ScreenAction -Mode On -AllDevices })

function Connect-WirelessTarget([string]$target, [switch]$SelectTarget) {
    Log ('正在连接无线设备 ' + $target + ' ...')
    [System.Windows.Forms.Application]::DoEvents()
    $connectRes = (adb connect $target 2>&1 | Out-String).TrimEnd()
    Log ('连接无线设备 ' + $target + ': ' + $connectRes)
    if ($SelectTarget) {
        Refresh-DeviceList -PreferredSerial $target
    } else {
        Refresh-DeviceList
    }
}

function Invoke-WirelessConnect {
    $dev = Get-CurrentSelectedDevice

    $ip = $txtWirelessIp.Text.Trim()
    $port = $txtWirelessPort.Text.Trim()

    # 支持直接在 IP 输入框粘贴 IP:端口
    if ($ip -match '^(\d{1,3}(?:\.\d{1,3}){3}):(\d{1,5})$') {
        $ip = $matches[1]
        $port = $matches[2]
        $txtWirelessIp.Text = $ip
        $txtWirelessPort.Text = $port
    }

    if (-not $ip) {
        if ($dev) {
            Refresh-WirelessIp $dev
            $ip = $txtWirelessIp.Text.Trim()
            if (-not $ip) {
                Log '未能自动获取设备 IP，请直接在“无线 IP”输入框中填写后重试。'
                return
            }
        } else {
            Log '当前未连接设备，请在“无线 IP”输入框中填写设备 IP（支持 IP:端口）后重试。'
            return
        }
    }

    if (-not (Test-ValidIPv4 $ip)) {
        Log '无线 IP 格式不正确，请输入例如 192.168.1.100 的地址。'
        return
    }

    $portNumber = 0
    if (-not [int]::TryParse($port, [ref]$portNumber) -or $portNumber -lt 1 -or $portNumber -gt 65535) {
        Log '无线调试端口不正确，请输入 1–65535 之间的数字。'
        return
    }

    $target = $ip + ':' + $portNumber
    if (-not $dev) {
        Connect-WirelessTarget -target $target -SelectTarget
        return
    }

    $devEp = Get-WirelessEndpointFromSerial $dev.Serial
    if ($devEp -and $devEp.Ip -ne '127.0.0.1') {
        if ($ip -ne $devEp.Ip -or $portNumber -eq $devEp.Port) {
            Connect-WirelessTarget -target $target -SelectTarget
            return
        }
    } else {
        $devIps = Get-DeviceAllIps $dev.Serial
        $isSameDeviceIp = ($devIps.Count -eq 0) -or ($ip -in $devIps)
        if (-not $isSameDeviceIp) {
            Connect-WirelessTarget -target $target -SelectTarget
            return
        }
    }

    Log ('正在开启设备无线调试端口 ' + $portNumber + ' ...')
    [System.Windows.Forms.Application]::DoEvents()
    $tcpipRes = (adb -s $dev.Serial tcpip $portNumber 2>&1 | Out-String).TrimEnd()
    Log ('设置端口 ' + $portNumber + ': ' + $tcpipRes)
    if ($script:wirelessDelay) { $script:wirelessDelay.Stop() }
    $delay = New-Object System.Windows.Threading.DispatcherTimer
    $delay.Interval = [TimeSpan]::FromSeconds(1)
    $delay.Tag = @{ Target = $target; Select = [bool]$devEp }
    $delay.Add_Tick({
        param($sender, $e)
        $sender.Stop()
        if ($script:isWindowClosing) { return }
        $payload = $sender.Tag
        Connect-WirelessTarget -target $payload.Target -SelectTarget:([bool]$payload.Select)
    })
    $script:wirelessDelay = $delay
    $delay.Start()
}

$btnEnableWireless.Add_Click({
    Invoke-WirelessConnect
})

foreach ($wirelessInput in @($txtWirelessIp, $txtWirelessPort)) {
    if ($wirelessInput) {
        $wirelessInput.Add_KeyDown({
            param($s, $e)
            if ($e.Key -eq [System.Windows.Input.Key]::Enter) {
                Invoke-WirelessConnect
            }
        })
    }
}

$btnEnableFirebase.Add_Click({
    $dev = Get-CurrentSelectedDevice
    $pkg = $txtPackage.Text.Trim()
    if (-not $dev -or -not $pkg) { Log '请确保已选设备和有效包名！'; return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'setprop', 'debug.firebase.analytics.app', (ConvertTo-ShQuoted $pkg))
    Log ('开启 Firebase 调试 -> ' + $ret.Output)
})

$btnDisableFirebase.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'setprop', 'debug.firebase.analytics.app', (ConvertTo-ShQuoted '.none.'))
    Log ('关闭 Firebase 调试 -> ' + $ret.Output)
})

$btnAppLog.Add_Click({
    Start-ToolbarAppLog
})

$btnGlobalLog.Add_Click({
    Start-ToolbarGlobalLog
})

function Resolve-DeviceTimeInput([string]$timeText) {
    $trimmed = if ($timeText) { $timeText.Trim() } else { '' }
    if ($trimmed -match '^([0-9]|[01]\d|2[0-3]):([0-5]\d)$') {
        $hour = $matches[1].PadLeft(2, '0')
        $minute = $matches[2]
        return [pscustomobject]@{
            Hour       = $hour
            Minute     = $minute
            Normalized = ($hour + ':' + $minute)
        }
    }
    return $null
}

$btnSetTodayTime.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $parsedTime = Resolve-DeviceTimeInput $txtDeviceTime.Text
    if (-not $parsedTime) {
        Log '时间格式不正确，请在主窗口使用 HH:mm（小时 0-9 自动补零），例如 14:30 或 9:30。'
        return
    }
    $txtDeviceTime.Text = $parsedTime.Normalized

    $md = (adb -s $dev.Serial shell date +%m%d 2>$null | Out-String).Trim()
    $year = (adb -s $dev.Serial shell date +%Y 2>$null | Out-String).Trim()
    if ($md.Length -ne 4 -or -not $year) { Log '获取设备日期失败。'; return }
    $month = $md.Substring(0,2)
    $day = $md.Substring(2,2)

    $res = Set-DeviceTime -serial $dev.Serial -year $year -month $month -day $day -hour $parsedTime.Hour -minute $parsedTime.Minute
    Log $res.Message
})

$btnSetFullTime.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $dateText = $txtDeviceDate.Text.Trim()
    $parsedTime = Resolve-DeviceTimeInput $txtDeviceTime.Text
    if ($dateText -notmatch '^\d{4}-\d{2}-\d{2}$' -or -not $parsedTime) {
        Log '日期或时间格式不正确，请使用 YYYY-MM-DD 与 HH:mm（小时 0-9 自动补零）格式。'
        return
    }
    $txtDeviceTime.Text = $parsedTime.Normalized

    try {
        $dt = [DateTime]::ParseExact(($dateText + ' ' + $parsedTime.Normalized), 'yyyy-MM-dd HH:mm', [System.Globalization.CultureInfo]::InvariantCulture)
    } catch {
        Log '日期无效，请检查月份、日期与时间后重试。'
        return
    }

    $res = Set-DeviceTime -serial $dev.Serial -year $dt.ToString('yyyy') -month $dt.ToString('MM') -day $dt.ToString('dd') -hour $dt.ToString('HH') -minute $dt.ToString('mm')
    Log $res.Message
})

function Restore-AutoTime([string]$serial) {
    $failed = New-Object System.Collections.Generic.List[string]
    foreach ($step in @(
        @('shell', 'settings', 'put', 'global', 'auto_time', '1'),
        @('shell', 'settings', 'put', 'global', 'auto_time_zone', '1'),
        @('shell', 'cmd', 'time_detector', 'set_auto_detection_enabled', 'true')
    )) {
        $ret = Invoke-Adb (@('-s', $serial) + $step)
        if ($ret.ExitCode -ne 0) { $failed.Add((($step -join ' ') + ' ' + $ret.Output).Trim()) }
    }

    Invoke-Adb @('-s', $serial, 'shell', 'cmd', 'time_detector', 'clear_system_clock_network_time') | Out-Null
    Invoke-Adb @('-s', $serial, 'shell', 'cmd', 'time_detector', 'clear_network_time') | Out-Null

    try {
        $uptimeStr = (adb -s $serial shell "cat /proc/uptime" 2>$null | Out-String).Trim()
        if ($uptimeStr) {
            $uptimeSec = $uptimeStr.Split(' ')[0]
            $elapsedMillis = [int64]([double]$uptimeSec * 1000)
            $nowEpochMs = [int64](([DateTimeOffset]::UtcNow).ToUnixTimeMilliseconds())
            Invoke-Adb @('-s', $serial, 'shell', "cmd time_detector suggest_network_time --elapsed_realtime $elapsedMillis --unix_epoch_time $nowEpochMs --uncertainty_millis 10") | Out-Null
        }
    } catch {}

    Start-Sleep -Milliseconds 600
    $curDate = (adb -s $serial shell date 2>$null | Out-String).Trim()
    if ($failed.Count -gt 0 -or -not $curDate) {
        $detail = if ($failed.Count -gt 0) { $failed -join ' | ' } else { '未能读回设备时间' }
        return @{ Success = $false; Message = "恢复自动时间失败: $detail" }
    }
    return @{ Success = $true; Message = "已成功校准恢复为网络真实时间，并开启系统自动确定时间！`r`n当前设备时间: $curDate" }
}

$btnRestoreAutoTime.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $res = Restore-AutoTime $dev.Serial
    Log $res.Message
})

$btnOpenPlayStore.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'monkey', '-p', (ConvertTo-ShQuoted $playStorePackage), '-c', 'android.intent.category.LAUNCHER', '1')
    Log ('打开 Play Store -> ' + $ret.Output)
})

$btnClearPlayCache.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'pm', 'trim-caches', '16G')
    if ($ret.ExitCode -eq 0) {
        Log '清除 Play Store 缓存成功。'
    } else {
        $rm = 'rm -rf /data/data/com.android.vending/cache/* /data/user/0/com.android.vending/cache/* /cache/*com.android.vending*'
        $ret2 = Invoke-Adb @('-s', $dev.Serial, 'shell', ('su -c ' + (ConvertTo-ShQuoted $rm)))
        Log ('su 清除 Play Store 缓存 -> ' + $ret2.Output)
    }
})

$btnClearPlayData.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }
    if (-not (Show-ConfirmDialog -message '将清除 Play Store 全部应用数据，需重新登录 Google 账号。' -actionText '清除数据' -owner $window)) { return }
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'pm', 'clear', (ConvertTo-ShQuoted $playStorePackage))
    Log ('清除 Play Store 应用数据 -> ' + $ret.Output)
})

$script:KnownWebTldSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
    # 常见通用顶级域与新顶级域
    'com', 'cn', 'net', 'org', 'edu', 'gov', 'mil', 'int', 'info', 'biz', 'name', 'pro', 'mobi', 'tel', 'asia', 'jobs', 'travel', 'coop', 'aero', 'museum',
    'xyz', 'top', 'vip', 'club', 'shop', 'store', 'site', 'online', 'website', 'web', 'tech', 'app', 'dev', 'ai', 'io', 'me', 'co', 'tv', 'cc',
    'icu', 'cloud', 'live', 'wiki', 'blog', 'news', 'media', 'link', 'click', 'fun', 'work', 'ltd', 'inc', 'llc', 'wang', 'xin', 'ren', 'kim',
    'space', 'zone', 'world', 'life', 'team', 'group', 'studio', 'design', 'art', 'game', 'games', 'play', 'video', 'music', 'photo', 'pics',
    'social', 'chat', 'forum', 'community', 'support', 'help', 'center', 'service', 'services', 'solutions', 'systems', 'network', 'digital',
    'data', 'code', 'software', 'tools', 'host', 'hosting', 'server', 'email', 'mail', 'box', 'pub', 'run', 'one', 'plus', 'red', 'blue', 'ink',
    'company', 'agency', 'market', 'trade', 'sale', 'deals', 'buy', 'pay', 'money', 'cash', 'bank', 'finance', 'health', 'care', 'fit',
    'home', 'house', 'land', 'city', 'town', 'place', 'guide', 'direct', 'express', 'go', 'today', 'now', 'show', 'press', 'review', 'tips',
    'best', 'cool', 'win', 'lol', 'bid', 'date', 'download', 'faith', 'loan', 'party', 'science', 'stream', 'webcam', 'bar', 'cafe', 'coffee',
    'gold', 'guru', 'hotel', 'law', 'love', 'pet', 'promo', 'rest', 'school', 'style', 'taxi', 'tours', 'watch', 'works', 'academy', 'audio',
    'auto', 'beauty', 'build', 'cam', 'car', 'cars', 'cheap', 'clinic', 'coach', 'codes', 'college', 'cooking', 'coupons', 'courses', 'dance',
    'delivery', 'doctor', 'domains', 'earth', 'education', 'energy', 'estate', 'events', 'expert', 'family', 'fans', 'farm', 'fashion', 'film',
    'fitness', 'flowers', 'food', 'football', 'foundation', 'fyi', 'gallery', 'garden', 'gift', 'gifts', 'glass', 'global', 'golf', 'graphics',
    'green', 'holiday', 'homes', 'hospital', 'industries', 'institute', 'international', 'investments', 'jewelry', 'kitchen', 'lawyer', 'legal',
    'lighting', 'limited', 'luxury', 'marketing', 'menu', 'moda', 'mortgage', 'movie', 'ninja', 'partners', 'parts', 'photography', 'photos',
    'pictures', 'pizza', 'poker', 'properties', 'property', 'racing', 'realty', 'recipes', 'rentals', 'repair', 'report', 'republican',
    'reviews', 'rip', 'rocks', 'rodeo', 'sarl', 'security', 'shoes', 'singles', 'ski', 'solar', 'soy', 'supplies', 'supply', 'surgery', 'tax',
    'technology', 'tennis', 'theater', 'tickets', 'tienda', 'tires', 'toys', 'training', 'university', 'vacations', 'vegas', 'ventures',
    'vet', 'viajes', 'villas', 'vin', 'vision', 'vodka', 'vote', 'voto', 'voyage', 'wedding', 'wine', 'wtf', 'yoga',
    # 常用国家与地区顶级域（及短链域名常见后缀）
    'hk', 'tw', 'mo', 'jp', 'kr', 'sg', 'us', 'uk', 'de', 'fr', 'ca', 'au', 'eu', 'ru', 'nl', 'ch', 'se', 'no', 'fi', 'dk', 'es', 'it', 'pt',
    'br', 'mx', 'ar', 'cl', 'in', 'id', 'th', 'vn', 'my', 'ph', 'pk', 'bd', 'ae', 'sa', 'tr', 'il', 'za', 'nz', 'ua', 'by', 'kz', 'uz',
    'la', 'ws', 'bz', 'nu', 'fm', 'am', 'im', 'gg', 'ly', 'to', 'so', 'sx', 'vc', 'cx', 'gs', 'ac', 'pw', 'su', 're', 'tk', 'ml', 'ga', 'cf', 'gq',
    'be', 'at', 'cz', 'gr', 'hu', 'ie', 'is', 'lu', 'lv', 'lt', 'ee', 'ro', 'bg', 'hr', 'si', 'sk', 'eg', 'ma', 'ng', 'ke', 'pe', 'ec', 'uy'
), [System.StringComparer]::OrdinalIgnoreCase)

$script:BarePackageExclusionTlds = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
    'com', 'cn', 'net', 'org', 'edu', 'gov', 'hk', 'tw', 'jp', 'kr', 'uk', 'us', 'de', 'fr', 'au', 'ca', 'sg', 'eu', 'ru', 'xyz', 'top', 'cc', 'tv', 'me', 'co', 'info', 'biz'
), [System.StringComparer]::OrdinalIgnoreCase)

function Test-BareClipboardUrl([string]$candidate) {
    if (-not $candidate -or $candidate -match '\s') { return $false }

    # 1. localhost(:port)(/...)
    if ($candidate -match '^localhost(?::(?<port>\d{1,5}))?(?:[/?#]\S*)?$') {
        if ($matches['port']) {
            $p = 0
            return ([int]::TryParse($matches['port'], [ref]$p) -and $p -ge 1 -and $p -le 65535)
        }
        return $true
    }

    # 2. IPv4 需带端口或路径（避免把纯设备局域网 IP 当成网页打开）
    if ($candidate -match '^(?<ip>\d{1,3}(?:\.\d{1,3}){3})(?::(?<port>\d{1,5})(?:[/?#]\S*)?|[/?#]\S*)$') {
        if (-not (Test-ValidIPv4 $matches['ip'])) { return $false }
        if ($matches['port']) {
            $p = 0
            return ([int]::TryParse($matches['port'], [ref]$p) -and $p -ge 1 -and $p -le 65535)
        }
        return $true
    }

    # 3. 域名格式（www. 开头或匹配已知网站后缀）
    if ($candidate -notmatch '^(?<host>(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,24})(?::(?<port>\d{1,5}))?(?<rest>[/?#]\S*)?$') {
        return $false
    }
    if ($matches['port']) {
        $p = 0
        if (-not [int]::TryParse($matches['port'], [ref]$p) -or $p -lt 1 -or $p -gt 65535) { return $false }
    }

    $hostName = $matches['host']
    $labels = $hostName.Split('.')
    $tld = $labels[-1]
    $hasPortOrPath = [bool]($matches['port'] -or $matches['rest'])

    if ($labels[0] -ieq 'www') { return $true }
    if (-not $script:KnownWebTldSet.Contains($tld)) { return $false }

    # 防止无协议无路径的安卓包名（如 com.example.app / org.foo.pro）被误判为网页链接
    if (-not $hasPortOrPath -and $labels.Count -ge 3 -and ($labels[0] -iin @('com', 'org', 'net', 'android', 'androidx', 'java', 'javax', 'kotlin', 'io'))) {
        if (-not $script:BarePackageExclusionTlds.Contains($tld)) { return $false }
    }

    return $true
}

function Resolve-BrowserUrlFromText([string]$rawText, [switch]$RequireExplicitLink) {
    $candidate = if ($rawText) { $rawText.Trim() } else { '' }
    if (-not $candidate -or $candidate -eq 'https://' -or $candidate -eq 'http://') {
        return $null
    }
    if ($RequireExplicitLink) {
        if ($candidate -match '\s') { return $null }
        if ($candidate -notmatch '^https?://[^\s]+$') {
            if (-not (Test-BareClipboardUrl $candidate)) {
                return $null
            }
            $candidate = 'https://' + $candidate
        }
    } elseif ($candidate -notmatch '^[a-zA-Z][a-zA-Z0-9+.-]*://') {
        $candidate = 'https://' + $candidate
    }

    $uri = $null
    if (-not [System.Uri]::TryCreate($candidate, [System.UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -notin @('http', 'https') -or -not $uri.Host) {
        return $null
    }
    return $uri.AbsoluteUri
}

$btnOpenBrowserUrl.Add_Click({
    $dev = Get-CurrentSelectedDevice
    if (-not $dev) { Log '请先选择设备！'; return }

    $rawInput = $txtBrowserUrl.Text.Trim()
    $fromClipboard = (-not $rawInput -or $rawInput -eq 'https://' -or $rawInput -eq 'http://')
    if ($fromClipboard) {
        $clipText = ''
        try {
            if ([System.Windows.Clipboard]::ContainsText()) {
                $clipText = [System.Windows.Clipboard]::GetText()
            }
        } catch {}
        if (-not $clipText -or -not $clipText.Trim()) {
            Log '请先在主窗口“网页链接”输入框中填写网址，或先复制网页链接。'
            return
        }
        $resolvedUrl = Resolve-BrowserUrlFromText $clipText -RequireExplicitLink
        if (-not $resolvedUrl) {
            Log '网页链接输入框为空，且剪贴板内容不是有效的网页链接。'
            return
        }
        $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'am', 'start', '-a', 'android.intent.action.VIEW', '-d', (ConvertTo-ShQuoted $resolvedUrl))
        Log ('从剪贴板打开链接 (' + $resolvedUrl + ') -> ' + $ret.Output)
        return
    }

    $resolvedUrl = Resolve-BrowserUrlFromText $rawInput
    if (-not $resolvedUrl) {
        Log '网址格式不正确，目前支持 http 与 https 链接。'
        return
    }
    $txtBrowserUrl.Text = $resolvedUrl
    $ret = Invoke-Adb @('-s', $dev.Serial, 'shell', 'am', 'start', '-a', 'android.intent.action.VIEW', '-d', (ConvertTo-ShQuoted $resolvedUrl))
    Log ('浏览器打开链接 -> ' + $ret.Output)
})

# ═══ 双主题调色板：默认浅色工业风，可切换深色 ═══
$script:CurrentTheme = 'light'
$script:ThemePalette = @{
    dark = @{
        BrushWindowBg       = '#111410'
        BrushPanelBg        = '#191D18'
        BrushPanelHeaderBg  = '#1E231D'
        BrushInputBg        = '#22281F'
        BrushInputHoverBg   = '#2A3127'
        BrushDropdownBg     = '#1D221C'
        BrushBorderSoft     = '#323A2F'
        BrushBorderStrong   = '#4A5645'
        BrushTextPrimary    = '#ECEFE7'
        BrushTextSecondary  = '#B2BAAC'
        BrushTextMuted      = '#899381'
        BrushBtnBg          = '#22281F'
        BrushBtnHoverBg     = '#2A3127'
        BrushSignal         = '#D16A3C'
        BrushSignalHover    = '#E07B4D'
        BrushSignalText     = '#17130F'
        BrushGoBg           = '#2F7D57'
        BrushGoHover        = '#3B9167'
        BrushDangerBg       = '#D36B63'
        BrushDangerHover    = '#B94B45'
        BrushItemHoverBg    = '#38271E'
        BrushItemHoverText  = '#F0A17D'
        BrushItemSelectedBg = '#463024'
        BrushItemSelectedText = '#F0A17D'
        BrushTerminalBg     = '#0D100C'
        BrushTerminalText   = '#DCE3D6'
    }
    light = @{
        BrushWindowBg       = '#F2F3EF'
        BrushPanelBg        = '#FBFCF9'
        BrushPanelHeaderBg  = '#F5F6F2'
        BrushInputBg        = '#FDFEFB'
        BrushInputHoverBg   = '#F0F2EC'
        BrushDropdownBg     = '#FDFEFB'
        BrushBorderSoft     = '#D8DDD4'
        BrushBorderStrong   = '#B8C1B4'
        BrushTextPrimary    = '#20261F'
        BrushTextSecondary  = '#4E5A4C'
        BrushTextMuted      = '#6E786A'
        BrushBtnBg          = '#F4F6F1'
        BrushBtnHoverBg     = '#E9EDE5'
        BrushSignal         = '#B84A24'
        BrushSignalHover    = '#963B1C'
        BrushSignalText     = '#FFFDF8'
        BrushGoBg           = '#276A4D'
        BrushGoHover        = '#1E563D'
        BrushDangerBg       = '#A63B36'
        BrushDangerHover    = '#87302C'
        BrushItemHoverBg    = '#F6E8DF'
        BrushItemHoverText  = '#8E371B'
        BrushItemSelectedBg = '#EFDCCF'
        BrushItemSelectedText = '#853316'
        BrushTerminalBg     = '#20261F'
        BrushTerminalText   = '#E6EADF'
    }
}

function Apply-AppTheme([string]$themeName) {
    $script:CurrentTheme = $themeName
    $isDark = ($themeName -eq 'dark')
    $palette = $script:ThemePalette[$themeName]

    foreach ($key in $palette.Keys) {
        $c = [System.Windows.Media.ColorConverter]::ConvertFromString($palette[$key])
        $brush = New-Object System.Windows.Media.SolidColorBrush($c)
        $brush.Freeze()
        $window.Resources.Remove($key)
        $window.Resources.Add($key, $brush)
    }

    $txtThemeBtn = $window.FindName('TxtThemeBtn')
    $icoThemePath = $window.FindName('IcoThemePath')
    if ($txtThemeBtn) {
        if ($isDark) {
            $txtThemeBtn.Text = '浅色模式'
        } else {
            $txtThemeBtn.Text = '深色模式'
        }
    }
    if ($icoThemePath) {
        if ($isDark) {
            $icoThemePath.Data = [System.Windows.Media.Geometry]::Parse('M12 2v2 M12 20v2 M4.93 4.93l1.41 1.41 M17.66 17.66l1.41 1.41 M2 12h2 M20 12h2 M6.34 17.66l-1.41 1.41 M19.07 4.93l-1.41 1.41 M12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10z')
        } else {
            $icoThemePath.Data = [System.Windows.Media.Geometry]::Parse('M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z')
        }
    }

    try {
        $helper = New-Object System.Windows.Interop.WindowInteropHelper($window)
        if ([bool]([System.Type]::GetType('DwmThemeCustom'))) {
            [DwmThemeCustom]::SetTheme($helper.Handle, $isDark)
        } elseif ([bool]([System.Type]::GetType('DwmTheme'))) {
            if ($isDark) { [DwmTheme]::EnableDark($helper.Handle) }
        }
    } catch {}
}

$btnToggleTheme = $window.FindName('BtnToggleTheme')
if ($btnToggleTheme) {
    $btnToggleTheme.Add_Click({
        $next = 'light'
        $label = '浅色模式 (Light)'
        if ($script:CurrentTheme -ne 'dark') {
            $next = 'dark'
            $label = '深色模式 (Dark)'
        }
        Apply-AppTheme $next
        Log ('已切换界面主题为: ' + $label)
    })
}

# 初始化加载
if (Test-IsProcessElevated) {
    Log '当前工具以管理员权限运行；镜像窗口将自动通过标准桌面权限启动，以保留 APK 拖放安装。'
}
Ensure-AdbServerReady
$twStart = Get-TimeWaitStats
if ($twStart.Adb5037TimeWait -gt 200) {
    Log ('[端口状态] 当前检测到 ' + $twStart.Adb5037TimeWait + ' 个 5037 端口 TIME_WAIT 连接（总 TIME_WAIT: ' + $twStart.TotalTimeWait + '），已启用长连接监听模式保护端口池。')
}
Refresh-DeviceList
Start-DeviceMonitor
$window.ShowDialog() | Out-Null
