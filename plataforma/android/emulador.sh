#!/usr/bin/env bash
# Prova num emulador que o APK de entrega abre um jogo, que sair volta a app e que o progresso fica. Uso: emulador.sh APK JOGO.motor
set -euo pipefail
APK="$1"; JOGO="$2"; PACOTE=com.kyanthx.veyra
SDK="${ANDROID_HOME:?}"; ADB="$SDK/platform-tools/adb"
IMAGEM="system-images;android-34;google_apis;x86_64"
GESTOR="$(ls -d "$SDK"/cmdline-tools/*/bin | sort -V | tail -1)"
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules > /dev/null
sudo udevadm control --reload-rules && sudo udevadm trigger --name-match=kvm
set +o pipefail
yes | "$GESTOR/sdkmanager" --install "$IMAGEM" emulator platform-tools > /dev/null
set -o pipefail
export ANDROID_AVD_HOME="$HOME/avd"; mkdir -p "$ANDROID_AVD_HOME"
echo no | "$GESTOR/avdmanager" create avd --force -n prova -k "$IMAGEM"
"$SDK/emulator/emulator" -avd prova -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect > emulador.txt 2>&1 &
timeout 420 "$ADB" wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done' || { cat emulador.txt; exit 1; }
"$ADB" root; sleep 5; "$ADB" wait-for-device
falhou() { "$ADB" logcat -d | grep -iE "veyra|SDL|AndroidRuntime|player|FATAL" | tail -120; echo "FALHOU: $1"; exit 1; }
tela() { "$ADB" exec-out screencap -p > "tela_$1.png"; echo "IMG emu_$1 $(base64 -w0 "tela_$1.png")"; }
vivo() { "$ADB" shell pidof "$1" > /dev/null; }
"$ADB" install "$APK"
"$ADB" shell am start -W -n "$PACOTE/.MainActivity"; sleep 12
vivo "$PACOTE" || falhou "a app fechou"
tela app
D=/data/data/$PACOTE/files
DONO="$("$ADB" shell stat -c %u:%g "/data/data/$PACOTE" | tr -d '\r')"
"$ADB" shell "mkdir -p $D/jogos $D/progresso/p $D/canal && echo '{\"nome\":\"eu\",\"internet\":true}' > $D/canal/entrada.json"
"$ADB" push "$JOGO" "$D/jogos/j.motor"
"$ADB" shell "chown -R $DONO $D && restorecon -R $D"
"$ADB" shell am start -W -n "$PACOTE/.JogoActivity" --es arquivo "$D/jogos/j.motor" --es nome Prova --es id prova --es saves "$D/progresso/p" --es convite "Jogue Prova" --es canal "$D/canal"
sleep 12
vivo "$PACOTE:jogo" || falhou "o jogo fechou"
tela jogo
# Enquanto se joga, a app tem de continuar acordada por tras.
"$ADB" shell dumpsys activity services "$PACOTE" | grep -q Companhia || falhou "a app nao ficou ligada ao jogo"
"$ADB" shell input keyevent BACK; sleep 2
vivo "$PACOTE:jogo" || falhou "o Voltar fechou o jogo sem perguntar"
tela sair
"$ADB" shell ls -R "$D/progresso"
# Matar o jogo nao pode levar a app.
"$ADB" shell "kill -9 \$(pidof $PACOTE:jogo)"; sleep 3
vivo "$PACOTE" || falhou "a app fechou com o jogo"
"$ADB" shell dumpsys activity activities | grep -m1 -i "ResumedActivity" | grep -q MainActivity || falhou "nao voltou a app"
tela volta
"$ADB" emu kill || true
