extends AppBasis
## App Store: Linux-Apps von Flathub, Web-Apps und Android-Apps von F-Droid. Die Arbeit macht der Autoload "Obstladen".

const SEITEN := [["entdecken", "Entdecken"], ["spiele", "Spiele"], ["medien", "Musik und Video"], ["netz", "Internet und Chat"], ["kreativ", "Kreativ"], ["buero", "Büro und Lesen"], ["werkzeuge", "Werkzeuge"], ["web", "Web-Apps"], ["android", "Android"], ["installiert", "Installiert"]]
var _breite := 1402.0
var _spalten := 3

var _seite := "entdecken"
var _nav := {}
var _feld: LineEdit
var _inhalt: VBoxContainer
var _rolle: ScrollContainer
var _anzeigen := {}                    ## ID -> Liste von Funktionen, die bei Fortschritt neu zeichnen
var _offen := {}                       ## App auf der Detailseite
var _lauf := 0


func bauen() -> void:
	var h := paar(0)
	if os.hochkant:                            # Bereiche oben statt an der Seite
		_breite = 990.0
		_spalten = 2
	h.set_anchors_preset(PRESET_FULL_RECT)
	add_child(h)
	var links := PanelContainer.new()
	var s := UI.box(Color(1, 1, 1, 0.045), 0, 32)
	s.content_margin_top = 76
	links.add_theme_stylebox_override("panel", s)
	links.custom_minimum_size.x = 420
	h.add_child(links)
	var v := UI.spalte(6)
	links.add_child(v)
	var k := UI.zeile(16)
	var i := UI.bildflaeche(load("res://icons/fruitbasket.svg"))
	i.custom_minimum_size = Vector2(68, 68)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	k.add_child(i)
	k.add_child(UI.text("FruitBasket", 40, 740))
	v.add_child(k)
	_feld = LineEdit.new()
	_feld.placeholder_text = "Apps suchen"
	_feld.custom_minimum_size.y = 70
	_feld.text_submitted.connect(func(t: String) -> void:
		get_viewport().gui_release_focus()
		_suchen(t))
	v.add_child(_feld)
	var reihen: Container = v
	if os.hochkant:
		reihen = HFlowContainer.new()
		reihen.add_theme_constant_override("h_separation", 8)
		reihen.add_theme_constant_override("v_separation", 6)
		v.add_child(reihen)
	for n: Array in SEITEN:
		var b := UI.knopf(n[1], func() -> void: _zeige(n[0]), false, 27)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 68
		_nav[n[0]] = b
		reihen.add_child(b)
	var rand := MarginContainer.new()
	rand.size_flags_horizontal = SIZE_EXPAND_FILL
	rand.size_flags_vertical = SIZE_EXPAND_FILL
	for q: Array in [["left", 48], ["right", 40], ["top", 36 if os.hochkant else 76], ["bottom", 50]]:
		rand.add_theme_constant_override("margin_" + q[0], q[1])
	h.add_child(rand)
	_inhalt = UI.spalte(22)
	_rolle = UI.rolle(_inhalt)
	rand.add_child(_rolle)
	Obstladen.fortschritt.connect(func(id: String) -> void:
		for f: Callable in _anzeigen.get(id, []):
			if f.is_valid():
				f.call()
		if is_visible_in_tree():
			os._bewegt(150))
	Obstladen.geaendert.connect(func() -> void:
		if is_visible_in_tree():
			if _seite == "installiert" and _offen.is_empty():
				_zeige(_seite)
			else:
				for l: Array in _anzeigen.values():
					for f: Callable in l:
						if f.is_valid():
							f.call())
	Obstladen.fertig.connect(func(id: String, gut: bool, text: String) -> void:
		var a: Dictionary = Obstladen.auftraege.get(id, {})
		if a and a.stand != "abgebrochen" and os.is_visible_in_tree():
			var was: String = {"installieren": "ist da", "aktualisieren": "ist aktuell", "entfernen": "ist entfernt"}[a.tun]
			os.hinweis("%s %s" % [a.name, was] if gut else "%s: hat nicht geklappt" % a.name, text if text else "Du findest die App auf der Startseite." if a.tun == "installieren" else ""))


