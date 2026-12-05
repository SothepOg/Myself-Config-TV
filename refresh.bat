@echo off
setlocal
chcp 936 >nul
cd /d "%~dp0"

set "GITEXE=C:\Program Files\Git\cmd\git.exe"
if not exist "%GITEXE%" set "GITEXE=git"

echo ============================================================
echo   TVBox 源刷新
echo   电视端只填远端配置地址, 本脚本只负责把源列表更新到 GitHub
echo ============================================================

rem ---------------- 1. 本地检测 ----------------
echo.
echo [1/2] 本地检测源 (本机网络, 结果最准) ...
echo.
where python >nul 2>nul
if errorlevel 1 goto :no_python
python check.py
if errorlevel 1 goto :check_fail

rem ---------------- 2. 推 GitHub ----------------
echo.
echo [2/2] 提交并推送到 GitHub ...
"%GITEXE%" add repo.json config.json 2>nul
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
    echo            本地 repo.json 已生成, 但没有推到云端
    goto :done
)
echo     [OK] 已推送到 GitHub

:done
echo.
echo ============================================================
echo   完成.
echo   电视端配置地址 (填到壳的 设置 - 配置地址):
echo   https://cdn.jsdelivr.net/gh/SothepOg/Myself-Config-TV@main/config.json
echo ============================================================
pause

:no_python
echo [错误] 没找到 python, 先装 Python 3 并勾选 Add to PATH
echo.
pause
exit /b 1

:check_fail
echo [错误] check.py 执行失败
echo.
pause
exit /b 1
