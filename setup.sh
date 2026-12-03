#!/usr/bin/env bash
# One-time setup on Mac/Linux (same as setup_windows.bat)
set -e
cd "$(dirname "$0")"
rm -rf _keep && mkdir _keep && cp -r lib pubspec.yaml _keep/ && cp -r android/app/src/main _keep/main
flutter create --org com.restro --project-name restro_app --platforms android .
rm -rf lib && cp -r _keep/lib . && cp _keep/pubspec.yaml . && cp -r _keep/main/. android/app/src/main/ && rm -rf _keep
for f in android/app/build.gradle*; do perl -pi -e 's/flutter\.minSdkVersion/24/' "$f"; done
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings || true
echo "Done. Run: flutter run   |  Build APK: flutter build apk --release"
