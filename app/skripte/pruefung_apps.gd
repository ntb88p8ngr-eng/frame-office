class_name PruefungApps
extends RefCounted
## Selbsttest für Widgets, Musiksteuerung, Spotify, Finanzen und FruitBasket.
## Alles läuft gegen werkzeuge/apps_attrappe.py und nachgebaute Befehle in werkzeuge/attrappe_bin, nie gegen echte Dienste.

const PORT := 18474
const BASIS := "http://127.0.0.1:18474"

var bereit := false
var p: Node
var _pid := -1
var _ordner := ""


## Vor allem anderen: Adressen umbiegen, damit kein Teil des Tests ins Netz geht
func vorbereiten() -> void:
	var skript := ProjectSettings.globalize_path("res://werkzeuge/apps_attrappe.py")
	if OS.execute("which", ["python3"]) != 0 or not FileAccess.file_exists(skript):
		return
	_ordner = ProjectSettings.globalize_path("user://attrappe")
	DirAccess.make_dir_recursive_absolute(_ordner)
	OS.set_environment("ATTRAPPE", _ordner)
	OS.set_environment("ATTRAPPE_PAUSE", "0.12")
	OS.set_environment("PATH", ProjectSettings.globalize_path("res://werkzeuge/attrappe_bin") + ":" + OS.get_environment("PATH"))
	_pid = OS.create_process("python3", [skript, str(PORT), str(OS.get_process_id())])
	Netz.lokal_erlaubt = true
	var b: GDScript = Boerse.get_script()
	b.yahoo = BASIS + "/yahoo"
	b.gecko = BASIS + "/gecko"
	b.ezb = BASIS + "/ezb"
	var o: GDScript = Obstladen.get_script()
	o.flathub = BASIS + "/flathub"
	o.fdroid = BASIS + "/fdroid"
	o.nachschub = BASIS + "/nichts"
	SpotifyDienst.api = BASIS + "/spotify"
	SpotifyDienst.konto = BASIS + "/konto"
	(Github.get_script() as GDScript).seite = BASIS + "/ghseite"
	bereit = true


func lauf(wer: Node) -> void:
	p = wer
	_ohne_netz()
	if not bereit:
		print("  –       Apps: Prüfung mit Attrappe übersprungen (python3 fehlt)")
		return
	p._haupt.spieler.setzen("chef")
	for t: Array in [["Widgets", _widgets], ["Musik", _musik], ["Spotify", _spotify], ["Finanzen", _finanzen], ["FruitBasket", _laden], ["Android", _android], ["Insight", _insight], ["Start-App", _startapp], ["GitHub", _github]]:
		await t[1].call()
		p._os.nach_hause()
		await p._warte(0.4)
	OS.kill(_pid)


## Ohne Grafikkarte dauert ein Bild schon mal eine Sekunde, deshalb überall reichlich Geduld
func _bis(was: Callable, s := 30.0) -> bool:
	return await p._warte_auf(was, s)


func _hat(l: Array, f: String, w: Variant) -> bool:
	return l.any(func(x: Dictionary) -> bool: return x.get(f) == w)


# ------------------------------------------------------------------ Rechnen und Lesen
func _ohne_netz() -> void:
	var orte: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 1), Vector3i(0, 0, 2), Vector3i(1, 0, 0)]
	p._soll("Widgets: Seiten füllen sich der Reihe nach", WidgetLeiste.verteilen([["uhr", "mittel"], ["finanzen", "klein"], ["system", "klein"], ["musik", "mittel"], ["foto", "gross"]]) == orte)
	p._soll("Zahlen deutsch", Boerse.zahl(1234567.891, 2) == "1.234.567,89" and Boerse.zahl(-0.5, 1) == "−0,5" and Boerse.prozent(-1.234) == "↓ −1,23 %" and Boerse.prozent(2.0) == "↑ +2,00 %", [Boerse.zahl(1234567.891, 2), Boerse.zahl(-0.5, 1), Boerse.prozent(-1.234)])
	var k: Script = load("res://skripte/widgets/kalender.gd")
	p._soll("Kalenderwochen", k.kalenderwoche(2026, 12, 28) == 53 and k.kalenderwoche(2027, 1, 3) == 53 and k.kalenderwoche(2027, 1, 4) == 1, [k.kalenderwoche(2026, 12, 28), k.kalenderwoche(2027, 1, 3), k.kalenderwoche(2027, 1, 4)])
	var g := Mpris.auswerten("@@org.mpris.MediaPlayer2.vlc\n({'CanGoNext': <true>, 'Metadata': <{'mpris:trackid': <objectpath '/a/1'>, 'mpris:length': <int64 90000000>, 'xesam:artist': <['Käthe', \"O'Neil\"]>, 'xesam:title': <'Eins, zwei: {drei}'>, 'leer': <@as []>}>, 'PlaybackStatus': <'Paused'>, 'Position': <int64 30000000>, 'Volume': <0.75>},)\n@=\n(<'VLC'>,)\n@@org.boese; rm\n({'PlaybackStatus': <'Playing'>},)\n")
	p._soll("MPRIS: Ausgabe von gdbus", g.size() == 1 and g[0].titel == "Eins, zwei: {drei}" and g[0].kuenstler == "Käthe, O'Neil" and g[0].laenge == 90.0 and g[0].stelle == 30.0 and g[0].laut == 0.75 and g[0].name == "VLC" and not g[0].laeuft, g)
	p._soll("Adressen: nur sauberes https", Programme.adresse_ok("https://www.xbox.com/play?x=1&y=2") and not ["http://a.de/", "https://a.de/$(id)", "https://a.de/'x", "https://a.de/ b", "javascript:x", "https://a"].any(Programme.adresse_ok))
	p._soll("Katalog: Kennungen streng", Obstladen.flatpak_id_ok("org.kde.krita") and not Obstladen.flatpak_id_ok("org.kde") and not Obstladen.flatpak_id_ok("org.kde.krita --system") and not Obstladen.paket_ok("com.x;id"))
	p._soll("Katalog: alle Einträge gültig", Obstladen.katalog.size() == (Netz.lesen(FileAccess.get_file_as_string("res://daten/fruitbasket.json")).apps as Array).size() and Obstladen.empfohlen.size() >= 6, Obstladen.katalog.size())
	p._soll("Fortschritt aus der Ausgabe von flatpak", is_equal_approx(Obstladen.anteil("Installing 1/4… ███ 100%  3 MB/s\nInstalling 2/4…\nInstalling 2/4… █ 50%  2.3 MB/s\n"), 0.375) and is_equal_approx(Obstladen.anteil("Installing… 40%"), 0.4) and Obstladen.anteil("Looking for matches…") < 0)
	p._soll("Beschreibung ohne HTML", Obstladen.html_text("<p>A &amp; <b>B</b></p>\n<ul><li>C</li></ul>") == "A & B\n\n•  C", Obstladen.html_text("<p>A &amp; <b>B</b></p>\n<ul><li>C</li></ul>").c_escape())


