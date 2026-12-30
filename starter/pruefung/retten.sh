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
echo "Frame Office v0.1.40" >"$D/protokoll.txt"
echo "Start: Etage steht" >>"$D/protokoll.txt"
echo v0.1.40 >"$D/vorige"
echo "auto_update=true" >"$HOME/.local/share/frame-office/einstellungen.cfg"
echo v0.1.37 >"$T/app/version.txt"
echo Daten >"$T/app/frame-office.pck"
cp "$S/frame-office.sh" "$T/app/"
cat >"$T/app/frame-office.arm64" <<'SH'
#!/bin/bash
set -eu
test -z "${FRAME_OFFICE_STARTER:-}${FRAME_OFFICE_OK:-}${FRAME_OFFICE_SICHER:-}"
test ! -e "$(dirname "$0")/override.cfg"
echo "v0.1.37 $*" >>"$PROBE/lauf"
echo "Frame Office v0.1.37"
SH
chmod +x "$T/app/frame-office.arm64"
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
[ ! -e "$D/gut" ] && [ ! -e "$D/vorige" ] || exit 1
grep -q 'Etage steht' "$D"/vor-reparatur.*/protokoll.txt
grep -q 'Bericht' "$D"/vor-reparatur.*/absturz.txt
echo "OK Rückkehr bei fehlender oder beschädigter Version"
rm "$T/test.tgz"
mkdir -p "$D/versionen/v0.1.40"
ln -sfn versionen/v0.1.40 "$D/aktuell"
echo v0.1.40 >"$D/gut"
echo 'Fehlversuch' >"$D/versionen/v0.1.37/override.cfg"
bash -s <"$T/test.sh"
[ "$(readlink "$D/aktuell")" = versionen/v0.1.37 ]
for name in gesperrt abgesichert; do [ "$(cat "$D/$name")" = v0.1.40 ]; done
[ ! -e "$D/gut" ]
[ "$(cat "$D/absturz.txt")" = Bericht ]
[ "$(cat "$HOME/FrameOffice/projekt")" = eigen ]
[ "$(cat "$HOME/.local/share/frame-office/schluessel.cfg")" = privat ]
echo "OK Lokale Rückkehr ohne Download, Sperre und Daten bleiben erhalten"
for arg in "" --neu; do
	if bash "$D/frame-office.sh" --aktualisieren "$arg"; then exit 1; fi
done
if flock "$D/start.lock" bash "$D/frame-office.sh" 2>/dev/null; then exit 1; fi
export FRAME_OFFICE_STARTER=alt FRAME_OFFICE_OK=alt FRAME_OFFICE_SICHER=1
"$D/frame-office.sh"
"$D/frame-office.sh" --flach
"$D/frame-office.sh"
[ "$(grep -c '^v0.1.37 ' "$T/lauf")" = 3 ]
grep -qx 'v0.1.37 --xr-mode off -- --flach' "$T/lauf"
grep -qx 'auto_update=true' "$HOME/.local/share/frame-office/einstellungen.cfg"
grep -qx Bericht "$D/absturz.txt"
grep -q 'Etage steht' "$D"/vor-reparatur.*/protokoll.txt
echo "OK Wiederholte Starts und Fensterdiagnose, keine Updates und unveränderte Einstellungen"
