extends AppBasis

var _inhalt: VBoxContainer
var _update: Label
var _such: Button
var _messung: Label
var _zoll: Label
var _hoehe: Label
var _zoll_regler: HSlider
var _waehler: Array[Callable] = []


const BEREICHE := [
	["allgemein", "Allgemein", "Start, Updates, Version", "#8a93a5"],
	["schirme", "Bildschirme", "Größe, Schärfe, App beim Start", "#3f8cff"],
	["bewegung", "Bewegung und Körper", "Höhe, Laufen, Teleport, Drehen", "#35c26b"],
	["controller", "Controller", "Was welche Taste macht", "#7c6bff"],
	["tastatur", "Tastatur", "Belegung und Art", "#5b6474"],
	["ton", "Töne", "Geräusche, Flipper, Schritte", "#ff5a6e"],
	["leistung", "Bild und Leistung", "Qualität, Bildrate", "#ff9f2e"],
	["programme", "Programme und Stream", "Linux-Programme, Weitergabe", "#20b3a8"],
	["helfer", "ChefAI", "Fliegender Helfer, Rückfragen", "#4aa8e0"],
	["zugaenge", "KI-Zugänge", "API-Keys für Claude und die Agents", "#d9774f"],
]

var _bereich := "allgemein"
var _leiste_links: VBoxContainer
var _titel: Label
var _rolle: ScrollContainer


func bauen() -> void:
	var v := rahmen("Einstellungen")
	var z := UI.zeile(32)
	z.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(z)
	var links := UI.karte(14, UI.KARTE, 32)
	links.custom_minimum_size.x = 560
	links.size_flags_vertical = SIZE_EXPAND_FILL
	z.add_child(links)
	_leiste_links = UI.spalte(4)
	links.add_child(UI.rolle(_leiste_links))
	var rechts := UI.spalte(18)
	rechts.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(rechts)
	_titel = UI.text("", 40, 680)
	rechts.add_child(_titel)
	_inhalt = UI.spalte(22)
	_rolle = UI.rolle(_inhalt)
	rechts.add_child(_rolle)
	if os.has_meta("leistung"):
		var l: Leistung = os.get_meta("leistung")
		l.gemessen.connect(func() -> void:
			if is_instance_valid(_messung):
				_messung.text = l.text())
	Aktuell.status.connect(_status)
	Einst.geaendert.connect(_abgleichen)
	zeigen(_bereich)


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String:
		zeigen(ziel)


## Öffnet einen Bereich, links markiert, rechts der Inhalt
func zeigen(b: String) -> void:
	_bereich = b
	UI.leeren(_leiste_links)
	for a: Array in BEREICHE:
		_leiste_links.add_child(_eintrag(a, a[0] == b))
		if a[0] == b:
			_titel.text = a[1]
	UI.leeren(_inhalt)
	_waehler.clear()
	_rolle.scroll_vertical = 0
	call("_" + b)
	_abgleichen("")