# ------------------------------------------------------------------ Widgets
func _widgets() -> void:
	var o: ChefOS = p._os
	var w: WidgetLeiste = o.widgets
	var vorher: Array = (Einst.hole("widgets") as Array).duplicate(true)
	p._soll("Widgets auf zwei Seiten", w.widgets.size() == 7 and w.seiten == 2, [w.widgets.size(), w.seiten])
	await p._klick(w.widgets[0])
	await p._warte(0.5)
	p._soll("Widget Uhr öffnet die App", o.offen != null and o.offen.info.id == "uhr")
	o.nach_hause()
	await p._warte(0.4)
	# Lange drücken wie mit dem Abzug
	var m: Schirm = p._haupt.monitor
	var px: Vector2 = w.widgets[1].get_global_rect().get_center()
	m.zeigen(px)
	m.druecken(true, px)
	await p._warte(0.9)
	m.druecken(false, px)
	p._soll("Langes Drücken öffnet das Bearbeiten", w.am_bearbeiten and not o._start.seiten_feld.visible)
	await p._klick(p._knopf(o._start.wahl, "Kalender"))
	await p._warte(0.2)
	p._soll("Widget hinzugefügt und gleich zu sehen", Einst.hole("widgets")[-1] == ["kalender", "klein"] and w.widgets[-1].is_visible_in_tree(), Einst.hole("widgets"))
	var griffe := func() -> Array: return w._band.get_children().filter(func(x: Node) -> bool: return x is Panel)[-1].find_children("*", "Button", true, false)
	await p._klick(griffe.call()[3])
	await p._warte(0.2)
	p._soll("Größe geändert", Einst.hole("widgets")[-1] == ["kalender", "gross"], Einst.hole("widgets")[-1])
	await p._klick(griffe.call()[1])
	await p._warte(0.2)
	p._soll("Nach vorn geschoben", Einst.hole("widgets")[-2] == ["kalender", "gross"], Einst.hole("widgets"))
	Einst.setze("widgets", [["kaputt", "klein"], 7, ["uhr", "riesig"]])
	p._soll("Unbekannte Widgets stören nicht", w.widgets.size() == 1 and w.widgets[0].groesse == "klein")
	Einst.setze("widgets", vorher)
	await p._klick(p._knopf(w, "Fertig"))
	p._soll("Bearbeiten beendet", not w.am_bearbeiten and o._start.seiten_feld.visible)
	w.blaettern(1)
	await p._warte(0.5)
	var schalter: Button = w.widgets.filter(func(x: WidgetBasis) -> bool: return x.art == "schnell")[0]._an
	await p._klick(schalter)
	p._soll("Schnellschalter macht das Licht aus", Einst.hole("licht_raeume").get("chef") == [0.0, 0.0], Einst.hole("licht_raeume"))
	await p._klick(schalter)
	p._soll("… und wieder an", Einst.hole("licht_raeume").get("chef") == [1.0, 1.0], Einst.hole("licht_raeume"))
	w.blaettern(0)
	await p._warte(0.5)


