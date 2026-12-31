#!/usr/bin/env bash
# Run once. Needs the latest stable Flutter and the Android SDK.
set -euo pipefail
cd "$(dirname "$0")"
flutter create --platforms=android --org uz.sarfai --project-name sarf_ai .
cp -r android_overlay/. android/app/src/
rm -f test/widget_test.dart
flutter pub add http shared_preferences record image_picker path_provider fl_chart dev:flutter_lints
flutter analyze --no-fatal-infos
