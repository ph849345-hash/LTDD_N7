#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
TMP_PROJECT="${TMPDIR:-/tmp}/smartcook_flutter_android_seed"
rm -rf "$TMP_PROJECT"
flutter create --platforms=android --org vn.smartcook --project-name smartcook "$TMP_PROJECT"
rm -rf android
cp -R "$TMP_PROJECT/android" ./android
cp android_overrides/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
mkdir -p android/app/src/main/kotlin/vn/smartcook/smartcook
cp android_overrides/MainActivity.kt android/app/src/main/kotlin/vn/smartcook/smartcook/MainActivity.kt
rm -rf "$TMP_PROJECT"
echo "Android platform ready. Run: flutter pub get && flutter run"