# ------------------------------------------------------------------ Musik über MPRIS
func _musik() -> void:
	var o: ChefOS = p._os
	var w: WidgetBasis = o.widgets.widgets.filter(func(x: WidgetBasis) -> bool: return x.art == "musik")[0]
	p._soll("Musik-Widget zeigt den laufenden Player", await _bis(func() -> bool: return Medien.jetzt.get("name") == "Riff" and w._titel.text == "Ganz \"leise\" · Lied" and w._wer.text == "Anna, Ben"), Medien.jetzt)
	p._soll("Position läuft zwischen den Abfragen weiter", Medien.stelle() >= 61.0, Medien.stelle())
	await p._klick(w._spiel)
	p._soll("Pause im Widget erreicht den Player", await _bis(func() -> bool: return FileAccess.get_file_as_string(_ordner + "/spieler").strip_edges() == "Paused" and not Medien.jetzt.laeuft), Medien.jetzt)
	Medien.tun("laut", 0.25)
	Medien.tun("springen", 100.0)
	p._soll("Lautstärke und Stelle", await _bis(func() -> bool:
		var t := FileAccess.get_file_as_string(_ordner + "/busctl")
		return "Volume d 0.250" in t and "SetPosition ox /lied/1 100000000" in t, 4.0))
	# Eigene Musik geht vor
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = PackedByteArray()
	wav.data.resize(88200)
	var pfad := Einst.ordner("Musik").path_join("Probelied.wav")
	wav.save_to_wav(pfad)
	o.oeffnen("musik", pfad)
	await p._warte(0.4)
	o.nach_hause()
	p._soll("Eigene Musik erscheint im Widget", await _bis(func() -> bool: return w._titel.text == "Probelied"), w._titel.text)
	o._apps.musik._ton.stop()
	o._apps.musik._ton.stream = null
	DirAccess.remove_absolute(pfad)
	Medien.abfragen()
	await p._warte(0.4)


# ------------------------------------------------------------------ Spotify
func _spotify() -> void:
	var o: ChefOS = p._os
	await p._klick(o._icons.spotify)
	await p._warte(0.5)
	var app: AppBasis = o.offen
	await p._klick(p._knopf(app, "Playlists"))
	p._soll("Spotify erklärt die Client-ID", app._rechts.has_meta("anmelden") and p._knopf(app, "Verbinden") != null)
	p._soll("Client-ID wird geprüft", SpotifyDienst.id_gueltig("0123456789abcdef0123456789ABCDEF") and not SpotifyDienst.id_gueltig("mein-geheimnis"))
	var s := Medien.spotify
	s.setze_client_id("0123456789abcdef0123456789abcdef")
	var u := s.anmelden()
	p._soll("Anmeldung mit PKCE", "code_challenge_method=S256" in u and "redirect_uri=http%3A%2F%2F127.0.0.1%3A8912%2Fcallback" in u and not s._pruefer in u, u)
	await Netz.rufen(SpotifyDienst.rueckweg() + "?code=gut&state=falsch")
	p._soll("Fremde Rückleitung zählt nicht", not s.verbunden())
	var a := await Netz.rufen(SpotifyDienst.rueckweg() + "?code=gut&state=" + s._zustand)
	p._soll("Rückleitung angenommen", a.code == 200 and "Fertig" in a.text and await _bis(s.verbunden), a)
	p._soll("Tokens nur für den Benutzer lesbar", FileAccess.get_unix_permissions(Ki._datei()) == (FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER))
	# Der erste Zugang wird mit 401 abgelehnt, dann erneuert der Dienst ihn selbst
	await s.stand_holen()
	p._soll("Wiedergabe auf einem anderen Gerät", s.stand.get("titel") == "Nachtfahrt" and s.stand.geraet == "Küche" and s.stand.laeuft and is_equal_approx(s.stand.laut, 0.4), [s.stand, s.fehler])
	Medien.waehlen("spotify")
	p._soll("Spotify im Player", await _bis(func() -> bool: return Medien.jetzt.get("id") == "spotify" and app._titel.text == "Nachtfahrt"), Medien.jetzt)
	await Medien.tun("umschalten")
	p._soll("Fernsteuern: Pause", await _bis(func() -> bool: return s.stand.get("laeuft") == false), s.stand)
	app._zeige("playlists")
	p._soll("Playlists", await _bis(func() -> bool: return app._rechts.get_child_count() == 4))
	p._soll("Suche verträgt Lücken", (await s.suche("nacht")).get("tracks", []).size() == 1)
	p._soll("Nur echte Spotify-Adressen", not await s.spielen("https://example.org") and await s.spielen("spotify:playlist:p1"))
	s.trennen()
	p._soll("Trennen vergisst den Zugang", not s.verbunden() and Ki.geheimnis("spotify", "refresh") == "")
	s.setze_client_id("")
	Medien.abfragen()


