#!/bin/bash
# Abre cada tela no emulador, com a biblioteca inventada, e tira uma foto. O tamanho é o do POCO X5 Pro.
P=app.overtone; mkdir -p telas; A=$(which adb); adb() { timeout 40 "$A" "$@"; }; timeout 200 "$A" wait-for-device; timeout 200 "$A" install -r sai/emulador.apk || exit 1
adb shell wm size 1080x2400; adb shell wm density 440; adb shell settings put system accelerometer_rotation 0; adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural
adb shell settings put global sysui_demo_allowed 1; adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1005 >/dev/null; adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false >/dev/null
adb shell settings put global hide_error_dialogs 1; adb shell settings put secure immersive_mode_confirmations confirmed; adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
adb logcat -c; adb shell am start -W -n $P/.Tela; sleep 12; adb exec-out screencap -p > telas/entrada.png
for t in ${TELAS:-inicio novo radio biblioteca busca album artista mix genero musicas ajustes favoritas toca letra fila onde menu frase novas comprar livros livro confere ouve ouvetexto elementos barralivro faxina mes eq cartao tunel amigos amigosvazio listajunto dada servidor baixadas ajsom ajcapas ajespaco ajgeral ajservidor}; do
  adb shell am force-stop $P; adb logcat -c; 
  adb shell am start -W -n $P/.Tela --ez demo true --es tela $t --es lingua en >/dev/null
  for i in $(seq 40); do adb logcat -d -s overtone:I | grep -q "pronta" && break; adb logcat -d -s overtone:W AndroidRuntime:E | grep -qE "cerebro|FATAL" && break; sleep 0.5; done; sleep ${CALMA:-4}; adb exec-out screencap -p > telas/$t.png
  [ $t = inicio ] && ! adb logcat -d -s overtone:I | grep -q "pronta" && { echo "a biblioteca não abriu"; adb logcat -d -s overtone:* AndroidRuntime:E | head -40; exit 1; }
  adb logcat -d -s AndroidRuntime:E overtone:* > telas/$t.txt; grep -q "FATAL" telas/$t.txt && { echo "caiu: $t"; grep -m6 -E "Exception|Error|at app" telas/$t.txt; } || { [ -s telas/$t.txt ] && grep -q " [WE] overtone" telas/$t.txt || rm telas/$t.txt; }
done
# a troca de versão de verdade: uma pelo botão, outra sozinha com o app fora da tela
if [ -n "$TROCA" ]; then
  adb root; sleep 4; timeout 60 "$A" wait-for-device; D=/data/data/$P; adb shell am force-stop $P; adb shell pm grant $P android.permission.READ_MEDIA_AUDIO; adb shell pm grant $P android.permission.POST_NOTIFICATIONS; adb shell appops set $P REQUEST_INSTALL_PACKAGES allow
  DONO=$(adb shell stat -c %u $D | tr -d '\r'); v() { adb shell dumpsys package $P | grep -m1 versionName | tr -d ' \r'; }
  poe() { adb push "$1" /data/local/tmp/n.apk >/dev/null; adb shell "mkdir -p $D/files/dados $D/shared_prefs; cp /data/local/tmp/n.apk $D/files/dados/nova.apk; [ -f $D/shared_prefs/overtone.xml ] && grep -q local $D/shared_prefs/overtone.xml || echo '<map><boolean name=\"local\" value=\"true\" /></map>' > $D/shared_prefs/overtone.xml; chown -R $DONO:$DONO $D/files $D/shared_prefs; restorecon -R $D"; }
  toca() { adb shell uiautomator dump /sdcard/u.xml >/dev/null; B=$(adb shell cat /sdcard/u.xml | tr '>' '\n' | grep -m1 -E "(text|content-desc)=\"$1\"" | grep -oE 'bounds="[^"]+"' | grep -oE '[0-9]+' | tr '\n' ' '); set -- $B; [ -n "$4" ] && adb shell input tap $((($1+$3)/2)) $((($2+$4)/2)) || echo "não achei o botão"; }
  echo "antes: $(v)"; poe sai/nova-2.1.1.apk; adb logcat -c; adb shell am start -W -n $P/.Tela >/dev/null; sleep 9; toca "(Settings|Ajustes)"; sleep 3; adb exec-out screencap -p > telas/troca_antes.png; toca "(Update now|Atualizar agora)"; sleep 12; adb exec-out screencap -p > telas/troca_depois.png; echo "pelo botão: $(v)"
  adb shell cmd statusbar expand-notifications; sleep 2; adb exec-out screencap -p > telas/troca_aviso.png; adb shell cmd statusbar collapse
  adb shell am force-stop $P; poe sai/nova-2.1.2.apk; adb shell am start -W -n $P/.Tela >/dev/null; sleep 9; adb shell input keyevent HOME
  for i in $(seq 22); do sleep 10; [ "$(v)" = versionName=2.1.2 ] && break; done; echo "sozinha: $(v) em $((i*10)) s"; adb logcat -d -s overtone:* AndroidRuntime:E PackageInstallerSession:* > telas/troca.txt; adb shell am start -W -n $P/.Tela >/dev/null; sleep 6; adb exec-out screencap -p > telas/troca_volta.png
fi
[ -n "$LADO" ] || { command -v mogrify >/dev/null && mogrify -resize x1100 telas/*.png; ls telas; exit 0; }
# deitado, um passo por vez: o emulador sem placa de vídeo pode morrer, e assim se sabe em qual
adb shell am force-stop $P; adb shell wm density 293; adb shell wm size 1600x720; sleep 5; adb shell input keyevent HOME; sleep 3; adb exec-out screencap -p > telas/lado0.png; echo "area de trabalho: $(adb shell echo vivo)"
for t in deitado; do
  adb shell am force-stop $P; adb logcat -c; adb shell am start -W -n $P/.Tela --ez demo true --es tela $t --es lingua en >/dev/null
  for i in $(seq 20); do adb logcat -d -s overtone:I | grep -q "pronta" && break; sleep 1; done; sleep 6; adb exec-out screencap -p > telas/lado_$t.png; adb logcat -d -s AndroidRuntime:E DEBUG:F libc:F > telas/lado_$t.txt; v=$(adb shell echo vivo); echo "$t: $v"; [ "$v" = vivo ] || break
  [ $t = deitado ] && adb shell top -b -n 1 -m 5 > telas/uso.txt
done
adb shell wm size 1080x2400; adb shell wm density 440
command -v mogrify >/dev/null && mogrify -resize x1100 telas/*.png; ls telas; exit 0
