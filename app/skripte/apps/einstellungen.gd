extends AppBasis

var _inhalt: VBoxContainer
var _update: Label
var _such: Button
var _messung: Label
var _zoll: Label
var _hoehe: Label
var _zoll_regler: HSlider
var _waehler: Array[Callable] = []


const FARBEN := ["ff8533", "ff5a5f", "e0608a", "a06bff", "4d8dff", "20b8c8", "35c26b", "f2c033", "d8dce6"]
const BEREICHE := [
	["allgemein", "Allgemein", "Start, Updates, Version", "#8a93a5"],
	["menue", "Hauptmenü", "Symbole, Leiste, Widgets, Farbe", "#e0608a"],
	["schirme", "Bildschirme", "Größe, Schärfe, App beim Start", "#3f8cff"],
	["durchsicht", "Durchsicht", "Echte Umgebung, Klarbild, Schärfe", "#2aa6c9"],
	["bewegung", "Bewegung und Körper", "Höhe, Laufen, Teleport, Drehen", "#35c26b"],
	["controller", "Controller", "Was welche Taste macht", "#7c6bff"],
	["tastatur", "Tastatur und Sprache", "Belegung, Art, Spracheingabe", "#5b6474"],
	["ton", "Töne", "Geräusche, Flipper, Schritte", "#ff5a6e"],
	["leistung", "Bild und Leistung", "Qualität, Stromsparen, Flugmodus", "#ff9f2e"],
	["programme", "Programme und Stream", "Linux-Programme, Weitergabe", "#20b3a8"],
	["helfer", "ChefAI und Figuren", "OpenAI Voice, Modell, Aussehen", "#4aa8e0"],
	["kosten", "Kosten und Nutzung", "GPT-Sprache, APIs und Desktop-Apps", "#35c26b"],
	["zugaenge", "KI-Zugänge", "OpenAI, Claude und weitere Anbieter", "#d9774f"],
]

var _bereich := "allgemein"
var _leiste_links: GridContainer
var _titel: Label
var _rolle: ScrollContainer


func bauen() -> void:
	var v := rahmen("Einstellungen")
	var z := paar(32)
	z.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(z)
	var links := UI.karte(14, UI.KARTE, 32)
	links.custom_minimum_size.x = 560
	links.size_flags_vertical = SIZE_FILL if os.hochkant else SIZE_EXPAND_FILL
	z.add_child(links)
	var g := GridContainer.new()
	g.columns = 2 if os.hochkant else 1        # hochkant liegen die Bereiche als Raster über dem Inhalt
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 4)
	_leiste_links = g
	if os.hochkant:
		links.add_child(g)
	else:
		links.add_child(UI.rolle(g))
	var rechts := UI.spalte(18)
	rechts.size_flags_horizontal = SIZE_EXPAND_FILL
	rechts.size_flags_vertical = SIZE_EXPAND_FILL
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
	Ki.schluessel_geaendert.connect(func(a: String) -> void:
		if a == "openai" and _bereich == "helfer":
			_nochmal("helfer"))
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
	for c in _inhalt.get_children():          # lange Hinweise umbrechen: sonst schieben sie die ganze Seite rechts aus dem Bild
		if c is Label:
			c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_abgleichen("")


func _eintrag(a: Array, an: bool) -> Button:
	var k := Button.new()
	k.focus_mode = FOCUS_NONE
	k.custom_minimum_size = Vector2(0, 88)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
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
	var i := UI.bildflaeche(load("res://icons/z_%s.svg" % {"allgemein": "neu", "schirme": "voll", "bewegung": "hand", "controller": "griff", "tastatur": "tastatur", "ton": "lautsprecher", "leistung": "play", "programme": "plus", "zugaenge": "senden", "helfer": "mikro", "kosten": "bogen", "menue": "groesse", "durchsicht": "auge"}[a[0]]))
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
	u.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(u)
	z.add_child(v)
	var p := UI.text("›", 40, 500, UI.LEISE)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.visible = not os.hochkant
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
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	if Waechter.sicher:
		var warum := UI.text("Du startest am Schreibtisch mit einfacher Grafik. Start-Apps, Handverfolgung ohne Controller, Mikrofon und zusätzliche VR-Ebenen bleiben aus. Deine Einstellungen sind gespeichert.", 26, 440, UI.LEISE)
		warum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_gruppe("Sicherer Modus", [
			["", warum],
			["", UI.knopf("Beim nächsten Start alles einschalten", func() -> void:
				Waechter.normal()
				os.hinweis("Sicherer Modus", "Der nächste Start läuft wieder normal."))]])
	var bericht := Waechter.bericht()
	if bericht:
		var zeilen := Array(bericht.split("\n")).filter(func(z: String) -> bool: return z.strip_edges() != "")
		var kurz := UI.text("\n".join(zeilen.slice(0, 2) + zeilen.slice(2).slice(-26)), 21, 430, UI.LEISE)
		kurz.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_gruppe("Letzter Absturz", [["", kurz], ["", UI.knopf("Bericht kopieren", func() -> void:
			Zwischenablage.setzen(bericht)
			os.hinweis("Bericht", "Der ganze Bericht liegt in der Zwischenablage."))]])