# ------------------------------------------------------------------ Finanzen
func _finanzen() -> void:
	var vorher: Array = (Einst.hole("finanzen") as Array).duplicate(true)
	Einst.setze("finanzen", [{"art": "etf", "id": "EUNL.DE", "name": "Welt", "stueck": 10.0, "kauf": 100.0}, {"art": "aktie", "id": "AAPL", "name": "Apple", "stueck": 2.0}, {"art": "aktie", "id": "SHEL.L", "name": "Shell"}, {"art": "krypto", "id": "bitcoin", "kurz": "BTC", "name": "Bitcoin", "stueck": 0.1, "kauf": 50000.0}])
	var o: ChefOS = p._os
	await p._klick(o._icons.finanzen)
	Boerse._versucht = 0.0
	Boerse.auffrischen(true)
	p._soll("Kurse geladen", await _bis(func() -> bool: return not Boerse.laedt and Boerse.kurse.has("wert:SHEL.L") and Boerse.kurse.has("krypto:bitcoin")), [Boerse.fehler, Boerse.kurse.keys()])
	var l := Boerse.liste()
	p._soll("Dollar und Pence in Euro", is_equal_approx(Boerse.preis_euro(l[1]), 287.4 / 1.0695) and is_equal_approx(Boerse.preis_euro(l[2]), 28.15 / 0.83718), [Boerse.preis_euro(l[1]), Boerse.preis_euro(l[2])])
	p._soll("Tagesänderung", absf(Boerse.tag(l[0]) - 0.7407) < 0.001 and absf(Boerse.tag(l[3]) - 0.60124) < 0.001, [Boerse.tag(l[0]), Boerse.tag(l[3])])
	var s := Boerse.summe()
	p._soll("Gesamtwert und Gewinn", absf(s.wert - (1312.4 + 2 * 287.4 / 1.0695 + 4625.9)) < 0.01 and absf(s.gewinn - (312.4 - 374.1)) < 0.01 and s.posten == 3, s)
	for z: String in Boerse.SPANNEN:
		for w: Dictionary in [l[0], l[3]]:
			var v := await Boerse.verlauf(w, z)
			if v.get("k", []).size() < 20 or v.t.size() != v.k.size():
				p._soll("Verlauf %s %s" % [w.name, z], false, v)
	var t: Variant = await Boerse.suchen("sap")
	p._soll("Suche ohne Indizes", t is Array and t.size() == 1 and t[0].id == "SAP.DE" and t[0].art == "aktie", t)
	var app: AppBasis = o.offen
	p._soll("Deutsche Zahlen einlesen", app.lese_zahl("1.234,5") == 1234.5 and app.lese_zahl("12.5") == 12.5 and app.lese_zahl("abc") == 0.0)
	# Ohne Verbindung bleiben die alten Kurse stehen
	var b: GDScript = Boerse.get_script()
	b.yahoo = "http://127.0.0.1:9"
	Boerse.auffrischen(true)
	p._soll("Ausfall wird gemeldet, Kurse bleiben", await _bis(func() -> bool: return not Boerse.laedt and "Yahoo" in Boerse.fehler) and Boerse.kurse["wert:AAPL"].preis == 287.4, Boerse.fehler)
	b.yahoo = BASIS + "/yahoo"
	Boerse.entfernen(l[1])
	p._soll("Wert entfernt", Boerse.liste().size() == 3)
	Einst.setze("finanzen", vorher)


