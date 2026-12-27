# Frame Office

Native Linux-App (ARM64) für die Steam Frame: ein Chefbüro im 42. Stock mit einem eigenen Rechner darin, dem Chef-PC.
Die App läuft direkt auf der Brille. Ein PC ist nicht nötig.

## Installieren

Auf der Brille Konsole öffnen (Linux-Desktop) und eingeben:

```sh
curl -fsSL https://raw.githubusercontent.com/ntb88p8ngr-eng/frame-office/main/starter/installieren.sh | bash
```

Danach steht „Frame Office“ im Startmenü und, wenn Steam läuft, in der Steam-Bibliothek. Alles liegt im Benutzerordner, `sudo` ist nicht nötig.

Solange das Repo privat ist, braucht die Brille einen GitHub-Token, der dieses Repo lesen darf. Er gehört in
`~/.config/frame-office/github-token` (`chmod 600`). Bei einem öffentlichen Repo entfällt das.

## Bedienung

| | In VR | Am Bildschirm (`--flach`) |
|---|---|---|
| Zeigen und klicken | Controller zeigen, Abzug | Maus, Linksklick |
| Bildschirm antippen | Controllerspitze ans Glas | – |
| Rollen | Stick, während du auf den Monitor zeigst | Mausrad |
| Laufen | linker Stick | W A S D |
| Umsehen und drehen | rechter Stick | rechte Maustaste halten |
| Startseite | B, Y oder Menütaste | F1 |

## Chef-PC

Apps: Steam Link, Fenster, Dateien, Notizen, Fotos, Malen, Wetter, Uhr, Rechner, Neon-Schlange, Musik, Licht, Einstellungen.

**Steam Link** nutzt das vorinstallierte Steam. Läuft der PC-Stream in einem anderen Tab, erkennt die App sein Fenster und zeigt es auf dem Monitor.
**Fenster** macht dasselbe mit jedem anderen offenen Programm.

Notizen und Zeichnungen liegen in `~/FrameOffice`.

## Studio-Schreibtisch

Zweiter Schreibtisch mit 1 bis 6 Monitoren von 24 bis 50 Zoll. Jeder Monitor hat sein eigenes Chef-OS und merkt sich die zuletzt offene App.
Anzahl und Größe stellst du am Bedienfeld auf dem Tisch oder unter Einstellungen → Studio-Schreibtisch ein.

## Leistung

Licht und Spiegelbilder sind in Blender vorberechnet, zur Laufzeit gibt es keine Lichtquellen. Der Chef-PC zeichnet nur neu, wenn sich etwas ändert.
Dazu misst die App Bildrate und Grafikzeit und wählt aus fünf Qualitätsstufen. Fehlen Bilder, geht sie sofort eine Stufe zurück.
Die Messwerte stehen unter Einstellungen → Leistung, dort lässt sich die Stufe auch fest wählen.

## Updates

Jeder Push auf `main` wird geprüft und als Release gebaut. Der Starter holt neue Versionen beim Start, prüft die Prüfsumme und behält die vorige.
Stürzt eine neue Version beim Start ab, läuft wieder die alte. Die App sucht außerdem alle 30 Minuten und bietet einen Neustart an.

## Aufbau

- `app/` Godot-Projekt (4.7.2)
- `blender/` Büro und Skyline als Python-Skripte für Blender, dazu `buero.blend`
- `helfer/` kleines C-Programm, das Linux-Fenster spiegelt
- `starter/` Installer und Updater

Büro neu berechnen (braucht `pip install bpy oidn numpy pillow scipy opencv-python-headless`):

```sh
python3 blender/stadt.py bau/stadt 8192 18
cp bau/stadt/stadt.jpg app/assets/
mkdir -p bau/modell
python3 blender/buero.py backen bau/licht bau/stadt/stadt.npy bau/modell
cp bau/modell/anker.json app/assets/
python3 blender/kanten.py bau/licht bau/modell/buero.glb app/assets/buero.glb
godot --headless --path app -s werkzeuge/lichtkarten.gd -- "$PWD/bau/licht"
```

Selbsttest: `godot --path app -- --flach --test`

Schrift: Inter, SIL Open Font License. Wetterdaten: Open-Meteo.
