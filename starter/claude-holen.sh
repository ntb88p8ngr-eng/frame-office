#!/usr/bin/env bash
# Installiert Claude Code mit dem offiziellen Skript von Anthropic (https://code.claude.com/docs/en/setup). Kein sudo, alles landet in ~/.local.
# Wird nur gestartet, wenn der Chef in den Einstellungen auf „Installieren“ tippt.
set -euo pipefail
command -v curl >/dev/null || { echo "Es fehlt das Programm curl."; exit 2; }
frei=$(df -Pk "$HOME" | awk 'NR==2 {print $4}')
[ "$frei" -gt 800000 ] || { echo "Zum Laden müssen 800 MB frei sein."; exit 2; }
t=$(mktemp -d)
trap 'rm -rf -- "${t:?}"' EXIT
# Erst ganz laden, dann ausführen: Ein abgerissener Download läuft so nicht halb
curl -fsSL --connect-timeout 15 --retry 2 -o "$t/install.sh" https://claude.ai/install.sh
head -c 2 "$t/install.sh" | grep -q '#!' || { echo "Die Antwort von claude.ai war kein Installationsskript."; exit 3; }
bash "$t/install.sh"
"$HOME/.local/bin/claude" --version
