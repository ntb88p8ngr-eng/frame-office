#!/usr/bin/env bash
# Simuliert nur die vom VR-Prozess gemeldeten Zustände, ohne Brille oder Netz.
set -euo pipefail
S=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf -- "${T:?}"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/konf" FRAME_OFFICE_ORT="$T/ort"
D="$FRAME_OFFICE_ORT"
mkdir -p "$D/versionen" "$HOME/.local/share/frame-office"
echo auto_update=false >"$HOME/.local/share/frame-office/einstellungen.cfg"
F="$D/frame-office.sh"
cp "$S/frame-office.sh" "$F"
for v in v0.1.37 v0.1.39 v0.1.40; do
	dir="$D/versionen/$v"
	mkdir -p "$dir"
	echo "$v" >"$dir/version.txt"
	echo Daten >"$dir/frame-office.pck"
	cat >"$dir/frame-office.arm64" <<'SH'
#!/usr/bin/env bash
set -eu
v=$(basename "$(dirname "$0")")
log="$FRAME_OFFICE_ORT/liste"
echo "$v" >>"$log"
case "$v" in
	v0.1.37) echo "$v" >"$FRAME_OFFICE_OK" ;;
	v0.1.39) exit 139 ;;
	v0.1.40)
		echo "Start: OpenXR ist nicht bereit. Versuch $(wc -l <"$log")"
		exit 75 ;;
esac
SH
	chmod +x "$dir/frame-office.arm64"
done

ln -s versionen/v0.1.40 "$D/aktuell"
echo v0.1.37 >"$D/gut"
echo v0.1.39 >"$D/vorige"
bash "$F"
test "$(readlink "$D/aktuell")" = versionen/v0.1.37
test "$(cat "$D/gesperrt")" = v0.1.40
test "$(tr '\n' ' ' <"$D/liste")" = "v0.1.40 v0.1.40 v0.1.37 "
grep -q 'Versuch 1' "$D/absturz.txt"
grep -q 'Versuch 2' "$D/absturz.txt"
echo "OK Zwei OpenXR-Fehler im normalen Start führen zurück zur v0.1.37"

# Eine schon bewährte Installation bei vorübergehend fehlendem SteamVR behalten.
ln -sfn versionen/v0.1.40 "$D/aktuell"
echo v0.1.40 >"$D/gut"
echo v0.1.37 >"$D/vorige"
rm -f "$D/gesperrt" "$D/abgesichert"
: >"$D/liste"
code=0
bash "$F" || code=$?
test "$code" = 75
test "$(wc -l <"$D/liste")" = 2
test "$(readlink "$D/aktuell")" = versionen/v0.1.40
test ! -e "$D/gesperrt"
echo "OK Fehlendes SteamVR sperrt keine bestätigte Version"

rm "$D/vorige"
bash "$F" --zurueck
test "$(readlink "$D/aktuell")" = versionen/v0.1.37
echo "OK Lokale v0.1.37 ohne alte Versionsangabe wiedergefunden"
