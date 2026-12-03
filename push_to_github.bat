@echo off
REM ==========================================================
REM  Uploads this app folder to your GitHub repository.
REM  1) Create an EMPTY repo on github.com first (no README).
REM  2) Double-click this file and paste the repo link.
REM ==========================================================
cd /d "%~dp0"
where git >nul 2>nul || (echo Git is not installed. Download: https://git-scm.com/download/win & pause & exit /b 1)
for /f "delims=" %%e in ('git config --global user.email') do set GEMAIL=%%e
if "%GEMAIL%"=="" (
  set /p GNAME=Your name for GitHub: 
  set /p GEMAIL2=Your GitHub email: 
  call git config --global user.name "%%GNAME%%"
  call git config --global user.email "%%GEMAIL2%%"
)
if not exist .git (
  git init
  git branch -M main
)
set /p REPO=Paste your GitHub repo link (e.g. https://github.com/yourname/restro_app.git): 
git remote remove origin >nul 2>nul
git remote add origin %REPO%
git add .
git commit -m "Restaurant app update" 
git push -u origin main
echo.
echo If you saw no red errors, the code is on GitHub. Codemagic will now build the APK.
pause
