#!/usr/bin/env bash
# Zwischenablage des Linux-Desktops, den Frame Office gestartet hat: desktop-ablage.sh setzen TEXT | holen
# Plasma führt sie in Klipper, erreichbar über den eigenen D-Bus dieser Sitzung. Andere Sitzungen fasst das Skript nicht an.
set -u
for p in $(pgrep -u "$(id -u)" -x plasmashell); do
	umgebung=$(tr '\0' '\n' <"/proc/$p/environ" 2>/dev/null) || continue
	grep -q '^FRAME_OFFICE_PROGRAMM=Desktop$' <<<"$umgebung" || continue
	DBUS_SESSION_BUS_ADDRESS=$(sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p' <<<"$umgebung")
	[ -n "$DBUS_SESSION_BUS_ADDRESS" ] || continue
	export DBUS_SESSION_BUS_ADDRESS
	if [ "$1" = setzen ]; then
		timeout 3 dbus-send --session --type=method_call --dest=org.kde.klipper /klipper org.kde.klipper.klipper.setClipboardContents "string:$2"
	else
		timeout 3 gdbus call --session --dest org.kde.klipper --object-path /klipper --method org.kde.klipper.klipper.getClipboardContents >/dev/null 2>&1 || exit 4
		timeout 3 busctl --address="$DBUS_SESSION_BUS_ADDRESS" --json=short call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardContents 2>/dev/null |
			python3 -c 'import json,sys; sys.stdout.write(json.load(sys.stdin)["data"][0])'
	fi
	exit
done
exit 3