func _eintrag(a: Array, an: bool) -> Button:
	var k := Button.new()
	k.focus_mode = FOCUS_NONE
	k.custom_minimum_size = Vector2(0, 88)
	for s: Array in [["normal", 0.12 if an else 0.0], ["hover", 0.16 if an else 0.07], ["pressed", 0.22]]:
		k.add_theme_stylebox_override(s[0], UI.box(Color(1, 1, 1, s[1]), 22, 14))
	k.pressed.connect(func() -> void: zeigen(a[0]))
	var z := UI.zeile(20)
	z.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
	z.mouse_filter = MOUSE_FILTER_IGNORE
	k.add_child(z)
	var f := PanelContainer.new()
	f.add_theme_stylebox_override("panel", UI.box(Color(a[3]), 15))
	f.custom_minimum_size = Vector2(56, 56)
	f.size_flags_vertical = SIZE_SHRINK_CENTER
	f.mouse_filter = MOUSE_FILTER_IGNORE
	var i := UI.bildflaeche(load("res://icons/z_%s.svg" % {"allgemein": "neu", "schirme": "voll", "bewegung": "hand", "controller": "griff", "tastatur": "tastatur", "ton": "lautsprecher", "leistung": "play", "programme": "plus", "zugaenge": "senden"}[a[0]]))
	i.custom_minimum_size = Vector2(38, 38)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := CenterContainer.new()
	m.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(i)
	f.add_child(m)
	z.add_child(f)
	var v := UI.spalte(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(UI.text(a[1], 29, 600))
	var u := UI.text(a[2], 21, 430, UI.LEISE)
	u.clip_text = true
	v.add_child(u)
	z.add_child(v)
	var p := UI.text("›", 40, 500, UI.LEISE)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	z.add_child(p)
	for n: Control in z.find_children("*", "Control", true, false):
		n.mouse_filter = MOUSE_FILTER_IGNORE
	return k


func _regler(schluessel: String, von: float, bis: float) -> HSlider:
	return UI.regler(von, bis, Einst.hole(schluessel), func(w: float) -> void: Einst.setze(schluessel, w))


func _an_aus(schluessel: String) -> Button:
	return UI.schalter(Einst.hole(schluessel), func(w: bool) -> void: Einst.setze(schluessel, w))


# ------------------------------------------------------------------ Bereiche
func _allgemein() -> void:
	_inhalt.add_child(UI.text("Startpunkt: Hier stehst oder sitzt du nach dem Öffnen", 27, 640, UI.LEISE))
	var k := UI.karte(24, UI.KARTE, 32)
	_inhalt.add_child(k)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	k.add_child(g)
	var l := [["Zuletzt gewesen", "letzter"]]
	for o: String in Grundriss.orte:
		l.append([Grundriss.orte[o][0], o])
	for e: Dictionary in Einst.hole("eigene_orte"):
		l.append([e.name, "eigen:" + String(e.name)])
	for a: Array in l:
		var an: bool = Einst.hole("startpunkt") == a[1]
		var b := UI.knopf(a[0], func() -> void:
			Einst.setze("startpunkt", a[1])
			zeigen("allgemein"), an, 26)
		b.custom_minimum_size = Vector2(0, 76)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.clip_text = true
		g.add_child(b)
	_inhalt.add_child(UI.text("Eigene Punkte merkst du dir im Handmenü unter Orte.", 24, 430, UI.LEISE))
	_update = UI.text("", 28, 480, UI.LEISE)
	_update.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_such = UI.knopf("Nach Updates suchen", func() -> void: Aktuell.pruefen())
	_gruppe("Frame Office", [
		["Automatisch aktualisieren", _an_aus("auto_update")],
		["", _update, _such],
		["", UI.knopf("Neu starten", func() -> void: os.neustart.emit()), UI.knopf("Frame Office beenden", func() -> void: os.beenden.emit())],
	])
	_status(Aktuell.text, Aktuell.bereit)


func _schirme() -> void:
	_gruppe("Monitor am Chef-Schreibtisch", [
		["Größe", _regler("monitor_groesse", 0.6, 1.5)],
		["Näher heran", _regler("monitor_abstand", 0, 0.6)],
		["Helligkeit", _regler("helligkeit", 0.3, 1.3)],
		["Große Wand", _wahl(["Dashboard", "Chef-PC", "Aus"], "wand_inhalt", ["dashboard", "pc", "aus"])],
	])
	_zoll = UI.text("", 28, 520, UI.LEISE)
	_zoll.custom_minimum_size.x = 120
	_zoll_regler = UI.regler(Studio.MIN_ZOLL, Studio.MAX_ZOLL, Einst.hole("studio_zoll"), func(w: float) -> void: Einst.setze("studio_zoll", w), 1)
	_gruppe("Studio-Schreibtisch", [
		["Monitore", _wahl(["1", "2", "3", "4", "5", "6"], "studio_anzahl", [1, 2, 3, 4, 5, 6], 76)],
		["Größe", _zoll_regler, _zoll],
	])
	_gruppe("Schärfe", [
		["Auflösung", _wahl(["Full HD", "1440p", "4K"], "schirm_schaerfe", [1.0, 1.3333, 2.0])],
		["Direkt auf die Linsen", _an_aus("schirm_ebenen")],
	])
	_inhalt.add_child(UI.text("Direkt auf die Linsen ist am schärfsten. Bleibt ein Bildschirm schwarz, schalte es aus.", 24, 430, UI.LEISE))
	_gruppe("Hintergrund", [["Farbwelt", _wahl(["Abendrot", "Lagune", "Beere", "Graphit"], "hintergrund", [0, 1, 2, 3])]])
	_startapp()


## Welche App dieser Monitor beim Start zeigt. Gilt nur für den Monitor, an dem man es einstellt.
func _startapp() -> void:
	_inhalt.add_child(UI.text("Beim Start öffnen auf: " + ChefOS.monitorname(os.kennung), 27, 640, UI.LEISE))
	var k := UI.karte(24, UI.KARTE, 32)
	_inhalt.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	var jetzt := ChefOS.start_app(os.kennung)
	var g := _raster(4)
	v.add_child(g)
	var malen := func(app: String, ziel: String) -> void:
		ChefOS.setze_start_app(os.kennung, app, ziel)
		var wo := _rolle.scroll_vertical
		zeigen("schirme")
		(func() -> void: _rolle.scroll_vertical = wo).call_deferred()
	g.add_child(_kachel("Startseite", jetzt.is_empty(), malen.bind("", "")))
	for a: Dictionary in ChefOS.APPS:
		var erstes := ChefOS.ziele(a.id)
		g.add_child(_kachel(a.name, jetzt and jetzt[0] == a.id, malen.bind(a.id, erstes[0][0] if erstes else "")))
	var ziele := ChefOS.ziele(jetzt[0]) if jetzt else []
	if ziele:
		v.add_child(UI.trenner())
		v.add_child(UI.text("Ansicht", 27, 620))
		var h := _raster(4)
		v.add_child(h)
		for z: Array in ziele:
			h.add_child(_kachel(z[1], jetzt[1] == z[0], malen.bind(jetzt[0], z[0])))
	_inhalt.add_child(UI.text("Jeder Monitor hat seine eigene Einstellung. Öffne die Einstellungen dort, wo du sie ändern willst.", 24, 430, UI.LEISE))


func _raster(spalten: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = spalten
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	return g


func _kachel(t: String, an: bool, tun: Callable) -> Button:
	var b := UI.knopf(t, tun, an, 25)
	b.custom_minimum_size = Vector2(0, 74)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.clip_text = true
	return b


func _bewegung() -> void:
	_hoehe = UI.text("", 28, 520, UI.LEISE)
	_hoehe.custom_minimum_size.x = 130
	_gruppe("Höhe", [
		["Augenhöhe", _regler("kopfhoehe", -0.8, 1.2), _hoehe],
		["Schnell setzen", UI.knopf("Sitzend 1,20 m", func() -> void: _auf_hoehe(1.20)), UI.knopf("Stehend 1,70 m", func() -> void: _auf_hoehe(1.70)), UI.knopf("Echt", func() -> void: Einst.setze("kopfhoehe", 0.0))],
		["Sitzend spielen: beim Gehen auf Stehhöhe", _an_aus("stehhoehe")],
	])
	_gruppe("Sticks", [
		["Linker Stick", _wahl(["Laufen", "Teleport"], "stick_links", ["laufen", "teleport"])],
		["Rechter Stick nach vorn", _wahl(["Teleport", "Nur drehen"], "stick_rechts", ["teleport", "drehen"])],
		["Drehen in Schritten", _wahl(["15°", "30°", "45°", "90°"], "drehschritt", [15.0, 30.0, 45.0, 90.0], 100)],
		["Lauftempo", _regler("tempo", 0.8, 4)],
		["Sichtfeld beim Laufen verengen", _an_aus("blende")],
	])
	_gruppe("Platz nehmen", [["", UI.knopf("Chef-PC", func() -> void: os.hinsetzen.emit("chef")), UI.knopf("Studio-Tisch", func() -> void: os.hinsetzen.emit("studio"))]])


func _controller() -> void:
	var l := []
	for a: Array in [["Rechter Stick nach vorn", "Teleport: zielen, Stick drehen für die Blickrichtung, loslassen"], ["Rechter Stick zur Seite", "Drehen, nach hinten ein Schritt zurück"],
		["Linker Stick", "Laufen; auf einem Bildschirm rollt er"], ["Abzug", "Klicken, Agents ansprechen, Gehaltenes benutzen"],
		["Greifen", "Dinge nehmen und werfen, Fenster verschieben"], ["A oder X", "Handmenü"], ["B oder Y", "Startseite des Monitors, den du ansiehst"],
		["Beide Greiftasten halten", "Gibt dir die Controller aus einem Programm zurück"]]:
		var t := UI.text(a[1], 25, 450, UI.LEISE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.append([a[0], t])
	_gruppe("Hände", [
		["Haut", _wahl(["Hell", "Mittel", "Braun", "Dunkel", "Handschuh"], "hand_haut", ["hell", "mittel", "braun", "dunkel", "handschuh"], 100)],
		["Neigung der Hand am Griff", _regler("hand_neigung", -20, 40)],
	])
	_gruppe("Belegung", l)


func _tastatur() -> void:
	_gruppe("Tastatur", [
		["Bei Textfeldern", _wahl(["Schwebend", "Im Bildschirm"], "tastatur_art", ["schwebend", "schirm"])],
		["Belegung", _wahl(Tastenlayout.NAMEN.values(), "tastatur_layout", Tastenlayout.NAMEN.keys(), 110)],
		["Tasten auf dem Tisch beleuchten", _an_aus("tastatur_licht")],
		["Tempo der Maus auf dem Tisch", _regler("maus_tempo", 0.3, 3)],
		["", UI.knopf("Schwebende Tastatur zeigen", func() -> void: SchwebeTastatur.jetzt.auf())],
	])


func _ton() -> void:
	_gruppe("Lautstärke", [
		["Alles", _regler("lautstaerke", 0, 1)],
		["Dinge und Schalter", _regler("effekte", 0, 1)],
		["Flipper", _regler("flipper_ton", 0, 1)],
		["Büro und Stadt", _regler("umgebung", 0, 1)],
		["Schritte beim Laufen", _an_aus("schritte")],
	])


func _leistung() -> void:
	_messung = UI.text("Messe …", 27, 480, UI.LEISE)
	_gruppe("Qualität", [
		["Stufe", _wahl(["Automatisch", "Schön", "Ausgewogen", "Schnell"], "leistung", [0, 1, 2, 3], 110)],
		["", _messung],
	])
	_gruppe("Einzelheiten", [
		["Boden wie ein Spiegel", _an_aus("boden_spiegel")],
		["Bildrand gröber zeichnen (Versuch)", _an_aus("randschaerfe")],
	])


func _programme() -> void:
	_gruppe("Fenster und Stream", [
		["Bilder pro Sekunde", _wahl(["30", "60", "90"], "bildrate", [30, 60, 90])],
		["Zeiger und Tasten weitergeben", _an_aus("eingaben")],
	])
	_gruppe("Linux-Programme", [["Eigene Umgebung je Programm", _an_aus("programme_eigen")]])
	_inhalt.add_child(UI.text("Hängt ein Programm unsichtbar im Hintergrund, beendest du es im Taskmanager.", 24, 430, UI.LEISE))
	_gruppe("", [["", UI.knopf("Programme verwalten", func() -> void: os.oeffnen("programme")), UI.knopf("Taskmanager", func() -> void: os.oeffnen("aufgaben"))]])


func _helfer() -> void:
	_gruppe("Wo er ist", [["", _wahl(["Schreibtisch", "Folgt mir", "Aus"], "helfer", ["tisch", "folgt", "aus"], 210)], ["Liest Antworten vor", _an_aus("helfer_stimme")]])
	var m := [["Schnellstes", ""]]
	for x: Dictionary in Ki.modelle.get(HelferKopf.anbieter(), []):
		m.append([x.name, x.id])
	if m.size() > 1:
		var r := _raster(3)
		for a: Array in m.slice(0, 9):
			r.add_child(_kachel(a[0], Einst.hole("helfer_modell") == a[1], func() -> void:
				Einst.setze("helfer_modell", a[1])
				zeigen("helfer")))
		_gruppe("Modell", [["", r]])
	_gruppe("Linux und Büro", [["Ohne Rückfrage handeln", _an_aus("helfer_ohne_nachfrage")]])
	_inhalt.add_child(TeamUI.absatz("Einfache lesende Befehle laufen immer sofort. Mit diesem Schalter startet er auch andere Befehle, schreibt Dateien und vergibt bezahlte Aufträge, ohne zu fragen. Löschen, Systemeingriffe, Downloads, Umleitungen in Dateien, geschützte Dateien und Entlassungen fragen immer nach.", 25, 440, UI.LEISE))


func _zugaenge() -> void:
	_inhalt.add_child(Zugaenge.new())
	_inhalt.add_child(TeamUI.absatz("Mikrofon und gesprochene Antworten laufen über den OpenAI-Key. Ohne ihn bleibt das Mikrofon ausgeblendet.", 25, 440, UI.LEISE))


## Übernimmt Werte, die anderswo geändert wurden (Bedienfeld, anderer Monitor)
func _abgleichen(_n: String) -> void:
	if is_instance_valid(_hoehe):
		_hoehe.text = "%s cm" % ("%+d" % roundi(float(Einst.hole("kopfhoehe")) * 100))
	if is_instance_valid(_zoll):
		_zoll.text = "%d Zoll" % roundi(Einst.hole("studio_zoll"))
		_zoll_regler.set_value_no_signal(Einst.hole("studio_zoll"))
	for w: Callable in _waehler:
		w.call()


func _auf_hoehe(h: float) -> void:
	(get_tree().current_scene.get("spieler") as Spieler).auf_hoehe(h)


func _status(t: String, bereit: bool) -> void:
	if not is_instance_valid(_update):
		return
	_update.text = "Version %s%s" % [Einst.version(), "  ·  " + t if t else ""]
	if bereit and _such.text != "Neu starten":
		_such.text = "Neu starten"
		for v: Dictionary in _such.pressed.get_connections():
			_such.pressed.disconnect(v.callable)
		_such.pressed.connect(func() -> void: os.neustart.emit())


func _gruppe(titel: String, zeilen: Array) -> void:
	if titel:
		_inhalt.add_child(UI.text(titel, 27, 640, UI.LEISE))
	var k := UI.karte(30, UI.KARTE, 32)
	_inhalt.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	for i in zeilen.size():
		var z: Array = zeilen[i]
		var h := UI.zeile(30)
		h.custom_minimum_size.y = 68
		if z[0]:
			var l := UI.text(z[0], 30, 500)
			l.custom_minimum_size.x = 330
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if not z[1] is HSlider:
				l.size_flags_horizontal = SIZE_EXPAND_FILL
			h.add_child(l)
		for q: Control in z.slice(1):
			if q is Label:
				q.size_flags_horizontal = SIZE_EXPAND_FILL
			q.size_flags_vertical = SIZE_SHRINK_CENTER
			h.add_child(q)
		v.add_child(h)
		if i < zeilen.size() - 1:
			v.add_child(UI.trenner())


func _wahl(namen: Array, schluessel: String, werte: Array, breite := 130) -> HBoxContainer:
	var z := UI.zeile(10)
	var kn := []
	var malen := func() -> void:
		for i in kn.size():
			var an: bool = Einst.hole(schluessel) == werte[i] if werte[i] is String else is_equal_approx(float(Einst.hole(schluessel)), float(werte[i]))
			kn[i].add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.85) if an else UI.KARTE_HELL, 20, 18))
			kn[i].add_theme_color_override("font_color", Color(0.09, 0.04, 0) if an else UI.TEXT)
	for i in namen.size():
		var b := UI.knopf(namen[i], func() -> void:
			Einst.setze(schluessel, werte[i])
			malen.call(), false, 26)
		b.custom_minimum_size.x = breite
		kn.append(b)
		z.add_child(b)
	malen.call()
	_waehler.append(malen)
	return z