func _durchsicht() -> void:
	var h := get_tree().current_scene
	var d: Durchsicht = h.get("durchsicht")
	var lang := func(t: String) -> Label:
		var l := UI.text(t, 25, 440, UI.LEISE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return l
	_inhalt.add_child(lang.call("Das Büro verschwindet und du siehst deine echte Umgebung. Schwebende Fenster, Chef-OS, Handmenü, Tastatur und ChefAI bleiben. Laufen und Springen ruhen so lange."))
	_inhalt.add_child(UI.knopf("Zurück ins Büro" if d.an else "Durchsicht einschalten", func() -> void:
		d.umschalten(), true, 30))
	_gruppe("Kamerabild", [
		["Quelle", _wahl(["SteamVR", "Klarbild"], "durchsicht_bild", ["system", "klar"], 190)],
		["", lang.call("SteamVR: das gewohnte Bild, sofort da, kleinste Verzögerung. Klarbild (Versuch): Frame Office rechnet aus den Rohbildern der beiden unteren Kameras ein eigenes, schärferes Bild. Es legt viele Aufnahmen genau übereinander, nimmt das Rauschen heraus und schärft nach. Das braucht mehr Akku.")],
		["Virtuelle Hände zeigen", _an_aus("durchsicht_haende")],
	])
	var stand: Label = lang.call("")
	var zeigen_ := func() -> void:
		if is_instance_valid(stand):
			stand.text = d.kamera.text() if d.kamera.stand != "aus" else "Startet mit der Durchsicht."
			if d.kamera.stand == "laeuft":
				stand.text += " %.0f Aufnahmen je Sekunde%s" % [d.kamera.bilder_pro_s, "" if d.kamera.klar and d.kamera.klar.mass.werk else ", ohne Werksmessung der Linsen: Das Bild kann etwas verzogen sein"]
	zeigen_.call()
	var uhr := Timer.new()
	uhr.wait_time = 1.0
	uhr.autostart = true
	uhr.timeout.connect(zeigen_)
	stand.add_child(uhr)
	_gruppe("Klarbild", [
		["Stand", stand],
		["Schärfe", _regler("klar_schaerfe", 0.0, 2.0)],
		["Kontrast", _regler("klar_kontrast", 0.8, 2.0)],
		["Helligkeit", _regler("klar_helligkeit", 0.6, 1.5)],
		["Ruhe (weniger Rauschen)", _regler("klar_ruhe", 2.0, 32.0)],
		["Feinheit", _wahl(["Sparsam", "Fein", "Sehr fein"], "klar_fein", [1.0, 1.5, 2.0], 170)],
		["Farbton", _wahl(["Neutral", "Warm", "Grün"], "klar_ton", ["neutral", "warm", "gruen"], 150)],
		["Abstände messen", _an_aus("klar_tiefe")],
		["Zeitversatz (−30 bis 30 ms)", _regler("klar_versatz", -30.0, 30.0)],
		["", lang.call("Schwimmt das Bild beim Kopfdrehen, stell den Zeitversatz nach, bis es ruhig steht. Verziehen sich nahe Dinge, schalte „Abstände messen“ aus.")],
	])
	var befehl := "curl -fsSL https://raw.githubusercontent.com/ZzzDevXR/Steam-Frame-Camera-Access/main/install.sh | sudo bash"
	_gruppe("Einmal einrichten", [
		["", lang.call("SteamVR gibt Apps keine Rohbilder. Das Klarbild braucht darum Frame Camera Access, ein freies Projekt von ZzzDevXR, nicht von Valve und nicht von mir. Es läuft als Dienst mit Systemrechten, fragt in der Brille um Erlaubnis und kann nach einem SteamOS-Update ausfallen. Lies es dir vorher an: github.com/ZzzDevXR/Steam-Frame-Camera-Access")],
		["", lang.call("Wenn du das möchtest, führ im Desktop-Modus im Terminal aus:\n" + befehl)],
		["", UI.knopf("Befehl kopieren", func() -> void:
			Zwischenablage.setzen(befehl)
			os.hinweis("Durchsicht", "Der Befehl liegt in der Zwischenablage."))],
		["", lang.call("Die Kamerabilder bleiben im Arbeitsspeicher der Brille. Frame Office speichert sie nicht, außer du machst selbst ein Foto, und gibt sie weder ChefAI noch den Mitarbeitern.")],
	])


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
		["Direkt auf die Linsen (Versuch)", _an_aus("schirm_ebenen")],
	])
	_inhalt.add_child(UI.text("Direkt auf die Linsen ist am schärfsten, auf der Steam Frame zittern die Bildschirme dabei aber und liegen vor deinen Händen. Der Laser bleibt davor sichtbar.", 24, 430, UI.LEISE))
	_startapp()


