#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_SDK_ROOT:?Indica il percorso Android SDK}"
: "${CASSA_KEYSTORE:?Indica il keystore privato della cassa}"
: "${CASSA_KEYSTORE_PASSWORD:?Indica la password del keystore}"
bt="$(find "$ANDROID_SDK_ROOT/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
sdk="$ANDROID_SDK_ROOT/platforms/android-35/android.jar"
mkdir -p android-cassa/build/classes android-cassa/build/dex
"$bt/aapt2" compile --dir android-cassa/res -o android-cassa/build/resources.zip
"$bt/aapt2" link -o android-cassa/build/base.apk --manifest android-cassa/AndroidManifest.xml -I "$sdk" android-cassa/build/resources.zip
java --module jdk.compiler/com.sun.tools.javac.Main -source 8 -target 8 -Xlint:-options -cp "$sdk" -d android-cassa/build/classes android-cassa/src/com/ceraldi/cassa/CassaActivity.java
"$bt/d8" --lib "$sdk" --min-api 26 --output android-cassa/build/dex android-cassa/build/classes/com/ceraldi/cassa/*.class
(cd android-cassa/build/dex && zip -q -j ../base.apk classes.dex)
"$bt/zipalign" -f 4 android-cassa/build/base.apk android-cassa/build/aligned.apk
"$bt/apksigner" sign --ks "$CASSA_KEYSTORE" --ks-key-alias cassa --ks-pass env:CASSA_KEYSTORE_PASSWORD --key-pass env:CASSA_KEYSTORE_PASSWORD --out public/CassaCeraldi.apk android-cassa/build/aligned.apk
"$bt/apksigner" verify --verbose public/CassaCeraldi.apk
rm -f public/CassaCeraldi-Android.zip
(cd public && zip -q -X CassaCeraldi-Android.zip CassaCeraldi.apk)
(cd android-cassa && zip -q -X ../public/CassaCeraldi-Android.zip INSTALLAZIONE.txt)
