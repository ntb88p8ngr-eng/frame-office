#!/bin/sh
# Claude Code ruft das bei der Anmeldung als "Browser" auf. Die App öffnet die Adresse dann im Browser des Chefs.
[ -n "${FRAME_OFFICE_ADRESSE:-}" ] || exit 1
umask 077
printf '%s\n' "$1" > "$FRAME_OFFICE_ADRESSE.neu" && mv "$FRAME_OFFICE_ADRESSE.neu" "$FRAME_OFFICE_ADRESSE"
