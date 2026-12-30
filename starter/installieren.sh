#!/usr/bin/env bash
# Installiert Frame Office auf der Steam Frame, nur im Benutzerordner und ohne sudo.
set -euo pipefail

REPO="${FRAME_OFFICE_REPO:-ntb88p8ngr-eng/frame-office}"
ORT="${FRAME_OFFICE_ORT:-$HOME/.local/share/frame-office-app}"
KONF="${XDG_CONFIG_HOME:-$HOME/.config}/frame-office"
ROH="${FRAME_OFFICE_ROH:-https://raw.githubusercontent.com/$REPO/main}"

if [ "$(uname -m)" != aarch64 ] && [ -z "${FRAME_OFFICE_TEST:-}" ]; then
	echo "Diese Fassung läuft nur auf ARM64, also direkt auf der Steam Frame." >&2
	exit 1
fi
for p in curl python3 tar sha256sum flock; do
	command -v "$p" >/dev/null || { echo "Es fehlt: $p" >&2; exit 1; }
done
mkdir -p "$ORT" "$KONF"
exec 8>"$ORT/start.lock"
flock -n 8 || { echo "Bitte Frame Office vor der Installation beenden." >&2; exit 1; }

hier=""
if [ -n "${BASH_SOURCE[0]:-}" ]; then hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); fi
neu=$(mktemp "$ORT/.starter.XXXXXXXX")
trap 'rm -f -- "$neu"' EXIT
if [ -n "$hier" ] && [ -f "$hier/frame-office.sh" ]; then
	cp "$hier/frame-office.sh" "$neu"
else
	curl -fsSL --retry 3 "$ROH/starter/frame-office.sh" -o "$neu"
fi
[ -s "$neu" ] && bash -n "$neu" || { echo "Starter unvollständig." >&2; exit 1; }
chmod +x "$neu"
mv -T "$neu" "$ORT/frame-office.sh"

echo "Lade die neueste Version ..."
ergebnis=$("$ORT/frame-office.sh" --aktualisieren "${1:-}" 8>&- | tail -n 1 || true)
case "$ergebnis" in
geladen* | aktuell*) echo "Version ${ergebnis#* }" ;;
gesperrt*)
	echo "Version ${ergebnis#* } bleibt nach einem Startfehler gesperrt. Die aktive Version bleibt unverändert." >&2
	exit 1
	;;
kein-zugang*)
	echo "Kein Zugriff auf $REPO." >&2
	echo "Ist das Repo privat, leg einen GitHub-Token mit Leserecht in $KONF/github-token ab (chmod 600)." >&2
	exit 1
	;;
platz*)
	echo "Auf dem Speicher ist zu wenig Platz. Etwa 2 GB müssen frei sein." >&2
	exit 1
	;;
*)
	echo "Der Download hat nicht geklappt ($ergebnis). Prüfe die Verbindung und starte noch einmal. Was schon geladen ist, bleibt." >&2
	exit 1
	;;
esac

mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
cp "$ORT/aktuell/frame-office.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/frame-office.svg"
eintrag="$HOME/.local/share/applications/frame-office.desktop"
cat >"$eintrag" <<ENDE
[Desktop Entry]
Type=Application
Name=Frame Office
Comment=Chefbüro und Chef-PC in VR
Exec="$ORT/frame-office.sh"
Icon=frame-office
Categories=Game;Utility;
Terminal=false
ENDE
chmod +x "$eintrag"
exec 8>&-

# In die Steam-Bibliothek eintragen, wenn Steam läuft
if [ ! -e "$KONF/in-steam" ] && command -v steam >/dev/null && pgrep -x steam >/dev/null; then
	touch /tmp/addnonsteamgamefile
	url=$(python3 -c 'import sys, urllib.parse; print("steam://addnonsteamgame/" + urllib.parse.quote(sys.argv[1], safe=""))' "$eintrag")
	if (steam "$url" >/dev/null 2>&1 &); then
		touch "$KONF/in-steam"
		echo "Frame Office ist jetzt in deiner Steam-Bibliothek unter „Nicht-Steam-Spiele“."
	fi
else
	echo "Tipp: In Steam über „Nicht-Steam-Spiel hinzufügen“ findest du Frame Office."
fi
echo "Fertig. Starten geht auch im Terminal: $ORT/frame-office.sh"