# ------------------------------------------------------------------ FruitBasket
func _laden() -> void:
	var o: ChefOS = p._os
	# Nachgeladener Katalog: Böses fällt raus, Befehle gehen verloren
	var alt := Obstladen.katalog.duplicate()
	var stand := Obstladen.stand
	(Obstladen.get_script() as GDScript).nachschub = BASIS + "/katalog"
	Obstladen._nachgeladen = -99999.0
	await Obstladen.nachladen()
	p._soll("Neuer Katalog ohne schädliche Einträge", Obstladen.katalog.map(func(e: Dictionary) -> String: return e.id) == ["neu", "org.wikipedia"] and not Obstladen.katalog[1].has("befehl"), Obstladen.katalog)
	Obstladen.katalog = alt
	Obstladen.stand = stand
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://fruitbasket.json"))
	await p._klick(o._icons.fruitbasket)
	await p._warte(0.8)
	var app: AppBasis = o.offen
	p._soll("FruitBasket zeigt Empfehlungen", app._inhalt.get_child_count() > 4)
	app._suchen("ma")
	p._soll("Suche in Flathub", await _bis(func() -> bool: return app._inhalt.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return x.text == "Malkasten")))
	var t: Variant = await Obstladen.suchen("arm")
	p._soll("Nur-PC-Apps sind gekennzeichnet", t.size() == 1 and not t[0].arm, t)
	# Installieren mit Fortschritt
	var e: Dictionary = (await Obstladen.suchen("malkasten"))[0]
	app._detail(e)
	p._soll("Detailseite nennt die Größe", await _bis(func() -> bool: return app._inhalt.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return x.text == "135 MB")))
	await p._warte(0.2)
	var schritte := []
	var merke := func(id: String) -> void: schritte.append(Obstladen.auftraege[id].anteil)
	Obstladen.fortschritt.connect(merke)
	OS.set_environment("ATTRAPPE_PAUSE", "1")
	await p._klick(p._knopf(app, "Holen"))
	p._soll("Installation läuft durch", await _bis(func() -> bool: return Obstladen.ist_da(e) and not Obstladen.arbeitet()), Obstladen.auftraege)
	Obstladen.fortschritt.disconnect(merke)
	OS.set_environment("ATTRAPPE_PAUSE", "0.12")
	p._soll("Fortschritt steigt", schritte.size() >= 3 and schritte.any(func(x: float) -> bool: return x > 0.05 and x < 0.95), schritte)
	p._soll("Nur für den Benutzer installiert", "install --user -y flathub org.example.Malkasten" in FileAccess.get_file_as_string(_ordner + "/aufrufe"))
	p._soll("Liegt auf der Startseite", _hat(Programme.auf_startseite(), "id", "org.example.Malkasten.desktop") and o._icons.has("linux:org.example.Malkasten.desktop"))
	p._soll("Startet mit dem Starter von Flatpak", "org.example.Malkasten" in Obstladen.starter(e).get("befehl", ""), Obstladen.starter(e))
	Obstladen.auftrag(e, "entfernen")
	p._soll("Entfernen räumt auch die Startseite auf", await _bis(func() -> bool: return not Obstladen.arbeitet() and not Obstladen.ist_da(e)) and not _hat(Programme.auf_startseite(), "id", "org.example.Malkasten.desktop"))
	# Fehler und Abbruch
	var k := {"id": "org.example.Kaputt", "art": "flathub", "name": "Kaputt"}
	Obstladen.auftrag(k)
	p._soll("Fehler in klaren Worten", await _bis(func() -> bool: return Obstladen.auftraege[k.id].stand == "fehler") and "gibt es nicht" in Obstladen.auftraege[k.id].text, Obstladen.auftraege[k.id])
	var r := {"id": "org.example.Radio", "art": "flathub", "name": "Radio"}
	OS.set_environment("ATTRAPPE_PAUSE", "2")
	Obstladen.auftrag(r)
	await p._warte(1.0)
	Obstladen.abbrechen(r.id)
	await p._warte(0.6)
	p._soll("Abbrechen hält an", Obstladen.auftraege[r.id].stand == "abgebrochen" and not Obstladen.arbeitet() and not FileAccess.file_exists(_ordner + "/org.example.Radio.app"))
	OS.set_environment("ATTRAPPE_PAUSE", "0.12")
	# Web-Apps
	var x := Obstladen.finden("xbox-cloud")
	Obstladen.auftrag(x)
	p._soll("Web-App auf der Startseite, ohne Befehl", Programme.auf_startseite()[-1].web == "https://www.xbox.com/play" and Programme.auf_startseite()[-1].befehl == "", Programme.auf_startseite()[-1])
	var s := OS.get_environment("HOME").path_join(".local/share/applications/com.google.Chrome.desktop")
	DirAccess.make_dir_recursive_absolute(s.get_base_dir())
	var f := FileAccess.open(s, FileAccess.WRITE)
	f.store_string("[Desktop Entry]\nType=Application\nName=Google Chrome\nExec=/usr/bin/flatpak run --branch=stable --arch=aarch64 --command=/app/bin/chrome --file-forwarding com.google.Chrome @@u %U @@\nIcon=\n")
	f.close()
	Programme.liste(true)
	var b: String = Programme.web_app(Programme.auf_startseite()[-1]).get("befehl", "")
	p._soll("Web-App startet als Fenster in Chrome", "com.google.Chrome " in b and "--app='https://www.xbox.com/play'" in b and "frame-office/xbox-cloud'" in b and "--nosocket=wayland" in Programme.fuer_x11(b), b)
	DirAccess.remove_absolute(s)
	Programme.liste(true)
	Obstladen.auftrag(x, "entfernen")
	p._soll("Web-App entfernt", not Obstladen.ist_da(x))


