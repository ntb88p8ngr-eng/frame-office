#!/usr/bin/env bash
# Prüft Starter und Installer mit nachgestellten Versionen und einem nachgestellten GitHub
bash "$(dirname "$0")/retten.sh" || exit 1
bash "$(dirname "$0")/openxr.sh" || exit 1
S=$(cd "$(dirname "$0")/.." && pwd); T=$(mktemp -d); FEHLER=0; export HOME=$T/home XDG_CONFIG_HOME=$T/konf FRAME_OFFICE_ORT=$T/ort FRAME_OFFICE_API=http://127.0.0.1:8555 no_proxy=127.0.0.1 NO_PROXY=127.0.0.1 FRAME_OFFICE_TEST=1
mkdir -p $HOME $T/srv $FRAME_OFFICE_ORT
paket() { # tag verhalten
	d=$(mktemp -d $T/p.XXXX); echo "$1" >$d/version.txt; cp $S/frame-office.sh $d/; echo '<svg/>' >$d/frame-office.svg; head -c 3000000 /dev/urandom >$d/frame-office.pck
	printf '#!/bin/bash\nV=%s\necho "laeuft $V" >>%s/lauf\n%s\n' "$1" "$T" "$2" >$d/frame-office.arm64; chmod +x $d/frame-office.arm64; tar -czf $T/srv/$1.tgz -C $d .; }
