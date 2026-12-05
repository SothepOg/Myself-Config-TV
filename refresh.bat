@echo off
chcp 65001 >nul
cd /d "%~dp0"

rem ============================================================
rem  一键刷新: 本地检测 -> 提交 GitHub -> 推到电视
rem  改下面一处: TV_IP 换成你电视的局域网 IP
rem ============================================================
set TV_IP=192.168.1.100

echo.
echo [1/3] 检测源 (本机网络, 结果最准)...
python check.py
if errorlevel 1 (
    echo 检测全部失败, 检查网络或更新 check.py 里的 SEEDS
    pause
    exit /b 1
)

echo.
echo [2/3] 提交到 GitHub...
git add repo.json
git commit -m "refresh %date% %time%" >nul 2>&1
git push
if errorlevel 1 echo    [提示] push 失败: 检查网络或 GitHub 凭证 (需要 PAT)

echo.
echo [3/3] 推送到电视 %TV_IP% ...
adb connect %TV_IP%:5555
adb shell mkdir -p /sdcard/tvbox
adb push config.json /sdcard/tvbox/config.json
adb push repo.json   /sdcard/tvbox/repo.json
if errorlevel 1 (
    echo    [提示] adb 推送失败, 检查: 电视 ADB 是否开启 / 是否同一局域网
) else (
    echo    已推送到 /sdcard/tvbox/
)

echo.
echo 完成. 回电视: TVBox 设置 -^> 配置地址 -^> file:///sdcard/tvbox/config.json
pause
