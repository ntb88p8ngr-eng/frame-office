#!/usr/bin/env bash
# Startet Frame Office und hält es über GitHub-Releases aktuell.
#   frame-office.sh                 Update suchen, dann starten
#   frame-office.sh --aktualisieren nur Update suchen und laden
set -uo pipefail

REPO="${FRAME_OFFICE_REPO:-ntb88p8ngr-eng/frame-office}"
API="${FRAME_OFFICE_API:-https://api.github.com}"
ORT="${FRAME_OFFICE_ORT:-$HOME/.local/share/frame-office-app}"
KONF="${XDG_CONFIG_HOME:-$HOME/.config}/frame-office"
AUSGABE="frame-office-linux-arm64.tar.gz"

mkdir -p "$ORT/versionen" "$KONF"

netz() { # URL [weitere curl-Optionen]
	local url=$1
	shift
	local kopf=(-H "User-Agent: frame-office" -H "X-GitHub-Api-Version: 2022-11-28")
	# Nur bei privatem Repo nötig. Datei mit einem Token, der dieses Repo lesen darf.
	if [ -s "$KONF/github-token" ]; then
		printf 'header = "Authorization: Bearer %s"\n' "$(tr -d '[:space:]' <"$KONF/github-token")" |
			curl -fsSL --proto '=https,http' "${kopf[@]}" -K - "$@" "$url"
	else
		curl -fsSL --proto '=https,http' "${kopf[@]}" "$@" "$url"
	fi
}

feld() { # liest ein Feld aus der Release-Antwort
	python3 -c '
import json, sys
d = json.load(sys.stdin)
if sys.argv[1] == "tag":
    print(d["tag_name"])
else:
    print(next(a["url"] for a in d["assets"] if a["name"] == sys.argv[1]))
' "$1" 2>/dev/null
}

jetzige() { basename "$(readlink "$ORT/aktuell" 2>/dev/null)" 2>/dev/null; }

aktualisieren() {
	local antwort tag url summe tmp code
	antwort=$(netz "$API/repos/$REPO/releases/latest" -H "Accept: application/vnd.github+json" --connect-timeout 4 --max-time 10)
	code=$?
	if [ $code -eq 22 ]; then
		echo "kein-zugang"
		return 1
	elif [ $code -ne 0 ]; then
		echo "offline"
		return 1
	fi
	tag=$(printf '%s' "$antwort" | feld tag)
	[[ "$tag" =~ ^v[0-9A-Za-z._-]+$ ]] || { echo "fehler"; return 1; }
	if [ "$tag" = "$(jetzige)" ] || [ "$tag" = "$(cat "$ORT/gesperrt" 2>/dev/null)" ]; then
		echo "aktuell $tag"
		return 0
	fi
	url=$(printf '%s' "$antwort" | feld "$AUSGABE")
	summe=$(printf '%s' "$antwort" | feld "$AUSGABE.sha256")
	[ -n "$url" ] && [ -n "$summe" ] || { echo "fehler"; return 1; }
	tmp=$(mktemp -d "$ORT/laden.XXXXXX") || return 1
	if netz "$url" -H "Accept: application/octet-stream" --connect-timeout 5 --speed-limit 2000 --speed-time 20 -o "$tmp/$AUSGABE" &&
		netz "$summe" -H "Accept: application/octet-stream" --max-time 20 -o "$tmp/$AUSGABE.sha256" &&
		(cd "$tmp" && sha256sum -c --status "$AUSGABE.sha256") &&
		mkdir "$tmp/app" && tar -xzf "$tmp/$AUSGABE" -C "$tmp/app" --no-same-owner &&
		[ -x "$tmp/app/frame-office.arm64" ] && [ "$(cat "$tmp/app/version.txt")" = "$tag" ]; then
		rm -rf "${ORT:?}/versionen/$tag"
		mv "$tmp/app" "$ORT/versionen/$tag"
		local alt
		alt=$(jetzige)
		[ -n "$alt" ] && printf '%s' "$alt" >"$ORT/vorige"
		ln -sfn "versionen/$tag" "$ORT/aktuell.neu" && mv -T "$ORT/aktuell.neu" "$ORT/aktuell"
		# Den Starter selbst mitnehmen
		if [ -f "$ORT/versionen/$tag/frame-office.sh" ]; then
			cp "$ORT/versionen/$tag/frame-office.sh" "$ORT/frame-office.sh.neu" && chmod +x "$ORT/frame-office.sh.neu" &&
				mv "$ORT/frame-office.sh.neu" "$ORT/frame-office.sh"
		fi
		rm -rf "$tmp"
		# Nur die laufende und die vorige Version behalten
		local v
		for v in "$ORT"/versionen/*; do
			case "$(basename "$v")" in "$tag" | "$alt") ;; *) rm -rf "$v" ;; esac
		done
		echo "geladen $tag"
		return 0
	fi
	rm -rf "$tmp"
	echo "fehler"
	return 1
}

zurueck() { # letzte funktionierende Version wieder einsetzen
	local vorige
	vorige=$(cat "$ORT/vorige" 2>/dev/null)
	if [ -n "$vorige" ] && [ -d "$ORT/versionen/$vorige" ] && [ "$vorige" != "$(jetzige)" ]; then
		jetzige >"$ORT/gesperrt"
		ln -sfn "versionen/$vorige" "$ORT/aktuell.neu" && mv -T "$ORT/aktuell.neu" "$ORT/aktuell"
		return 0
	fi
	return 1
}

auto_an() {
	! grep -qs '^auto_update=false' "$HOME/.local/share/frame-office/einstellungen.cfg"
}

exec 9>"$ORT/sperre"
if [ "${1:-}" = "--aktualisieren" ]; then
	flock -w 60 9 || { echo "fehler"; exit 1; }
	aktualisieren
	exit $?
fi

if auto_an && flock -n 9; then
	aktualisieren
	flock -u 9
fi
exec 9>&-

export FRAME_OFFICE_STARTER="$ORT/frame-office.sh"
export FRAME_OFFICE_OK="$ORT/laeuft"
while :; do
	[ -x "$ORT/aktuell/frame-office.arm64" ] || { echo "Keine Version installiert. Bitte installieren.sh ausführen." >&2; exit 1; }
	rm -f "$FRAME_OFFICE_OK"
	"$ORT/aktuell/frame-office.arm64" "$@" >"$ORT/protokoll.txt" 2>&1
	code=$?
	[ $code -eq 42 ] && continue
	if [ $code -ne 0 ] && [ ! -s "$FRAME_OFFICE_OK" ] && zurueck; then
		continue
	fi
	exit $code
done
