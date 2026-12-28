#!/usr/bin/env bash
# Valves Steam Link für ARM64 erwartet Bibliotheken aus Debian, SteamOS hat davon nicht alle.
# Holt genau die fehlenden aus Debian in den Ordner von Steam Link, geprüft mit Debians Signatur. Braucht kein sudo, ändert nichts am System.
set -euo pipefail

oben="${XDG_DATA_HOME:-$HOME/.local/share}/SteamLink"
ziel="$oben/lib-debian"
quelle="${TEILE_QUELLE:-https://deb.debian.org/debian}"
stand="${TEILE_STAND:-trixie}"
art="${TEILE_ART:-arm64}"
bereiche="${TEILE_BEREICHE:-main}"
[ -x "$oben/bin/shell" ] || { echo "Steam Link ist noch nicht geladen."; exit 2; }
for b in curl gpg ldd xz; do command -v "$b" >/dev/null || { echo "Es fehlt das Programm $b."; exit 2; }; done
command -v bsdtar >/dev/null || command -v ar >/dev/null || { echo "Es fehlt bsdtar oder ar zum Auspacken."; exit 2; }

qt=$(ls -d "$oben"/Qt* "$oben"/qt* 2>/dev/null | sort -V | tail -1 || true)
export LD_LIBRARY_PATH="$oben/lib${qt:+:$qt/lib}:$ziel"
fehlt() {
	{
		for b in "$oben/bin/shell" "$oben/bin/streaming_client" "${qt:-$oben}"/plugins/platforms/libqxcb.so "$ziel"/*.so*; do
			[ -f "$b" ] && ldd "$b" 2>/dev/null || true
		done
		true
	} | awk '/not found/ && $1 !~ /:$/ {print $1}' | sort -u
}
offen=$(fehlt)
[ -n "$offen" ] || { echo "Es fehlt keine Bibliothek."; exit 0; }
echo "Es fehlen: $(echo $offen)"

T=$(mktemp -d)
trap 'rm -rf "${T:?}"' EXIT
hol() { curl -fsSL --connect-timeout 10 --retry 2 -o "$2" "$quelle/$1"; }
if [ -n "${TEILE_SCHLUESSEL:-}" ]; then
	cp "$TEILE_SCHLUESSEL" "$T/schluessel"
else
	cat > "$T/schluessel" <<'SCHLUESSEL'
-----BEGIN PGP PUBLIC KEY BLOCK-----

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
=j8B4
-----END PGP PUBLIC KEY BLOCK-----
SCHLUESSEL
fi
export GNUPGHOME="$T/gpg"
mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --import "$T/schluessel"
hol "dists/$stand/InRelease" "$T/InRelease"
# Nur was wirklich unterschrieben ist, zählt: gpg gibt den geprüften Text aus
gpg --batch --status-fd 3 --decrypt "$T/InRelease" > "$T/Release" 2>/dev/null 3> "$T/status" || true
grep -q "^\[GNUPG:\] VALIDSIG " "$T/status" && [ -s "$T/Release" ] || { echo "Die Signatur von Debian stimmt nicht. Nichts wurde installiert."; exit 4; }
unset GNUPGHOME

# Datei aus dem Verzeichnis laden und mit der unterschriebenen Prüfsumme vergleichen
geprueft() {
	local soll
	soll=$(awk -v d="$1" '/^SHA256:/ {an = 1; next} /^[^ ]/ {an = 0} an && $3 == d {print $1; exit}' "$T/Release")
	[ -n "$soll" ] || return 1
	hol "dists/$stand/$1" "$2"
	echo "$soll  $2" | sha256sum -c --quiet - >/dev/null 2>&1 || { echo "Prüfsumme von $1 stimmt nicht."; exit 4; }
}
echo "Lade das Verzeichnis von Debian $stand …"
: > "$T/inhalt"
: > "$T/pakete"
geprueft "Contents-$art.gz" "$T/c.gz" && gzip -dc "$T/c.gz" >> "$T/inhalt"
for b in $bereiche; do
	geprueft "$b/Contents-$art.gz" "$T/c.gz" && gzip -dc "$T/c.gz" >> "$T/inhalt"
	geprueft "$b/binary-$art/Packages.xz" "$T/p.xz" && xz -dc "$T/p.xz" >> "$T/pakete"
done
[ -s "$T/inhalt" ] && [ -s "$T/pakete" ] || { echo "Debian liefert das Verzeichnis gerade nicht."; exit 3; }

mkdir -p "$T/lib"
geholt=" "
for runde in 1 2 3 4 5 6; do
	neu=""
	for so in $offen; do
		[[ "$so" =~ ^[A-Za-z0-9._+-]+$ ]] || continue
		# Paket suchen, das genau diese Datei im normalen Bibliotheksordner hat
		paket=$(awk -v s="$so" '{n = split($1, t, "/")} t[n] == s && $1 ~ /^(usr\/)?lib\/[a-z0-9_]+-linux-gnu\/[^\/]+$/ {split($NF, q, ","); m = split(q[1], r, "/"); print r[m]; exit}' "$T/inhalt")
		[ -n "$paket" ] || { echo "Zu $so gibt es kein Paket."; continue; }
		[[ "$geholt" == *" $paket "* ]] && continue
		zeile=$(awk -v p="$paket" 'BEGIN {RS = ""; FS = "\n"} $1 == "Package: " p {for (i = 1; i <= NF; i++) {if ($i ~ /^Filename: /) f = substr($i, 11); if ($i ~ /^SHA256: /) h = substr($i, 9)} print h, f; exit}' "$T/pakete")
		read -r summe pfad <<< "$zeile"
		[[ "$summe" =~ ^[0-9a-f]{64}$ && "$pfad" == pool/* && "$pfad" != *..* ]] || { echo "Zu $paket fehlt die Prüfsumme."; continue; }
		echo "Lade $paket"
		hol "$pfad" "$T/p.deb"
		echo "$summe  $T/p.deb" | sha256sum -c --quiet - >/dev/null 2>&1 || { echo "Prüfsumme von $paket stimmt nicht."; exit 4; }
		rm -rf "${T:?}/aus"
		mkdir "$T/aus" "$T/aus/deb" "$T/aus/inhalt"
		if command -v bsdtar >/dev/null; then
			bsdtar -xf "$T/p.deb" -C "$T/aus/deb"
			bsdtar -xf "$T"/aus/deb/data.tar.* -C "$T/aus/inhalt"
		else
			(cd "$T/aus/deb" && ar x "$T/p.deb")
			tar -xf "$T"/aus/deb/data.tar.* -C "$T/aus/inhalt" --no-same-owner
		fi
		find "$T/aus/inhalt" -path '*-linux-gnu/*.so*' -maxdepth 5 \( -type f -o -type l \) -exec cp -P {} "$T/lib/" \;
		geholt="$geholt$paket "
		neu=1
	done
	[ -n "$neu" ] || break
	mkdir -p "$ziel"
	cp -Pf "$T"/lib/* "$ziel/"
	offen=$(fehlt)
	[ -n "$offen" ] || break
done
if [ -n "$offen" ]; then
	echo "Es fehlt noch: $(echo $offen)"
	exit 5
fi
echo "Fertig: Alle Bibliotheken sind da ($(du -sh "$ziel" | cut -f1))."
