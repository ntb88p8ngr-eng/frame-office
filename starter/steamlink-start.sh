#!/bin/bash
# Startet Valves Steam Link (ARM64, eigentlich für den Raspberry Pi) auf der Steam Frame.
# Das mitgelieferte steamlink.sh bricht ab, wenn es kein Debian findet. Hier passiert dasselbe ohne diese Abfrage:
# Umgebung setzen, Oberfläche starten und den Stream, den sie anfordert.
oben="${XDG_DATA_HOME:-$HOME/.local/share}/SteamLink"
[ -x "$oben/bin/shell" ] || { echo "Steam Link ist nicht vollständig installiert: $oben/bin/shell fehlt."; ls "$oben" "$oben/bin" 2>/dev/null | head -30; exit 2; }

export TOP="$oben" TMPDIR="$oben/.tmp"
mkdir -p "$TMPDIR"
auftrag="$TMPDIR/launch_cmdline.txt"
rm -f "$auftrag"
qt=$(ls -d "$oben"/Qt* "$oben"/qt* 2>/dev/null | sort -V | tail -1)
export PATH="$oben/bin:$PATH"
export LD_LIBRARY_PATH="$oben/lib${qt:+:$qt/lib}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}:$oben/lib-debian"
[ -n "$qt" ] && export QTDIR="$qt" QT_PLUGIN_PATH="$qt/plugins"
export SDL_GAMECONTROLLERCONFIG_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/Valve Corporation/SteamLink/controller_map.txt"
# Ohne das startet der Videodecoder von Qualcomm bei jedem Bildwechsel neu und das Bild bleibt grün
export STEAMLINK_V4L2_RESET_AFTER_LAST_BUF="${STEAMLINK_V4L2_RESET_AFTER_LAST_BUF:-1}"
unset QT_QPA_PLATFORM QT_STYLE_OVERRIDE QT_QPA_PLATFORMTHEME

fehlt=$(for b in "$oben/bin/shell" "$oben/bin/streaming_client" "${qt:-$oben}"/plugins/platforms/libqxcb.so; do [ -f "$b" ] && ldd "$b" 2>/dev/null; done | awk '/not found/ {print $1}' | sort -u | tr '\n' ' ')
[ -n "$fehlt" ] && echo "Der Brille fehlen Bibliotheken für Steam Link: $fehlt"

bericht() { # was man zur Fehlersuche wissen muss
	echo "----- Bericht Steam Link -----"
	sed -n 's/^PRETTY_NAME=//p;s/^VERSION_ID=//p' /etc/os-release 2>/dev/null
	echo "Paket: $(cat "$oben/version.txt" "$oben/.version" 2>/dev/null | head -2 | tr '\n' ' ')  Qt: ${qt:-keins}"
	echo "Fehlende Bibliotheken: ${fehlt:-keine}"
	file -b "$oben/bin/shell" 2>/dev/null | cut -c1-120
	ls "$oben" "$oben/bin" "$oben/lib" 2>/dev/null | head -60 | tr '\n' ' '
	echo
	command -v podman distrobox flatpak
}

while true; do
	beginn=$(date +%s)
	"$oben/bin/shell" -platform xcb "$@"
	code=$?
	if [ -f "$auftrag" ]; then
		befehl=$(cat "$auftrag")
		rm -f "$auftrag"
		# Leerer Auftrag heißt: Oberfläche neu starten
		[ -n "$befehl" ] && (cd "$oben" && eval "$befehl")
		continue
	fi
	# Kennt diese Fassung die Fenstergröße nicht, geht es ohne sie
	if [ "$code" -ne 0 ] && [ $# -gt 0 ] && [ $(($(date +%s) - beginn)) -lt 5 ]; then
		echo "Steam Link endete mit Code $code, neuer Versuch ohne Größenangabe."
		set --
		continue
	fi
	[ "$code" -ne 0 ] && { bericht; echo "Steam Link endete mit Code $code."; }
	exit "$code"
done
