#!/usr/bin/env bash
# One-time setup on Mac/Linux (same as setup_windows.bat)
set -e
cd "$(dirname "$0")"
rm -rf _keep && mkdir _keep && cp -r lib pubspec.yaml android/app/src/main/AndroidManifest.xml _keep/
flutter create --org com.restro --project-name restro_app --platforms android .
rm -rf lib && cp -r _keep/lib . && cp _keep/pubspec.yaml . && cp _keep/AndroidManifest.xml android/app/src/main/ && rm -rf _keep
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings || true
echo "Done. Run: flutter run   |  Build APK: flutter build apk --release"