## Aussehen der Startseite. Gilt für alle Monitore, oder nur für diesen, wenn er ein eigenes Menü hat.
func _menue() -> void:
	var k := os.kennung
	var d := Startseite.laden(k)
	var neu := func(was: String, wert: Variant) -> void:
		Startseite.setze(k, was, wert)
		_nochmal("menue")
	var wahl := func(namen: Array, was: String, werte: Array, breite := 130) -> HBoxContainer:
		var z := UI.zeile(10)
		for i in namen.size():
			var b := UI.knopf(namen[i], func() -> void: neu.call(was, werte[i]), d[was] == werte[i], 26)
			b.custom_minimum_size.x = breite
			z.add_child(b)
		return z
	_gruppe("Symbole", [
		["Apps verschieben, Ordner, ausblenden", UI.knopf("Jetzt anordnen", func() -> void:
			os.nach_hause()
			os._start.setze_anordnen(true), true, 26)],
		["Spalten", wahl.call(["4", "5", "6"] if os.hochkant else ["4", "5", "6", "7", "8"], "spalten", [4, 5, 6, 7, 8], 84)],
		["Zeilen", wahl.call(["2", "3", "4", "5"], "zeilen", [2, 3, 4, 5], 84)],
		["Größe", UI.regler(0.45, 1.1, d.symbol, func(w: float) -> void: Startseite.setze(k, "symbol", w))],
		["Namen unter den Symbolen", UI.schalter(d.namen, func(w: bool) -> void: Startseite.setze(k, "namen", w))],
	])
	_gruppe("Leiste", [
		["Platz", wahl.call(["Unten", "Oben", "Links", "Rechts", "Aus"], "leiste_ort", ["unten", "oben", "links", "rechts", "aus"], 104)],
		["Größe", UI.regler(0.5, 1.4, d.leiste_symbol, func(w: float) -> void: Startseite.setze(k, "leiste_symbol", w))],
		["Namen", UI.schalter(d.leiste_namen, func(w: bool) -> void: Startseite.setze(k, "leiste_namen", w))],
		["Hintergrund", UI.schalter(d.leiste_flaeche, func(w: bool) -> void: Startseite.setze(k, "leiste_flaeche", w))],
	])
	_gruppe("Widgets", [["Platz", wahl.call(["Oben", "Aus"], "widgets", ["links", "aus"]) if os.hochkant else wahl.call(["Links", "Rechts", "Aus"], "widgets", ["links", "rechts", "aus"])]])
	var f := UI.zeile(12)
	for c: String in FARBEN:
		var an := String(Einst.hole("os_farbe")).to_lower() == c
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(60, 60)
		for z in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(z, UI.box(Color(c), 30, 0, Color.WHITE if an else Color(0, 0, 0, 0)))
		b.pressed.connect(func() -> void:
			Einst.setze("os_farbe", c)
			_nochmal("menue"))
		f.add_child(b)
	_gruppe("Farben", [["Akzent", f], ["Hintergrund", _wahl(["Abendrot", "Lagune", "Beere", "Graphit"], "hintergrund", [0, 1, 2, 3])]])
	var eigen: Array = [] if os.hochkant else [                    # hochkant hat jeder Monitor immer seine eigene Anordnung
		["Eigenes Hauptmenü nur für diesen Monitor", UI.schalter(Startseite.eigenes(k), func(w: bool) -> void:
			var e: Dictionary = (Einst.hole("menue_eigen") as Dictionary).duplicate(true)
			if w:
				e[k] = Startseite.laden(k)
			else:
				e.erase(k)
			Einst.setze("menue_eigen", e)
			_nochmal("menue"))]]
	_gruppe(ChefOS.monitorname(k), eigen + [
		["Alles zurücksetzen", UI.knopf("Zurücksetzen", func() -> void:
			Startseite.speichern(k, {})
			_nochmal("menue"), false, 26)],
	])
	_handmenue()


## Schnellzugriffe im Handmenü: welche und in welcher Reihenfolge
func _handmenue() -> void:
	_inhalt.add_child(UI.text("Schnellzugriffe im Handmenü", 27, 640, UI.LEISE))
	var k := UI.karte(24, UI.KARTE, 32)
	_inhalt.add_child(k)
	var v := UI.spalte(8)
	k.add_child(v)
	var l := HandMenue.reihe()
	var aus: Array = Einst.hole("handmenue_aus")
	for i in l.size():
		var id: String = l[i]
		var z := UI.zeile(12)
		z.add_child(UI.dehnen(UI.text(HandMenue.name_von(id), 28, 500)))
		for w: Array in [["Hoch", -1], ["Runter", 1]]:
			var b := UI.knopf(w[0], func() -> void:
				var n := l.duplicate()
				n.remove_at(i)
				n.insert(clampi(i + w[1], 0, n.size()), id)
				Einst.setze("handmenue_reihe", n)
				_nochmal("menue"), false, 24)
			b.disabled = i + w[1] < 0 or i + w[1] >= l.size()
			z.add_child(b)
		z.add_child(UI.schalter(id not in aus, func(an: bool) -> void:
			var n := (Einst.hole("handmenue_aus") as Array).filter(func(x: Variant) -> bool: return x != id)
			if not an:
				n.append(id)
			Einst.setze("handmenue_aus", n)))
		v.add_child(z)


