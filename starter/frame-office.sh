#!/usr/bin/env bash
# Startet Frame Office und hält es über GitHub-Releases aktuell.
#   frame-office.sh                 starten und nebenher nach Updates suchen
#   frame-office.sh --aktualisieren nur Update suchen und laden (mit --neu auch eine, die schon einmal abgestürzt ist)
# Die installierte Version startet sofort. Neues lädt nebenher, abgebrochene Downloads gehen beim nächsten Mal weiter.
# Dateien im Ordner: stand (was der Updater gerade tut), gut (zuletzt sicher gelaufen), gesperrt (beim Start abgestürzt)
set -uo pipefail

REPO="${FRAME_OFFICE_REPO:-ntb88p8ngr-eng/frame-office}"
API="${FRAME_OFFICE_API:-https://api.github.com}"
ORT="${FRAME_OFFICE_ORT:-$HOME/.local/share/frame-office-app}"
KONF="${XDG_CONFIG_HOME:-$HOME/.config}/frame-office"
AUSGABE="frame-office-linux-arm64.tar.gz"

mkdir -p "$ORT/versionen" "$ORT/laden" "$KONF"

# Steam gibt seinen Spielen eigene Bibliotheken mit. curl, python3 und tar brauchen die des Systems.
sauber() { env -u LD_PRELOAD -u LD_LIBRARY_PATH -u PYTHONHOME -u PYTHONPATH "$@" 9>&-; }

netz() { # URL [weitere curl-Optionen]
	local url=$1
	shift
	local kopf=(-fL --proto '=https,http' -H "User-Agent: frame-office" -H "X-GitHub-Api-Version: 2022-11-28")
	# Nur bei privatem Repo nötig. Datei mit einem Token, der dieses Repo lesen darf.
	if [ -s "$KONF/github-token" ]; then
		printf 'header = "Authorization: Bearer %s"\n' "$(tr -d '[:space:]' <"$KONF/github-token")" |
			sauber curl "${kopf[@]}" -K - "$@" "$url"
	else
		sauber curl "${kopf[@]}" "$@" "$url"
	fi
}

feld() { # tag, oder url/size einer Datei aus der Release-Antwort
	sauber python3 -c '
import json, sys
d = json.load(sys.stdin)
if sys.argv[1] == "tag":
    print(d["tag_name"])
else:
    print(next(a[sys.argv[2]] for a in d["assets"] if a["name"] == sys.argv[1]))
' "$@" 2>/dev/null
}

jetzige() { basename "$(readlink "$ORT/aktuell" 2>/dev/null)" 2>/dev/null; }
lies() { cat "$ORT/$1" 2>/dev/null; }

stand() { printf '%s\n' "$*" >"$ORT/stand.neu" && mv "$ORT/stand.neu" "$ORT/stand"; }

ende() { # Ergebnis für App und Installer
	stand "$1"
	echo "$1"
	case "$1" in geladen* | aktuell*) return 0 ;; *) return 1 ;; esac
}

gut_merken() { # Die App schreibt ihre Version nach laeuft, sobald sie ein paar Sekunden stabil ist
	[ -s "$ORT/laeuft" ] && [ -d "$ORT/versionen/$(lies laeuft)" ] && cp "$ORT/laeuft" "$ORT/gut"
}

