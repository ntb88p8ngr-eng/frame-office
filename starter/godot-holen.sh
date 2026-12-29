#!/usr/bin/env bash
# Lädt Godot für den Testraum, damit Godot-Projekte der Agents auf der Brille laufen. Offizielle Veröffentlichung auf GitHub,
# mit fester Prüfsumme verglichen. Braucht kein sudo.
#   godot-holen.sh        laden (rund 80 MB, danach 140 MB auf der Platte)
#   godot-holen.sh weg    wieder löschen
set -euo pipefail
ziel="${FRAME_OFFICE_GODOT:-${XDG_DATA_HOME:-$HOME/.local/share}/frame-office-godot}"
version=4.7.2
case "$(uname -m)" in
	aarch64) bau=arm64; summe=dd59918da086bd49bde2f5450b5e567ff8650cbde9abbd7b8f4ca1197ff8c609baa38834666d032deafb47099078d7822279e2a0e06e5665745468f26533e7e2 ;;
	x86_64) bau=x86_64; summe=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65 ;;
	*) echo "Für diese Bauart gibt es kein Godot."; exit 2 ;;
esac
if [ "${1:-}" = weg ]; then
	rm -f -- "$ziel/godot" "$ziel/godot.zip" "$ziel/fertig"
	rmdir -- "$ziel" 2>/dev/null || true
	echo "Gelöscht."
	exit 0
fi
for b in curl sha512sum; do command -v "$b" >/dev/null || { echo "Es fehlt das Programm $b."; exit 2; }; done
mkdir -p "$ziel"
name="Godot_v$version-stable_linux.$bau"
adresse="https://github.com/godotengine/godot/releases/download/$version-stable/$name.zip"
curl -fsSL --connect-timeout 15 --retry 3 -C - -o "$ziel/godot.zip" "$adresse" || { rm -f -- "$ziel/godot.zip"; curl -fsSL --connect-timeout 15 --retry 3 -o "$ziel/godot.zip" "$adresse"; }
echo "$summe  $ziel/godot.zip" | sha512sum -c --quiet - || { rm -f -- "$ziel/godot.zip"; echo "Die Prüfsumme stimmt nicht, der Download wurde verworfen."; exit 3; }
if command -v unzip >/dev/null; then unzip -p "$ziel/godot.zip" "$name" > "$ziel/godot.neu"
elif command -v bsdtar >/dev/null; then bsdtar -xOf "$ziel/godot.zip" "$name" > "$ziel/godot.neu"
else python3 -c 'import sys,zipfile,shutil; shutil.copyfileobj(zipfile.ZipFile(sys.argv[1]).open(sys.argv[2]), open(sys.argv[3],"wb"))' "$ziel/godot.zip" "$name" "$ziel/godot.neu"; fi
[ -s "$ziel/godot.neu" ] || { echo "Das Archiv ließ sich nicht auspacken."; exit 3; }
chmod 755 "$ziel/godot.neu"
mv -f -- "$ziel/godot.neu" "$ziel/godot"
rm -f -- "$ziel/godot.zip"
echo "$version" > "$ziel/fertig"
echo "Fertig."
