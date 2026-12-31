#!/usr/bin/env bash
# Nach dem ersten Godot-Import ausführen. Braucht den geladenen Spracherkenner und die Klänge von alsa-utils, kein Mikrofon.
set -euo pipefail
cd "$(dirname "$0")/../.."
export SPRACHE_GUT="${SPRACHE_GUT:-$HOME/.local/share/frame-office-sprache}"
temp="$(mktemp -d)"
trap 'rm -rf -- "$temp"' EXIT
export SPRACHE_KAPUTT="$temp/kaputt" SPRACHE_TON="$temp/ton.f32"
mkdir -p "$temp/kaputt/bin" "$temp/kaputt/modell"
touch "$temp/kaputt/fertig" "$temp/kaputt/modell/tokens.txt"
printf '#!/bin/sh\nexit 1\n' > "$temp/kaputt/bin/sherpa-onnx-offline"
chmod +x "$temp/kaputt/bin/sherpa-onnx-offline"
python3 - "$SPRACHE_TON" <<'P'
import sys, wave, array
o = array.array('f')
for n in "Front_Center Front_Left Front_Right Rear_Center Rear_Left Rear_Right Side_Left Side_Right".split() * 2:
    r = wave.open(f'/usr/share/sounds/alsa/{n}.wav'); c = r.getnchannels(); k = r.getframerate() / 16000
    d = array.array('h', r.readframes(r.getnframes()))[::c]
    b = max(1, int(k))
    o.extend(sum(d[int(j * k):int(j * k) + b]) / b / 32768 for j in range(int(len(d) / k) - 1))
open(sys.argv[1], 'wb').write(o.tobytes())
P
export HOME="$temp" XDG_CONFIG_HOME="$temp/config" XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache"
unset OPENAI_API_KEY ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN
cat > "$temp/start.gd" <<'GDS'
extends SceneTree
func _initialize() -> void:
	start.call_deferred()

func start() -> void:
	var datei: GDScript = load("res://werkzeuge/sprache_pruefen.gd")
	if not datei or not datei.can_instantiate():
		quit(1)
		return
	var probe := datei.new() as Node
	root.add_child(probe)
	await probe.lauf()
	quit(probe.fehler)
GDS
timeout 90 "${GODOT:-godot}" --xr-mode off --headless --path app --script "$temp/start.gd" 2>&1 | tee "$temp/log"
! grep -Eq 'SCRIPT ERROR|FAIL' "$temp/log" && grep -q '^SPRACHE OK' "$temp/log"
