# Frame Office

Native Linux-App (ARM64) für die Steam Frame: ein Chefbüro im 42. Stock mit einem eigenen Rechner darin, dem Chef-PC.
Die App läuft direkt auf der Brille. Ein PC ist nicht nötig.

## Installieren

**Startprobleme mit v0.1.39 oder v0.1.40?** Bei einer bestehenden Installation kannst du [gezielt zu v0.1.37 zurückkehren](#wenn-frame-office-nicht-mehr-startet). Der normale Installationsbefehl lädt das neueste Release.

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
| Rollen | Stick, während du auf den Monitor zeigst: hoch, runter und zur Seite. In Web-Apps mit Medien-Steuerung (z. B. Spotify) rollt der rechte Stick, der linke spult | Mausrad |
| Laufen | linker Stick | W A S D |
| Teleport | rechten Stick nach vorn halten, zielen, loslassen; Stick drehen bestimmt die Blickrichtung | Reisemenü |
| Hinsetzen | Laser auf einen Stuhl oder ein Sofa richten: Der Punkt erscheint, Abzug setzt dich hin. Oder den Teleport darauf zielen | Punkt anklicken |
| Drehen, ein Schritt zurück | rechter Stick zur Seite, nach hinten | rechte Maustaste halten |
| Handmenü | A oder X | F2 |
| Dinge nehmen, werfen, heranholen | Greiftaste, Abzug benutzt das Gehaltene | Maus auf dem Ding, gedrückt halten |
| Schwebendes Fenster, Tastatur, Handmenü packen | Greiftaste | Leiste am Fenster |
| Controller aus einem Programm zurückholen | beide Greiftasten kurz halten | – |
| Rechtsklick | B oder Y, solange der Laser auf einem Bildschirm liegt | – |
| Startseite | Menütaste; B oder Y, wenn der Laser auf keinem Bildschirm liegt | F1 |

Wer im Sitzen spielt, wird beim Gehen auf Stehhöhe gehoben. Augenhöhe, Sticks und der Startpunkt stehen in den Einstellungen.

**Handmenü:** Schnellzugriffe, alle Orte und eigene Teleportpunkte, neue schwebende Fenster mit jeder App in wählbarer Größe (auch an der Ecke aufziehbar), Bilder an die Wand hängen, Foto machen, Lautstärke, Licht, Augenhöhe.

**Tastatur und Maus auf dem Tisch:** Sie funktionieren wirklich. Mit den Fingerkuppen tippen, die Maus greifen und schieben. Eingaben gehen an den Bildschirm des Tisches, auch in Linux-Programme. Die Belegung stellst du unter Einstellungen → Tastatur und Sprache ein.

**Einfügen:** Jede Tastatur hat eine Taste zum Einfügen, ein Rechtsklick auf ein Textfeld auch. Es zählt, was zuletzt kopiert wurde, egal in welchem Programm. Das Symbol mit dem Handy holt Text aus dem eigenen WLAN: Die Tastatur zeigt eine Adresse und einen Code, im Browser am Handy oder PC öffnest du die Adresse, gibst den Code ein, fügst den Text ein und sendest. So kommen auch Passwörter und API-Keys ohne Tippen in die Brille.

**Dateien vom Handy:** Dieselbe Seite nimmt auch Bilder, 3D-Modelle, Videos und alles andere, mehrere auf einmal. Es gibt sie über das Handy-Symbol, über „Vom Handy“ in Fotos, Poster, Modelle, Kino, Musik und Dateien und im Handmenü. Die Brille sortiert ein, was kommt:

| Datei | landet in |
|---|---|
| JPG, PNG, WebP, HEIC vom iPhone (das Handy wandelt es um) | Fotos (`FrameOffice/Bilder`), aufrecht gedreht |
| GLB, dazu STL, OBJ, FBX, glTF, auch als ZIP mit Texturen | Modelle (`FrameOffice/Modelle`), umgewandelt in GLB |
| MP4, MOV, WebM, MKV, OGV | Kino (`FrameOffice/Filme`), hochkant Gefilmtes steht aufrecht. HEVC geht nicht |
| MP3, OGG, WAV | Musik (`FrameOffice/Musik`) |
| alles andere | `FrameOffice/Empfangen` |

Die Größe begrenzt nur der freie Platz (1,5 GB bleiben immer frei). Reißt die Verbindung kurz ab, geht es danach weiter. Nichts wird überschrieben, ausführbar gemacht oder von selbst gestartet. Text und Dateien verschlüsselt das Handy mit dem Code, die Seite gibt es nur, solange du wartest (fünf Minuten nach der letzten Sendung ist Schluss), und nach fünf falschen Codes ist sie zu.

**Sprechen statt tippen:** Das Mikrofon auf der Tastatur schreibt, was du sagst, in das Textfeld oder Linux-Programm, in dem du gerade bist. Beim ersten Mal lädt Frame Office auf Wunsch einen Spracherkenner (rund 520 MB von GitHub, mit fester Prüfsumme). Er läuft danach ganz auf der Brille und erkennt 25 Sprachen von selbst. Ohne ihn geht es über einen OpenAI-Key. In Felder für Keys und Passwörter wird nicht diktiert. Programm: [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache-2.0), Modell: NVIDIA Parakeet TDT 0.6B v3 ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)).

**Schwebende Tastatur:** erscheint bei Textfeldern oder über das Handmenü. Beide Hände tippen gleichzeitig, mit Strahl oder Finger. Belegung: Deutsch, US, UK, Französisch, Schweiz. Zweite Seite: Fernbedienung für TV-Oberflächen.

## Räume

