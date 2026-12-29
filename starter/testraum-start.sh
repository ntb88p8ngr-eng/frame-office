#!/usr/bin/env bash
# Startet ein Spiel der Agents abgeschottet (bubblewrap), im eigenen unsichtbaren Bildschirm von Frame Office.
#   testraum-start.sh ART SPIELORDNER DATENORDNER START BREITE HOEHE [GODOT]
#   ART: godot (START = Ordner mit project.godot oder eine .pck), linux (START = Programm), python (START = .py)
# Das Spiel sieht: seine eigenen Dateien, einen eigenen Datenordner, Grafik, Ton, den virtuellen Controller und nur diesen Bildschirm.
# Es sieht nicht: deine Ordner, das Netz, andere Programme, die Zwischenablage. Kein sudo.
set -uo pipefail
art=$1 spiel=$2 daten=$3 start=$4 breite=$5 hoehe=$6 godot=${7:-}

case "/$start/" in */../*|//*) echo "Dieser Startpfad ist nicht erlaubt."; exit 2 ;; esac
[[ "$breite$hoehe" =~ ^[0-9]+$ ]] || exit 2
[ -d "$spiel" ] && [ -d "$daten" ] || { echo "Das Spiel ist nicht geladen."; exit 2; }
command -v bwrap >/dev/null || { echo "Hier fehlt bubblewrap. Ohne Container startet der Testraum nichts."; exit 3; }
nr=${DISPLAY:-}; nr=${nr#*:}; nr=${nr%%.*}
[[ "$nr" =~ ^[0-9]+$ ]] && [ -S "/tmp/.X11-unix/X$nr" ] || { echo "Der eigene Bildschirm fehlt."; exit 3; }
lauf=${XDG_RUNTIME_DIR:-/tmp}

# Dieser Bildschirm nimmt nicht an der gemeinsamen Zwischenablage teil
mkdir -p "$lauf/frame-office-zu" && echo $$ > "$lauf/frame-office-zu/$nr"
trap 'rm -f -- "$lauf/frame-office-zu/$nr"' EXIT
sleep 0.6

a=(--unshare-all --die-with-parent --new-session --hostname testraum --cap-drop ALL --clearenv
	--ro-bind /usr /usr --proc /proc --dev /dev --tmpfs /tmp --tmpfs /run --tmpfs /var --tmpfs /home --ro-bind-try /sys /sys
	--bind "$daten" /home/spiel --bind "$spiel" /spiel
	--perms 0700 --dir /run/spiel
	--setenv PATH /usr/local/bin:/usr/bin:/bin --setenv HOME /home/spiel --setenv USER spiel --setenv LANG "${LANG:-C.UTF-8}"
	--setenv XDG_RUNTIME_DIR /run/spiel --setenv XDG_SESSION_TYPE x11 --setenv SDL_VIDEODRIVER x11 --setenv APPIMAGE_EXTRACT_AND_RUN 1
	--setenv DISPLAY ":$nr" --ro-bind "/tmp/.X11-unix/X$nr" "/tmp/.X11-unix/X$nr")
bwrap --unshare-user --disable-userns --ro-bind / / true 2>/dev/null && a+=(--unshare-user --disable-userns)
for d in bin sbin lib lib32 lib64; do
	if [ -L "/$d" ]; then a+=(--symlink "$(readlink "/$d")" "/$d"); elif [ -d "/$d" ]; then a+=(--ro-bind "/$d" "/$d"); fi
done
for f in ld.so.cache ld.so.conf ld.so.conf.d fonts alternatives localtime vulkan glvnd drirc alsa asound.conf; do a+=(--ro-bind-try "/etc/$f" "/etc/$f"); done
for g in /dev/dri /dev/kgsl-3d0; do a+=(--dev-bind-try "$g" "$g"); done
if [ -n "${XAUTHORITY:-}" ] && [ -f "$XAUTHORITY" ]; then a+=(--ro-bind "$XAUTHORITY" /run/spiel/xauth --setenv XAUTHORITY /run/spiel/xauth); fi
ton=${PULSE_SERVER:-}; ton=${ton#unix:}; [ -S "$ton" ] || ton="$lauf/pulse/native"
[ -S "$ton" ] && a+=(--ro-bind "$ton" /run/spiel/pulse --setenv PULSE_SERVER unix:/run/spiel/pulse)
# Vom Eingabesystem nur der virtuelle Controller, keine Tastatur und kein echtes Gerät
a+=(--ro-bind-try /run/udev /run/udev)
for e in /sys/class/input/event* /sys/class/input/js*; do
	[ "$(cat "$e/device/name" 2>/dev/null)" = "Frame Office Controller" ] && a+=(--dev-bind-try "/dev/input/${e##*/}" "/dev/input/${e##*/}")
done

# Ein Spiel, das den Speicher vollschreibt, soll die Brille nicht mitreißen
grenze=()
if command -v systemd-run >/dev/null && systemd-run --user --scope -q --collect true 2>/dev/null; then
	grenze=(systemd-run --user --scope -q --collect -p MemoryMax=5G -p MemorySwapMax=512M -p TasksMax=800 -p CPUWeight=60)
fi

echo "== Container: ohne Netz, ohne Zugriff auf deine Dateien =="
case "$art" in
godot)
	[ -x "$godot" ] || { echo "Godot ist noch nicht geladen."; exit 3; }
	a+=(--ro-bind "$godot" /run/spiel/godot)
	if [ "${start##*.}" = pck ]; then
		"${grenze[@]}" bwrap "${a[@]}" --chdir /spiel -- /run/spiel/godot --main-pack "/spiel/$start" --resolution "${breite}x$hoehe" --position 0,0
	else
		"${grenze[@]}" bwrap "${a[@]}" --chdir /spiel -- /bin/sh -c '
			if [ ! -e "$1/.godot/frame-office" ]; then echo "== Bereite das Projekt vor =="; /run/spiel/godot --headless --path "$1" --import; mkdir -p "$1/.godot"; : > "$1/.godot/frame-office"; fi
			echo "== Los =="; exec /run/spiel/godot --path "$1" --resolution "$2" --position 0,0' sh "/spiel/$start" "${breite}x$hoehe"
	fi ;;
linux)
	chmod u+x -- "$spiel/$start"
	"${grenze[@]}" bwrap "${a[@]}" --chdir "$(dirname "/spiel/$start")" -- "/spiel/$start" ;;
python)
	"${grenze[@]}" bwrap "${a[@]}" --chdir "$(dirname "/spiel/$start")" -- python3 -u "/spiel/$start" ;;
*) echo "Unbekannte Art."; exit 2 ;;
esac
r=$?
echo "== Ende ($r) =="
exit $r
