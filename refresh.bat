@echo off
setlocal
chcp 936 >nul
cd /d "%~dp0"

rem ================== 配置区 ==================
rem 电视的局域网 IP (电视: 设置 - 网络 - 当前连接)
set "TV_IP=192.168.1.100"
rem ============================================

set "GITEXE=C:\Program Files\Git\cmd\git.exe"
if not exist "%GITEXE%" set "GITEXE=git"

echo ============================================================
echo   TVBox 源刷新
echo ============================================================

rem ---------------- 1. 本地检测 ----------------
echo.
echo [1/3] 本地检测源 (本机网络, 结果最准) ...
echo.
where python >nul 2>nul
if errorlevel 1 goto :no_python
python check.py
if errorlevel 1 goto :check_fail

rem ---------------- 2. 推 GitHub ----------------
echo.
echo [2/3] 提交并推送到 GitHub ...
"%GITEXE%" add repo.json config.json .github 2>nul
"%GITEXE%" diff --cached --quiet
if errorlevel 1 (
    "%GITEXE%" commit -m "auto: local refresh" >nul
    echo     [OK] 已提交
) else (
    echo     repo.json 无变化, 跳过提交
)
rem 先同步云端(避免 CI 抢先提交导致 rejected), 冲突时保留本地
"%GITEXE%" fetch origin >nul 2>nul
"%GITEXE%" merge -X ours --no-edit origin/main >nul 2>nul
"%GITEXE%" push
if errorlevel 1 (
    echo.
    echo     [失败] push 未成功, 检查网络或 GitHub 凭证
    echo            本地 repo.json 已生成, 电视端本地路径仍可用
    goto :adb_step
)
echo     [OK] 已推送到 GitHub

:adb_step
rem ---------------- 3. 推电视 ----------------
echo.
echo [3/3] 推送到电视 %TV_IP% ...
where adb >nul 2>nul
if errorlevel 1 goto :no_adb
adb connect %TV_IP%:5555
adb shell mkdir -p /sdcard/Download/tvbox
adb push config.json /sdcard/Download/tvbox/config.json
adb push repo.json   /sdcard/Download/tvbox/repo.json
if errorlevel 1 (
    echo     [注意] adb 推送失败: 电视 ADB 是否开启? 是否同局域网?
) else (
    echo     [OK] 已推到 /sdcard/Download/tvbox/
)
goto :done

:no_python
echo [错误] 没找到 python, 先装 Python 3 并勾选 Add to PATH
goto :done

:check_fail
echo [错误] check.py 执行失败
goto :done

:no_adb
echo     [跳过] 没安装 adb, 手动把 config.json + repo.json 拷到电视

:done
echo.
echo ============================================================
echo   完成. 电视端配置地址:
echo   file:///sdcard/Download/tvbox/config.json
echo ============================================================
pause
