@echo off
REM ============================================================
REM  One-time setup: creates the Android project around the app
REM  code. Your lib\, pubspec.yaml and AndroidManifest.xml are kept.
REM ============================================================
cd /d "%~dp0"
echo [1/4] Saving app files...
if exist _keep rmdir /S /Q _keep
mkdir _keep
xcopy /E /I /Y /Q lib _keep\lib >nul
copy /Y pubspec.yaml _keep\ >nul
copy /Y android\app\src\main\AndroidManifest.xml _keep\ >nul
echo [2/4] Creating Android project files...
call flutter create --org com.restro --project-name restro_app --platforms android .
if errorlevel 1 goto :err
xcopy /E /I /Y /Q _keep\lib lib >nul
copy /Y _keep\pubspec.yaml . >nul
copy /Y _keep\AndroidManifest.xml android\app\src\main\ >nul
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