soll() { if [ "$2" = "$3" ]; then echo "  ok      $1"; else echo "  FEHLER  $1: '$2' statt '$3'"; FEHLER=1; fi; }
paket v0.1.5 'sleep 1; echo $V >$FRAME_OFFICE_OK; sleep ${DAUER:-1}'
paket v0.1.6 'sleep 1; echo $V >$FRAME_OFFICE_OK; sleep 1'
paket v0.1.7 'echo kaputt; exit 139'
paket v0.1.8 'exit 143'
paket v0.1.9 '[ "${FRAME_OFFICE_SICHER:-}" = 1 ] || { echo nur sicher; exit 134; }; grep -q "hand_tracking=false" "$(dirname "$0")/override.cfg" && echo sicher >>'$T'/lauf; echo $V >$FRAME_OFFICE_OK'
paket v0.1.10 'echo $V >$FRAME_OFFICE_OK; [ -e '$T'/einmal ] || { touch '$T'/einmal; echo Ebenen; exit 139; }'
echo v0.1.5 >$T/srv/tag.txt; python3 $S/pruefung/github_attrappe.py 8555 $T/srv 20000 & W=$!; sleep 1
bash $S/installieren.sh 2>/dev/null | grep -E "Version|Fertig" | head -3
F=$FRAME_OFFICE_ORT/frame-office.sh; J() { basename $(readlink $FRAME_OFFICE_ORT/aktuell); }
soll "Installation" "$(J)" v0.1.5
kill $W; python3 $S/pruefung/github_attrappe.py 8555 $T/srv 500 & W=$!; sleep 1
echo v0.1.6 >$T/srv/tag.txt; t0=$(date +%s%N); (sleep .6; cat $T/lauf >$T/frueh) & DAUER=1 bash $F; soll "Startet sofort, ohne auf den Download zu warten" "$(cat $T/frueh)" "laeuft v0.1.5"
soll "Nach dem Beenden läuft kein Download weiter" "$(pgrep -fc "127.0.0.1:8555/a")" 0
A=$(stat -c %s $FRAME_OFFICE_ORT/laden/v0.1.6.tar.gz); echo "  Teil geladen: $A"
DAUER=8 bash $F; soll "Zweiter Start lädt den Rest" "$(J)" v0.1.6; soll "Fortgesetzt statt neu begonnen" "$([ $(tail -1 $T/srv/zugriffe) -ge $A ] && echo ja)" ja
soll "Stand" "$(cat $FRAME_OFFICE_ORT/stand)" "geladen v0.1.6"
: >$T/lauf; bash $F; soll "Neue Version läuft" "$(cat $T/lauf)" "laeuft v0.1.6"; soll "Gute gemerkt" "$(cat $FRAME_OFFICE_ORT/gut)" v0.1.6
kill $W; python3 $S/pruefung/github_attrappe.py 8555 $T/srv 50000 & W=$!; sleep 1
echo v0.1.7 >$T/srv/tag.txt; bash $F --aktualisieren; : >$T/lauf; bash $F 2>/dev/null; soll "Absturz: erst sicherer Modus, dann zurück zur guten" "$(tr '\n' ' ' <$T/lauf)" "laeuft v0.1.7 laeuft v0.1.7 laeuft v0.1.6 "; soll "Bericht mit beiden Abstürzen" "$(grep -c kaputt $FRAME_OFFICE_ORT/absturz.txt)" 2
soll "Gesperrte wird nicht wieder geladen" "$(bash $F --aktualisieren)" "gesperrt v0.1.7"; soll "Von Hand schon" "$(bash $F --aktualisieren --neu)" "geladen v0.1.7"
echo v0.1.8 >$T/srv/tag.txt; bash $F --aktualisieren; bash $F; soll "Von Steam beendet ist kein Absturz" "$? $(J)" "143 v0.1.8"
soll "Aufgeräumt, die gute bleibt" "$(ls $FRAME_OFFICE_ORT/versionen | tr '\n' ' ')" "v0.1.6 v0.1.8 "
kill $W; sleep .5; echo v0.1.9 >$T/srv/tag.txt; soll "Offline" "$(bash $F --aktualisieren 2>/dev/null)" offline
python3 $S/pruefung/github_attrappe.py 8555 $T/srv 50000 & W=$!; sleep 1
bash $F --aktualisieren; : >$T/lauf; bash $F; soll "Läuft im sicheren Modus weiter" "$(tr '\n' ' ' <$T/lauf)" "laeuft v0.1.9 laeuft v0.1.9 sicher "
: >$T/lauf; bash $F; soll "Bleibt im sicheren Modus" "$(tr '\n' ' ' <$T/lauf)" "laeuft v0.1.9 sicher "
soll "Sicherer Start ohne Kantenglättung" "$(grep '^anti_aliasing' "$FRAME_OFFICE_ORT/aktuell/override.cfg")" "anti_aliasing/quality/msaa_3d=0"
echo v0.1.10 >$T/srv/tag.txt; bash $F --aktualisieren; : >$T/lauf; bash $F; soll "Absturz kurz nach dem Start: gleich noch einmal, ohne Rückfall" "$(tr '\n' ' ' <$T/lauf)$(J) $(ls $FRAME_OFFICE_ORT/sicher 2>/dev/null)" "laeuft v0.1.10 laeuft v0.1.10 v0.1.10 "
paket v0.1.11 'kill -9 $PPID; exit 1'; echo v0.1.11 >$T/srv/tag.txt; bash $F --aktualisieren; : >$T/lauf
for i in 1 2 3 4 5; do bash $F 2>/dev/null; sleep .3; done; soll "Reißt den Starter mit: nach zwei Versuchen sicher, nach vier zurück" "$(tr '\n' ' ' <$T/lauf)$(J)" "laeuft v0.1.11 laeuft v0.1.11 laeuft v0.1.11 laeuft v0.1.11 laeuft v0.1.10 v0.1.10"
kill $W
# Umstieg vom ersten Starter: kennt nur "vorige" und "gesperrt", lässt Ordner laden.XXXXXX liegen
python3 $S/pruefung/github_attrappe.py 8555 $T/srv 50000 & W=$!; sleep 1
rm -f $FRAME_OFFICE_ORT/{gut,laufend,stand,laeuft,sicher,abgesichert,versuche}; mkdir $FRAME_OFFICE_ORT/laden.abc123
echo v0.1.6 >$T/srv/tag.txt; echo v0.1.6 >$FRAME_OFFICE_ORT/gesperrt; rm -rf $FRAME_OFFICE_ORT/versionen/v0.1.6; ln -sfn versionen/v0.1.10 $FRAME_OFFICE_ORT/aktuell
soll "Auch die Sperre des ersten Starters bleibt erhalten" "$(bash $F --aktualisieren) $(J)" "gesperrt v0.1.6 v0.1.10"
echo v0.1.6 >$FRAME_OFFICE_ORT/gesperrt; echo v0.1.6 >$FRAME_OFFICE_ORT/abgesichert; ln -sfn versionen/v0.1.10 $FRAME_OFFICE_ORT/aktuell; mkdir -p $FRAME_OFFICE_ORT/laden.abc123
bash $S/installieren.sh >"$T/install" 2>&1
soll "Installer respektiert die Sperre" "$? $(J) $(cat "$FRAME_OFFICE_ORT/gesperrt")" "1 v0.1.10 v0.1.6"
soll "Alte Reste weg" "$(ls -d $FRAME_OFFICE_ORT/laden.?????? 2>/dev/null)" ""
bash "$S/installieren.sh" --neu >"$T/install" 2>&1
soll "Nur explizites --neu gibt die Version frei" "$? $(J)" "0 v0.1.6"
: >$T/lauf; bash $F; soll "Läuft" "$(cat $T/lauf)" "laeuft v0.1.6"
D=$FRAME_OFFICE_ORT
rm "$D/aktuell/frame-office.pck"
soll "Fehlendes Datenpaket repariert" "$(bash "$F" --aktualisieren) $(stat -c %s "$D/aktuell/frame-office.pck")" "geladen v0.1.6 3000000"
paket v0.1.12 'if [[ "$*" == "--xr-mode off -- --flach" ]]; then echo Fenster >>'$T'/lauf; exit 0; fi; echo v0.1.5 >"$FRAME_OFFICE_OK"; exit 1'
echo v0.1.12 >$T/srv/tag.txt; bash "$F" --aktualisieren
: >"$T/lauf"; bash "$F" --flach
soll "Fensterdiagnose bestätigt keine VR-Version" "$(tail -1 "$T/lauf") $(cat "$D/gut")" "Fenster v0.1.6"
: >"$T/lauf"; bash "$F" 2>/dev/null
soll "Fremde Startbestätigung verworfen" "$(J) $(cat "$D/gut")" "v0.1.6 v0.1.6"
paket v0.1.13 'if [ ! -f '$T'/xr ]; then touch '$T'/xr; exit 75; fi; echo "$V" >"$FRAME_OFFICE_OK"'
echo v0.1.13 >$T/srv/tag.txt; bash "$F" --aktualisieren
rm -f "$D/vorige"     # Update wurde noch vom älteren Starter eingesetzt
: >"$T/lauf"; bash "$F"
soll "OpenXR erst beim zweiten Start bereit" "$(wc -l <"$T/lauf") $(cat "$D/gut")" "2 v0.1.13"
soll "Reserve vom alten Starter übernommen" "$(cat "$D/vorige")" v0.1.6
kill $W
flock "$D/start.lock" bash "$F" 2>/dev/null
soll "Kein doppelter Start" "$?" 1
flock "$D/sperre" bash "$F" --zurueck 2>/dev/null
soll "Kein Wechsel bei laufendem Download" "$? $(J)" "1 v0.1.13"
bash "$F" --zurueck 2>/dev/null
soll "Offline zurück trotz bereits bestätigter Version" "$? $(J) $(cat "$D/gesperrt")" "0 v0.1.6 v0.1.13"
bash "$F" --aktualisieren --neu >/dev/null 2>&1
soll "Fehlgeschlagener Download hebt keine Sperre auf" "$(cat "$D/gesperrt")" v0.1.13
rm -rf "${T:?}"
exit $FEHLER
