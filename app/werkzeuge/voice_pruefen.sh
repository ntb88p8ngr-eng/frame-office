#!/usr/bin/env bash
# Im Repository nach dem ersten Godot-Import ausführen. Kein Konto, Mikrofon oder Headset nötig.
set -euo pipefail
cd "$(dirname "$0")/../.."
temp="$(mktemp -d)"
trap 'rm -rf -- "$temp"' EXIT
export HOME="$temp" XDG_CONFIG_HOME="$temp/config" XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache"
unset OPENAI_API_KEY ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN
cat > "$temp/start.gd" <<'GDS'
extends SceneTree
func _initialize() -> void:
	start.call_deferred()

func start() -> void:
	var datei: GDScript = load("res://werkzeuge/voice_pruefen.gd")
	if not datei or not datei.can_instantiate():
		quit(1)
		return
	var probe := datei.new() as Node
	root.add_child(probe)
	await probe.lauf()
	quit(probe.fehler)
GDS
timeout 35 godot --xr-mode off --headless --path app --script "$temp/start.gd" 2>&1 | tee "$temp/log"
! grep -Eq 'SCRIPT ERROR|^ERROR|FAIL' "$temp/log" && grep -q '^VOICE OK' "$temp/log"
