#!/usr/bin/env bash
# Build a release Android APK for NoteLink.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter build apk --release
echo "APK: build/app/outputs/flutter-apk/app-release.apk"
