#!/bin/bash
# Zeigt den Linux-Desktop (KDE Plasma) als Fenster: eine eigene, verschachtelte Sitzung, die SteamOS nicht stört.
# desktop-start.sh [BREITE HOEHE]
b=${1:-1920} h=${2:-1080}
unset LD_PRELOAD WAYLAND_DISPLAY QT_QPA_PLATFORM GDK_BACKEND SDL_VIDEODRIVER XDG_SESSION_TYPE
[ -n "$DISPLAY" ] || { echo "Kein Bildschirm (DISPLAY) vorhanden."; exit 2; }
if ! command -v startplasma-wayland >/dev/null; then
	command -v steamos-nested-desktop >/dev/null && exec steamos-nested-desktop
	echo "Auf diesem System fehlt der Plasma-Desktop (startplasma-wayland)."
	exit 3
fi
ordner="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/frame-office-desktop"
mkdir -p "$ordner"
# Plasma startet kwin über diesen Namen: so bekommt es die Fenstergröße mit
kwin=$(command -v kwin_wayland_wrapper || command -v kwin_wayland)
printf '#!/bin/sh\nexec %s --width %d --height %d --x11-display "%s" --no-lockscreen "$@"\n' "$kwin" "$b" "$h" "$DISPLAY" > "$ordner/kwin_wayland_wrapper"
chmod 700 "$ordner/kwin_wayland_wrapper"
export PATH="$ordner:$PATH"
exec dbus-run-session startplasma-wayland
