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

hier=$(cd "$(dirname "${BASH_SOURCE[0]:-/dev/null}")" 2>/dev/null && pwd || true)
if [ -n "$hier" ] && [ -f "$hier/frame-office.sh" ]; then
	cp "$hier/frame-office.sh" "$ORT/frame-office.sh"
else
	curl -fsSL "$ROH/starter/frame-office.sh" -o "$ORT/frame-office.sh"
fi
chmod +x "$ORT/frame-office.sh"

if [ -s "$ORT/gesperrt" ]; then
	echo "Hinweis: Version $(cat "$ORT/gesperrt") war hier beim Start abgestürzt. Ich versuche es noch einmal."
fi
echo "Lade die neueste Version ..."
ergebnis=$("$ORT/frame-office.sh" --aktualisieren --neu | tail -n 1 || true)
case "$ergebnis" in
geladen* | aktuell*) echo "Version ${ergebnis#* }" ;;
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
