#!/usr/bin/env bash
# Die Reparatur auch ohne Netzwerk, ARM-Prozessor oder echte Installation testen.
set -euo pipefail
S=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf -- "${T:?}"' EXIT
export HOME="$T/home" PATH="$T/bin:$PATH" PROBE="$T"
D="$HOME/.local/share/frame-office-app"
export FRAME_OFFICE_ORT="$D"
mkdir -p "$D/versionen/v0.1.39" "$T/bin" "$T/app" "$HOME/FrameOffice" "$HOME/.local/share/frame-office"
printf 'eigen\n' >"$HOME/FrameOffice/projekt"
printf 'privat\n' >"$HOME/.local/share/frame-office/schluessel.cfg"
printf '#!/bin/sh\necho aarch64\n' >"$T/bin/uname"
cat > "$T/bin/curl" <<'SH'
#!/bin/bash
set -eu
[[ "$*" == *"/releases/download/v0.1.37/frame-office-linux-arm64.tar.gz"* ]]
cp "$PROBE/test.tgz" "${!#}"
SH
chmod +x "$T/bin/"*
ln -s versionen/v0.1.39 "$D/aktuell"
echo v0.1.39 >"$D/gut"
echo Bericht >"$D/absturz.txt"
echo v0.1.37 >"$T/app/version.txt"
echo Daten >"$T/app/frame-office.pck"
cp "$S/frame-office.sh" "$T/app/"
cp /bin/true "$T/app/frame-office.arm64"
tar -czf "$T/test.tgz" -C "$T/app" .
summe=$(sha256sum "$T/test.tgz")
sed "s/^SHA256=.*/SHA256=${summe%% *}/" "$S/retten.sh" >"$T/test.sh"
if bash "$S/retten.sh" >"$T/fehler" 2>&1; then exit 1; fi
grep -q 'Prüfsumme falsch' "$T/fehler"
[ "$(readlink "$D/aktuell")" = versionen/v0.1.39 ]
echo "OK Ungültiges Paket verändert die aktive Version nicht"
if flock "$D/sperre" bash "$T/test.sh" >"$T/fehler" 2>&1; then exit 1; fi
grep -q 'läuft noch' "$T/fehler"
echo "OK Laufender Download bleibt unberührt"
mkdir "$D/versionen/v0.1.37"
echo Rest >"$D/versionen/v0.1.37/rest"
bash -s <"$T/test.sh"
[ -s "$D/aktuell/frame-office.pck" ] && [ -x "$D/frame-office.sh" ] || exit 1
[ -f "$D"/sicherung-v0.1.37.*/app/rest ]
[ ! -e "$D/gut" ]
echo "OK Rückkehr bei fehlender oder beschädigter Version"
rm "$T/test.tgz"
ln -sfn versionen/v0.1.39 "$D/aktuell"
bash -s <"$T/test.sh"
[ "$(readlink "$D/aktuell")" = versionen/v0.1.37 ]
for name in gesperrt abgesichert; do [ "$(cat "$D/$name")" = v0.1.39 ]; done
[ "$(cat "$D/absturz.txt")" = Bericht ]
[ "$(cat "$HOME/FrameOffice/projekt")" = eigen ]
[ "$(cat "$HOME/.local/share/frame-office/schluessel.cfg")" = privat ]
echo "OK Lokale Rückkehr ohne Download, Sperre und Daten bleiben erhalten"