func gezeigt(ziel: Variant = null) -> void:
	Obstladen.nachladen()
	Obstladen.bestand_laden()
	if ziel is String and Obstladen.finden(ziel):
		_detail(Obstladen.finden(ziel))
	elif _inhalt.get_child_count() == 0:
		_zeige("entdecken")


# ------------------------------------------------------------------ Seiten
func _leeren() -> int:
	UI.leeren(_inhalt)
	_anzeigen.clear()
	_offen = {}
	_rolle.scroll_vertical = 0
	_lauf += 1
	return _lauf


func _zeige(n: String) -> void:
	_seite = n
	for x: String in _nav:
		var b: Button = _nav[x]
		if x == n:
			var sb: StyleBoxFlat = UI.thema().get_stylebox("normal", "Button").duplicate()
			sb.bg_color = Color(UI.AKZENT, 0.38)
			b.add_theme_stylebox_override("normal", sb)
		else:
			b.add_theme_stylebox_override("normal", _flach())
	var lauf := _leeren()
	match n:
		"entdecken":
			_entdecken()
		"web":
			_kopf("Web-Apps", "Öffnen sich als eigenes Fenster in Google Chrome oder Chromium, ohne Browserleiste.")
			_browserhinweis()
			_raster(Obstladen.katalog.filter(func(e: Dictionary) -> bool: return e.art == "web"))
		"android":
			_android()
		"installiert":
			_installiert()
		_:
			_kopf(Obstladen.KATEGORIEN[n][0])
			_raster(Obstladen.katalog.filter(func(e: Dictionary) -> bool: return e.kategorie == n and e.art != "android"))
			await _aus_flathub(lauf, "Beliebt auf Flathub", Obstladen.kategorie.bind(n))


func _flach() -> StyleBoxFlat:
	var sb: StyleBoxFlat = UI.thema().get_stylebox("normal", "Button").duplicate()
	sb.bg_color = Color(1, 1, 1, 0.0)
	return sb


func _kopf(t: String, unter := "") -> void:
	_inhalt.add_child(UI.text(t, 48, 720))
	if unter:
		_inhalt.add_child(_absatz(unter, 26, UI.LEISE))