aktualisieren() {
	local antwort tag url summe groesse soll datei code versuch frei uhr v leise=(-sS)
	stand "suche"
	antwort=$(netz "$API/repos/$REPO/releases/latest" -sS -H "Accept: application/vnd.github+json" --connect-timeout 8 --max-time 20)
	code=$?
	[ $code -eq 22 ] && { ende "kein-zugang"; return; }
	[ $code -ne 0 ] && { ende "offline"; return; }
	tag=$(printf '%s' "$antwort" | feld tag)
	[[ "$tag" =~ ^v[0-9A-Za-z._-]+$ ]] || { ende "fehler"; return; }
	[ "$tag" = "$(jetzige)" ] && { ende "aktuell $tag"; return; }
	[ "$tag" = "$(lies gesperrt)" ] && { ende "gesperrt $tag"; return; }
	url=$(printf '%s' "$antwort" | feld "$AUSGABE" url)
	groesse=$(printf '%s' "$antwort" | feld "$AUSGABE" size)
	summe=$(printf '%s' "$antwort" | feld "$AUSGABE.sha256" url)
	[ -n "$url" ] && [ -n "$summe" ] && [[ "$groesse" =~ ^[1-9][0-9]*$ ]] || { ende "fehler"; return; }

	datei="$ORT/laden/$tag.tar.gz"
	rm -rf "$ORT/laden/app" "$ORT"/laden.??????              # Reste früherer Versuche, auch vom alten Starter
	for v in "$ORT"/laden/*.tar.gz; do [ "$v" = "$datei" ] || rm -f "$v"; done
	frei=$(df -Pk "$ORT" | awk 'NR==2 {print $4}')
	if [ -n "$frei" ] && [ $((frei * 1024 + $(stat -c %s "$datei" 2>/dev/null || echo 0))) -lt $((groesse * 5 / 2)) ]; then
		ende "platz"
		return
	fi
	soll=$(netz "$summe" -sS -H "Accept: application/octet-stream" --connect-timeout 8 --max-time 30) || { ende "offline"; return; }
	soll=${soll%% *}
	[[ "$soll" =~ ^[0-9a-f]{64}$ ]] || { ende "fehler"; return; }

	stand "laden $tag 0"
	(while sleep 1; do
		stand "laden $tag $(($(stat -c %s "$datei" 2>/dev/null || echo 0) * 100 / groesse))"
	done) 9>&- >/dev/null 2>&1 &
	uhr=$!
	[ -t 2 ] && leise=(--progress-bar)
	for versuch in 1 2 3 4 5; do
		[ "$(stat -c %s "$datei" 2>/dev/null || echo 0)" -ge "$groesse" ] && break
		netz "$url" "${leise[@]}" -C - -H "Accept: application/octet-stream" --connect-timeout 10 --speed-limit 2000 --speed-time 30 -o "$datei" && break
		sleep $((versuch * 2))
	done
	kill $uhr 2>/dev/null
	wait $uhr 2>/dev/null
	if [ "$(stat -c %s "$datei" 2>/dev/null || echo 0)" -lt "$groesse" ]; then
		ende "offline"                                     # der Anfang bleibt liegen, beim nächsten Mal geht es dort weiter
		return
	fi
	stand "auspacken $tag"
	if ! echo "$soll  $datei" | sha256sum -c --status; then
		rm -f "$datei"
		ende "fehler"
		return
	fi
	if ! mkdir "$ORT/laden/app" || ! sauber tar -xzf "$datei" -C "$ORT/laden/app" --no-same-owner ||
		[ ! -x "$ORT/laden/app/frame-office.arm64" ] || [ "$(cat "$ORT/laden/app/version.txt")" != "$tag" ]; then
		rm -rf "$ORT/laden/app" "$datei"
		ende "fehler"
		return
	fi
	gut_merken
	[ -d "$ORT/versionen/$(lies gut)" ] && [ -s "$ORT/gut" ] || jetzige >"$ORT/gut"
	rm -rf "${ORT:?}/versionen/$tag"
	mv "$ORT/laden/app" "$ORT/versionen/$tag"
	rm -f "$datei"
	ln -sfn "versionen/$tag" "$ORT/aktuell.neu" && mv -T "$ORT/aktuell.neu" "$ORT/aktuell"
	# Den Starter selbst mitnehmen
	if [ -f "$ORT/versionen/$tag/frame-office.sh" ]; then
		cp "$ORT/versionen/$tag/frame-office.sh" "$ORT/frame-office.sh.neu" && chmod +x "$ORT/frame-office.sh.neu" &&
			mv "$ORT/frame-office.sh.neu" "$ORT/frame-office.sh"
	fi
	# Behalten: die neue, die gerade laufende und die letzte gute Version
	for v in "$ORT"/versionen/*; do
		case "$(basename "$v")" in "$tag" | "$(lies laufend)" | "$(lies gut)") ;; *) rm -rf "$v" ;; esac
	done
	ende "geladen $tag"
}

zurueck() { # letzte funktionierende Version wieder einsetzen
	local v kaputt
	kaputt=$(jetzige)
	for v in "$(lies gut)" "$(lies vorige)"; do
		if [ -n "$v" ] && [ "$v" != "$kaputt" ] && [ -x "$ORT/versionen/$v/frame-office.arm64" ]; then
			printf '%s\n' "$kaputt" >"$ORT/gesperrt"
			cp "$ORT/protokoll.txt" "$ORT/absturz.txt"
			ln -sfn "versionen/$v" "$ORT/aktuell.neu" && mv -T "$ORT/aktuell.neu" "$ORT/aktuell"
			echo "Version $kaputt ist beim Start abgestürzt, es läuft wieder $v. Bericht: $ORT/absturz.txt" >&2
			return 0
		fi
	done
	return 1
}

auto_an() {
	! grep -qs '^auto_update=false' "$HOME/.local/share/frame-office/einstellungen.cfg"
}

if [ "${1:-}" = "--aktualisieren" ]; then
	exec 9>"$ORT/sperre"
	if ! flock -n 9; then                                 # ein anderer lädt schon: der schreibt auch den Stand
		[ -t 2 ] && echo "Ein Download läuft schon, ich warte darauf ..." >&2
		flock -w "$([ -t 2 ] && echo 1800 || echo 1)" 9 || { echo "laeuft"; exit 0; }
	fi
	[ "${2:-}" = "--neu" ] && rm -f "$ORT/gesperrt"
	aktualisieren
	exit $?
fi

lader=""
aufraeumen() { [ -n "$lader" ] && kill -- "-$lader" 2>/dev/null; }
trap aufraeumen EXIT
trap 'exit 143' TERM INT HUP

rm -f "$ORT/stand"
if [ ! -x "$ORT/aktuell/frame-office.arm64" ]; then
	bash "$ORT/frame-office.sh" --aktualisieren
elif auto_an; then
	setsid bash "$ORT/frame-office.sh" --aktualisieren >/dev/null 2>&1 </dev/null &
	lader=$!
fi

export FRAME_OFFICE_STARTER="$ORT/frame-office.sh"
export FRAME_OFFICE_OK="$ORT/laeuft"
while :; do
	[ -x "$ORT/aktuell/frame-office.arm64" ] || { echo "Keine Version installiert. Bitte installieren.sh ausführen." >&2; exit 1; }
	rm -f "$FRAME_OFFICE_OK"
	jetzige >"$ORT/laufend"
	"$ORT/versionen/$(jetzige)/frame-office.arm64" "$@" >"$ORT/protokoll.txt" 2>&1
	code=$?
	gut_merken
	[ $code -eq 42 ] && { rm -f "$ORT/stand"; continue; }
	case $code in
	0 | 129 | 130 | 143) ;;                               # beendet, auch von Steam aus: kein Absturz
	*) [ ! -s "$FRAME_OFFICE_OK" ] && [ "$(lies laufend)" = "$(jetzige)" ] && zurueck && continue ;;
	esac
	exit $code
done
