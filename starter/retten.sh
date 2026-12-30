#!/usr/bin/env bash
# Rückkehr zu v0.1.37 nach fehlgeschlagenen Updates auf v0.1.39 oder v0.1.40.
# Funktioniert auch über curl | bash. Die Nutzerdaten liegen außerhalb des App-Ordners.
set -euo pipefail

ORT="${FRAME_OFFICE_ORT:-$HOME/.local/share/frame-office-app}"
VERSION=v0.1.37
PAKET=frame-office-linux-arm64.tar.gz
SHA256=d66a40d3f9d8e3cdd2974786e4408020c4309394e4380f9f800e985fb392764a

abbruch() { echo "$*" >&2; exit 1; }

vollstaendig() {
	[ -x "$1/frame-office.arm64" ] && [ -s "$1/frame-office.arm64" ] && [ -s "$1/frame-office.pck" ] &&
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
	# Der alte Starter versucht bei manueller Suche selbst eine gesperrte
	# Version erneut. Im Reparaturbetrieb wird nur das feste Paket gestartet.
	cat >"$arbeit/starter" <<'STARTER'
#!/usr/bin/env bash
set -uo pipefail
ort="${FRAME_OFFICE_ORT:-$HOME/.local/share/frame-office-app}"
app="$ort/versionen/v0.1.37"
if [ "${1:-}" = --aktualisieren ]; then
	echo "Updates pausieren bis zur erneuten Installation."
	exit 1
fi
exec 8>"$ort/start.lock" || exit 1
flock -n 8 || { echo "Frame Office läuft bereits." >&2; exit 1; }
# Ohne FRAME_OFFICE_STARTER startet auch die 30-Minuten-Suche in der App nicht.
unset FRAME_OFFICE_STARTER FRAME_OFFICE_OK FRAME_OFFICE_SICHER
if [ "${1:-}" = --flach ]; then
	shift
	set -- --xr-mode off -- --flach "$@"
fi
while :; do
	"$app/frame-office.arm64" "$@" 8>&- >"$ort/protokoll.txt" 2>&1
	code=$?
	if [ "$code" != 42 ]; then exit "$code"; fi
	sleep 2
done
STARTER
	chmod 755 "$arbeit/starter"
	bash -n "$arbeit/starter"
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
	# Vor dem ersten erneuten Start die alten Diagnosedaten und den Starter sichern.
	local sicherung
	sicherung=$(mktemp -d "$PWD/vor-reparatur.XXXXXXXX")
	for datei in frame-office.sh protokoll.txt absturz.txt gut vorige laufend laeuft versuche sicher stand gesperrt abgesichert; do
		if [ -f "$datei" ]; then cp -p -- "$datei" "$sicherung/"; fi
	done
	if [ -L aktuell ]; then readlink aktuell >"$sicherung/aktive-version"; fi
	if [ -f "$ziel/override.cfg" ]; then mv -- "$ziel/override.cfg" "$sicherung/override.cfg"; fi
	echo "Bisherige Startprotokolle und Versionsangaben gesichert unter $sicherung"
	for datei in absturz.txt protokoll.txt; do
		if [ -s "$sicherung/$datei" ]; then
			echo "Letzte Startmeldungen aus $datei"
			grep -E '^(Frame Office |Start:|Anzeige:|Error .*xrCreateInstance|SCRIPT ERROR:)' "$sicherung/$datei" | tail -n 15 || true
		fi
	done
	ln -s "$ziel" "$arbeit/aktuell"
	printf '%s\n' v0.1.40 >"$arbeit/gesperrt"
	cp "$arbeit/gesperrt" "$arbeit/abgesichert"
	for datei in gesperrt abgesichert; do mv -fT "$arbeit/$datei" "$datei"; done
	mv -fT "$arbeit/starter" frame-office.sh
	mv -fT "$arbeit/aktuell" aktuell
	rm -f gut vorige versuche stand laeuft laufend sicher
	echo "Frame Office $VERSION ist aktiv. Starte die Brille neu und öffne Frame Office über Steam."
	echo "Updates sind pausiert. Der normale Installationsbefehl hebt die Pause wieder auf."
}

retten "$@"
