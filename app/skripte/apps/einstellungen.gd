extends AppBasis

var _inhalt: VBoxContainer
var _update: Label
var _such: Button
var _messung: Label
var _zoll: Label
var _hoehe: Label
var _zoll_regler: HSlider
var _waehler: Array[Callable] = []


func bauen() -> void:
	var v := rahmen("Einstellungen")
	_inhalt = UI.spalte(24)
	v.add_child(UI.rolle(_inhalt))
	_gruppe("Monitor", [
		["Größe", UI.regler(0.6, 1.5, Einst.hole("monitor_groesse"), func(w: float) -> void: Einst.setze("monitor_groesse", w))],
		["Näher heran", UI.regler(0, 0.6, Einst.hole("monitor_abstand"), func(w: float) -> void: Einst.setze("monitor_abstand", w))],
		["Helligkeit", UI.regler(0.3, 1.3, Einst.hole("helligkeit"), func(w: float) -> void: Einst.setze("helligkeit", w))],
		["Große Wand", _wahl(["Dashboard", "Chef-PC", "Aus"], "wand_inhalt", ["dashboard", "pc", "aus"])],
	])
	_zoll = UI.text("", 28, 520, UI.LEISE)
	_zoll.custom_minimum_size.x = 120
	_zoll_regler = UI.regler(Studio.MIN_ZOLL, Studio.MAX_ZOLL, Einst.hole("studio_zoll"), func(w: float) -> void: Einst.setze("studio_zoll", w), 1)
	_gruppe("Studio-Schreibtisch", [
		["Anzahl der Monitore", _wahl(["1", "2", "3", "4", "5", "6"], "studio_anzahl", [1, 2, 3, 4, 5, 6])],
		["Größe", _zoll_regler, _zoll],
	])
	_gruppe("Hintergrund", [["Farbwelt", _wahl(["Abendrot", "Lagune", "Beere", "Graphit"], "hintergrund", [0, 1, 2, 3])]])
	_gruppe("Geräusche", [
		["Dinge und Schalter", UI.regler(0, 1, Einst.hole("effekte"), func(w: float) -> void: Einst.setze("effekte", w))],
		["Flipper", UI.regler(0, 1, Einst.hole("flipper_ton"), func(w: float) -> void: Einst.setze("flipper_ton", w))],
		["Büro und Stadt im Hintergrund", UI.regler(0, 1, Einst.hole("umgebung"), func(w: float) -> void: Einst.setze("umgebung", w))],
		["Schritte beim Laufen", UI.schalter(Einst.hole("schritte"), func(w: bool) -> void: Einst.setze("schritte", w))],
	])
	_gruppe("Hände in VR", [
		["Haut", _wahl(["Hell", "Mittel", "Braun", "Dunkel", "Handschuh"], "hand_haut", ["hell", "mittel", "braun", "dunkel", "handschuh"])],
		["Neigung der Hand am Controller", UI.regler(-20, 40, Einst.hole("hand_neigung"), func(w: float) -> void: Einst.setze("hand_neigung", w))],
	])
	_hoehe = UI.text("", 28, 520, UI.LEISE)
	_hoehe.custom_minimum_size.x = 150
	_gruppe("Bewegung", [
		["Drehen in Schritten von", _wahl(["15°", "30°", "45°", "90°"], "drehschritt", [15.0, 30.0, 45.0, 90.0])],
		["Linker Stick", _wahl(["Laufen", "Teleport"], "stick_links", ["laufen", "teleport"])],
		["Rechter Stick nach vorn", _wahl(["Teleport", "Nur drehen"], "stick_rechts", ["teleport", "drehen"])],
		["Augenhöhe", UI.regler(-0.8, 1.2, Einst.hole("kopfhoehe"), func(w: float) -> void: Einst.setze("kopfhoehe", w)), _hoehe],
		["Augenhöhe schnell setzen", UI.knopf("Sitzend 1,20 m", func() -> void: _auf_hoehe(1.20)), UI.knopf("Stehend 1,70 m", func() -> void: _auf_hoehe(1.70)), UI.knopf("Echt", func() -> void: Einst.setze("kopfhoehe", 0.0))],
		["Im Sitzen spielen: beim Gehen auf Stehhöhe", UI.schalter(Einst.hole("stehhoehe"), func(w: bool) -> void: Einst.setze("stehhoehe", w))],
		["Sichtfeld beim Laufen verengen", UI.schalter(Einst.hole("blende"), func(w: bool) -> void: Einst.setze("blende", w))],
		["Lauftempo", UI.regler(0.8, 4, Einst.hole("tempo"), func(w: float) -> void: Einst.setze("tempo", w))],
		["Platz nehmen", UI.knopf("Chef-PC", func() -> void: os.hinsetzen.emit("chef")), UI.knopf("Studio", func() -> void: os.hinsetzen.emit("studio"))],
	])
	_gruppe("Belegung der Controller", [
		["Rechter Stick nach vorn halten", UI.text("Teleport: zielen, Stick drehen für die Blickrichtung, loslassen", 26, 450, UI.LEISE)],
		["Rechter Stick zur Seite / zurück", UI.text("Drehen / einen Schritt zurück", 26, 450, UI.LEISE)],
		["Linker Stick", UI.text("Laufen; auf einem Bildschirm rollt der Stick", 26, 450, UI.LEISE)],
		["Abzug", UI.text("Klicken, Agents ansprechen, Gehaltenes benutzen", 26, 450, UI.LEISE)],
		["Greifen", UI.text("Dinge nehmen, werfen, heranholen; schwebendes Fenster verschieben", 26, 450, UI.LEISE)],
		["A / X", UI.text("Zurück an den Chef-Schreibtisch", 26, 450, UI.LEISE)],
		["B / Y", UI.text("Startseite des Monitors, den du ansiehst", 26, 450, UI.LEISE)],
	])
	_gruppe("Stream und Fenster", [
		["Bilder pro Sekunde", _wahl(["30", "60", "90"], "bildrate", [30, 60, 90])],
		["Zeiger und Tasten weitergeben", UI.schalter(Einst.hole("eingaben"), func(w: bool) -> void: Einst.setze("eingaben", w))],
	])
	_messung = UI.text("Messe …", 27, 480, UI.LEISE)
	_gruppe("Leistung", [
		["Qualität", _wahl(["Automatisch", "Schön", "Ausgewogen", "Schnell"], "leistung", [0, 1, 2, 3])],
		["Boden wie ein Spiegel", UI.schalter(Einst.hole("boden_spiegel"), func(w: bool) -> void: Einst.setze("boden_spiegel", w))],
		["Bildrand gröber zeichnen (Versuch)", UI.schalter(Einst.hole("randschaerfe"), func(w: bool) -> void: Einst.setze("randschaerfe", w))],
		["", _messung],
	])
	if os.has_meta("leistung"):
		var l: Leistung = os.get_meta("leistung")
		l.gemessen.connect(func() -> void: _messung.text = l.text())
	_inhalt.add_child(UI.text("KI-Zugänge (API-Keys)", 27, 640, UI.LEISE))
	_inhalt.add_child(Zugaenge.new())
	_inhalt.add_child(TeamUI.absatz("Mikrofon und gesprochene Antworten laufen über den OpenAI-Key. Ohne ihn bleibt das Mikrofon ausgeblendet.", 25, 440, UI.LEISE))
	_gruppe("Linux-Programme", [["Eigene Umgebung je Programm", UI.schalter(Einst.hole("programme_eigen"), func(w: bool) -> void: Einst.setze("programme_eigen", w))]])
	_update = UI.text("Version " + Einst.version(), 28, 480, UI.LEISE)
	_such = UI.knopf("Nach Updates suchen", func() -> void: Aktuell.pruefen())
	_gruppe("Frame Office", [
		["Automatisch aktualisieren", UI.schalter(Einst.hole("auto_update"), func(w: bool) -> void: Einst.setze("auto_update", w))],
		["", _update, _such],
		["", UI.knopf("Frame Office beenden", func() -> void: os.beenden.emit())],
	])
	Aktuell.status.connect(_status)
	Einst.geaendert.connect(_abgleichen)
	_abgleichen("")
	_status(Aktuell.text, Aktuell.bereit)


