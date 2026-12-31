# Sarf AI mobile (Android)

## Once
1. Install the latest stable Flutter and Android Studio (for the Android SDK).
   `sudo snap install flutter --classic && sudo snap install android-studio --classic`
2. Open Android Studio once, install the SDK and "Command-line Tools", then:
   `flutter doctor --android-licenses && flutter doctor`
3. `./setup.sh`

## Run
Start the backend (`uvicorn main:app`), connect a phone with USB debugging (or start an emulator), then:

    adb reverse tcp:8000 tcp:8000   # repeat after reconnecting
    flutter run

The default URL `http://127.0.0.1:8000` then works. Enter your APP_TOKEN in Settings.
Over Wi-Fi instead: start uvicorn with `--host 0.0.0.0` and use `http://<PC-IP>:8000`.
(`adb` is in `~/Android/Sdk/platform-tools`.)

## APK
    flutter build apk --debug       # build/app/outputs/flutter-apk/app-debug.apk
    flutter test

A release build blocks plain HTTP: deploy the backend behind HTTPS first.