Chefbüro mit Studio-Tisch und Flipper, Lobby mit Aufzügen, zwei Teamräume, Büroleitung, Archiv mit Leinwand, Besprechung, Fitness, Cafeteria, Toiletten und ein zweites Chefbüro für später.
Fast alles darin lässt sich nehmen, werfen und zerbrechen. Aufräumen geht im Handmenü oder macht der Putzroboter. Jeder Raum hat eigene Lichtschalter.

### Etage 43

Mit dem Aufzug im Flur: hineingehen, 43 drücken. Oder über das Handmenü.

- **Statistik:** zwölf Bildschirme, jeder mit eigenem Chef-OS. Sie zeigen von Anfang an Insight-Ansichten (Ausgaben, Projekte, Leute je Monat …), GitHub und Überwachung. Welche App ein Monitor beim Start öffnet, stellst du dort unter Einstellungen → Bildschirme ein. Ohne echte Zahlen laufen gekennzeichnete Beispiele.
- **Meditation:** Projektor mit Touch, Räucherstäbchen, Gong, Klangschale, Brunnen. Der Traumfänger am Fenster lässt sich anklicken.
- **Gaming-Kammer:** Sitzsack, Mini-PC und Wandmonitor.
- **Testraum:** ein Container mit großem Schirm, in dem die Spiele deiner Agents laufen, siehe [Testraum](#testraum).

### Etage 44

- **Animationsstudio:** acht Zeichenplätze, Storyboardwand, Schnittplatz und eine kleine Trickfilmbühne. Hier arbeitet dein Team, wenn das Ziel eine Animation oder 3D-Modelle sind.
- **Kino:** fünfzehn Plätze, Leinwand, Vorhang. Beginnt ein Film, geht das Licht aus, und die Leinwand beleuchtet den Saal.
- **Modellgalerie:** 3D-Modelle als Projektion in der Mitte des Raums, sechs weitere klein auf Sockeln.

Wie man beides benutzt, steht unter [Filme und 3D-Modelle](#filme-und-3d-modelle).

### Tiefgarage und Atelier 07

Im Aufzug **U1** drücken. Unten stehen ein paar Autos, der weiße Sportwagen gehört dir (ein eigener Entwurf). Auf ihn zeigen und abdrücken: Die Lichter blinken, es wird schwarz, und du stehst zu Hause im **Atelier 07**. Bis zur ersten Fahrt ist das Apartment nirgends im Menü zu sehen, danach steht es bei den Reisezielen. Zurück in die Garage geht es durch die Wohnungstür.

- Wohnraum mit Küche, Schlafzimmer, Bad und Balkon stammen aus dem Originalmodell des Hausherrn, samt Möbeln, Pflanzen, Texturen und Aussicht.
- **PC:** Auf dem gebogenen Monitor läuft ein eigenes Chef-OS. Es lässt sich mit Laser und Finger bedienen und mit der Tastatur und der Maus, die auf dem Tisch liegen. Der zweite Monitor daneben steht hochkant und hat sein eigenes Chef-OS: Widgets oben, Symbole darunter, Apps über die volle Höhe. Anordnung und Widgets stellst du dort getrennt ein.
- **Fernseher:** ebenfalls ein eigenes Chef-OS.
- **Plattenspieler** hinter dem Sofa: antippen startet und hält die Musik an, auch die aus Spotify. Läuft nichts, liegt eine eigene Platte auf.
- Die Lichtschalter an der Wand schalten links die Lampen, rechts das Neon. Die Badspiegel spiegeln wirklich.

### ChefAI

ChefAI sitzt auf dem Schreibtisch oder fliegt mit dir. Er bedient Chef-OS, Linux und die Agents. Unter **Einstellungen → ChefAI und Figuren → Gespräch** wählst du den Sprachmodus.

Wähle unter **Standort** die Option **Folgt mir**. Zeige mit dem Laser auf ChefAI, halte die **Greiftaste** und bewege ihn an die gewünschte Stelle im Blickfeld. Am Bildschirm ziehst du ihn mit der linken Maustaste. Ein kurzer Klick öffnet wie bisher das Gespräch.

Beim Loslassen merkt sich ChefAI seine Position relativ zur Blickmitte. Wenn du dich drehst, den Kopf neigst oder den Raum wechselst, bleibt er an dieser Stelle im Sichtfeld. In Wandnähe weicht er aus. Der Platz bleibt auch nach einem Neustart und beim Wechsel der Figur erhalten. Mit **Einstellungen → ChefAI und Figuren → Flugposition → Position zurücksetzen** holst du ihn wieder nach rechts unten.

- **Klassisch** ist bei der ersten Einrichtung aktiv. Wähle das Textmodell oder lass ChefAI automatisch zwischen deinen Zugängen wählen. Die Spracherkennung läuft lokal oder über OpenAI. Die Ausgabe startet mit „Nur Text“. „Über OpenAI vorlesen“ übermittelt den Antworttext zur Vertonung an OpenAI, auch wenn Claude den Text geschrieben hat.
- **OpenAI direkt** verwendet für Mikrofon und Tastatureingaben die [Realtime-API](https://developers.openai.com/api/docs/guides/realtime-conversations). Hinterlege unter **Einstellungen → KI-Zugänge** deinen eigenen OpenAI-API-Key. Wähle Realtime 2.1 Mini für kurze Reaktionszeiten oder Realtime 2.1. Die KI-Stimmen Marin, Cedar und Shimmer sind wählbar. Auch mit „Nur Text“ bleibt ChefAI in diesem Modus bei OpenAI. Claude-Abo, bisherige Modellauswahl und die Einstellungen der Mitarbeiter bleiben erhalten.

Tippe auf die Figur oder das Mikrofon und sprich, sobald es bereit ist. Eine Pause oder erneutes Antippen beendet deine Eingabe. Die Antwort kommt direkt aus der Richtung der Figur. Tippe beim Sprechen auf die Figur, um sie zu unterbrechen und selbst weiterzusprechen. Mit „Nach der Antwort weiter zuhören“ öffnet sich das Mikrofon nach einer gesprochenen Runde erneut. Diese Funktion ist anfangs aus. Stopp, Schließen und längere Stille beenden die Aufnahme.

Im Direktmodus gehen während der Aufnahme Mikrofonton, eingegebener Text, Gesprächskontext und Ergebnisse ausgeführter Aktionen an OpenAI. Für ein leeres Gespräch wähle vor dem Wechsel „Neu“. Die Mitschrift dient dem Verlauf auf der Brille und ist separat kostenpflichtig. Frame Office speichert für diesen Verlauf Text und keine Audiodateien. Bei fehlendem Key oder Verbindungsfehler bleibt ChefAI beim gewählten Modus. Linux-Befehle, Dateizugriffe, Bildschirmfotos und neue bezahlte Aufträge bestätigst du im Direktmodus in der Sprechblase.

**Verlauf:** Jedes Gespräch mit ChefAI bleibt auf der Brille gespeichert. „Verlauf“ in seiner Sprechblase zeigt alle, mit Suche, Weiterführen und Löschen. Auf dem großen Bildschirm stehen sie in der Claude-App unter „ChefAI“. Er kann auch selbst nachsehen: „Was haben wir gestern besprochen?“

**Claude über dein Abo:** Unter Einstellungen → KI-Zugänge installierst du auf Wunsch das offizielle [Claude Code](https://code.claude.com/docs/en/setup) und meldest dich dort mit deinem Claude-Konto an (Pro, Max oder höher). Die Claude-App und ChefAI mit automatischer Auswahl verwenden dann dein Abo. Über „Anmeldung öffnen“ kommst du während der Anmeldung wieder zum Browser. Die Anmeldung läuft auf der Seite von Anthropic in deinem Browser, Frame Office sieht keine Zugangsdaten. Claude Code bekommt keine eigenen Werkzeuge für Dateien oder Befehle, nur die von Frame Office mit denselben Rückfragen. Das ist für dich auf deiner eigenen Brille gedacht: Wer die App an andere weitergibt, muss die [Regeln von Anthropic](https://code.claude.com/docs/en/legal-and-compliance) beachten. Die Agents im Büro arbeiten in der Cloud und brauchen weiter einen API-Key.

Unter **Einstellungen → ChefAI und Figuren** wählst du für ChefAI **PIP** mit türkisfarbenem Gesicht, **BOLT** mit zwei Plasmadüsen und Greifzangen oder **KITE** mit schwenkbaren Flügeln. In Ruhe lassen die drei ihre Arme seitlich hängen und blinzeln gelegentlich. Beim Zuhören, Nachdenken, Sprechen und bei Rückfragen ändern sich Gesicht und Haltung. Auf dem Schreibtisch winkeln sie die Unterarme leicht nach vorne an. Für die Mitarbeiter stehen Büroroboter, Menschen, Astronauten oder eine Mischung zur Wahl.

Im klassischen Modus laufen einfache lesende Befehle sofort. Alles andere fragt vorher nach. Der Schalter „Ohne Rückfrage handeln“ hebt das auf, außer bei Löschen, Systemeingriffen, Downloads, geschützten Dateien und Entlassungen.

### Kosten und Nutzung

**Einstellungen → Kosten und Nutzung** zeigt die Werte für heute und den laufenden Monat. Mit dem Pfeil zum Aktualisieren holst du den aktuellen Stand.

- Die USD-Schätzung umfasst direktes GPT-Audio, Text und Kontext, Mitschrift, Vorlesen sowie unterstützte API-Modelle in ChefAI und der Claude-App. Die App rechnet pro Antwort anhand der gemeldeten Tokens, einschließlich Cache-Treffern. GPT-Transcribe wird nach Dauer berechnet, die Kosten von Mini TTS werden über die erzeugte Audiolänge angenähert. Fehlende Tarife und unterbrochene Anfragen können offen bleiben. Die Kosten der Agents erscheinen separat.
- Die Tageswerte stehen in einer lokalen Datei für bis zu 62 erfasste Tage. Sie enthalten keine Schlüssel, Gesprächsinhalte oder Fenstertitel. Die Erfassung der Anzeigezeit kannst du abschalten. Sichtbare Desktop- und Web-Apps zählen jeweils einmal, auch wenn du dasselbe Programm auf zwei Monitoren anzeigst.
- Abos werden extern abgerechnet. Trage den tatsächlichen Monatspreis je Abo einmal in Euro ein. Ein leeres Feld entfernt den Preis. In der Monatsansicht berechnet die App daraus den Durchschnitt je erfasster Anzeigestunde. Er ist unabhängig von möglichen zusätzlichen API-Kosten.

Preisgrundlagen vom 30.12.2026 sind die Standardtarife von [OpenAI](https://developers.openai.com/api/docs/pricing), [GPT-Transcribe](https://developers.openai.com/api/docs/models/gpt-transcribe) und [Anthropic](https://platform.claude.com/docs/en/about-claude/pricing). Preise, Steuern, Rabatte und Nutzungsgrenzen können abweichen. Maßgeblich ist die Abrechnung beim Anbieter.

## Chef-PC

Apps: Steam Link, Claude, ChatGPT, Überwachung, Fenster, Desktop, YouTube TV, Programme, Taskmanager, Dateien, Notizen, Fotos, Malen, Wetter, Uhr, Rechner, Neon-Schlange, Musik, Licht, Spotify, Finanzen, FruitBasket, Insight, GitHub, Einstellungen.

**PC-Stream im Büro:** SteamVR lässt nur eine VR-App gleichzeitig zu, deshalb endet ein Steam-Link-Stream, sobald Frame Office (oder ein anderes VR-Spiel) startet.
Als eigenes Fenster läuft der PC dagegen auf dem Monitor weiter. Zwei Wege, beide in der App Steam Link:

- **Steam Link** in Valves Fassung für ARM64 (gedacht für den Raspberry Pi). Die App holt sie direkt von Valve und prüft Valves Signatur. Fehlen der Brille Bibliotheken, lädt sie die auf Wunsch aus Debian nach, geprüft mit Debians Signatur. Auf der Steam Frame noch nicht erprobt.
- **[Moonlight](https://flathub.org/apps/com.moonlight_stream.Moonlight)** mit Sunshine auf dem PC: installieren, einmal koppeln, verbinden. Auf Wunsch verbindet es sich bei jedem Start selbst.

**Steam Link** nutzt das vorinstallierte Steam. Läuft der PC-Stream in einem anderen Tab, erkennt die App sein Fenster und zeigt es auf dem Monitor.
**Fenster** zeigt die offenen Programme. Mit **Wechseln** kommst du auch aus einer laufenden Web-App direkt in die Liste. „Fortsetzen“ führt dich zur aktuellen App zurück. Unter „Taskmanager“ kannst du ein Programm beenden.

**ChatGPT** öffnet chatgpt.com mit eigenem Browserprofil. Du meldest dich dort mit deinem Konto an. Die API-Zugänge der Büro-Agents sind davon unabhängig.

**ARD, Twitch und andere Web-Apps** öffnen auf dem Monitor eine eigene Ansicht mit Zurück, Neuladen, Tastatur und Fensterwechsel. Bei Videos und Musik erscheinen zusätzliche Tasten. Im Vollbild holst du die Leiste über den oberen Rand zurück. Zurück schließt zuerst einen Dialog oder verlässt das Vollbild. Anmelde- und Zustimmungsdialoge bedienst du selbst. Bleibt der Laser gesperrt, prüfe „Eingaben aktivieren“. Fehlt ein Browser, kannst du über FruitBasket einen installieren.

**Claude** chattet über deinen API-Key von Anthropic oder öffnet claude.ai. Mit „Zugriff auf die Brille“ bedient Claude auch das Chef-OS und das Linux der Brille.
Jeder Befehl und jeder Dateizugriff wird vorher angezeigt und läuft erst nach „Erlauben“. API-Keys liegen nur auf der Brille in `~/.config/frame-office/schluessel.cfg`.

**Controller im Programm:** In der allgemeinen Fensterleiste wählst du, was die Controller dort tun. Web-Apps verwenden das passende Profil. Die Wahl wird je Programm gemerkt.

- *Laser*: Der Strahl ist die Maus, der Abzug klickt, der Stick rollt.
- *Medien* (von selbst bei Twitch, ZDF, ARD, YouTube im Browser, Netflix, VLC und anderen Videoprogrammen): Laser klickt, Stick rollt und spult, A hält an, B geht zurück (aus dem Vollbild zuerst ins normale Bild), X Vollbild, Y Ton.
- *Fernbedienung*: Stick und Tasten werden zu Pfeiltasten, Enter und Zurück, ideal für YouTube TV.
- *Gamepad*: ein virtueller Controller, den Spiele erkennen. Der Laser bedient dann nur noch die Leiste, sie kommt am oberen Bildrand.

**Eine Zwischenablage für alles:** Was du im Chef-OS kopierst, liegt sofort in jedem Linux-Programm, im Linux-Desktop und in SteamOS bereit, und umgekehrt. Jeder Text im Chef-OS lässt sich mit Rechtsklick kopieren. Was ein Passwortmanager als geheim kennzeichnet, wandert nicht weiter. Abschalten: Einstellungen → Programme und Stream. In einen gestreamten PC (Steam Link, Moonlight) kommt der Text über „Einfügen“ auf der schwebenden Tastatur: Frame Office tippt ihn dort ein, mit der Belegung aus Einstellungen → Tastatur und Sprache. Sie muss zu der des PCs passen.

**Hinaus geht es immer gleich:** B halten oder Menütaste (beim Gamepad die Menütaste halten), oder das ✕ oben links im Bild. Es erscheint, sobald sich der Laser im Bild bewegt; daneben liegt „Zurück“. Videos halten dabei an, Musik läuft weiter. Schaust du woanders hin oder hältst beide Greiftasten, gehören die Controller wieder dir.

**Bildrate der Programme:** Das Fenster, auf das du schaust, läuft mit bis zu 60 Bildern je Sekunde, die anderen langsamer. Dauert das Abholen der Bilder zu lange, werden sie bei Bewegung kleiner übertragen und im Stillstand scharf nachgereicht. Die Leiste zeigt Bilder je Sekunde, Abholzeit und Bildgröße. YouTube TV startet in 720p, 1080p ist in seiner App wählbar.

**Schärfe:** Die nächsten Bildschirme zeigt SteamVR direkt auf den Linsen an, ohne Umweg über das gerenderte Bild. Bleibt einer schwarz, unter Einstellungen → Bildschirme ausschalten.

**Programme** listet die verfügbaren Linux-Programme. Sie öffnen sich auf dem Monitor oder schwebend im Raum: verschieben, Größe, Wölbung, an die Hand heften, Kino.
Mit „Zur Startseite“ bekommen sie ein eigenes Symbol, langes Drücken zeigt die Auswahl.

Notizen und Zeichnungen liegen in `~/FrameOffice`.

### Hauptmenü anpassen

„Anordnen“ unter den Symbolen (oder ein Symbol lange drücken) macht alles verschiebbar: auf andere Felder und Seiten, in die Leiste, aufeinander für Ordner. Das Minus blendet aus, „Rückgängig“ nimmt den letzten Schritt zurück. Raster, Symbolgröße, Platz der Leiste (unten, oben, links, rechts, aus), Widgets, Akzentfarbe und die Schnellzugriffe im Handmenü stehen unter Einstellungen → Hauptmenü. Auf Wunsch bekommt jeder Monitor sein eigenes Menü.

### Poster

Bild oder Vorlage wählen, Text, Farben, Format und Rahmen einstellen, „Im Raum aufhängen“, auf eine Wand zeigen, Abzug. Geht in jedem Raum. Ein hängendes Poster anklicken zum Ändern, Umhängen oder Abnehmen. Bilder kommen aus den Ordnern der Brille, von einer Adresse oder über „Vom Handy“.

### Widgets

Links auf der Startseite: Uhr, Wetter, Musik, Finanzen, Kalender, Notiz, System, Agents, Schnellschalter, Weltuhr und Foto, je nach Art klein, mittel oder groß.
Wischen blättert, „Anpassen“ oder langes Drücken öffnet das Bearbeiten. Widgets fragen nur Daten ab, solange man sie sieht.

### Musik und Spotify

Die App **Spotify** öffnet ausschließlich den Web-Player in einem eigenen Profil. Melde dich auf der Spotify-Seite an. Für geschützte Wiedergabe muss der Browser den erforderlichen Kopierschutz unterstützen. Eine separate Spotify-Client-ID wird nicht mehr gebraucht.

Die App-Leiste bietet vorheriger Titel, Wiedergabe oder Pause und nächster Titel. Das Musik-Widget steuert weiterhin die Player, die sich über MPRIS auf der Brille melden. Frühere Linux-Verknüpfungen zu Spotify und Riff werden ausgeblendet. Bereits installierte Pakete und vorhandene Kontodaten bleiben erhalten.

### FruitBasket

App Store mit drei Quellen. Installiert wird nur, was man antippt, alles im Benutzerordner. Neue Apps landen auf der Startseite.

- **Linux** von Flathub mit Suche, Größe und Prozessor. Apps nur für x86-64 sind gekennzeichnet und lassen sich nicht installieren.
- **Web-Apps** wie Xbox Cloud Gaming, YouTube oder Twitch im eigenen Browserprofil. Frame Office bevorzugt Chrome, Chromium oder Brave im App-Modus. Firefox ist ein Ausweichweg mit eigener Browseroberfläche.
- **Android** von F-Droid, jede Datei gegen SHA-256 geprüft. SteamOS 0.5 nimmt sie über „Zu Steam hinzufügen“ an und startet sie mit Lepton. Findet die App keinen Android-Unterbau, bleibt es beim Herunterladen. Auf der Steam Frame noch nicht erprobt.

**Codex** findest du als optionale Web-App in FruitBasket unter „Werkzeuge“. Sie öffnet [Codex](https://chatgpt.com/codex/) in einem eigenen Profil. Melde dich mit deinem Konto an. Der Funktionsumfang hängt von deinem Zugang ab. Für ChefAI ist diese Installation optional.

Der Katalog steht in `app/daten/fruitbasket.json`. Die App lädt die neueste Fassung aus `main` nach, sobald `stand` höher ist. Einträge haben eine Art (`flathub`, `web`, `android`) und eine Kennung oder https-Adresse, Befehle sind nicht möglich.

### Finanzen

Beobachtungsliste und Bestand für Aktien, ETFs und Krypto mit Verlauf über einen Tag bis fünf Jahre, umgerechnet in Euro. Kein Handel, keine Anlageberatung, Kurse verzögert.
Aktien und ETFs kommen über die inoffizielle Chart-Schnittstelle von Yahoo Finance, Krypto von CoinGecko, die Umrechnung von Frankfurter (EZB). Fällt eine Quelle aus, bleiben die letzten Kurse stehen.

### Insight

Schaubilder aus dem Büro: Ausgaben, Projekte, Leute je Monat, Tokens, Aufträge, Fragen mit Antwortzeit, Commits, Dateien und eine Zeitleiste, wer wann gearbeitet hat.
Art, Zeitraum, Gruppierung und Farbe merkt sich jeder Monitor. Zeigt eine Viertelminute lang niemand darauf, verschwindet die Bedienung und die Zahlen werden größer.
Die Daten schreibt Frame Office seit dieser Version selbst mit (`~/.local/share/frame-office/chronik.json`, höchstens 400 Tage). Es sind nur Zahlen, Namen und kurze Titel. „Beispiel ansehen“ zeigt erfundene, so beschriftete Werte.

**App beim Start:** Unter Einstellungen → Bildschirme legt jeder Monitor fest, welche App und Ansicht er nach dem Öffnen zeigt.

### GitHub

Anmelden mit einem fein begrenzten Token (empfohlen) oder mit einem Code über eine eigene OAuth- oder GitHub-App. Der Token liegt bei den API-Keys.
Unter Repos schaltest du einzeln frei, wo deine Leute schreiben dürfen; voreingestellt ist nichts. Sie arbeiten im Zweig `frame-office/<projekt>`, in den Hauptzweig nur mit eigenem Schalter. Claude hält sich in der Cloud daran, weil es im Auftrag steht. Erzwingen kann das nur der Schutz des Hauptzweigs auf GitHub, die App zeigt, ob er an ist.
Jeder committet unter seinem Namen, etwa „Mira (Frame Office)“, mit den Zeilen `Agent:` und `Agent-Rolle:`. Die Übersicht zeigt Commits je Person mit Diff. Pull Requests legst nur du an, mit einem Tippen.

### Taskmanager

**Taskmanager** zeigt laufende Programme und ihre Fenster. „Anzeigen“ öffnet eine App wieder. „Fenster“ zeigt alle verfügbaren Fenster einzeln. „Unsichtbare beenden“ überspringt laufende Starts und Prozesse unter 30 Sekunden. Bei einer unvollständigen Fensterabfrage ist diese Sammelaktion gesperrt.

Web-Apps suchen zuerst ihre vorhandene Sitzung. Bei einem neuen Start meldet die private Umgebung ihren Bildschirm. Bleibt die Meldung aus oder scheitert der Start, wird bei Web-Apps ein direkter Start versucht. Der Browser hat pro Versuch bis zu 12 Sekunden für sein Fenster. Das Laden der Internetseite kann länger dauern. Nach dem Verbinden meldet die App, wenn innerhalb von sechs Sekunden kein Bild eintrifft.

Unter `~/.local/share/frame-office/` stehen die Startzeiten der Web-Apps in `start-*.log`. Die Zeit reicht bis zur Fenstererkennung. Die Protokolle enthalten keine Anmeldelinks. Andere Programme verwenden `programmstart.log`.

## KI-Büro

Zwei Teamräume mit je vier Plätzen und ein Büroleiter. Beim Ziel stehen **Spiel**, **Animation**, **3D-Modelle** und **Frame Office** zur Wahl. Mit „Frame Office“ arbeitest du am Büro selbst, darunter Chef-OS, Bedienung und 3D-Ausstattung. Verbinde dazu unter Überwachung → Projekte das richtige Repository oder stelle die Quelldateien bereit. Die GitHub-Freigaben gelten weiterhin. Änderungen werden nicht automatisch auf der Brille installiert.

Unter **Überwachung → Kosten und Grenzen** wählst du Modell und Anbieter für die Büroleitung sowie die Vorgabe für neue Agents. Beim manuellen Einstellen kannst du die Vorgabe ändern. Vorhandene Mitarbeiter wechseln unter **Mehr → Modell** oder am eigenen PC. Ein Wechsel bei laufenden Aufträgen oder Gesprächen ist gesperrt. Danach beginnt ein neues Modellgespräch. Der bisherige Aufgabenverlauf bleibt erhalten. Die verfügbaren API-Modelle kommen vom jeweiligen Anbieter.

**So geht's:** Ziel an der Zieltafel oder in der App Überwachung setzen. Der Büroleiter plant, stellt bis zu acht Leute ein, verteilt die Arbeit und räumt am Ende auf. Du kannst auch selbst einstellen, Aufträge geben und entlassen.

**Claude-Leute** laufen als [Managed Agents](https://platform.claude.com/docs/en/managed-agents/overview): Jede Person hat eine eigene Linux-Maschine bei Anthropic, kann Code ausführen, testen und Bilder machen und arbeitet weiter, wenn die Brille aus ist.
Ohne Zugang dazu und bei allen anderen Anbietern gibt es nur Werkzeuge für Dateien im Projekt.

**Reden:** Person anklicken und sprechen oder schreiben. Es antwortet ihr Assistent, die Arbeit läuft weiter. Neue Anweisungen kommen dran, sobald der jetzige Schritt fertig ist.
**Fragen** erscheinen auf jedem Monitor, am PC der Person und auf den Tafeln. Bleibt eine liegen, kommt die Person nach drei Minuten zu dir ins Büro. Das Mikrofon braucht den Spracherkenner oder einen OpenAI-Key, die Stimmen einen OpenAI-Key.

**Kosten:** höchstens 3 $ je Auftrag und 15 $ je Ziel, danach wird gefragt. Beides ist in der Überwachung einstellbar. Preise zeigt die App nur, wenn der Anbieter sie meldet, sonst Tokens. Die Tokens des Büroleiters und der Gespräche zählen nicht zum Budget.

**Wandtafeln** in jedem Raum zeigen Bilder, Aufgaben, Fragen, Ziel und mehr. „Anpassen“ antippen, Felder verschieben, vergrößern, tauschen.
**Archiv:** alle Projekte mit Bildern und Dateien, auf der Leinwand vorführen oder von einer Person erklären lassen.

Projekte liegen in `~/FrameOffice/Projekte/<projekt>/` (`dateien/`, `bilder/`, `projekt.json`). Gehört zum Projekt ein in der App GitHub freigegebenes Repo, arbeiten alle im Zweig `frame-office/<projekt>`.

### Testraum

Auf Etage 43 steht ein Container mit einem großen Schirm. Hier probierst du die Spiele deiner Agents aus (auch als App **Testraum** auf jedem Monitor):

1. Links ein Projekt oder ein in der App GitHub freigegebenes Repo wählen, rechts eine Fassung **laden**: ein ZIP von einem Agent, der Projektordner oder der Arbeitszweig auf GitHub.
2. **Starten** antippen oder auf den roten Knopf neben dem Sofa drücken. Die Ampel zeigt gelb (lädt), grün (läuft) oder rot (Fehler), der Schirm über der Werkbank das Protokoll.
3. Unter **Rückmeldung** sagen, was besser werden soll. Sie geht mit den Fehlermeldungen an die Büroleitung.

| Art | Wie sie läuft |
| --- | --- |
| Web-Spiel (`index.html`) | Chrome oder Chromium mit eigenem Profil. Es darf nur die Dateien des Spiels laden, keine anderen Adressen. |
| Godot-Projekt (`project.godot`, `.pck`) | Container mit Godot 4.7.2, das der Testraum auf Wunsch einmal lädt (80 MB, offizielle Datei mit Prüfsumme). |
| Linux-Programm für ARM64, Python | Container |

Der Container (bubblewrap) hat kein Netz und sieht nur die Dateien des Spiels, einen eigenen Ordner für Spielstände, Grafik, Ton, den virtuellen Controller und seinen eigenen Bildschirm. Deine Ordner, andere Programme und die Zwischenablage sieht er nicht. Windows- und x86-Programme laufen dort nicht. Es startet nie etwas von selbst.

### Filme und 3D-Modelle

**Animation:** Das Team zieht ins Animationsstudio und macht erst Drehbuch, Storyboard und ein grobes Animatic, dann die Szenen, den Ton und den Schnitt. Zwischenstände und die fertige Fassung legt die Büroleitung ins Kino, du bekommst eine Mitteilung mit „Ins Kino“. Auf der Leinwand suchst du dir einen Film aus. Zeigst du auf das Bild, erscheint die Leiste mit Pause, Spulen, Lautstärke und Beenden. Die App **Kino** zeigt dieselben Filme auf jedem Monitor und schickt deine Rückmeldung mit der angehaltenen Stelle ans Büro. Eigene Videos (MP4 mit H.264, WebM, OGV) gehören in `~/FrameOffice/Filme`.

**3D-Modelle:** Die Agents bauen nur Modelle, noch keine Animation. Sie erscheinen in der Modellgalerie: Du gehst um sie herum, drehst sie mit dem Laser (Abzug halten und ziehen), stellst am Pult Größe, echte Größe und Aussehen ein (wie gebaut, Ton, Gitter, Hologramm) und gibst an der Tafel oder in der App **Modelle** Rückmeldung. „Daraus einen Film machen“ führt dasselbe Projekt als Animation weiter. Eigene Modelle (GLB) gehören in `~/FrameOffice/Modelle`.

Filme entpackt ein eigener kleiner Prozess, der weder ins Netz noch andere Programme starten darf. So bleibt das Büro beim Zuschauen flüssig. Modelle werden vor dem Laden geprüft: Dateien, die auf andere Dateien verweisen oder zu groß sind, lehnt die Galerie ab.

## Durchsicht (Versuch)

Handmenü → Durchsicht blendet das Büro aus und zeigt deine echte Umgebung. Schwebende Fenster mit Chef-OS, Handmenü, Tastatur und ChefAI bleiben. Die Quelle wählst du unter Einstellungen → Durchsicht:

- **SteamVR:** das gewohnte Kamerabild der Brille hinter der App.
- **Klarbild:** ein eigenes Bild aus den Rohbildern der beiden unteren Kameras. Es misst Abstände aus beiden Kameras, legt viele Aufnahmen genau übereinander und wird dadurch schärfer und ruhiger. Schärfe, Kontrast, Helligkeit, Farbton und Zeitversatz sind einstellbar. Die Kameras sehen nur Graustufen.

Das Klarbild braucht [Frame Camera Access](https://github.com/ZzzDevXR/Steam-Frame-Camera-Access) (MIT-Lizenz), einen Dienst eines Dritten mit Systemrechten. Er fragt in der Brille um Erlaubnis. Frame Office installiert ihn nicht selbst, den Befehl findest du in den Einstellungen. Die Aufnahmen bleiben im Arbeitsspeicher, werden nicht gespeichert und gehen weder an ChefAI noch an Mitarbeiter. Auf einer echten Steam Frame ist das Klarbild noch nicht erprobt.

## Studio-Schreibtisch

Zweiter Schreibtisch mit 1 bis 6 Monitoren von 24 bis 50 Zoll. Jeder Monitor hat sein eigenes Chef-OS und merkt sich die zuletzt offene App.
Sie hängen an einer VESA-Halterung mit Tischklemme, Säule und Gelenkarmen; ab sechs großen Bildschirmen sind es zwei Säulen mit Traverse. Die Halterung wird für jede Anzahl und Größe berechnet und bleibt immer hinter den Monitoren (`app/skripte/monitorarm.gd`).
Anzahl und Größe stellst du am Bedienfeld auf dem Tisch oder unter Einstellungen → Studio-Schreibtisch ein.

## Leistung

Licht und Spiegelbilder sind in Blender vorberechnet, zur Laufzeit gibt es keine Lichtquellen. Der Chef-PC zeichnet nur neu, wenn sich etwas ändert.
Dazu misst die App Bildrate und Grafikzeit und wählt aus fünf Qualitätsstufen. Fehlen Bilder, geht sie sofort eine Stufe zurück.
Die Messwerte stehen unter Einstellungen → Leistung, dort lässt sich die Stufe auch fest wählen.

### Strom und Flugmodus

Der Stromsparmodus (Einstellungen → Bild und Leistung, Handmenü oder ChefAI) schaltet sich auf Wunsch von selbst ein, wenn der Akku unter 20 Prozent fällt. Zuerst wird nur die Sicht kürzer: Die Ferne verschwindet im Nebel und wird nicht mehr gezeichnet. Erst unter 15 Prozent wird auch das Bild einfacher. Der Flugmodus schaltet das WLAN der Brille ab, Bluetooth bleibt für die Controller an.

## Updates

Jeder Push auf `main` wird geprüft und als Release gebaut. Frame Office startet sofort mit der installierten Version und lädt Neues nebenher. Ein abgebrochener Download geht beim nächsten Mal weiter, die Prüfsumme wird immer geprüft. Ist alles da, bietet die App einen Neustart an. Danach sucht sie alle 30 Minuten.
Ein VR-Start gilt erst nach mehreren Sekunden mit sichtbaren, gerenderten Bildern als erfolgreich. Ist OpenXR noch nicht bereit, versucht es der Starter einmal nach einer Pause in einem neuen Prozess. Stürzt die App beim Start ab, beginnt sie im sicheren Modus am Schreibtisch mit einfacher Grafik. Start-Apps, Handverfolgung, Mikrofon und zusätzliche VR-Ebenen pausieren. Scheitert auch dieser Start, aktiviert der Starter die vorherige vollständige Version, sofern vorhanden. Den Bericht findest du unter Einstellungen → Allgemein und in `~/.local/share/frame-office-app/absturz.txt`.

Den Stand siehst du unter Einstellungen → Allgemein. Die Updatesuche und der normale Installationsbefehl überspringen eine gesperrte Version. Ein neueres Release wird wieder angeboten. Nur ein ausdrückliches `--neu` beim Installieren erlaubt einen weiteren Versuch mit derselben gesperrten Version.

### Wenn Frame Office nicht mehr startet

Beende Frame Office vollständig. Führe die Reparatur auf der Steam Frame im Linux-Terminal ohne `sudo` aus.

**Bei Startproblemen mit v0.1.39 oder v0.1.40** setzt dieser Befehl eine bestehende Installation auf v0.1.37 zurück. Er verwendet die lokale Kopie, falls vorhanden, oder lädt rund 678 MB herunter und prüft das Paket per SHA-256. Projekte, Einstellungen und Schlüssel bleiben erhalten.

```bash
curl -fsSL https://raw.githubusercontent.com/ntb88p8ngr-eng/frame-office/668b890d94c7b8a1ac6425ec2b9558b808b935ca/starter/retten.sh | bash
```

Nach „Frame Office v0.1.37 ist aktiv“ die Brille neu starten und das Spiel aus Steam öffnen. Der Reparaturstarter pausiert Updates, bis du den normalen Installationsbefehl erneut ausführst. Warte dafür auf eine Version, die du ausprobieren möchtest.

Der Befehl zeigt die letzten Startmeldungen an und sichert alte Protokolle im angezeigten Unterordner von `~/.local/share/frame-office-app/`. Für die Fehlersuche sind die Versionsnummer, der letzte Startschritt und der Rückgabecode hilfreich. Prüfe Meldungen vor dem Teilen auf persönliche Daten.

**Bei anderen Updates** kannst du mit dem regulären Starter ab v0.1.40 offline zu einer vorhandenen Vorgängerversion wechseln. Diese kann auch v0.1.39 sein.

```bash
"$HOME/.local/share/frame-office-app/frame-office.sh" --zurueck
```

Mit beiden Startern öffnet `"$HOME/.local/share/frame-office-app/frame-office.sh" --flach` die App zur Diagnose im Fenster. Dieser Start bestätigt kein VR-Update.

## Aufbau

- `app/` Godot-Projekt (4.7.2)
- `blender/` Büro und Skyline als Python-Skripte für Blender, dazu `buero.blend`
- `helfer/` kleine C-Programme: spiegeln Linux-Fenster, holen Kamerabilder für das Klarbild (mit der Client-Bibliothek von Frame Camera Access, siehe `helfer/fremd/fca/`), lesen Filme mit einem kleinen Teil von [FFmpeg](https://ffmpeg.org) (LGPL 2.1, gebaut von `helfer/film-bib.sh`)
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

Etage 43 und 44: `blender/anbau.py` und `blender/filmetage.py` (Aufruf steht am Anfang der Dateien), danach `karte43.py`, `karte44.py`, `karte_u1.py` und `sitze.py`. Der Vorfilm im Kino kommt aus `blender/vorfilm.py`.

Tiefgarage: `blender/garage.py`. Apartment: `blender/atelier.py` liest das Originalmodell (GLB, liegt nicht im Repo), wirft weg, was man nirgends sieht, und berechnet das Licht dazu. Das Einlesen steht in `blender/original.py`.

Nach jedem Export kommt `python3 blender/dichten.py app/assets`: Es sucht in allen Räumen Flächen, die übereinander liegen, rückt sie auseinander oder schneidet sie aus und setzt fehlende Abschlüsse ein. Die Lichtkarten bleiben dabei gültig. Wie Lichtkarten ausgelegt und geglättet werden, steht in `blender/lichtlage.py`.

Selbsttest: `godot --path app -- --flach --test`

Schrift: Inter, SIL Open Font License. Wetterdaten: Open-Meteo.

### Lokaler Sprachtest

Nach dem ersten Godot-Import prüft `bash app/werkzeuge/voice_pruefen.sh` den Direktmodus und die Kostenansicht unter Linux mit einem lokalen WebSocket-Server, simuliertem Mikrofon und temporärem Benutzerverzeichnis. Für den Gerätetest auf der Steam Frame brauchst du einen eigenen API-Key. Dabei können Kosten entstehen. Prüfe dort Hörbarkeit, Pausenerkennung, Unterbrechen, Weiterhören und eine abgelehnte Büroaktion.