# ------------------------------------------------------------------ Android
func _android() -> void:
	var w := Obstladen.finden("org.wikipedia")
	Obstladen.auftrag(w)
	p._soll("Android: geladen und geprüft", await _bis(func() -> bool: return Obstladen.auftraege[w.id].stand in ["fertig", "fehler"]) and Obstladen.auftraege[w.id].stand == "fertig" and Obstladen.apk_geladen(w.id), Obstladen.auftraege[w.id])
	var i: Dictionary = Obstladen.fdroid_stand().get("apps", {}).get(w.id, {})
	p._soll("Android: neueste fertige Fassung für ARM64", i.get("version") == "5.5", i)
	p._soll("Android: ehrlich ohne Unterbau", not Obstladen.ist_da(w) and "Noch nicht möglich" in Obstladen.android.text, Obstladen.android)
	var b := Obstladen.finden("org.breezyweather")
	Obstladen.auftrag(b)
	p._soll("Android: falsche Prüfsumme wird gelöscht", await _bis(func() -> bool: return Obstladen.auftraege[b.id].stand in ["fertig", "fehler"]) and "Prüfsumme" in Obstladen.auftraege[b.id].text and not Obstladen.apk_geladen(b.id), Obstladen.auftraege[b.id])
	# Mit einem Android-Unterbau wie auf SteamOS 0.5
	var bin := _ordner.path_join("bin")
	DirAccess.make_dir_recursive_absolute(bin)
	var f := FileAccess.open(bin.path_join("steamos-add-to-steam"), FileAccess.WRITE)
	f.store_string("#!/bin/sh\n# application/vnd.android.package-archive\necho \"$1\" >\"$ATTRAPPE/steam\"\n")
	f.close()
	FileAccess.set_unix_permissions(bin.path_join("steamos-add-to-steam"), 0x1C0)
	var alt := OS.get_environment("PATH")
	OS.set_environment("PATH", bin + ":" + alt)
	Obstladen.auftrag(w)
	p._soll("Android: über „Zu Steam hinzufügen“", await _bis(func() -> bool: return Obstladen.ist_da(w) and not Obstladen.arbeitet()) and FileAccess.get_file_as_string(_ordner + "/steam").strip_edges().ends_with("org.wikipedia_55.apk"), [Obstladen.auftraege[w.id], Obstladen.android])
	# Eintrag in Steams shortcuts.vdf wiederfinden
	var o := OS.get_environment("HOME").path_join(".local/share/Steam/userdata/1/config")
	DirAccess.make_dir_recursive_absolute(o)
	var v := FileAccess.open(o.path_join("shortcuts.vdf"), FileAccess.WRITE)
	v.store_buffer("xx".to_ascii_buffer() + PackedByteArray([2]) + "appid".to_ascii_buffer() + PackedByteArray([0, 0x44, 0x33, 0x22, 0xF1, 1]) + "AppName".to_ascii_buffer() + PackedByteArray([0]) + "org.wikipedia_55.apk".to_ascii_buffer() + PackedByteArray([0]))
	v.close()
	p._soll("Android: Kennung in Steam", Obstladen.steam_kennung(w.id) == String.num_uint64((0xF1223344 << 32) | 0x02000000), Obstladen.steam_kennung(w.id))
	DirAccess.remove_absolute(o.path_join("shortcuts.vdf"))
	Obstladen.auftrag(w, "entfernen")
	p._soll("Android: entfernt", await _bis(func() -> bool: return not Obstladen.ist_da(w) and not Obstladen.arbeitet()))
	OS.set_environment("PATH", alt)


# ------------------------------------------------------------------ Insight
func _insight() -> void:
	var v := Verlauf.new()
	v.jetzt = int(Time.get_unix_time_from_datetime_string("2026-12-28T12:00:00")) - Verlauf._versatz()
	var tag := 86400
	v.leute = {"a": {"name": "Mira", "farbe": "ff8a4c", "von": v.jetzt - 70 * tag, "bis": 0}, "b": {"name": "Emil", "farbe": "ffcf4d", "von": v.jetzt - 60 * tag, "bis": v.jetzt - 40 * tag}, "c": {"name": "Lea", "farbe": "5fd38a", "von": v.jetzt - 3 * tag, "bis": 0}}
	v.projekte = {"p1": "Insel"}
	var t := v.tag()
	t.usd = 3.0
	t.agent = {"Mira": [2.0, 100], "Emil": [0.5, 50]}
	t.projekt = {"p1": [3.0, 150]}
	t.antwort = [240, 2]
	v.tag(v.jetzt - 8 * tag).usd = 1.5
	var r := v.verbrauch("usd", "14t", "agent")
	p._soll("Ausgaben je Person mit Rest", r.map(func(x: Dictionary) -> String: return "%s %.2f" % [x.name, Insight_summe(x)]) == ["Mira 2.00", "Emil 0.50", "Andere 2.00"] and r[0].farbe == Color("ff8a4c"), r)
	p._soll("Wochen und Monate", Insight_summe(v.verbrauch("usd", "12w", "gesamt")[0]) == 4.5 and v.verbrauch("usd", "12m", "gesamt")[0].werte[-1] == 4.5 and v.abschnitte("12m")[-1].titel == "Dez" and v.abschnitte("12w")[-1].titel == "28.12.", v.abschnitte("12w")[-1])
	var b := v.belegschaft()
	p._soll("Leute je Monat", Array(b[0].werte.slice(-3)) == [2.0, 0.0, 1.0] and Array(b[1].werte.slice(-3)) == [2.0, 2.0, 2.0], [b[0].werte, b[1].werte])
	p._soll("Antwortzeit in Minuten", v.antwortzeit("14t")[-1] == 2.0 and is_nan(v.antwortzeit("14t")[0]))
	v.arbeit = [["Mira", v.jetzt - 3000, 0, "Baut", "p1"], ["Emil", v.jetzt - 9000, v.jetzt - 8000, "Malt", "p1"]]
	var z := v.zeilen(v.jetzt - 7200, v.jetzt)
	p._soll("Zeitleiste zeigt nur den Zeitraum", z.size() == 1 and z[0].laeuft and z[0].dauer == 3000, z)
	var w := Verlauf.new()
	w.laden(JSON.parse_string(JSON.stringify(v.als_daten())))
	p._soll("Verlauf übersteht einen Neustart", w.verbrauch("usd", "14t", "agent").size() == 3 and w.arbeit[0][2] == v.jetzt, w.arbeit)
	p._soll("Runde Achsen", Diagramm.schritt(4.69, 4) == 2.0 and Diagramm.schritt(0.9, 4) == 0.25, [Diagramm.schritt(4.69, 4), Diagramm.schritt(0.9, 4)])
	var o: ChefOS = p._os
	o.oeffnen("insight", "fragen")
	await p._warte(0.4)
	var app: AppBasis = o.offen
	p._soll("Insight öffnet eine Ansicht direkt", app._ansicht == "fragen")
	app._ansicht = "ausgaben"
	app._beispiel = Verlauf.beispiel()
	for a: Array in app.ZIELE:
		app._ansicht = a[0]
		for bedienung: bool in [false, true]:
			app._bedienung = bedienung
			app._letzte = Time.get_ticks_msec()
			app._abdruck = ""
			app._neu()
			await p.get_tree().process_frame
			var titel: Array = app._inhalt.find_children("*", "Label", true, false)
			if not titel.any(func(l: Label) -> bool: return "BEISPIEL" in l.text):
				p._soll("Beispiel ist beschriftet: " + a[1], false)
	app._ansicht = "tokens"
	app._abdruck = ""
	app._neu()
	await p._warte(0.2)
	await p._klick(p._knopf(app, "Art: Balken"))
	p._soll("Diagrammart je Bildschirm gemerkt", Einst.hole("insight").get("chef", {}).get("tokens", {}).get("art") == "linie", Einst.hole("insight"))
	await p._warte(0.2)
	await p._klick(p._knopf(app, "Beispiel beenden"))
	p._soll("Beispiel lässt sich beenden", app._beispiel == null)
	Einst.setze("insight", {})


