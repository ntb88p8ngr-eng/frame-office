#!/bin/bash
# Prüft steamlink-teile.sh: ein nachgestelltes Steam Link braucht Bibliotheken, die hier fehlen. Geholt wird aus Ubuntus Archiv (x86-64), Ablauf wie auf der Brille.
set -euo pipefail
hier=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT
export HOME="$T/heim" XDG_DATA_HOME="$T/heim/.local/share"
S="$XDG_DATA_HOME/SteamLink"; mkdir -p "$S/bin" "$S/lib" "$T/stub"
for n in libjpeg.so.62 libSDL2_mixer-2.0.so.0; do
	echo "int f_$(echo $n | tr -c a-zA-Z0-9 _)(void) {return 1;}" > "$T/stub/a.c"
	gcc -shared -fPIC -Wl,-soname,$n -o "$T/stub/$n" "$T/stub/a.c"
done
echo 'int main(void) {return 0;}' > "$T/m.c"
gcc -o "$S/bin/shell" "$T/m.c" -Wl,--no-as-needed "$T/stub/libjpeg.so.62" "$T/stub/libSDL2_mixer-2.0.so.0"
"$S/bin/shell" 2>/dev/null && { echo "FEHLER: läuft schon ohne die Bibliotheken"; exit 1; }
export TEILE_QUELLE=http://archive.ubuntu.com/ubuntu TEILE_STAND=noble TEILE_ART=amd64 TEILE_BEREICHE="main universe" TEILE_SCHLUESSEL=/usr/share/keyrings/ubuntu-archive-keyring.gpg
TEILE_SCHLUESSEL= bash "$hier/steamlink-teile.sh" > "$T/falsch.txt" 2>&1 && { echo "FEHLER: fremde Signatur angenommen"; exit 1; }
grep -q "Signatur" "$T/falsch.txt" && [ ! -d "$S/lib-debian" ] && echo "ok  fremde Signatur abgelehnt"
bash "$hier/steamlink-teile.sh"
LD_LIBRARY_PATH="$S/lib:$S/lib-debian" "$S/bin/shell" && echo "ok  startet mit den geholten Bibliotheken"
bash "$hier/steamlink-teile.sh" | grep -q "keine Bibliothek" && echo "ok  zweiter Lauf lädt nichts"
