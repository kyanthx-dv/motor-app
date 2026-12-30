#!/usr/bin/env bash
# Faz a pasta android/ (nome, icone, internet e a tela dos jogos). Uso: preparar.sh PASTA_DO_MOTOR
# PASTA_DO_MOTOR traz `jniLibs/` e `java/`, feitos por `base.sh` do motor-runtime.
set -euo pipefail
MOTOR="${1:?uso: preparar.sh PASTA_DO_MOTOR}"
T="$(mktemp -d)"
flutter create --platforms=android --org com.kyanthx --project-name veyra "$T/veyra"
rm -rf android
cp -r "$T/veyra/android" android
A=android/app/src/main
cp -r plataforma/android/res "$A/"
cp -r "$MOTOR/jniLibs" "$A/"
mkdir -p "$A/java/com/kyanthx/veyra"
cp -r "$MOTOR/java/org" "$A/java/"
cp plataforma/android/java/JogoActivity.java plataforma/android/java/Companhia.java "$A/java/com/kyanthx/veyra/"
M_KT="$(find "$A/kotlin" -name MainActivity.kt)"
test -n "$M_KT"
cp plataforma/android/java/MainActivity.kt "$M_KT"
cp plataforma/android/proguard-rules.pro android/app/
M="$A/AndroidManifest.xml"
sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.VIBRATE"/>\n    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29"/>\n    <application android:requestLegacyExternalStorage="true"#; s#android:label="[^"]*"#android:label="Veyra"#' "$M"
sed -i 's#</application>#    <activity android:name=".JogoActivity" android:process=":jogo" android:exported="false" android:theme="@android:style/Theme.Black.NoTitleBar.Fullscreen" android:configChanges="layoutDirection|locale|orientation|uiMode|screenLayout|screenSize|smallestScreenSize|keyboard|keyboardHidden|navigation"/>\n    <service android:name=".Companhia" android:exported="false"/>\n    </application>#' "$M"
grep -q 'android:label="Veyra"' "$M"
grep -q 'JogoActivity' "$M"
G=android/app/build.gradle.kts
# Bibliotecas comprimidas: menos para baixar. O motor pede Android 7.
sed -i 's/^android {/android {\n    packaging { jniLibs { useLegacyPackaging = true } }/; s/minSdk = .*/minSdk = maxOf(24, flutter.minSdkVersion)/' "$G"
grep -q useLegacyPackaging "$G"
grep -q 'maxOf(24' "$G"