## Bereich neu aufbauen, ohne dass die Rolle nach oben springt
func _nochmal(b: String) -> void:
	var wo := _rolle.scroll_vertical
	zeigen(b)
	await get_tree().process_frame
	await get_tree().process_frame
	_rolle.scroll_vertical = wo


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
	_gruppe("Platz nehmen", [["Punkte über Stühlen und Sofas", _an_aus("sitzpunkte")], ["", UI.knopf("Chef-PC", func() -> void: os.hinsetzen.emit("chef")), UI.knopf("Studio-Tisch", func() -> void: os.hinsetzen.emit("studio"))]])


func _controller() -> void:
	var l := []
	for a: Array in [["Rechter Stick nach vorn", "Teleport: zielen, Stick drehen für die Blickrichtung, loslassen"], ["Rechter Stick zur Seite", "Drehen, nach hinten ein Schritt zurück"],
		["Linker Stick", "Laufen; auf einem Bildschirm rollt er"], ["Abzug", "Klicken, Agents ansprechen, Gehaltenes benutzen"],
		["Greifen", "Dinge nehmen und werfen, Fenster verschieben"], ["A oder X", "Handmenü"], ["B oder Y", "Rechtsklick, solange der Laser auf einem Bildschirm liegt; auf Webseiten geht B eine Seite zurück. Sonst Startseite des Monitors, den du ansiehst"], ["Menütaste", "Startseite. Mit Gamepad-Steuerung halten, sonst reicht ein Druck"], ["B halten", "Aus jedem Programm hinaus"], ["Videos (Steuerung Medien)", "A hält an, B zurück, X Vollbild, Y Ton, Stick rollt und spult"],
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
	_spracheingabe()


func _spracheingabe() -> void:
	var da := Sprache.offline()
	var wer := [["Automatisch", "auto"], ["Auf der Brille", "brille"], ["OpenAI", "openai"]]
	_gruppe("Spracheingabe", [
		["Spracherkenner auf der Brille" + (": bereit" if da else ""), UI.knopf("Löschen", func() -> void:
			await Sprache.entfernen()
			zeigen("tastatur"), false, 26) if da else UI.knopf("Laden (520 MB)", func() -> void: SchwebeTastatur.jetzt.erklaeren(""), true, 26)],
		["Wer erkennt", _wahl(wer.map(func(x: Array) -> String: return x[0]), "sprache_mit", wer.map(func(x: Array) -> String: return x[1]), 130)],
		["Ich spreche", _wahl(["Deutsch", "Englisch", "Beides"], "sprache_sprachen", ["de", "en", "de,en"], 130)],
		["Fertig nach einer Pause von", _wahl(["Kurz", "Mittel", "Lang"], "sprechpause", [1.1, 1.6, 2.6], 110)],
	])
	_inhalt.add_child(UI.text("Das Mikrofon auf jeder Tastatur schreibt, was du sagst, in das Feld oder Programm, in dem du gerade bist. Automatisch heißt: auf der Brille und ohne Netz, wenn der Spracherkenner geladen ist, sonst über deinen OpenAI-Key. OpenAI bekommt deine Aufnahme geschickt. Die Sprache stellst du für OpenAI ein, der Erkenner auf der Brille merkt sie selbst.", 24, 430, UI.LEISE))
	var zeile := HFlowContainer.new()
	_gruppe("Mikrofon", [["Gerät", zeile]])
	_mikrofone(zeile)
	_mikrotest()


func _mikrofone(zeile: HFlowContainer) -> void:
	zeile.alignment = FlowContainer.ALIGNMENT_END
	zeile.custom_minimum_size.x = 560
	zeile.add_child(UI.text("Suche …", 26, 450, UI.LEISE))
	var e := await Shell.warte(["timeout", "6", Fenster.helfer(), "mikros"])
	if not is_instance_valid(zeile):
		return
	for k in zeile.get_children():
		k.queue_free()
	var liste := [["Automatisch", ""]]
	if e.code == 0:
		for z in String(e.text).split("\n", false):
			var t := z.split("\t")
			if t.size() == 3:
				liste.append([t[1].left(38), t[0]])
	var jetzt: String = Einst.hole("mikrofon")
	if jetzt and not liste.any(func(x: Array) -> bool: return x[1] == jetzt):
		liste.append([jetzt.left(30) + " (nicht da)", jetzt])
	for x: Array in liste:
		zeile.add_child(UI.knopf(x[0], func() -> void:
			Einst.setze("mikrofon", x[1])
			for k in zeile.get_children():
				k.queue_free()
			_mikrofone(zeile), x[1] == jetzt, 25))


## Aufnehmen, Pegel sehen, anhören und lesen, was verstanden wurde: zeigt gleich, ob es am Mikrofon oder am Erkenner liegt
func _mikrotest() -> void:
	var l := VBoxContainer.new()
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.add_theme_constant_override("separation", 14)
	var pegel := ProgressBar.new()
	pegel.show_percentage = false
	pegel.max_value = 1.0
	pegel.custom_minimum_size = Vector2(0, 22)
	pegel.add_theme_stylebox_override("background", UI.box(Color(1, 1, 1, 0.08), 11))
	pegel.add_theme_stylebox_override("fill", UI.box(UI.AKZENT, 11))
	var text := UI.text("Sag einen Satz, zum Beispiel: Wie weit ist das Team mit dem Spiel?", 27, 450, UI.LEISE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var knoepfe := HBoxContainer.new()
	knoepfe.add_theme_constant_override("separation", 14)
	var spieler := AudioStreamPlayer.new()
	l.add_child(spieler)
	var hoer := UI.knopf("Anhören", func() -> void: spieler.play(), false, 26)
	hoer.visible = false
	var los := UI.knopf("Mikrofon testen", Callable(), true, 26)
	los.pressed.connect(func() -> void:
		if not Sprache.hoert():
			SchwebeTastatur.jetzt.erklaeren("")
			return
		if Sprache.text_zustand() and Sprache.besitzer != l:
			return
		Sprache.behalten = true
		Sprache.diktieren(l, func(t: String) -> void:
			Sprache.behalten = false
			var m := Sprache.letzte
			hoer.visible = m.has("ton")
			if m.has("ton"):
				spieler.stream = AudioStreamWAV.load_from_buffer(m.ton)
				m.erase("ton")
			var db := roundi(20.0 * log(maxf(m.oben, 0.000001)) / log(10.0))
			var abstand := roundi(20.0 * log(maxf(m.oben, 0.000001) / maxf(m.boden, 0.000001)) / log(10.0))
			text.text = ("Verstanden: „%s“" % t if t else Sprache.hoerfehler) + "\n%.1f s, Lautstärke %d dB, %d dB über dem Raum. %s" % [m.dauer, db, abstand,
				"Das Mikrofon übersteuert, sprich leiser oder stell es leiser." if m.zu_laut > 200 else "Es ist laut um dich herum." if m.gesprochen > 0.1 and abstand < 14 else "Der Klang ist gut." if m.gesprochen > 0.1 else ""]))
	knoepfe.add_child(los)
	knoepfe.add_child(hoer)
	l.add_child(knoepfe)
	l.add_child(pegel)
	l.add_child(text)
	var neu := func(_z: String) -> void:
		var meins := Sprache.besitzer == l
		los.text = "Fertig" if meins and Sprache.nimmt_auf() else "Mikrofon testen"
		if meins and Sprache.kurz():
			text.text = Sprache.kurz()
	Sprache.zustand.connect(neu)
	var uhr := Timer.new()
	uhr.wait_time = 0.08
	uhr.autostart = true
	uhr.timeout.connect(func() -> void:
		var w := Sprache.pegel if Sprache.besitzer == l and Sprache.nimmt_auf() else 0.0
		if not is_equal_approx(pegel.value, w):
			pegel.value = w)
	l.add_child(uhr)
	l.tree_exiting.connect(func() -> void:
		Sprache.zustand.disconnect(neu)
		Sprache.behalten = false
		Sprache.abbrechen(l))
	_gruppe("Mikrofon prüfen", [["", l]])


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
	var strom := UI.text("", 27, 480, UI.LEISE)
	var flug := UI.schalter(Strom.flug, func(w: bool) -> void: Strom.flug_setzen(w))
	var malen := func() -> void:
		strom.text = "%s  ·  Akku %s" % [Strom.text(), "%d %%%s" % [Strom.prozent, ", lädt" if Strom.laedt else ""] if Strom.prozent >= 0 else "nicht gefunden"] if not Strom.meldung else Strom.meldung
		flug.set_pressed_no_signal(Strom.flug)
		flug.set_meta("x", 1.0 if Strom.flug else 0.0)
		flug.queue_redraw()
	Strom.geaendert.connect(malen)
	strom.tree_exiting.connect(func() -> void: Strom.geaendert.disconnect(malen))
	_gruppe("Strom", [
		["Stromsparmodus", _wahl(["Aus", "An", "Automatisch"], "strom_sparen", ["aus", "an", "auto"], 130)],
		["Automatisch ab", _wahl(["40 %", "30 %", "20 %", "10 %"], "strom_ab", [40, 30, 20, 10], 100)],
		["", strom],
		["Flugmodus", flug],
	])
	malen.call()
	_inhalt.add_child(TeamUI.absatz("Stromsparen verkürzt zuerst nur die Sicht: Die Ferne verschwindet im Nebel und wird nicht mehr gezeichnet, die Bildqualität bleibt. Erst unter 15 Prozent wird auch das Bild einfacher. Der Flugmodus schaltet das WLAN ab, ein laufender PC-Stream endet dabei. Bluetooth bleibt an, damit deine Controller verbunden bleiben.", 24, 440, UI.LEISE))
	_gruppe("Einzelheiten", [
		["Boden wie ein Spiegel", _an_aus("boden_spiegel")],
		["Bildrand gröber zeichnen (Versuch)", _an_aus("randschaerfe")],
	])


func _programme() -> void:
	_gruppe("Fenster und Stream", [
		["Bilder pro Sekunde, höchstens", _wahl(["30", "60"], "bildrate", [30, 60])],
		["Laser, Tasten und Controller an Programme weitergeben", _an_aus("eingaben")],
		["Videos anhalten, wenn du sie verlässt", _an_aus("video_anhalten")],
		["Eine Zwischenablage für alle Programme", _an_aus("ablage_teilen")],
	])
	_gruppe("Linux-Programme", [
		["Bildgröße neuer Programme", _wahl(["720p", "900p", "1080p"], "programm_hoehe", [720, 900, 1080])],
		["Bildgröße für Videos", _wahl(["720p, flüssig", "1080p, scharf"], "video_hoehe", [720, 1080], 200)],
		["Eigene Umgebung je Programm", _an_aus("programme_eigen")],
	])
	_inhalt.add_child(UI.text("Kleiner läuft flüssiger, größer ist schärfer. Bewegt sich viel, überträgt Frame Office von selbst kleinere Bilder und holt das scharfe nach, sobald es stillsteht.", 24, 430, UI.LEISE))
	_inhalt.add_child(UI.text("Hängt ein Programm unsichtbar im Hintergrund, beendest du es im Taskmanager.", 24, 430, UI.LEISE))
	_gruppe("", [["", UI.knopf("Programme verwalten", func() -> void: os.oeffnen("programme")), UI.knopf("Taskmanager", func() -> void: os.oeffnen("aufgaben"))]])


func _figuren_wahl(titel: String, schluessel: String, modelle: Array, bilder: String) -> void:
	_inhalt.add_child(UI.text(titel, 27, 640, UI.LEISE))
	var z := UI.zeile(14)
	_inhalt.add_child(z)
	for a: Array in modelle:
		var an: bool = Einst.hole(schluessel) == a[0]
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 250)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		for s: Array in [["normal", 0.075], ["hover", 0.14], ["pressed", 0.20]]:
			b.add_theme_stylebox_override(s[0], UI.box(Color(1, 1, 1, s[1]), 24, 0, UI.AKZENT if an else Color(0, 0, 0, 0)))
		var t := UI.bildflaeche(load("res://assets/%s_%s.webp" % [bilder, a[0]]))
		t.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		t.offset_bottom = -54
		b.add_child(t)
		var n := UI.text(a[1], 25, 620)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		n.offset_top = -50
		n.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(n)
		b.pressed.connect(func() -> void:
			Einst.setze(schluessel, a[0])
			_nochmal("helfer"))
		z.add_child(b)


func _helfer() -> void:
	_gruppe("ChefAI", [
		["Standort", _wahl(["Schreibtisch", "Folgt mir", "Aus"], "helfer", ["tisch", "folgt", "aus"], 150)],
		["Gespräch", _wahl(["Klassisch", "OpenAI direkt"], "helfer_direkt", [false, true], 175)]])
	if Einst.hole("helfer_direkt"):
		if not Ki.bereit("openai"):
			_inhalt.add_child(UI.knopf("OpenAI-Key einrichten", zeigen.bind("zugaenge"), true, 26))
		_gruppe("OpenAI Voice", [
			["Realtime 2.1", _wahl(["Mini · schnell", "Standard"], "direkt_modell", OpenAIDirekt.MODELLE, 175)],
			["Antworten", _wahl(["Nur Text", "KI-Stimme"], "direkt_ton", [false, true], 165)],
			["Stimme", _wahl(["Marin", "Cedar", "Shimmer"], "direkt_stimme", OpenAIDirekt.STIMMEN, 125)],
			["Nach der Antwort weiter zuhören", _an_aus("direkt_weiter")]])
		_inhalt.add_child(TeamUI.absatz("Für ChefAI gehen Text, der aktuelle Gesprächskontext und beim Sprechen Mikrofonton direkt an OpenAI. Die Mitschrift erscheint im Verlauf. Mit KI-Stimme und aktiviertem Weiterhören öffnet sich das Mikrofon nach einer gesprochenen Runde erneut. Stopp oder Schließen beendet das Gespräch.", 24, 450, UI.LEISE))
		var tarif := TeamUI.absatz("", 24, 520)
		_inhalt.add_child(tarif)
		_waehler.append(func() -> void: tarif.text = Kosten.minutenpreis(Einst.hole("direkt_modell")))
	else:
		_gruppe("Klassisch", [
			["Anbieter und Modell", TeamUI.modell_knopf(self, "helfer")],
			["Antworten", _wahl(["Nur Text", "Über OpenAI vorlesen"], "helfer_stimme", [false, true], 170)]])
		_inhalt.add_child(TeamUI.absatz("Beim Vorlesen sendet ChefAI Antworttexte an OpenAI. Mit OpenAI direkt versteht ChefAI Mikrofonton und antwortet selbst mit einer KI-Stimme.", 24, 440, UI.LEISE))
	_inhalt.add_child(TeamUI.absatz("Beide Sprachoptionen brauchen einen OpenAI-API-Key und können Kosten verursachen. Die Einstellungen der Agents bleiben erhalten.", 24, 440, UI.LEISE))
	_inhalt.add_child(UI.knopf("Kosten und Nutzung ansehen", zeigen.bind("kosten"), false, 25))
	if Einst.hole("helfer_direkt"):
		_inhalt.add_child(TeamUI.absatz("Bei OpenAI direkt bestätigst du Linux-Befehle, Dateizugriffe, Bildschirmfotos und neue bezahlte Aufträge in der Sprechblase.", 24, 440, UI.LEISE))
	else:
		_gruppe("Linux und Büro", [["Ohne Rückfrage handeln", _an_aus("helfer_ohne_nachfrage")]])
		_inhalt.add_child(TeamUI.absatz("Einfache lesende Befehle laufen immer sofort. Mit diesem Schalter startet er auch andere Befehle, schreibt Dateien und vergibt bezahlte Aufträge, ohne zu fragen. Löschen, Systemeingriffe, Downloads, Umleitungen in Dateien, geschützte Dateien und Entlassungen fragen immer nach.", 25, 440, UI.LEISE))
	_gruppe("Flugposition", [["Im Blickfeld", UI.knopf("Position zurücksetzen", func() -> void: Einst.setze("helfer_platz", Einst.STANDARD.helfer_platz))]])
	_inhalt.add_child(TeamUI.absatz("Bei „Folgt mir“ mit dem Laser auf ChefAI zeigen, die Greiftaste halten und ihn verschieben. Am Bildschirm mit der linken Maustaste ziehen. Beim Loslassen merkt sich ChefAI den Platz im Blickfeld. Das Chatfenster änderst du an der Ecke unten rechts in der Größe.", 24, 440, UI.LEISE))
	_figuren_wahl("Aussehen von ChefAI", "figur_helfer", Helfer.MODELLE, "wahl_helfer")
	_figuren_wahl("Aussehen der Mitarbeiter", "figur_team", Figur.MODELLE, "wahl_team")


func _zugaenge() -> void:
	_inhalt.add_child(Zugaenge.new())
	_inhalt.add_child(TeamUI.absatz("Unter ChefAI und Figuren kannst du direkt über OpenAI sprechen oder Antworten vorlesen lassen. Die API wird separat abgerechnet.", 25, 440, UI.LEISE))
	_inhalt.add_child(UI.knopf("ChefAI und Figuren", zeigen.bind("helfer"), false, 25))


var _monat := false


func _kosten() -> void:
	var heute := Time.get_date_string_from_system()
	var zeitraum := heute.left(7) if _monat else heute
	var d := Kosten.summe(zeitraum)
	var zeile := UI.zeile(14)
	_inhalt.add_child(zeile)
	for name_: String in ["Heute", "Dieser Monat"]:
		var monat := name_ == "Dieser Monat"
		zeile.add_child(UI.knopf(name_, func() -> void:
			_monat = monat
			zeigen("kosten"), _monat == monat, 25))
	zeile.add_child(UI.symbol("neu", _nochmal.bind("kosten"), 68))
	var betrag := Kosten.betrag(d.usd) if d.api else "Noch keine Nutzung"
	if d.api and d.api.keys().all(func(n: String) -> bool: return n.ends_with("Claude-Abo")):
		betrag = "Nur Abo · extern"
	if d.offen:
		betrag = ("ab " + betrag if d.usd > 0 else "Preis offen") + " · unvollständig"
	_inhalt.add_child(TeamUI.absatz("Sprache und Chats · " + betrag, 30, 660))
	var reihen := []
	for n: String in d.api:
		var e: Dictionary = d.api[n]
		var wert := Kosten.betrag(e.usd) if e.anzahl > e.offen else "Preis offen"
		if e.offen and e.offen < e.anzahl:
			wert += " + offen"
		if n.ends_with("Claude-Abo"):
			wert = "Abo · extern"
		if e.tokens:
			wert += " · %s Tokens" % TeamUI.zahl(int(e.tokens))
		if e.sek:
			wert += " · %s" % TeamUI.dauer(ceili(e.sek))
		reihen.append([n, TeamUI.absatz(wert, 23, 520)])
	if reihen:
		_gruppe("Nach Funktion und Modell", reihen)
	_inhalt.add_child(TeamUI.absatz("Schätzung nach Standardtarif in USD vor Steuern. Gesprächskontext zählt erneut, Cache-Treffer sind günstiger. Fehlende Preise und unvollständige Abrechnungsdaten sind als offen markiert. Maßgeblich ist die Abrechnung des Anbieters.", 24, 440, UI.LEISE))
	_gruppe("GPT-Sprache · Richtwerte", [
		["Realtime 2.1 Mini", TeamUI.absatz(Kosten.minutenpreis(OpenAIDirekt.MODELLE[0]), 22)],
		["Realtime 2.1", TeamUI.absatz(Kosten.minutenpreis(OpenAIDirekt.MODELLE[1]), 22)],
		["Klassisch", TeamUI.absatz("Lokale Erkennung ohne API-Gebühr. GPT-Transcribe ca. 0,0045 USD/Min. Mini TTS ca. 0,015 USD/Min. für Vorlesen.", 22)]])
	var team_usd := 0.0
	var team_tokens := 0
	for tag: String in Team.verbrauch:
		if tag.begins_with(zeitraum):
			team_usd += Team.verbrauch[tag].usd
			team_tokens += int(Team.verbrauch[tag].tokens)
	_inhalt.add_child(TeamUI.absatz("Agents und Büroleitung · %s Tokens · %s" % [TeamUI.zahl(team_tokens), Kosten.betrag(team_usd) + " gemeldet" if team_usd > 0 else "keine Kosten gemeldet"], 26, 590))
	_inhalt.add_child(TeamUI.absatz("Das Team wird separat gezählt. Grenzen und einzelne Aufträge findest du unter Überwachung → Kosten und Grenzen.", 23, 440, UI.LEISE))
	_gruppe("Desktop-Apps und Web-Apps", [["Anzeigezeit lokal zählen", _an_aus("app_zeiten")]])
	_inhalt.add_child(TeamUI.absatz("Sichtbare Fenster zählen je App einmal, auch auf mehreren Monitoren. Die Anzeigezeit verursacht in Frame Office keine API-Gebühr. Trage jeden Monatspreis nur einmal ein, auch wenn ein Abo mehrere Apps umfasst. Ein leeres Feld entfernt den Preis.", 24, 440, UI.LEISE))
	var preise: Dictionary = Einst.hole("app_preise")
	var apps := {"ChatGPT": true, "Claude": true, "Codex": true, "Spotify": true}
	apps.merge(d.apps)
	apps.merge(preise)
	var eur := 0
	for cent: int in preise.values():
		eur += cent
	if _monat and preise:
		_inhalt.add_child(TeamUI.absatz("Für den Durchschnitt teilen wir deinen Monatspreis durch die bisher erfasste Anzeigezeit im Monat.", 23, 440, UI.LEISE))
	_inhalt.add_child(TeamUI.absatz(("Hinterlegte Abos · %.2f €/Monat" % (eur / 100.0)).replace(".", ",") if preise else "Noch keine Abopreise hinterlegt", 26, 600))
	for n: String in apps:
		_app_preis(n, int(d.apps.get(n, 0)), preise)
	_inhalt.add_child(UI.knopf("ChefAI und Figuren", zeigen.bind("helfer"), false, 25))


func _app_preis(n: String, zeit: int, preise: Dictionary) -> void:
	var feld := LineEdit.new()
	feld.placeholder_text = "€/Monat"
	feld.max_length = 9
	feld.custom_minimum_size.x = 168
	feld.add_theme_font_size_override("font_size", 24)
	if preise.has(n):
		feld.text = ("%.2f" % (int(preise[n]) / 100.0)).replace(".", ",")
	var speichern := func() -> void:
		var wert := feld.text.strip_edges().replace(",", ".")
		if wert and not RegEx.create_from_string("^[0-9]{1,6}([.][0-9]{1,2})?$").search(wert):
			os.hinweis("Ungültiger Preis", "Gib einen Monatspreis wie 12,99 ein.")
			return
		var aktuell: Dictionary = (Einst.hole("app_preise") as Dictionary).duplicate()
		if wert:
			aktuell[n] = roundi(wert.to_float() * 100.0)
		else:
			aktuell.erase(n)
		Einst.setze("app_preise", aktuell)
		_nochmal("kosten")
	feld.text_submitted.connect(func(_t: String) -> void: speichern.call())
	var anzeige := TeamUI.dauer(zeit)
	if _monat and zeit > 0 and preise.has(n):
		anzeige += ("\n%.2f €/Std. im Schnitt" % (int(preise[n]) * 36.0 / zeit)).replace(".", ",")
	_gruppe("", [[n, TeamUI.absatz(anzeige, 22), feld, UI.knopf("Speichern", speichern, false, 22)]])


## Übernimmt Werte, die anderswo geändert wurden (Bedienfeld, anderer Monitor)
func _abgleichen(_n: String) -> void:
	if _n == "helfer_direkt" and _bereich == "helfer":
		_nochmal("helfer")
		return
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
