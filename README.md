# MAYA AI 1.0 — Developer: Aayush Jaishi

## Backend
    cd backend
    ANTHROPIC_API_KEY=... APP_TOKEN=long-random-text node server.js
Deploy to an HTTPS host. In the app: Settings → URL + token → Test & connect.
The AI key stays on the server.

## Test APK (debug-signed)
    bash setup.sh
    flutter build apk --release
Or push this folder to GitHub and download the APK from Actions.

## Signed release
    keytool -genkey -v -keystore ~/maya.jks -keyalg RSA -keysize 2048 -validity 10000 -alias maya
    export KEYSTORE_PATH=$HOME/maya.jks KEYSTORE_PASSWORD=yourpassword
    flutter build apk --release
Keep the keystore private and backed up.

## Commands
torch on / टर्च बन्द · call 98XXXXXXXX · timer 5 · alarm 06:30 · open youtube · open example.com · open settings · कति बज्यो

## Not yet built
Splash, onboarding, profile, login, screen reader, notification center, background service,
G-APP mode, voice picker, theme switch (follows system), media volume.
Nepali voice needs a speech engine with ne-NP (e.g. Speech Services by Google).
