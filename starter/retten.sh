#!/usr/bin/env bash
# Einmalige Reparatur für bestehende Installationen nach dem Update auf v0.1.39.
# Funktioniert auch über curl | bash. Die Nutzerdaten liegen außerhalb des App-Ordners.
set -euo pipefail

ORT="${FRAME_OFFICE_ORT:-$HOME/.local/share/frame-office-app}"
VERSION=v0.1.37
PAKET=frame-office-linux-arm64.tar.gz
SHA256=d66a40d3f9d8e3cdd2974786e4408020c4309394e4380f9f800e985fb392764a

abbruch() { echo "$*" >&2; exit 1; }

vollstaendig() {
	[ -x "$1/frame-office.arm64" ] && [ -s "$1/frame-office.pck" ] &&
		[ -s "$1/frame-office.sh" ] && [ "$(cat "$1/version.txt" 2>/dev/null)" = "$VERSION" ]
}

retten() {
	[ "$(uname -m)" = aarch64 ] || abbruch "Bitte direkt auf der Steam Frame ausführen."
	[ -d "$ORT/versionen" ] || abbruch "Keine Frame-Office-Installation gefunden. Bitte installieren.sh verwenden."
	cd "$ORT"
	exec 8>start.lock 9>sperre
	flock -n 8 && flock -n 9 || abbruch "Frame Office oder ein Update läuft noch. Bitte zuerst beenden."
	local ziel="versionen/$VERSION" datei exe
	# Ältere Starter kennen start.lock noch nicht.
	for datei in /proc/[0-9]*/exe; do
		exe=$(readlink "$datei" 2>/dev/null) || continue
		case "$exe" in "$PWD"/versionen/*/frame-office.arm64) abbruch "Bitte Frame Office zuerst beenden." ;; esac
	done
	arbeit=$(mktemp -d "$PWD/.rettung.XXXXXXXX")
	trap 'rm -rf -- "${arbeit:?}"' EXIT
	if ! vollstaendig "$ziel" || [ "${1:-}" = --neu ]; then
		echo "Lade Frame Office $VERSION für die Steam Frame …"
		curl -fL --proto '=https' --proto-redir '=https' --retry 3 --connect-timeout 15 \
			"https://github.com/ntb88p8ngr-eng/frame-office/releases/download/$VERSION/$PAKET" -o "$arbeit/paket"
		(cd "$arbeit" && printf '%s  paket\n' "$SHA256" | sha256sum -c -) || abbruch "Prüfsumme falsch. Bisherige Installation unverändert."
		mkdir "$arbeit/app"
		tar -xzf "$arbeit/paket" -C "$arbeit/app" --no-same-owner
		vollstaendig "$arbeit/app" || abbruch "Unvollständiges Paket. Bisherige Installation unverändert."
		if [ -e "$ziel" ] || [ -L "$ziel" ]; then
			local alt
			alt=$(mktemp -d "$PWD/sicherung-$VERSION.XXXXXXXX")
			mv -T "$ziel" "$alt/app"
			mv -T "$arbeit/app" "$ziel" || { mv -T "$alt/app" "$ziel"; abbruch "Einsetzen fehlgeschlagen."; }
		else
			mv -T "$arbeit/app" "$ziel"
		fi
	else
		echo "Frame Office $VERSION ist bereits vorhanden."
	fi
	install -m 755 "$ziel/frame-office.sh" "$arbeit/starter"
	ln -s "$ziel" "$arbeit/aktuell"
	# v0.1.37 respektiert beide Sperrdateien. Ein späterer Fix darf geladen werden.
	printf '%s\n' v0.1.39 >"$arbeit/gesperrt"
	cp "$arbeit/gesperrt" "$arbeit/abgesichert"
	for datei in gesperrt abgesichert; do mv -fT "$arbeit/$datei" "$datei"; done
	mv -fT "$arbeit/starter" frame-office.sh
	mv -fT "$arbeit/aktuell" aktuell
	if [ "$(cat gut 2>/dev/null || true)" = v0.1.39 ]; then rm -f gut; fi
	rm -f versuche stand laeuft laufend sicher
	echo "Frame Office $VERSION ist aktiv. v0.1.39 ist gesperrt. Starte die Brille neu und öffne Frame Office über Steam."
}

retten "$@"
