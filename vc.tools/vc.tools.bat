@echo off
setlocal
set "VC_TOOLS_SELF=%~f0"
set "VC_TOOLS_DIR=%~dp0"
set "VC_TOOLS_ARGS=%*"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:VC_TOOLS_SELF); $i=$s.IndexOf('::' + '#PS'); if ($i -lt 0) { exit 1 }; Invoke-Expression ($s.Substring($i + 5))"
set "VC_TOOLS_RC=%ERRORLEVEL%"
exit /b %VC_TOOLS_RC%

::#PS
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent ($env:VC_TOOLS_DIR.TrimEnd('\'))
$releaseDir = Join-Path $repoRoot 'flutter\build\windows\x64\runner\Release'
$defaultInstallDir = 'C:\Program Files\RustDesk'
$menuItems = @('构建windows版', '构建windows版并更新本机安装版', '退出')

function Get-InstallDir {
    try {
        $reg = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\RustDesk' -ErrorAction Stop
        if ($reg.InstallLocation -and (Test-Path (Join-Path $reg.InstallLocation 'RustDesk.exe'))) {
            return $reg.InstallLocation
        }
    } catch { }
    return $defaultInstallDir
}

function Invoke-FlutterBuild {
    if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
        Write-Host '未找到 flutter 命令，请把 Flutter SDK 的 bin 目录加入 PATH。' -ForegroundColor Red
        return $false
    }
    Push-Location (Join-Path $repoRoot 'flutter')
    try {
        & cmd.exe /c 'flutter build windows --release --no-pub' | Out-Host
        return ($LASTEXITCODE -eq 0)
    } finally {
        Pop-Location
    }
}

function Invoke-UpdateInstall {
    $installDir = Get-InstallDir
    if (-not (Test-Path (Join-Path $installDir 'RustDesk.exe'))) {
        Write-Host "未找到已安装的 RustDesk：$installDir" -ForegroundColor Red
        return $false
    }
    if (-not (Test-Path (Join-Path $releaseDir 'RustDesk.exe'))) {
        Write-Host "未找到构建产物：$releaseDir" -ForegroundColor Red
        return $false
    }
    $log = Join-Path $env:TEMP 'vc_tools_update.log'
    Remove-Item $log -ErrorAction SilentlyContinue
    $updateCode = @'
$ErrorActionPreference = 'Stop'
$log = Join-Path $env:TEMP 'vc_tools_update.log'
function Log([string]$m) { "$(Get-Date -Format 'HH:mm:ss') $m" | Out-File -FilePath $log -Append -Encoding utf8 }
try {
    Log '停止 RustDesk 服务'
    Stop-Service -Name RustDesk -Force -ErrorAction SilentlyContinue
    Log '结束 RustDesk 进程'
    Get-Process -Name RustDesk -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Log '复制更新文件'
    & robocopy '__SRC__' '__DST__' /E /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-File -FilePath $log -Append -Encoding utf8
    if ($LASTEXITCODE -ge 8) { throw "robocopy 失败，退出码 $LASTEXITCODE" }
    Log '启动 RustDesk 服务'
    Start-Service -Name RustDesk
    Start-Sleep -Seconds 1
    Log "服务状态：$((Get-Service RustDesk).Status)"
    Log '完成'
    exit 0
} catch {
    Log "错误：$_"
    exit 1
}
'@
    $updateCode = $updateCode.Replace('__SRC__', $releaseDir.Replace("'", "''")).Replace('__DST__', $installDir.Replace("'", "''"))
    $updateScript = Join-Path $env:TEMP 'vc_tools_update_install.ps1'
    Set-Content -Path $updateScript -Value $updateCode -Encoding UTF8
    Write-Host '正在请求管理员权限更新安装版（如弹出 UAC 请确认）...' -ForegroundColor Yellow
    $code = 1
    try {
        $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$updateScript -PassThru -Wait
        $code = $p.ExitCode
    } catch {
        Write-Host "提权被取消：$_" -ForegroundColor Red
    }
    Remove-Item $updateScript -ErrorAction SilentlyContinue
    if (Test-Path $log) { Get-Content $log | ForEach-Object { Write-Host "  $_" } }
    return ($code -eq 0)
}

function Start-RustDeskGui {
    $exe = Join-Path (Get-InstallDir) 'RustDesk.exe'
    if (Test-Path $exe) {
        Start-Process -FilePath $exe
        return $true
    }
    return $false
}

function Show-Menu {
    param([int]$Selected)
    try { [Console]::CursorVisible = $false } catch { }
    while ($true) {
        [Console]::Clear()
        Write-Host ''
        Write-Host '  vc.tools - RustDesk 构建工具' -ForegroundColor Cyan
        Write-Host '  -----------------------------' -ForegroundColor DarkCyan
        Write-Host ''
        for ($i = 0; $i -lt $menuItems.Count; $i++) {
            if ($i -eq $Selected) {
                Write-Host ("  > " + $menuItems[$i]) -ForegroundColor Black -BackgroundColor Cyan
            } else {
                Write-Host ("    " + $menuItems[$i])
            }
        }
        Write-Host ''
        Write-Host '  上下方向键移动，Enter 确认，Esc 退出' -ForegroundColor DarkGray
        $key = [Console]::ReadKey($true)
        switch ($key.Key.ToString()) {
            'UpArrow' { $Selected = ($Selected - 1 + $menuItems.Count) % $menuItems.Count }
            'DownArrow' { $Selected = ($Selected + 1) % $menuItems.Count }
            'Enter' {
                [Console]::CursorVisible = $true
                return $Selected
            }
            'Escape' {
                [Console]::CursorVisible = $true
                return ($menuItems.Count - 1)
            }
            'D1' {
                [Console]::CursorVisible = $true
                return 0
            }
            'D2' {
                [Console]::CursorVisible = $true
                return 1
            }
        }
    }
}

function Invoke-MenuAction {
    param([int]$Choice)
    [Console]::Clear()
    if ($Choice -eq 0) {
        Write-Host '=== 构建windows版 ===' -ForegroundColor Cyan
        Write-Host ''
        $ok = Invoke-FlutterBuild
        Write-Host ''
        if ($ok) {
            Write-Host '构建成功。' -ForegroundColor Green
            Write-Host "产物目录：$releaseDir"
        } else {
            Write-Host '构建失败。' -ForegroundColor Red
        }
        return
    }
    Write-Host '=== 构建windows版并更新本机安装版 ===' -ForegroundColor Cyan
    Write-Host ''
    $ok = Invoke-FlutterBuild
    if (-not $ok) {
        Write-Host ''
        Write-Host '构建失败，跳过更新。' -ForegroundColor Red
        return
    }
    Write-Host ''
    Write-Host '构建成功，开始更新本机安装版...' -ForegroundColor Green
    $updated = Invoke-UpdateInstall
    if ($updated) {
        $started = Start-RustDeskGui
        Write-Host ''
        if ($started) {
            Write-Host '更新完成，已启动 RustDesk。' -ForegroundColor Green
        } else {
            Write-Host '更新完成（请手动启动 RustDesk）。' -ForegroundColor Yellow
        }
    } else {
        Write-Host ''
        Write-Host '更新失败。' -ForegroundColor Red
    }
}

$cliArgs = ''
if ($env:VC_TOOLS_ARGS) { $cliArgs = $env:VC_TOOLS_ARGS.Trim() }
if ($cliArgs -eq 'build') {
    if (Invoke-FlutterBuild) { exit 0 } else { exit 1 }
}
if ($cliArgs -eq 'update') {
    if (-not (Invoke-FlutterBuild)) { exit 1 }
    if (-not (Invoke-UpdateInstall)) { exit 1 }
    Start-RustDeskGui | Out-Null
    exit 0
}

if ([Console]::IsInputRedirected) {
    Write-Host '交互菜单需要在控制台窗口中运行（也可使用参数：build / update）。' -ForegroundColor Yellow
    exit 1
}

$selected = 0
while ($true) {
    $choice = Show-Menu -Selected $selected
    if ($choice -ge ($menuItems.Count - 1)) { break }
    $selected = $choice
    Invoke-MenuAction -Choice $choice
    Write-Host ''
    Write-Host '按任意键返回菜单...' -ForegroundColor DarkGray
    [Console]::ReadKey($true) | Out-Null
}
[Console]::CursorVisible = $true
