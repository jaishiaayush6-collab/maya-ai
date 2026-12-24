#!/usr/bin/env bash
# Run once, with Flutter installed: bash setup.sh
set -e
flutter create --platforms=android --org com.aayushjaishi --project-name maya_ai .
rm -rf test
flutter pub add speech_to_text flutter_tts http flutter_secure_storage shared_preferences url_launcher android_intent_plus torch_light
python3 - <<'PY'
p='android/app/src/main/AndroidManifest.xml'
s=open(p).read()
perms=''.join(f'<uses-permission android:name="{n}"/>\n' for n in ['android.permission.INTERNET','android.permission.RECORD_AUDIO','com.android.alarm.permission.SET_ALARM'])
q='<queries>'+''.join(f'<intent><action android:name="{a}"/></intent>' for a in ['android.speech.RecognitionService','android.intent.action.TTS_SERVICE'])
s=s.replace('<application',perms+'<application',1).replace('<queries>',q,1).replace('android:label="maya_ai"','android:label="MAYA AI"')
open(p,'w').write(s)
open('android/app/build.gradle.kts','a').write('''
android {
    val ks = System.getenv("KEYSTORE_PATH")
    if (ks != null) {
        signingConfigs.create("release") {
            storeFile = file(ks)
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = "maya"
            keyPassword = System.getenv("KEYSTORE_PASSWORD")
        }
        buildTypes.getByName("release").signingConfig = signingConfigs.getByName("release")
    }
}
''')
PY