static func Insight_summe(r: Dictionary) -> float:
	return Array(r.werte).reduce(func(a: float, b: float) -> float: return a + b, 0.0)


# ------------------------------------------------------------------ App beim Start
func _startapp() -> void:
	p._soll("Start-App: Vorgaben", ChefOS.start_app("chef").is_empty() and ChefOS.start_app("statistik1") == ["insight", "ausgaben"] and ChefOS.start_app("statistik10") == ["github", "commits"] and ChefOS.start_app("statistik12") == ["insight", "ausgaben"], ChefOS.start_app("statistik12"))
	ChefOS.setze_start_app("statistik1", "", "")
	p._soll("Start-App: Startseite wählbar", ChefOS.start_app("statistik1").is_empty())
	ChefOS.setze_start_app("statistik1", "insight", "tokens")
	var s := Schirm.new(Vector2i(1920, 1080), Vector2(1.0, 0.5625))
	var o := ChefOS.new()
	o.nebenan = true
	o.schlicht = true
	o.kennung = "statistik1"
	s.ansicht.add_child(o)
	p.add_child(s)
	s.rate = o.bildrate
	await p._warte(1.5)
	p._soll("Monitor startet mit seiner App", o.offen != null and o.offen.info.id == "insight" and o.offen._ansicht == "tokens" and o._start == null)
	var n: int = s.gezeichnet
	await p._warte(2.5)
	p._soll("Ruhige Anzeige zeichnet nicht", s.gezeichnet - n <= 2, s.gezeichnet - n)
	o.nach_hause()
	await p._warte(0.5)
	p._soll("Startseite entsteht erst beim Heimgehen", o.offen == null and o._start != null and o._start.visible and o.widgets.widgets.size() > 0)
	s.queue_free()
	Einst.setze("start_apps", {})


