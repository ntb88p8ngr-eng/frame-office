#!/bin/sh
# Baut den Fensterhelfer: bauen.sh ZIELORDNER [aarch64|x86_64]
set -eu
hier=$(cd "$(dirname "$0")" && pwd)
ziel=$1
arch=${2:-$(uname -m)}
cc=cc
[ "$arch" = "$(uname -m)" ] || cc="$arch-linux-gnu-gcc"
mkdir -p "$ziel"
# X11-Header sind auf allen Architekturen gleich
"$cc" -std=gnu11 -O2 -Wall -Wextra -idirafter /usr/include -o "$ziel/fenster" "$hier/fenster.c" "$hier/gamepad.c" -ldl
"${cc%gcc}strip" "$ziel/fenster" 2>/dev/null || strip "$ziel/fenster"
