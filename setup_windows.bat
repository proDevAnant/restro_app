@echo off
REM ============================================================
REM  One-time setup: creates the Android project around the app
REM  code. Your lib\, pubspec.yaml and android\app\src\main are kept.
REM ============================================================
cd /d "%~dp0"
echo [1/4] Saving app files...
if exist _keep rmdir /S /Q _keep
mkdir _keep
xcopy /E /I /Y /Q lib _keep\lib >nul
copy /Y pubspec.yaml _keep\ >nul
xcopy /E /I /Y /Q android\app\src\main _keep\main >nul
echo [2/4] Creating Android project files...
call flutter create --org com.restro --project-name restro_app --platforms android .
if errorlevel 1 goto :err
xcopy /E /I /Y /Q _keep\lib lib >nul
copy /Y _keep\pubspec.yaml . >nul
xcopy /E /I /Y /Q _keep\main android\app\src\main >nul
powershell -NoProfile -Command "Get-ChildItem android\app\build.gradle* | ForEach-Object { (Get-Content $_.FullName) -replace 'flutter\.minSdkVersion','24' | Set-Content $_.FullName }"
rmdir /S /Q _keep
echo [3/4] Downloading packages...
call flutter pub get
if errorlevel 1 goto :err
echo [4/4] Checking code...
call flutter analyze --no-fatal-infos --no-fatal-warnings
echo.
echo DONE. Connect your phone (USB debugging ON) and run:  flutter run
echo To build the APK:  flutter build apk --release
echo APK file: build\app\outputs\flutter-apk\app-release.apk
pause
exit /b 0
:err
echo Something failed. Run "flutter doctor" and fix the red items first.
pause
exit /b 1
