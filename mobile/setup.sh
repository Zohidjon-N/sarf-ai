#!/usr/bin/env bash
# Run once. Needs the latest stable Flutter and the Android SDK.
set -euo pipefail
cd "$(dirname "$0")"
flutter create --platforms=android --org uz.sarfai --project-name sarf_ai .
cp -r android_overlay/. android/app/src/
rm -f test/widget_test.dart
flutter pub add http shared_preferences record image_picker path_provider fl_chart dev:flutter_lints
# Launcher icons are generated once the 1024x1024 PNG has been added.
if [ -f assets/icon/app_icon.png ]; then
  dart run flutter_launcher_icons
else
  echo "No assets/icon/app_icon.png yet: keeping the default icon."
fi
flutter analyze --no-fatal-infos
