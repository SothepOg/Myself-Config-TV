@echo off
setlocal
cd /d "%~dp0"

rem ============ 配置区: 改成你电视的局域网 IP ============
set "TV_IP=192.168.1.100"
rem ======================================================

set "GITEXE=C:\Program Files\Git\cmd\git.exe"
if not exist "%GITEXE%" set "GITEXE=git"

echo.
echo [1/3] 检测源 (本机网络, 结果最准) ...
where python >nul 2>nul
if errorlevel 1 goto :no_python
python check.py
if errorlevel 1 goto :check_fail

echo.
echo [2/3] 同步到 GitHub ...
"%GITEXE%" rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 goto :no_git_repo
"%GITEXE%" add repo.json
"%GITEXE%" commit -m "refresh" >nul 2>nul
"%GITEXE%" push
if errorlevel 1 echo     [跳过] push 失败(哈希算法或凭证问题), 本地结果仍然可用
goto :adb_step

:no_git_repo
echo     [跳过] 当前目录不是 git 仓库

:adb_step
echo.
echo [3/3] 推送到电视 %TV_IP% ...
where adb >nul 2>nul
if errorlevel 1 goto :no_adb
adb connect %TV_IP%:5555
adb shell mkdir -p /sdcard/tvbox
adb push config.json /sdcard/tvbox/config.json
adb push repo.json /sdcard/tvbox/repo.json
if errorlevel 1 echo     [注意] adb 推送失败: 检查电视 ADB 是否开启 / 是否同一局域网
goto :done

:no_python
echo [错误] 没找到 python, 请先安装 Python 3 并勾选 Add to PATH
goto :done

:check_fail
echo [错误] 检测全部失败, 检查网络或更新 check.py 里的 SEEDS
goto :done

:no_adb
echo     [跳过] 没找到 adb, 手动把 config.json 和 repo.json 拷到电视 /sdcard/tvbox/

:done
echo.
echo 完成. 电视端: TVBox 设置 - 配置地址 - file:///sdcard/tvbox/config.json
pause
