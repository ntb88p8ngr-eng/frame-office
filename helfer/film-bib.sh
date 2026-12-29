#!/bin/sh
# Baut die Teile von FFmpeg, die der Filmhelfer braucht: film-bib.sh ZIELORDNER [aarch64|x86_64]
# Nur zum Lesen (MP4, WebM, OGV), ohne Netz, ohne GPL-Teile: FFmpeg steht hier unter der LGPL 2.1, siehe COPYING.LGPLv2.1 im Ziel.
set -eu
FASSUNG=n7.1.3
STAND=f46e514491172d15bd74b4abb1814cd2f05a763e
mkdir -p "$1"
ziel=$(cd "$1" && pwd)
arch=${2:-$(uname -m)}
[ -f "$ziel/fertig-$FASSUNG" ] && exit 0
bau=$(mktemp -d)
trap 'rm -rf "$bau"' EXIT
git -c advice.detachedHead=false clone -q --depth 1 --branch "$FASSUNG" https://github.com/FFmpeg/FFmpeg.git "$bau/ffmpeg"
[ "$(git -C "$bau/ffmpeg" rev-parse HEAD)" = "$STAND" ] || { echo "FFmpeg $FASSUNG ist nicht der erwartete Stand" >&2; exit 1; }
quer=
[ "$arch" = "$(uname -m)" ] || quer="--enable-cross-compile --cross-prefix=$arch-linux-gnu- --arch=$arch --target-os=linux"
cd "$bau/ffmpeg"
# shellcheck disable=SC2086
./configure --prefix="$ziel" $quer --enable-static --disable-shared --disable-everything --disable-programs --disable-doc --disable-network \
	--disable-autodetect --disable-avdevice --disable-avfilter --disable-postproc --disable-debug --enable-pic --enable-pthreads --enable-protocol=file \
	--enable-demuxer=mov,matroska,ogg,wav --enable-decoder=h264,vp8,vp9,theora,aac,vorbis,opus,mp3,flac,pcm_s16le \
	--enable-parser=h264,vp8,vp9,aac,vorbis,opus,mpegaudio,flac --enable-bsf=vp9_superframe_split >"$bau/configure.txt" || { tail -20 "$bau/configure.txt" >&2; exit 1; }
make -s -j"$(nproc)" >"$bau/make.txt" 2>&1 || { tail -20 "$bau/make.txt" >&2; exit 1; }
make -s install >/dev/null
cp COPYING.LGPLv2.1 "$ziel/"
: >"$ziel/fertig-$FASSUNG"
