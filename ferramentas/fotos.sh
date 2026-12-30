#!/bin/bash
# Abre cada tela no simulador, com a biblioteca inventada, e tira uma foto.
APP=build/Build/Products/Debug-iphonesimulator/Overtone.app; ID=io.github.overtone.ios; mkdir -p telas
U=$(xcrun simctl list devices available -j | python3 -c "import json,sys;d=json.load(sys.stdin)['devices'];l=[(k,x) for k,v in d.items() if 'iOS-26' in k for x in v if x['name'] in('iPhone 16e','iPhone 17e','iPhone 17','iPhone 16','iPhone 17 Pro','iPhone 16 Pro')];print(sorted(l,key=lambda t:(t[1]['name'][-1]=='e',t[0]))[-1][1]['udid'])")
xcrun simctl boot "$U"; xcrun simctl bootstatus "$U" -b >/dev/null; xcrun simctl status_bar "$U" override --time 10:05 --batteryLevel 100 --batteryState charged; xcrun simctl install "$U" "$APP"
for t in ${TELAS:-inicio novo radio biblioteca busca album artista mix genero musicas ajustes favoritas toca letra fila onde frase novas comprar livros livro ouve ouvetexto elementos barralivro faxina mes eq cartao joga tunel amigos amigo conversa listajunto estante dele servidor ajgeral deitado ajvisual ipod ipodmusicas ipodalbuns ipodflow ipodtoca ipodajustes ipodcheio ipodpreto ipodverm antigo antigobib antigoestante antigomusicas antigoalbum antigotoca antigofaixas antigolado antigolivros}; do
  xcrun simctl terminate "$U" $ID 2>/dev/null; xcrun simctl launch --stderr="$PWD/telas/$t.txt" "$U" $ID -demo -tela $t -lingua en $([[ $t == antigo* ]] && echo "-classico YES") >/dev/null; sleep 6; xcrun simctl io "$U" screenshot "telas/$t.png" >/dev/null 2>&1; xcrun simctl spawn "$U" launchctl list | grep -q $ID || echo "caiu: $t"
done
python3 ferramentas/servidor_de_prova.py telas/servidor.txt & S=$!; for k in $(seq 1 90); do curl -s -o /dev/null http://localhost:8123/api/musica && break; sleep 1; done; echo "servidor em $k s"
xcrun simctl uninstall "$U" $ID; xcrun simctl install "$U" "$APP"
xcrun simctl launch --stderr="$PWD/telas/prova.txt" "$U" $ID -casa http://localhost:8123 -prova -lingua en >/dev/null; for k in $(seq 1 60); do sleep 3; grep -q '^FIM' telas/prova.txt && break; done
xcrun simctl io "$U" screenshot telas/prova.png >/dev/null 2>&1; kill $S; grep -E '^(OK|NAO|FIM)' telas/prova.txt; find ~/Library/Logs/DiagnosticReports -name 'Overtone*.ips' -exec cp {} telas/ \; ; sips -Z 1100 telas/*.png >/dev/null; ls telas
