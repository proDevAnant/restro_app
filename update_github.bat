@echo off
REM Send code changes to GitHub again (Codemagic builds a new APK automatically)
cd /d "%~dp0"
git add .
git commit -m "Update %date% %time%"
git push
pause