func _absatz(t: String, g := 27, f := UI.TEXT, w := 440) -> Label:
	var l := UI.text(t, g, w, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func _entdecken() -> void:
	var gross: Array[Dictionary] = []
	for id: String in Obstladen.empfohlen:
		gross.append(Obstladen.finden(id))
	var h := UI.zeile(22)
	_inhalt.add_child(h)
	for e in gross.slice(0, 2):
		h.add_child(_plakat(e))
	_inhalt.add_child(UI.text("Empfohlen", 36, 700))
	_raster(gross.slice(2, 8))
	_inhalt.add_child(UI.text("Web-Apps", 36, 700))
	_raster(Obstladen.katalog.filter(func(e: Dictionary) -> bool: return e.art == "web" and e.id not in Obstladen.empfohlen).slice(0, 6))
	_inhalt.add_child(UI.text("Android", 36, 700))
	_raster(Obstladen.katalog.filter(func(e: Dictionary) -> bool: return e.art == "android").slice(0, 3))
	_inhalt.add_child(_absatz("Linux-Apps kommen von Flathub, Android-Apps von F-Droid. Installiert wird nur, was du hier antippst.", 23, UI.LEISE))


func _plakat(e: Dictionary) -> Control:
	var f := Color.html(e.farbe)
	var k := UI.karte(32, Color(f.darkened(0.35), 0.95), 36)
	k.custom_minimum_size = Vector2((_breite - 22) / 2, 280)
	k.gui_input.connect(_tipp.bind(e))
	k.mouse_filter = MOUSE_FILTER_PASS
	var v := UI.spalte(8)
	k.add_child(v)
	var z := UI.zeile(22)
	z.add_child(_symbol(e, 112))
	var t := UI.spalte(2)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.add_child(UI.text(_quelle(e), 23, 620, Color(1, 1, 1, 0.7)))
	t.add_child(WidgetBasis.zeile_kurz(e.name, 38, 740))
	z.add_child(t)
	v.add_child(z)
	v.add_child(WidgetBasis.dehner())
	var u := UI.zeile(20)
	var l := _absatz(e.kurz, 26, Color(1, 1, 1, 0.88), 500)
	u.add_child(l)
	u.add_child(_knopf(e))
	v.add_child(u)
	return k


func _raster(l: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = _spalten
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 18)
	g.mouse_filter = MOUSE_FILTER_PASS
	for e: Dictionary in l:
		g.add_child(_karte(e))
	_inhalt.add_child(g)
	return g


func _karte(e: Dictionary) -> Control:
	var k := UI.karte(20, UI.KARTE, 28)
	k.custom_minimum_size = Vector2((_breite - 36) / _spalten, 208)
	k.mouse_filter = MOUSE_FILTER_PASS
	k.gui_input.connect(_tipp.bind(e))
	var v := UI.spalte(10)
	k.add_child(v)
	var z := UI.zeile(16)
	z.add_child(_symbol(e, 84))
	var t := UI.spalte(0)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.add_child(WidgetBasis.zeile_kurz(e.name, 28, 660))
	var u := _absatz(e.kurz, 22, UI.LEISE)
	u.max_lines_visible = 2
	u.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	u.custom_minimum_size.y = 58
	u.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	t.add_child(u)
	z.add_child(t)
	v.add_child(z)
	v.add_child(WidgetBasis.dehner())
	var f := UI.zeile(12)
	f.add_child(WidgetBasis.zeile_kurz(_quelle(e), 21, 520, Color(1, 1, 1, 0.42)))
	f.add_child(_knopf(e))
	v.add_child(f)
	return k


func _quelle(e: Dictionary) -> String:
	return {"flathub": "Linux", "web": "Web-App", "android": "Android"}[e.art]


func _symbol(e: Dictionary, d: int) -> Control:
	var i: TextureRect
	if e.art == "flathub" and Obstladen.installiert.has(e.id) and Obstladen.starter(e):
		i = UI.bildflaeche(Programme.bild(Obstladen.starter(e).symbol))
	else:
		i = Netz.bildfeld(e.get("bild", ""), 256, Programme.bild(Obstladen.symbol(e)))
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	i.custom_minimum_size = Vector2(d, d)
	i.size_flags_vertical = SIZE_SHRINK_BEGIN
	return i


func _tipp(ev: InputEvent, e: Dictionary) -> void:
	# Rollen im Container gilt nicht als Tippen
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			set_meta("von", ev.global_position)
		elif (get_meta("von", Vector2.INF) as Vector2).distance_to(ev.global_position) < 30:
			_detail(e)


## Knopf, der den Zustand der App zeigt: Holen, Fortschritt, Öffnen
func _knopf(e: Dictionary, gross := false) -> Button:
	var b := UI.knopf("", func() -> void: pass, true, 28 if gross else 24)
	b.custom_minimum_size = Vector2(260 if gross else 148, 76 if gross else 64)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	var stand := func() -> void:
		var a: Dictionary = Obstladen.auftraege.get(e.id, {})
		var laeuft: bool = a.get("stand", "") in ["wartet", "laeuft"]
		b.disabled = false
		if laeuft:
			b.text = "%d %%" % roundi(a.anteil * 100) if a.anteil > 0.005 else "…"
		elif Obstladen.ist_da(e):
			b.text = "Öffnen"
		elif not e.get("arm", true):
			b.text = "Nur PC"
			b.disabled = true
		elif e.art == "android" and Obstladen.android and Obstladen.android.weg == "":
			b.disabled = Obstladen.apk_geladen(e.id)
			b.text = "Geladen" if b.disabled else "Laden"
		else:
			b.text = "Holen"
	stand.call()
	_merke(e.id, stand)
	b.pressed.connect(func() -> void:
		if Obstladen.auftraege.get(e.id, {}).get("stand", "") in ["wartet", "laeuft"]:
			_detail(e)
		elif Obstladen.ist_da(e):
			_oeffnen(e)
		else:
			_holen(e))
	return b


func _merke(id: String, f: Callable) -> void:
	if not _anzeigen.has(id):
		_anzeigen[id] = []
	_anzeigen[id].append(f)


func _holen(e: Dictionary) -> void:
	Obstladen.auftrag(e)
	if e.art == "web":
		if _browser() == "":
			_chrome_anbieten("%s liegt auf der Startseite. Zum Öffnen fehlt noch ein Browser." % e.name)
		else:
			os.hinweis(e.name, "Liegt jetzt auf der Startseite.")


func _oeffnen(e: Dictionary) -> void:
	if e.art == "android" and Obstladen.starter(e).is_empty():
		os.hinweis(e.name, await Obstladen.android_oeffnen(e))
		return
	if e.art == "web" and _browser() == "" and not Programme.liste().any(func(p: Dictionary) -> bool: return "WebBrowser" in p.art):
		_chrome_anbieten("Zum Öffnen fehlt ein Browser.")
		return
	var p := Obstladen.starter(e)
	if p:
		os.programm(p, false)
	else:
		os.hinweis(e.name, "Der Starter fehlt. Installiere die App neu oder sieh in „Programme“ nach.")


func _chrome_anbieten(t: String) -> void:
	os.hinweis("Browser fehlt", t, "Chrome holen", func() -> void:
		Obstladen.auftrag(Obstladen.finden("com.google.Chrome"))
		_detail(Obstladen.finden("com.google.Chrome")), 14)


## "chrome", "chromium" oder ""
static func _browser() -> String:
	for id: String in Programme.WEB_BROWSER:
		if Programme.liste().any(func(p: Dictionary) -> bool: return p.id == id):
			return "chrome" if "chrome" in id.to_lower() else "chromium"
	return ""


func _browserhinweis() -> void:
	var b := _browser()
	if b != "chrome":
		var k := UI.karte(22, Color(UI.AKZENT, 0.16), 26)
		var z := UI.zeile(20)
		k.add_child(z)
		z.add_child(_absatz("Google Chrome fehlt noch. Es öffnet Web-Apps als eigene Fenster und bringt den Kopierschutz für Spotify und Netflix mit." if b == "" else "Chromium ist da. Für Spotify und Netflix brauchst du Google Chrome, denn nur das bringt den Kopierschutz Widevine mit.", 25))
		z.add_child(_knopf(Obstladen.finden("com.google.Chrome")))
		_inhalt.add_child(k)


func _android() -> void:
	_kopf("Android", "Freie Apps von F-Droid. Jede Datei wird gegen die Prüfsumme von F-Droid geprüft.")
	var k := UI.karte(22, Color(1, 1, 1, 0.07), 26)
	var t := _absatz(Obstladen.android.get("text", "Suche nach einem Android-Unterbau …"), 25)
	k.add_child(t)
	_inhalt.add_child(k)
	_raster(Obstladen.katalog.filter(func(e: Dictionary) -> bool: return e.art == "android"))
	await Obstladen.android_pruefen()
	if is_instance_valid(t):
		t.text = Obstladen.android.text


## Liste aus Flathub nachladen, ohne die Seite aufzuhalten
func _aus_flathub(lauf: int, titel: String, holen: Callable) -> void:
	var w := UI.text("Lade von Flathub …", 26, 480, UI.LEISE)
	_inhalt.add_child(w)
	var l: Variant = await holen.call()
	if lauf != _lauf:
		return
	w.queue_free()
	if l == null:
		_inhalt.add_child(_absatz("Flathub ist gerade nicht erreichbar.", 26, UI.LEISE))
		return
	var da := Obstladen.katalog.map(func(e: Dictionary) -> String: return e.id)
	var neu: Array = (l as Array).filter(func(e: Dictionary) -> bool: return e.id not in da or titel.is_empty())
	if titel:
		_inhalt.add_child(UI.text(titel, 36, 700))
	if neu.is_empty():
		_inhalt.add_child(_absatz("Nichts gefunden.", 26, UI.LEISE))
	else:
		_raster(neu)
		if neu.any(func(e: Dictionary) -> bool: return not e.arm):
			_inhalt.add_child(_absatz("„Nur PC“ heißt: Diese App gibt es nur für x86-64, nicht für den Prozessor der Brille.", 23, UI.LEISE))


func _suchen(t: String) -> void:
	t = t.strip_edges()
	if t.is_empty():
		_zeige("entdecken")
		return
	_seite = ""
	for b: Button in _nav.values():
		b.add_theme_stylebox_override("normal", _flach())
	var lauf := _leeren()
	_kopf("Suche: " + t.left(40))
	var k := t.to_lower()
	var eigene := Obstladen.katalog.filter(func(e: Dictionary) -> bool: return e.art != "flathub" and (k in e.name.to_lower() or k in e.kurz.to_lower()))
	if eigene:
		_raster(eigene)
	await _aus_flathub(lauf, "", Obstladen.suchen.bind(t))


# ------------------------------------------------------------------ Installiert
func _installiert() -> void:
	_kopf("Installiert")
	var z := UI.zeile(16)
	var such := UI.knopf("Nach Updates suchen", func() -> void: pass, false, 26)
	such.custom_minimum_size.y = 70
	such.pressed.connect(func() -> void:
		such.text = "Suche …"
		such.disabled = true
		Obstladen.bestand_laden(true))
	z.add_child(such)
	if Obstladen.neuere:
		z.add_child(UI.knopf("Alle aktualisieren (%d)" % Obstladen.neuere.size(), func() -> void:
			for id: String in Obstladen.neuere:
				Obstladen.auftrag(_eintrag(id), "aktualisieren"), true, 26))
	_inhalt.add_child(z)
	var l: Array[Dictionary] = []
	for e in Obstladen.katalog:
		if e.art != "flathub" and Obstladen.ist_da(e):
			l.append(e)
	for id: String in Obstladen.installiert:
		l.append(_eintrag(id))
	for id: String in Obstladen.auftraege:
		if Obstladen.auftraege[id].stand in ["wartet", "laeuft"] and not l.any(func(e: Dictionary) -> bool: return e.id == id):
			l.push_front(Obstladen.auftraege[id].e)
	if not Obstladen.hat_flatpak:
		_inhalt.add_child(_absatz("Flatpak fehlt auf diesem System. Linux-Apps lassen sich deshalb nicht installieren, Web-Apps schon.", 26, UI.LEISE))
	if l.is_empty():
		_inhalt.add_child(leerhinweis("Noch nichts installiert", "Such dir unter Entdecken etwas aus."))
	for e in l:
		_inhalt.add_child(_zeile_installiert(e))


func _eintrag(id: String) -> Dictionary:
	var e := Obstladen.finden(id)
	if e:
		return e
	var s := Obstladen.starter({"id": id, "art": "flathub"})
	return {"id": id, "art": "flathub", "name": s.get("name", id.get_slice(".", id.get_slice_count(".") - 1)), "kurz": s.get("text", ""), "text": "", "hinweis": "", "arm": true}


func _zeile_installiert(e: Dictionary) -> Control:
	var k := UI.karte(18, UI.KARTE, 26)
	k.mouse_filter = MOUSE_FILTER_PASS
	k.gui_input.connect(_tipp.bind(e))
	var z := UI.zeile(20)
	k.add_child(z)
	z.add_child(_symbol(e, 72))
	var v := UI.spalte(0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(WidgetBasis.zeile_kurz(e.name, 29, 640))
	var i: Dictionary = Obstladen.installiert.get(e.id, {})
	v.add_child(WidgetBasis.zeile_kurz(_quelle(e) + (" · Version " + i.version if i.get("version") else ""), 22, 460, UI.LEISE))
	z.add_child(v)
	if Obstladen.neuere.has(e.id):
		z.add_child(_neuere_knopf(e))
	z.add_child(_knopf(e))
	return k


func _neuere_knopf(e: Dictionary) -> Button:
	var b := UI.knopf("Aktualisieren", func() -> void: Obstladen.auftrag(e, "aktualisieren"), false, 24)
	b.custom_minimum_size.y = 64
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


# ------------------------------------------------------------------ Einzelne App
func _detail(e0: Dictionary) -> void:
	var lauf := _leeren()
	_offen = e0
	var e := e0.duplicate()
	var zurueck := UI.zeile(16)
	zurueck.add_child(UI.symbol("zurueck", func() -> void: _zeige(_seite) if _seite else _suchen(_feld.text), 72))
	_inhalt.add_child(zurueck)
	var rumpf := UI.spalte(22)
	_inhalt.add_child(rumpf)
	_detail_fuellen(rumpf, e, e.art == "flathub")
	if e.art == "flathub":
		var g := await Obstladen.genauer(e.id)
		if lauf != _lauf:
			return
		if g:
			for f: String in g:
				# Unsere deutschen Texte haben Vorrang
				if f not in ["name", "kurz"] or not e.get(f):
					e[f] = g[f]
		UI.leeren(rumpf)
		_anzeigen.clear()
		_detail_fuellen(rumpf, e, false)


func _detail_fuellen(v: VBoxContainer, e: Dictionary, laedt: bool) -> void:
	var z := UI.zeile(32)
	v.add_child(z)
	z.add_child(_symbol(e, 176))
	var t := UI.spalte(6)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(t)
	t.add_child(UI.text(e.name, 52, 740))
	t.add_child(_absatz(e.kurz, 28, UI.LEISE))
	var k := UI.zeile(16)
	k.add_child(_knopf(e, true))
	var weg := UI.knopf("Entfernen", func() -> void: pass, false, 27)
	weg.custom_minimum_size.y = 76
	weg.pressed.connect(func() -> void:
		if weg.text == "Entfernen":
			weg.text = "Wirklich entfernen?"
			var zurueck := weg.create_tween()
			zurueck.tween_interval(4.0)
			zurueck.tween_callback(weg.set_text.bind("Entfernen"))
		else:
			weg.text = "Entfernen"
			Obstladen.auftrag(e, "entfernen"))
	k.add_child(weg)
	var ab := UI.knopf("Abbrechen", func() -> void: Obstladen.abbrechen(e.id), false, 27)
	ab.custom_minimum_size.y = 76
	k.add_child(ab)
	var neu := _neuere_knopf(e)
	neu.custom_minimum_size.y = 76
	k.add_child(neu)
	t.add_child(k)
	var balken := Control.new()
	balken.custom_minimum_size = Vector2(0, 14)
	balken.mouse_filter = MOUSE_FILTER_IGNORE
	balken.draw.connect(func() -> void:
		balken.draw_style_box(UI.box(Color(1, 1, 1, 0.12), 7), Rect2(Vector2.ZERO, balken.size))
		var x: float = balken.size.x * float(Obstladen.auftraege.get(e.id, {}).get("anteil", 0.0))
		if x > 14:
			balken.draw_style_box(UI.box(UI.AKZENT, 7), Rect2(0, 0, x, balken.size.y)))
	t.add_child(balken)
	var satz := _absatz("", 25, UI.LEISE)
	t.add_child(satz)
	var stand := func() -> void:
		var a: Dictionary = Obstladen.auftraege.get(e.id, {})
		var s: String = a.get("stand", "")
		var laeuft := s in ["wartet", "laeuft"]
		var i: Dictionary = Obstladen.installiert.get(e.id, {})
		weg.visible = Obstladen.ist_da(e) and not laeuft and i.get("ort", "user") == "user"
		ab.visible = laeuft
		neu.visible = Obstladen.neuere.has(e.id) and not laeuft
		balken.visible = laeuft
		balken.queue_redraw()
		satz.visible = laeuft or s in ["fehler", "abgebrochen"] or i.get("ort") == "system" or (s == "fertig" and a.text != "Fertig")
		satz.text = a.text if a else "Für das ganze System installiert. Entfernen geht im Linux-Desktop über Discover."
		satz.add_theme_color_override("font_color", Color(1, 0.72, 0.6) if s == "fehler" else UI.LEISE)
	stand.call()
	_merke(e.id, stand)
	# Eckdaten
	var d := UI.zeile(16)
	v.add_child(d)
	var eck := [["Quelle", {"flathub": "Flathub", "web": "Webseite", "android": "F-Droid"}[e.art]]]
	match e.art:
		"flathub":
			eck.append(["Prozessor", "ARM64, passt" if e.get("arm", true) else "nur x86-64"])
			eck.append(["Download", Obstladen.groesse(e.laden) if e.get("laden") else "…" if laedt else "unbekannt"])
			eck.append(["Belegt", Obstladen.groesse(e.platz) if e.get("platz") else "…" if laedt else "unbekannt"])
			if e.get("version"):
				eck.append(["Version", String(e.version).left(14)])
		"web":
			eck.append(["Adresse", e.adresse.trim_prefix("https://").trim_prefix("www.").get_slice("/", 0)])
			eck.append(["Läuft in", {"chrome": "Google Chrome", "chromium": "Chromium", "": "Browser fehlt"}[_browser()]])
		"android":
			var i: Dictionary = Obstladen.fdroid_stand().get("apps", {}).get(e.id, {})
			eck.append(["Prozessor", "ARM64" if i else "wird geprüft"])
			eck.append(["Größe", Obstladen.groesse(i.groesse) if i else "–"])
			if i:
				eck.append(["Version", String(i.version).left(14)])
	for q: Array in eck:
		var p := UI.karte(20, UI.KARTE, 24)
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		var pv := UI.spalte(0)
		pv.add_child(UI.text(q[0], 22, 500, UI.LEISE))
		pv.add_child(WidgetBasis.zeile_kurz(q[1], 28, 640))
		p.add_child(pv)
		d.add_child(p)
	var hin: String = e.get("hinweis", "")
	if e.art == "android":
		hin = (hin + " " + String(Obstladen.android.get("text", ""))).strip_edges()
		if Obstladen.android.is_empty():
			Obstladen.android_pruefen()
	if not e.get("arm", true):
		hin = "Diese App gibt es bei Flathub nur für x86-64-PCs. Auf der Brille lässt sie sich so nicht installieren."
	elif e.get("drm") and _browser() != "chrome":
		hin += " Hol dir dafür erst Google Chrome aus FruitBasket."
	if hin:
		var hk := UI.karte(22, Color(UI.AKZENT, 0.14), 26)
		hk.add_child(_absatz(hin, 26))
		v.add_child(hk)
	if e.get("foto"):
		var f := Netz.bildfeld(e.foto, 1280)
		f.custom_minimum_size = Vector2(0, 560)
		v.add_child(f)
	if e.get("text"):
		v.add_child(_absatz(e.text, 27, Color(UI.TEXT, 0.86)))
	if e.art == "flathub" and e.get("laufzeit"):
		v.add_child(_absatz("Beim ersten Mal kommt die gemeinsame Laufzeitumgebung %s dazu, falls sie noch fehlt. Lizenz: %s" % [String(e.laufzeit).replace("/", " "), String(e.get("lizenz", "unbekannt")).get_slice("=", 0).left(60)], 23, UI.LEISE))