## Übernimmt Werte, die anderswo geändert wurden (Bedienfeld, anderer Monitor)
func _abgleichen(_n: String) -> void:
	_hoehe.text = "%s cm" % ("%+d" % roundi(float(Einst.hole("kopfhoehe")) * 100))
	_zoll.text = "%d Zoll" % roundi(Einst.hole("studio_zoll"))
	_zoll_regler.set_value_no_signal(Einst.hole("studio_zoll"))
	for w: Callable in _waehler:
		w.call()


func _auf_hoehe(h: float) -> void:
	(get_tree().current_scene.get("spieler") as Spieler).auf_hoehe(h)


func _status(t: String, bereit: bool) -> void:
	_update.text = "Version %s%s" % [Einst.version(), "  ·  " + t if t else ""]
	if bereit and _such.text != "Neu starten":
		_such.text = "Neu starten"
		for v: Dictionary in _such.pressed.get_connections():
			_such.pressed.disconnect(v.callable)
		_such.pressed.connect(func() -> void: os.neustart.emit())


func _gruppe(titel: String, zeilen: Array) -> void:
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
			l.custom_minimum_size.x = 560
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


func _wahl(namen: Array, schluessel: String, werte: Array) -> HBoxContainer:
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
		b.custom_minimum_size.x = 130
		kn.append(b)
		z.add_child(b)
	malen.call()
	_waehler.append(malen)
	return z
