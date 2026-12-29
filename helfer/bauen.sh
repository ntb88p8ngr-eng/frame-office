#!/bin/sh
# Baut Fensterhelfer und Kamerahelfer: bauen.sh ZIELORDNER [aarch64|x86_64] [probe]
# probe: dazu das Testfenster für den Selbsttest
set -eu
hier=$(cd "$(dirname "$0")" && pwd)
ziel=$1
arch=${2:-$(uname -m)}
cc=cc
[ "$arch" = "$(uname -m)" ] || cc="$arch-linux-gnu-gcc"
mkdir -p "$ziel"
# Die Header von X11 und PulseAudio sind auf allen Architekturen gleich
"$cc" -std=gnu11 -O2 -Wall -Wextra -idirafter /usr/include -o "$ziel/fenster" "$hier/fenster.c" "$hier/gamepad.c" "$hier/mikro.c" -ldl
"$cc" -std=gnu11 -O2 -Wall -Wextra -o "$ziel/frame-office-kamera" "$hier/kamera.c" "$hier/fremd/fca/fca_client.c"
"${cc%gcc}strip" "$ziel/frame-office-kamera" 2>/dev/null || strip "$ziel/frame-office-kamera"
"${cc%gcc}strip" "$ziel/fenster" 2>/dev/null || strip "$ziel/fenster"
[ "${3:-}" != probe ] || "$cc" -std=gnu11 -O2 -Wall -Wextra -o "$ziel/probe" "$hier/probe.c" -lX11
# Filmhelfer: FFmpeg wird einmal je Architektur gebaut und danach wiederverwendet
bib=${FILM_BIB:-$hier/build/ffmpeg-$arch}
"$hier/film-bib.sh" "$bib" "$arch"
"$cc" -std=gnu11 -O2 -Wall -Wextra -I"$bib/include" -o "$ziel/frame-office-film" "$hier/film.c" -L"$bib/lib" -lavformat -lavcodec -lswresample -lswscale -lavutil -lm -lpthread
"${cc%gcc}strip" "$ziel/frame-office-film" 2>/dev/null || strip "$ziel/frame-office-film"
cp "$bib/COPYING.LGPLv2.1" "$ziel/FFmpeg-LGPLv2.1.txt"