# ------------------------------------------------------------------ GitHub
func _github() -> void:
	var alt := Projekt.github
	Projekt.github = BASIS + "/gh"
	Einst.setze("github_repos", {})
	Ki.setze_github_token("")
	var o: ChefOS = p._os
	o.oeffnen("github")
	await p._warte(0.5)
	var app: AppBasis = o.offen
	p._soll("GitHub fragt nach der Anmeldung", app._seite == "konto" and p._knopf(app, "Code holen") != null)
	p._soll("Token und Client-ID werden geprüft", not Github.token_gueltig("hallo") and Github.token_gueltig("github_pat_probeprobeprobe01") and not Github.id_gueltig("https://x") and "contents=write" in Github.tokenseite())
	p._soll("Falscher Token fällt auf", "nimmt die Anmeldung" in await Github.mit_token("github_pat_falschfalschfalsch"), Github.fehler)
	Github.abmelden()
	Ki.setze_geheimnisse("github", {"client_id": "Iv23probeprobeprobe1"})
	Github.anmelden()
	p._soll("Code erscheint groß", await _bis(func() -> bool: return app._inhalt.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "WDJB-MJHT")))
	p._soll("Anmeldung mit Code", await _bis(func() -> bool: return Github.nutzer.get("login") == "fk-probe"), Github.fehler)
	p._soll("Token nur für den Benutzer lesbar", FileAccess.get_unix_permissions(Ki._datei()) == (FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER))
	Ki.setze_geheimnisse("github", {"ablauf": "1"})
	await Github.pruefen()
	p._soll("Abgelaufener Token wird erneuert", Ki.github_token().ends_with("02") and Ki.geheimnis("github", "refresh") == "ghr_probe2", Github.fehler)
	p._soll("Repos geladen", await _bis(func() -> bool: return Github.repos.size() == 3), Github.repos)
	p._soll("Voreinstellung: nichts erlaubt", Github.freigegebene().is_empty() and not Github.erlaubt("fk/inselflucht"))
	var q := {"id": "inselflucht", "name": "Inselflucht", "repo": "fk/inselflucht"}
	p._soll("Ohne Freigabe kein Schreiben", "nicht freigegeben" in await Projekt.gh_schreiben(q, "a.txt", "x".to_utf8_buffer(), "Mira", "Leveldesign"))
	Github.freigeben("fk/inselflucht", "schreiben", true)
	p._soll("Eigener Zweig, nie der Hauptzweig", Projekt.zweig(q) == "frame-office/inselflucht")
	p._soll("Freigegeben: Schreiben geht", "gesichert" in await Projekt.gh_schreiben(q, "a.txt", "x".to_utf8_buffer(), "Mira", "Leveldesign"))
	var gesehen: Array = Netz.lesen((await Netz.rufen(BASIS + "/gesehen")).text)
	var puts := gesehen.filter(func(x: Array) -> bool: return x[0] == "PUT" and "/contents/a.txt" in x[1])
	var put: Dictionary = Netz.lesen(puts[-1][2]) if puts else {"branch": "", "author": {"name": ""}, "message": ""}
	p._soll("Commit trägt den Namen des Agents", put.branch == "frame-office/inselflucht" and put.author.name == "Mira (Frame Office)" and "\n\nAgent: Mira\nAgent-Rolle: Leveldesign" in put.message, put)
	Github.freigeben("fk/inselflucht", "haupt", true)
	p._soll("Hauptzweig nur nach eigenem Schalter", Projekt.zweig(q) == "main")
	Github.freigeben("fk/inselflucht", "haupt", false)
	p._soll("Namen können keinen Befehl einschmuggeln", Github.sauber("Mi\"ra'; rm $(x)\n`y`") == "Mira rm x y", Github.sauber("Mi\"ra'; rm $(x)\n`y`"))
	await Github.laden(true)
	p._soll("Commits beider Zweige, ohne Doppelte und fremde Zweige", await _bis(func() -> bool: return Github.commits.size() == 6), Github.commits)
	var c: Dictionary = Github.commits.filter(func(x: Dictionary) -> bool: return x.agent == "Mira")[0]
	p._soll("Wer war es?", c.rolle == "Gameplay-Programmierung" and c.zweig == "frame-office/inselflucht" and not "Agent" in c.text and Github.commits.any(func(x: Dictionary) -> bool: return x.agent == "" and x.wer == "Fk" and x.zweig == "main"), c)
	p._soll("Hauptzweig ist geschützt", Github.schutz.get("fk/inselflucht") == true)
	p._soll("Commits zählen im Verlauf", int(Chronik.v.tag(c.zeit).commits.get("Mira", 0)) >= 1)
	var summe := Insight_summe({"werte": Chronik.v.commits("14t").map(func(x: Dictionary) -> float: return Insight_summe(x))})
	Chronik.commits(Github.commits)
	p._soll("… und jeder nur einmal", Insight_summe({"werte": Chronik.v.commits("14t").map(func(x: Dictionary) -> float: return Insight_summe(x))}) == summe and summe >= 5.0, summe)
	app._zeige("commits")
	p._soll("Diff mit Vorzeichen", await _bis(func() -> bool: return app._inhalt.find_children("*", "RichTextLabel", true, false).any(func(l: RichTextLabel) -> bool: return "\n+    _kante = 0.1" in l.get_parsed_text() and "−    if Input" in l.get_parsed_text())))
	await p._klick(p._knopf(app, "      Emil  2"))
	p._soll("Filter nach Agent", app._wer == "Emil" and app._wahl == Github.commits.filter(func(x: Dictionary) -> bool: return x.agent == "Emil")[0].sha)
	p._soll("Zweig ist voraus", await Github.voraus("fk/inselflucht", "frame-office/inselflucht") == 5)
	p._soll("Pull Request angelegt", await Github.pull_request("fk/inselflucht", "frame-office/inselflucht", "Sprung", "Text") == "" and await _bis(func() -> bool: return Github.prs.size() == 1 and Github.prs[0].nach == "main"), Github.prs)
	p._soll("Kein Pull Request ohne Freigabe", await Github.pull_request("fk/werkzeuge", "frame-office/x", "Nein", "") != "")
	Github.abmelden()
	p._soll("Abmelden vergisst alles", not Github.verbunden() and Github.commits.is_empty() and Ki.geheimnis("github", "refresh") == "")
	Ki.setze_geheimnisse("github", {"client_id": ""})
	Einst.setze("github_repos", {})
	Projekt.github = alt
