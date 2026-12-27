#!/usr/bin/env bash
# Holt Valves Steam-Link-App für ARM64 (die Fassung für den Raspberry Pi) direkt von Valve,
# prüft Valves Signatur und legt sie in ~/.local/share/SteamLink ab. Braucht kein sudo.
set -euo pipefail

ZIEL="${XDG_DATA_HOME:-$HOME/.local/share}/SteamLink"
BASIS="${STEAMLINK_BASIS:-http://media.steampowered.com/steamlink/rpi}"
FINGER=BA23DAE64102FBE0BB140CE5387C648A24C0E740      # "Valve Steam Link Release Key"

[ "$(uname -m)" = aarch64 ] || [ -n "${STEAMLINK_BASIS:-}" ] || { echo "Nur für ARM64."; exit 2; }
adresse=""
for p in trixie/arm64 bookworm/arm64 arm64; do
	z=$(curl -fsL -m 12 "$BASIS/$p/public_build.txt" 2>/dev/null | head -1 | tr -d '[:space:]') || continue
	if [[ "$z" =~ ^https?://media\.steampowered\.com/steamlink/rpi/([A-Za-z0-9._/-]+\.tar\.[gx]z)$ ]] && [[ "$z" != *..* ]]; then
		adresse="$BASIS/${BASH_REMATCH[1]}"
	elif [[ "$z" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
		adresse="$BASIS/$p/steamlink-rpi-${p%%/*}-arm64-$z.tar.gz"
	else
		continue
	fi
	break
done
[ -n "$adresse" ] || { echo "Valve bietet unter $BASIS gerade keine ARM64-Fassung an, oder es gibt keine Verbindung."; exit 3; }
echo "Lade $adresse"
T=$(mktemp -d)
trap 'rm -rf "${T:?}"' EXIT
curl -fsSL --connect-timeout 10 -o "$T/paket" "$adresse"
curl -fsSL --connect-timeout 10 -o "$T/paket.sig" "$adresse.sig"
export GNUPGHOME="$T/gpg"
mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --import <<'SCHLUESSEL'
-----BEGIN PGP PUBLIC KEY BLOCK-----
Version: GnuPG v2

mQENBFVvmskBCAC4jYh/wyLWFgE8yVn7hQDa4yP/OIMsD2C49OAQIeovZIbVdLS4
ZlUgnQGbLae6amDVWaJTBzoKLuIK3qepyodIzRiQQdBJZ5gyV1b3Po7v8+UPPmsT
gxBdHmaVV4pbxSKmhRwdSSggdvRRUEz6DbYr1r5ZT5W5AYAZB30qI2s8Nu9GL5lq
rZttPJ40iBEtPnec2gHDaYWeONH900fvULtko6RihlABOyfdSrmapSdXkVKa0nni
l7j9QBh0VDTp9mNXqbWS+HLCcImUwIeRyVmFnLYtiZcm/CH/3mzaQaAy0WjOdjVD
HCxF9UohWDd3UexUd360hGvhVMkLvMfkRfMtABEBAAG0OVZhbHZlIFN0ZWFtIExp
bmsgUmVsZWFzZSBLZXkgPHN0ZWFtbGlua0BzdGVhbXBvd2VyZWQuY29tPokBOAQT
AQIAIgUCVW+ayQIbAwYLCQgHAwIGFQgCCQoLBBYCAwECHgECF4AACgkQOHxkiiTA
50BrCgf+M8M81KBvLGCf3JEfz0LVITSVDvNYOai/31qnOE1EC6VYQP0CtEkp7d2S
+UnGhDvS2jxvy7J4wSPcbvjfszkBrconrS75Wt1i/ZApIXFnxUY0evrefWozqc6m
4X0zagOyiRZyLX+vqUCwMe0SQIdTIPvIKeaoqXZvMmbnoZAkX0Z8boIIw/FKggwF
u26WXofe3z/c2YGCrW3/1vscsFMTDI5ItxVseJt202fW+9lElQjOjPrmheMTEOZg
znDxXUq5GzZ9Zv9r4Fz+p84mt6W9wpaMXriC2rOCGLft//aae8530vtx4OwwqLjT
T+aHD1bE1lL2iVZtu4CpcRVknHVrM7kBDQRVb5rJAQgAuB5mrhaPUreTowZ9lO9l
f0iOn26W5BWM3C1/KgPoQo59qCWmUog8cw9zYZdw4dUTgoZT9HA49QhZejmgGrFs
ovpcmdlAjSawroDJpt0zGiVmMqad8Nq400hb6XZLNdrf8hKergnCFKODQxob6XWO
D0oH3IK7bt/i9cL9Y30KgOEUIxDWXf8MaLo39E/ShVFfj6k8dzhtyb46S5NQgWdT
/iFMXxYjwN2L6X7yfAuh5lhdOMiw6QhSQrSZ2z6DRQQKLPZtgTIHPZmw4PY6mZeN
pw8DFGZpqvUGXH54nAmtrf8zpPeH1NnEivMKpyq1+N7Kc6KTx5Q1/Eo8CsxGFMIW
kwARAQABiQEfBBgBAgAJBQJVb5rJAhsMAAoJEDh8ZIokwOdA09oH/REJkUT0pdF6
J4lUqZY2pwDhv5Roo77FJfOb/H6182v0xxzv0vfKD+0LGBCbPBbCNRGGzbLzPAHY
JJUiujlUcAfP++4QAqL/fYAeD19L5J2GGSN3K0aFCgnlqQnVZUMiUx+p/h4p4g1n
+Ie9ocd1hyjWNkRBznNekoF6FL6sJQ/qn/OL3OJBET6H2MvgsEjJ7oeOpjKF5dJ/
olClj4cen8xgTYNFlxELFJRpTOSKozOIt12uR++lGsCi9uECxJxP01qBIgOTyvLw
l0LYZQs8UU8uoQiN0/TU/f28mab+9eh4EZJv2ttQmfcq/RpYX6gpJGcYJQyDoA8d
AX6m+QXmZnM=
=yB6a
-----END PGP PUBLIC KEY BLOCK-----
SCHLUESSEL
# Zählt nur, wenn genau dieser Schlüssel gültig unterschrieben hat
gpg --batch --status-fd 1 --verify "$T/paket.sig" "$T/paket" 2>/dev/null | grep -q "^\[GNUPG:\] VALIDSIG .*$FINGER" ||
	{ echo "Die Signatur stimmt nicht. Nichts wurde installiert."; exit 4; }
mkdir "$T/aus"
tar -xf "$T/paket" -C "$T/aus" --no-same-owner
[ -f "$T/aus/steamlink/steamlink.sh" ] || { echo "Im Paket fehlt steamlink.sh."; exit 5; }
mkdir -p "$(dirname "$ZIEL")"
[ -e "$ZIEL" ] && mv "$ZIEL" "$ZIEL.alt.$(date +%s)"
mv "$T/aus/steamlink" "$ZIEL"
chmod +x "$ZIEL/steamlink.sh"
echo "Fertig: $ZIEL"
