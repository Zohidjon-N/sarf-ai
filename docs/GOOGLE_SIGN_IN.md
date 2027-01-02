# Google Sign-In setup

## 1. A fixed debug keystore
CI otherwise creates a new key on every build, so the SHA-1 would never match.

    mkdir -p ~/.android
    # skip this command if ~/.android/debug.keystore already exists
    keytool -genkeypair -keystore ~/.android/debug.keystore -storepass android -keypass android \
      -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
    keytool -list -v -keystore ~/.android/debug.keystore -storepass android -alias androiddebugkey | grep SHA1
    base64 -w0 ~/.android/debug.keystore    # value for the GitHub secret

## 2. Google Cloud Console (https://console.cloud.google.com)
1. Create a project, for example "Sarf AI".
2. Open **Google Auth Platform**. Under **Branding** set the app name and support email.
3. Under **Audience** choose **External** and add your Gmail address as a test user.
4. **Clients → Create client → Web application**, name "Sarf AI backend". No redirect URIs are needed.
   Copy the client ID (ends in `.apps.googleusercontent.com`). The client secret is not used.
5. **Clients → Create client → Android**. Package name `uz.sarfai.sarf_ai`, SHA-1 from step 1.
   Its ID is not pasted anywhere; it only has to exist in the same project.

## 3. Configure
- Backend `backend/.env`: `GOOGLE_CLIENT_ID=<web client ID>`, then restart uvicorn.
- GitHub repo → Settings → Secrets and variables → Actions:
  - **Secrets** tab: `DEBUG_KEYSTORE_BASE64` = the base64 text from step 1.
  - **Variables** tab: `GOOGLE_SERVER_CLIENT_ID` = the **web** client ID.
- Local run: `flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=<web client ID>`

## Troubleshooting
"Sign-in was not completed" right after choosing an account usually means the SHA-1 or package name is wrong,
or the Android client ID was used where the web client ID belongs. Compare your SHA-1 with the one printed in
the "Show the APK signing SHA-1" step of the workflow. Changes in the console can take a while to apply.

For a Play Store release, add another Android client with the SHA-1 from Play Console → App signing.
