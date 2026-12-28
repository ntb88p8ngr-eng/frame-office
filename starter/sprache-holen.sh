#!/usr/bin/env bash
# Lädt den Spracherkenner für die Spracheingabe. Er läuft danach ganz auf der Brille, ohne Netz und ohne Key.
#   Programm: sherpa-onnx (Apache-2.0)   Modell: NVIDIA Parakeet TDT 0.6B v3 (CC BY 4.0), 25 Sprachen, erkennt Deutsch und Englisch von selbst
# Beides kommt von den Veröffentlichungen von sherpa-onnx auf GitHub und wird mit festen Prüfsummen verglichen. Braucht kein sudo.
#   sprache-holen.sh            laden (rund 520 MB, danach 700 MB auf der Platte)
#   sprache-holen.sh weg        wieder löschen
set -euo pipefail

ziel="${FRAME_OFFICE_SPRACHE:-${XDG_DATA_HOME:-$HOME/.local/share}/frame-office-sprache}"
version=1.13.8
quelle=https://github.com/k2-fsa/sherpa-onnx/releases/download
modell=sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8
modell_summe=45894326b0394a80b928be7f80dad937e94275acd0ebbd8de356c95f4d539f9d
case "$(uname -m)" in
	aarch64) programm=sherpa-onnx-v$version-linux-aarch64-shared-cpu; programm_summe=4e3734f82bc1379fd91f219f5869c7e9d03b7a4f7561907d8abca4849c51a789 ;;
	x86_64) programm=sherpa-onnx-v$version-linux-x64-shared-no-tts; programm_summe=d0f96c8b65c6cd0974fada22737e337de81bc8cd2abbec2e39caf358b1eec5fc ;;
	*) echo "Für diese Bauart gibt es keinen Spracherkenner."; exit 2 ;;
esac

if [ "${1:-}" = weg ]; then
	# nur löschen, was dieses Skript angelegt hat
	[ -f "$ziel/.frame-office-sprache" ] || { echo "Hier liegt kein Spracherkenner."; exit 0; }
	rm -rf -- "${ziel:?}/bin" "${ziel:?}/lib" "${ziel:?}/modell" "${ziel:?}/laden"
	rm -f -- "$ziel/.frame-office-sprache" "$ziel/fertig"
	rmdir -- "$ziel" 2>/dev/null || true
	echo "Gelöscht."
	exit 0
fi

for b in curl tar sha256sum; do command -v "$b" >/dev/null || { echo "Es fehlt das Programm $b."; exit 2; }; done
command -v bzip2 >/dev/null || command -v bsdtar >/dev/null || { echo "Es fehlt bzip2 zum Auspacken."; exit 2; }
mkdir -p "$ziel/laden"
touch "$ziel/.frame-office-sprache"
frei=$(df -Pk "$ziel" | awk 'NR==2 {print $4}')
[ "$frei" -gt 1600000 ] || { echo "Zum Laden müssen 1,6 GB frei sein."; exit 2; }

hol() { # Adresse Datei Summe; ein abgebrochener Download geht dort weiter, wo er aufgehört hat
	curl -fsSL --connect-timeout 15 --retry 3 -C - -o "$2" "$1" || { rm -f -- "$2"; curl -fsSL --connect-timeout 15 --retry 3 -o "$2" "$1"; }
	echo "$3  $2" | sha256sum -c --quiet - || { rm -f -- "$2"; echo "Die Prüfsumme stimmt nicht, der Download wurde verworfen."; exit 3; }
}
packaus() { if command -v bzip2 >/dev/null; then tar -xjf "$1" -C "$2"; else bsdtar -xf "$1" -C "$2"; fi; }

hol "$quelle/v$version/$programm.tar.bz2" "$ziel/laden/programm.tar.bz2" "$programm_summe"
hol "$quelle/asr-models/$modell.tar.bz2" "$ziel/laden/modell.tar.bz2" "$modell_summe"
packaus "$ziel/laden/programm.tar.bz2" "$ziel/laden"
packaus "$ziel/laden/modell.tar.bz2" "$ziel/laden"
rm -rf -- "${ziel:?}/bin" "${ziel:?}/lib" "${ziel:?}/modell"
mkdir -p "$ziel/bin"
mv "$ziel/laden/$programm/bin/sherpa-onnx-offline" "$ziel/bin/"
mv "$ziel/laden/$programm/lib" "$ziel/lib"
mv "$ziel/laden/$modell" "$ziel/modell"
rm -rf -- "${ziel:?}/laden" "${ziel:?}/modell/test_wavs"
echo "$version $modell" > "$ziel/fertig"
echo "Fertig."
