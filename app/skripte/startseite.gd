class_name Startseite
extends Control
## Startseite des Chef-OS. Symbole liegen frei auf Feldern, in Ordnern oder in der Leiste. "Anordnen" macht alles verschiebbar.
## Die Anordnung liegt im Einst-Schlüssel "menue" (für alle Monitore) oder je Monitor in "menue_eigen".

const LEISTE := ["steamlink", "claude", "ueberwachung", "fruitbasket", "musik", "licht", "einstellungen"]
const STANDARD := {"spalten": 5, "zeilen": 3, "symbol": 0.9, "namen": true, "leiste_ort": "unten", "leiste_symbol": 1.0, "leiste_namen": false, "leiste_flaeche": true, "widgets": "links", "seiten": [], "leiste": LEISTE, "ordner": {}, "aus": []}
const LEISTE_MAX := 14
const LANG := 550                   ## ms bis zur Auswahl

var os: ChefOS
var plan := {}
var widgets: WidgetLeiste
var seiten_feld: Control            ## Ausschnitt mit den App-Seiten
var band: Control
var punkte: HBoxContainer
var seite := 0
var seitenzahl := 1
var anordnen := false
var wahl: Control                   ## Auswahl der Widgets beim Anpassen
var _leiste: PanelContainer
var _flaeche: Rect2                 ## Platz für die App-Seiten
var _dock: Rect2
var _dock_symbol := 128.0
var _symbol := 150.0
var wischer := Wischer.new()
var _wisch := {}                    ## gedrückt: {"wer": Wischer, "von": Punkt, "taste": BaseButton oder null, "los": bool}
var _rad := 0                       ## wann der Stick zuletzt geblättert hat
var _fang: Control
var _ordner: Control
var _zug := {}                      ## beim Verschieben: {"id", "geist", "von", "los"}
var _ziel := {}
var _rand_seit := 0.0
var _vorher: Array[Dictionary] = []
var _baut := false


func _init(o: ChefOS) -> void:
	os = o


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)      # samt Abständen: sonst bleibt die Größe null und beim Anordnen fängt nichts die Klicks
	mouse_filter = MOUSE_FILTER_IGNORE
	Einst.geaendert.connect(func(n: String) -> void:
		if n in ["menue", "menue_eigen", "programme", "os_farbe"]:
			_neu())
	bauen()


func _neu() -> void:
	if not _baut:
		_baut = true
		(func() -> void:
			_baut = false
			bauen()).call_deferred()


# ------------------------------------------------------------------ Anordnung: reine Daten, ohne Oberfläche
static func bekannt() -> Array:
	var l := ChefOS.APPS.map(func(a: Dictionary) -> String: return a.id)
	for p: Dictionary in Programme.auf_startseite():
		l.append("linux:" + String(p.id))
	return l


static func eigenes(kennung: String) -> bool:
	return kennung and (Einst.hole("menue_eigen") as Dictionary).has(kennung)


static func laden(kennung: String) -> Dictionary:
	var d: Dictionary = (Einst.hole("menue_eigen") as Dictionary)[kennung] if eigenes(kennung) else Einst.hole("menue")
	if kennung in ChefOS.HOCHKANT and not eigenes(kennung):        # gleiche Symbole, anderes Raster
		d = d.duplicate(true)
		d.merge({"spalten": 4, "zeilen": 3, "leiste_ort": "unten"}, true)
	return normal(d, bekannt())


static func speichern(kennung: String, d: Dictionary) -> void:
	var hoch := kennung in ChefOS.HOCHKANT                         # hochkant ändert man nie die Anordnung der anderen
	if eigenes(kennung) or hoch:
		var e: Dictionary = (Einst.hole("menue_eigen") as Dictionary).duplicate(true)
		if hoch and d.is_empty():
			e.erase(kennung)
		else:
			e[kennung] = d.duplicate(true)
		Einst.setze("menue_eigen", e)
	else:
		Einst.setze("menue", d.duplicate(true))


## Ein Wert des Aussehens, z. B. "spalten"
static func setze(kennung: String, was: String, wert: Variant) -> void:
	var d := laden(kennung)
	d[was] = wert
	speichern(kennung, normal(d, bekannt()))


## Bringt gespeicherte Daten in Ordnung: nur bekannte Symbole, jedes genau einmal, neue hinten angefügt
static func normal(roh: Dictionary, ids: Array) -> Dictionary:
	var d := STANDARD.duplicate(true)
	for k: String in STANDARD:
		if roh.has(k) and (typeof(roh[k]) == typeof(STANDARD[k]) or roh[k] is float and STANDARD[k] is int or roh[k] is int and STANDARD[k] is float):
			d[k] = roh[k].duplicate(true) if roh[k] is Array or roh[k] is Dictionary else roh[k]
	d.spalten = clampi(int(d.spalten), 3, 9)
	d.zeilen = clampi(int(d.zeilen), 2, 6)
	d.symbol = clampf(d.symbol, 0.4, 1.1)
	d.leiste_symbol = clampf(d.leiste_symbol, 0.5, 1.4)
	if d.leiste_ort not in ["unten", "oben", "links", "rechts", "aus"]:
		d.leiste_ort = "unten"
	if d.widgets not in ["links", "rechts", "aus"]:
		d.widgets = "links"
	var n: int = d.spalten * d.zeilen
	var da := {}
	var gut := func(x: Variant) -> bool:
		if not x is String or x in da or not x in ids:
			return false
		da[x] = true
		return true
	d.leiste = (d.leiste as Array).filter(func(x: Variant) -> bool: return x is String and (not x.begins_with("ordner:") or x in d.ordner))
	d.leiste = (d.leiste as Array).filter(func(x: String) -> bool: return x.begins_with("ordner:") or gut.call(x))
	var ordner := {}
	for o: Variant in d.ordner:
		var w: Variant = d.ordner[o]
		if o is String and o.begins_with("ordner:") and w is Dictionary and w.get("apps") is Array:
			var l: Array = (w.apps as Array).filter(gut)
			if l:
				ordner[o] = {"name": str(w.get("name", "Ordner")).left(24), "apps": l}
	d.ordner = ordner
	var gesehen := {}
	var ordner_gut := func(x: String) -> bool:
		if x not in ordner or x in gesehen:
			return false
		gesehen[x] = true
		return true
	d.leiste = (d.leiste as Array).filter(func(x: String) -> bool: return not x.begins_with("ordner:") or ordner_gut.call(x)).slice(0, LEISTE_MAX)
	var roh_seiten: Array = (d.seiten as Array).filter(func(s: Variant) -> bool: return s is Array)
	var passt := roh_seiten.all(func(s: Array) -> bool: return s.size() == n)
	var seiten := []
	for s: Array in roh_seiten:
		var neu := s.map(func(x: Variant) -> String: return x if x is String and x and (ordner_gut.call(x) if x.begins_with("ordner:") else gut.call(x)) else "")
		if passt:
			seiten.append(neu)
		else:                                   # anderes Raster: der Reihe nach neu verteilen
			for x: String in neu:
				if x:
					_anhaengen(seiten, x, n)
	for x: String in ordner:
		if x not in gesehen:
			_anhaengen(seiten, x, n)
	d.aus = (d.aus as Array).filter(gut)
	for x: String in ids:
		if x not in da:
			_anhaengen(seiten, x, n)
	while seiten.size() > 1 and (seiten[-1] as Array).all(func(x: String) -> bool: return x.is_empty()):
		seiten.pop_back()
	if seiten.is_empty():
		seiten.append(_leer(n))
	d.seiten = seiten
	return d


static func _leer(n: int) -> Array:
	var l := []
	l.resize(n)
	l.fill("")
	return l


## Ans Ende, hinter das letzte belegte Feld
static func _anhaengen(seiten: Array, id: String, n: int) -> void:
	if seiten:
		var s: Array = seiten[-1]
		var i := n - 1
		while i >= 0 and s[i] == "":
			i -= 1
		if i < n - 1:
			s[i + 1] = id
			return
	var neu := _leer(n)
	neu[0] = id
	seiten.append(neu)


## Nimmt ein Symbol von seinem Platz
static func nehmen(d: Dictionary, id: String) -> void:
	for s: Array in d.seiten:
		var i := s.find(id)
		if i >= 0:
			s[i] = ""
	(d.leiste as Array).erase(id)
	(d.aus as Array).erase(id)
	for o: String in d.ordner:
		(d.ordner[o].apps as Array).erase(id)


## ziel: {"art": "feld", "seite", "platz"}, {"art": "leiste", "platz"}, {"art": "ordner", "id"} oder {"art": "aus"}
static func legen(d: Dictionary, id: String, ziel: Dictionary) -> bool:
	var ist_ordner := id.begins_with("ordner:")
	match ziel.get("art", ""):
		"feld":
			nehmen(d, id)
			while d.seiten.size() <= ziel.seite:
				d.seiten.append(_leer(d.spalten * d.zeilen))
			var s: int = ziel.seite
			var i: int = ziel.platz
			var trage := id
			while trage:                             # Belegtes rückt nach hinten, bis eine Lücke kommt
				var liste: Array = d.seiten[s]
				var alt: String = liste[i]
				liste[i] = trage
				trage = alt
				i += 1
				if i >= liste.size() and trage:
					i = 0
					s += 1
					if s >= d.seiten.size():
						d.seiten.append(_leer(liste.size()))
			return true
		"leiste":
			if id not in d.leiste and d.leiste.size() >= LEISTE_MAX:
				return false
			var vor: int = d.leiste.find(id)
			nehmen(d, id)
			var p: int = ziel.platz - (1 if vor >= 0 and vor < ziel.platz else 0)
			d.leiste.insert(clampi(p, 0, d.leiste.size()), id)
			return true
		"ordner":
			var z: String = ziel.id
			if ist_ordner or z == id:
				return false
			if z.begins_with("ordner:"):
				if z not in d.ordner:
					return false
				nehmen(d, id)
				d.ordner[z].apps.append(id)
				return true
			var nr := 1
			while "ordner:%d" % nr in d.ordner:
				nr += 1
			var neu := "ordner:%d" % nr
			nehmen(d, id)
			for s: Array in d.seiten:
				var i := s.find(z)
				if i >= 0:
					s[i] = neu
			var l: int = d.leiste.find(z)
			if l >= 0:
				d.leiste[l] = neu
			d.ordner[neu] = {"name": "Ordner", "apps": [z, id]}
			return true
		"aus":
			if ist_ordner or id == "einstellungen":       # ohne Einstellungen käme man nicht mehr zurück
				return false
			nehmen(d, id)
			d.aus.append(id)
			return true
	return false


# ------------------------------------------------------------------ Aufbau
func name_von(id: String) -> String:
	if id.begins_with("ordner:"):
		return plan.ordner[id].name
	if id.begins_with("linux:"):
		return _programm(id).get("name", "Programm")
	return os.info(id).get("name", id)


func _programm(id: String) -> Dictionary:
	for p: Dictionary in Programme.auf_startseite():
		if "linux:" + String(p.id) == id:
			return p
	return {}


func _bild(id: String) -> Texture2D:
	return Programme.bild(_programm(id).get("symbol", "")) if id.begins_with("linux:") else load("res://icons/%s.svg" % os.info(id).icon)


func _masse() -> void:
	var l := (plan.leiste as Array).size()
	var quer: bool = plan.leiste_ort in ["unten", "oben"]
	_dock_symbol = 128.0 * plan.leiste_symbol
	var name_h := 34.0 if plan.leiste_namen else 0.0
	var rand := 40.0 if os.hochkant else 96.0
	var platz := os.breit - (80.0 if os.hochkant else 160.0) if quer else os.tief - 220.0
	var luecke := 30.0 if quer else 22.0
	if l:
		_dock_symbol = minf(_dock_symbol, (platz - 40.0 + luecke) / l - luecke - (0.0 if quer else name_h))
	var lang := (_dock_symbol + (0.0 if quer else name_h) + luecke) * l - luecke + 40.0
	var dick := _dock_symbol + 40.0 + (name_h if quer else 0.0)
	if l == 0 and not anordnen or plan.leiste_ort == "aus":
		_dock = Rect2()
	elif quer:
		lang = maxf(lang, 300.0)
		_dock = Rect2(os.breit / 2 - lang / 2, os.tief - 50.0 - dick if plan.leiste_ort == "unten" else 84.0, lang, dick)
	else:
		lang = maxf(lang, 300.0)
		_dock = Rect2(34.0 if plan.leiste_ort == "links" else os.breit - 34.0 - dick, os.tief / 2 + 18.0 - lang / 2, dick, lang)
	var frei := Rect2(rand, 96, os.breit - rand * 2, os.tief - 146.0)
	if _dock.has_area():
		match plan.leiste_ort:
			"unten":
				frei.end.y = _dock.position.y - 6
			"oben":
				frei.position.y = _dock.end.y + 20
				frei.size.y = os.tief - 50.0 - frei.position.y
			"links":
				frei.position.x = _dock.end.x + 40
				frei.size.x = os.breit - rand - frei.position.x
			"rechts":
				frei.size.x = _dock.position.x - 40 - frei.position.x
	var w := Rect2()
	if plan.widgets != "aus":
		w = Rect2(frei.position.x if plan.widgets == "links" else frei.end.x - 500, frei.position.y, 500, minf(frei.size.y + 4, 860))
	_flaeche = Rect2(frei.position.x - 26, frei.position.y + 4, frei.size.x + 72, frei.size.y - 56)
	if os.hochkant:                                                # Widgets oben, die Symbole darunter
		_flaeche = Rect2(frei.position.x - 20, frei.position.y, frei.size.x + 40, frei.size.y - 56)
		if w.has_area():
			w = Rect2(frei.position.x, 92, frei.size.x, 556) if plan.leiste_ort != "oben" else Rect2(frei.position.x, frei.position.y, frei.size.x, 556)
			_flaeche.position.y = w.end.y + 4
			_flaeche.size.y = frei.end.y - 56 - _flaeche.position.y
	elif w.has_area():
		_flaeche.size.x -= 574 - (0 if plan.widgets == "links" else 26)
		if plan.widgets == "links":
			_flaeche.position.x += 600
			_flaeche.size.x -= 26
	set_meta("w", w)
	var f := feld()
	_symbol = clampf(minf(f.x - 40.0, f.y - (58.0 if plan.namen else 18.0)) * plan.symbol, 48.0, 240.0)


func feld() -> Vector2:
	return Vector2((_flaeche.size.x - 40.0) / plan.spalten, (_flaeche.size.y - 14.0) / plan.zeilen)


## Ausschnitt eines Felds auf der sichtbaren Seite
func feld_rect(i: int) -> Rect2:
	var f := feld()
	return Rect2(_flaeche.position + Vector2(20 + (i % int(plan.spalten)) * f.x, 14 + (i / int(plan.spalten)) * f.y), f)


func leiste_rect(i: int) -> Rect2:
	var quer: bool = plan.leiste_ort in ["unten", "oben"]
	var n := 34.0 if plan.leiste_namen else 0.0
	var schritt := _dock_symbol + (30.0 if quer else 22.0 + n)
	var lang: float = schritt * (plan.leiste as Array).size() - (30.0 if quer else 22.0)
	var start := ((_dock.size.x if quer else _dock.size.y) - lang) / 2
	return Rect2(_dock.position + (Vector2(start + i * schritt, 20) if quer else Vector2(20, start + i * schritt)), Vector2(_dock_symbol, _dock_symbol))


func bauen() -> void:
	plan = laden(os.kennung)
	_masse()
	var bearbeitet: bool = is_instance_valid(widgets) and widgets.am_bearbeiten
	var alte_seite := widgets.seite if is_instance_valid(widgets) else 0
	for k: Node in get_children():
		remove_child(k)
		k.queue_free()
	os._icons.clear()
	_zug = {}
	_ziel = {}
	wahl = null
	_ordner = null
	widgets = null
	var w: Rect2 = get_meta("w")
	if w.has_area():
		widgets = WidgetLeiste.new(os)
		widgets.position = w.position
		widgets.size = w.size
		widgets.seite = alte_seite
		widgets.am_bearbeiten = bearbeitet
		widgets.bearbeiten.connect(_widgets_bearbeiten)
		add_child(widgets)
	os.widgets = widgets
	seiten_feld = Control.new()
	seiten_feld.position = _flaeche.position
	seiten_feld.size = _flaeche.size
	seiten_feld.clip_contents = true
	seiten_feld.gui_input.connect(_rollen)
	add_child(seiten_feld)
	punkte = UI.zeile(16)
	punkte.position = Vector2(_flaeche.position.x, _flaeche.end.y - 6)
	punkte.custom_minimum_size = Vector2(_flaeche.size.x, 56)
	punkte.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(punkte)
	_seiten_bauen()
	if _dock.has_area():
		_leiste = PanelContainer.new()
		if plan.leiste_flaeche or anordnen:
			_leiste.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.13), 48))
		else:
			_leiste.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_leiste.position = _dock.position
		_leiste.size = _dock.size
		add_child(_leiste)
		for i in (plan.leiste as Array).size():
			var s := symbol(plan.leiste[i], _dock_symbol, plan.leiste_namen)
			var r := leiste_rect(i)
			s.position = r.position - Vector2((s.custom_minimum_size.x - r.size.x) / 2, 0)
			add_child(s)
	# Apps aus Ordnern und ausgeblendete: Beim Öffnen wachsen sie aus dem Ordner oder der Mitte
	for o: String in plan.ordner:
		for a: String in plan.ordner[o].apps:
			os._icons[a] = os._icons.get(o, seiten_feld)
	for a: String in plan.aus:
		os._icons[a] = seiten_feld
	if plan.leiste_ort == "aus":
		for a: String in plan.leiste:
			os._icons[a] = seiten_feld
	if bearbeitet:
		_widgets_bearbeiten(true)
	if anordnen:
		_fang_bauen()


func _seiten_bauen() -> void:
	seitenzahl = (plan.seiten as Array).size() + (1 if anordnen else 0)
	seite = clampi(seite, 0, seitenzahl - 1)
	band = Control.new()
	band.mouse_filter = MOUSE_FILTER_IGNORE
	wischer.einrichten(_flaeche.size.x, seitenzahl, seite)
	seiten_feld.add_child(band)
	var f := feld()
	for s in (plan.seiten as Array).size():
		for i in (plan.seiten[s] as Array).size():
			var id: String = plan.seiten[s][i]
			if id:
				var k := symbol(id, _symbol, plan.namen)
				var r := feld_rect(i)
				k.position = r.position - _flaeche.position + Vector2(s * _flaeche.size.x + (f.x - k.custom_minimum_size.x) / 2, (f.y - _symbol - (44.0 if plan.namen else 0.0)) / 2)
				band.add_child(k)
	_stellen()
	UI.leeren(punkte)
	if anordnen:
		punkte.add_child(UI.knopf("Fertig", func() -> void: setze_anordnen(false), true, 25))
		var z := UI.knopf("Rückgängig", _rueckgaengig, false, 25)
		z.disabled = _vorher.is_empty()
		punkte.add_child(z)
		punkte.add_child(UI.knopf("Ausgeblendet (%d)" % (plan.aus as Array).size(), _ausgeblendete, false, 25))
		punkte.add_child(UI.knopf("Aussehen", func() -> void:
			setze_anordnen(false)
			os.oeffnen("einstellungen", "menue"), false, 25))
	if seitenzahl > 1:
		for s in seitenzahl:
			var b := Button.new()
			b.focus_mode = FOCUS_NONE
			b.custom_minimum_size = Vector2(38, 50)
			for z in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(z, StyleBoxEmpty.new())
			b.draw.connect(func() -> void:
				var nah := clampf(1.0 - absf(wischer.stelle() - s), 0.0, 1.0)      # wandert mit der Bewegung
				b.draw_circle(Vector2(19, 25), lerpf(7.0, 9.0, nah), Color(1, 1, 1, lerpf(0.35, 0.95, nah)), true, -1, true))
			b.pressed.connect(func() -> void: blaettern(s))
			punkte.add_child(b)
	if not anordnen:
		var a := UI.knopf("Anordnen", func() -> void: setze_anordnen(true), false, 23)
		a.size_flags_horizontal = SIZE_SHRINK_END
		punkte.add_child(a)


## Symbol einer App, eines Linux-Programms oder eines Ordners
func symbol(id: String, d: float, mit_name: bool) -> Control:
	var v := Control.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.custom_minimum_size = Vector2(d + (44 if mit_name else 0), d + (44 if mit_name else 0))
	v.size = v.custom_minimum_size
	var b: Control
	if id.begins_with("ordner:"):
		b = Button.new()
		(b as Button).focus_mode = FOCUS_NONE
		for z: Array in [["normal", 0.16], ["hover", 0.22], ["pressed", 0.30]]:
			b.add_theme_stylebox_override(z[0], UI.box(Color(1, 1, 1, z[1]), int(d * 0.23)))
		var apps: Array = plan.ordner[id].apps
		for i in mini(apps.size(), 9):
			var spalten := 2 if apps.size() <= 4 else 3
			var m := UI.bildflaeche(_bild(apps[i]))
			var g := (d * 0.80) / spalten
			m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			m.position = Vector2(d * 0.10 + (i % spalten) * g + g * 0.06, d * 0.10 + (i / spalten) * g + g * 0.06)
			m.size = Vector2.ONE * g * 0.88
			m.mouse_filter = MOUSE_FILTER_IGNORE
			b.add_child(m)
	else:
		var t := TextureButton.new()
		t.texture_normal = _bild(id)
		t.ignore_texture_size = true
		t.stretch_mode = TextureButton.STRETCH_SCALE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.focus_mode = FOCUS_NONE
		b = t
	b.size = Vector2(d, d)
	b.position.x = (v.size.x - d) / 2
	b.pivot_offset = b.size / 2
	b.mouse_entered.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE * 1.05, 0.1))
	b.mouse_exited.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	var taste := b as BaseButton
	taste.button_down.connect(func() -> void:
		b.set_meta("seit", Time.get_ticks_msec())
		b.set_meta("bild", Engine.get_process_frames())
		b.modulate = Color(0.72, 0.72, 0.72))
	taste.button_up.connect(func() -> void: b.modulate = Color.WHITE)
	taste.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - int(b.get_meta("seit", 0)) > LANG and Engine.get_process_frames() - int(b.get_meta("bild", 0)) > 12:
			_auswahl(id)
		else:
			_oeffnen(id))
	os._icons[id] = b
	v.add_child(b)
	if mit_name:
		var l := UI.text(name_von(id), int(clampf(d * 0.165, 16, 27)), 560)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(-20, d + 8)
		l.size = Vector2(v.size.x + 40, 34)
		l.clip_text = true
		l.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(l)
	return v


func _oeffnen(id: String) -> void:
	if id.begins_with("ordner:"):
		ordner_zeigen(id)
		return
	_ordner_zu()
	if id.begins_with("linux:"):
		os.programm(_programm(id), false)
	else:
		os.oeffnen(id)


# ------------------------------------------------------------------ Blättern
func blaettern(s: int) -> void:
	wischer.federn(s)
	seite = wischer.seite
	os.fluss()


## Band und Punkte auf die Stelle des Wischers. Symbole verschwinden weich am Rand, was draußen liegt, wird nicht gezeichnet.
func _stellen() -> void:
	band.position.x = -wischer.ort
	var b := _flaeche.size.x
	var rand := feld().x * 0.46
	for k: Control in band.get_children():
		var mitte := k.position.x + k.size.x / 2 - wischer.ort
		var a := clampf(minf(mitte, b - mitte) / rand + 0.35, 0.0, 1.0)
		k.visible = a > 0.0
		if k.modulate.a != a:
			k.modulate.a = a
	if is_instance_valid(punkte):
		for p: Control in punkte.get_children():
			if p.custom_minimum_size.x == 38.0:
				p.queue_redraw()


## Seite, auf der ein Symbol liegt, oder -1 (Leiste, Ordner)
func seite_von(id: String) -> int:
	for s in (plan.seiten as Array).size():
		if id in plan.seiten[s]:
			return s
	return -1


## Stick oder Mausrad: eine Seite je Schub, auch wenn mehrere Schritte dicht hintereinander kommen
func _rollen(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP] and Time.get_ticks_msec() - _rad > 260:
		_rad = Time.get_ticks_msec()
		blaettern(seite + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))


## Wischen beginnt überall, auch auf einem Symbol: Erst wenn sich der Zeiger deutlich zur Seite bewegt, wird aus dem Tippen ein Wischen.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_wisch = _griff_bei(e.position) if is_visible_in_tree() and os.offen == null else {}
			if _wisch and _wisch.wer.zustand == Wischer.FEDERT and absf(_wisch.wer.ort - _wisch.wer.seite * _wisch.wer.breite) > 40.0:
				_wischen_beginnen(e.position)          # mitten in der Bewegung zugegriffen
				get_viewport().set_input_as_handled()
		elif _wisch:
			if _wisch.los:
				_wisch.wer.loslassen(Time.get_ticks_usec() / 1e6)
				if _wisch.wer == wischer:
					seite = wischer.seite
				elif is_instance_valid(widgets):
					widgets.seite = widgets.wischer.seite
				os.fluss()
			_wisch = {}
	elif e is InputEventMouseMotion and _wisch:
		if _wisch.los:
			_wisch.wer.ziehen(e.position.x, Time.get_ticks_usec() / 1e6)
			os.fluss()
		else:
			var d: Vector2 = e.position - _wisch.von
			if absf(d.x) > 26.0 and absf(d.x) > absf(d.y) * 1.2:
				_wischen_beginnen(e.position)


func _wischen_beginnen(p: Vector2) -> void:
	_wisch.los = true
	var t: BaseButton = _wisch.taste
	if is_instance_valid(t) and not t.disabled:
		t.disabled = true                      # nimmt das Tippen zurück, ohne die App zu öffnen
		t.disabled = false
		t.modulate = Color.WHITE
	if is_instance_valid(widgets):
		widgets.loslassen()
		if _wisch.wer == widgets.wischer:
			widgets.alle_zeigen()
	_wisch.wer.greifen(p.x, Time.get_ticks_usec() / 1e6)
	os.fluss()


## Was sich an dieser Stelle wischen lässt. Regler behalten ihre Bewegung, offene Ordner und Auswahlen liegen darüber.
func _griff_bei(p: Vector2) -> Dictionary:
	var k := get_viewport().gui_get_hovered_control()
	if k and not is_ancestor_of(k) or k is Range:
		return {}
	var wer: Wischer
	if is_instance_valid(widgets) and (k == widgets or k and widgets.is_ancestor_of(k)):
		wer = widgets.wischer
	elif anordnen and k == _fang:
		if _flaeche.has_point(p) and _unter(p).is_empty() and not _sichtbare().any(func(id: String) -> bool: return _minus(id).has_point(p)):
			wer = wischer
	elif k == seiten_feld or k and seiten_feld.is_ancestor_of(k):
		wer = wischer
	return {"wer": wer, "von": p, "taste": k as BaseButton, "los": false} if wer else {}


## Beim Anpassen liegt die Auswahl der Widgets über den App-Symbolen
func _widgets_bearbeiten(an: bool) -> void:
	seiten_feld.visible = not an
	punkte.visible = not an
	if is_instance_valid(wahl):
		wahl.queue_free()
	if an:
		wahl = widgets.auswahl()
		wahl.position = _flaeche.position - Vector2(0, 4)
		wahl.custom_minimum_size = Vector2(_flaeche.size.x - 20, 0)
		add_child(wahl)


# ------------------------------------------------------------------ Karten: Auswahl, Ordner, Ausgeblendete
func _karte(breite: float) -> Array:
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.6)
	g.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	g.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_ordner_zu()
			if is_instance_valid(g):
				g.queue_free())
	var m := CenterContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	g.add_child(m)
	var k := UI.karte(36, Color(0.13, 0.14, 0.18), 40)
	k.custom_minimum_size.x = breite
	m.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	add_child(g)
	return [g, v]


## Langes Drücken auf ein Symbol
func _auswahl(id: String) -> void:
	var t := _karte(minf(680, os.breit - 120))
	var g: Control = t[0]
	var v: Control = t[1]
	v.add_child(UI.text(name_von(id), 38, 700))
	var l := [["Öffnen", func() -> void: _oeffnen(id)]]
	if id.begins_with("linux:"):
		l.append(["Im Raum schweben lassen", func() -> void: os.programm(_programm(id), true)])
	if id in plan.leiste:
		l.append(["Aus der Leiste nehmen", func() -> void: _aendern(func(d: Dictionary) -> void:
			nehmen(d, id)
			_anhaengen(d.seiten, id, d.spalten * d.zeilen))])
	else:
		l.append(["In die Leiste legen", func() -> void: _aendern(func(d: Dictionary) -> void: legen(d, id, {"art": "leiste", "platz": 99}))])
	if not id.begins_with("ordner:"):
		if not id.begins_with("linux:"):
			l.append(["Beim Start dieses Monitors öffnen", func() -> void: ChefOS.setze_start_app(os.kennung, id, (ChefOS.ziele(id)[0][0] if ChefOS.ziele(id) else ""))])
		if id != "einstellungen":
			l.append(["Ausblenden", func() -> void: _aendern(func(d: Dictionary) -> void: legen(d, id, {"art": "aus"}))])
	if id.begins_with("linux:"):
		l.append(["Von der Startseite entfernen", func() -> void: Programme.entfernen(_programm(id).id)])
	l.append(["Symbole anordnen", func() -> void: setze_anordnen(true)])
	l.append(["Abbrechen", func() -> void: pass])
	for a: Array in l:
		v.add_child(UI.knopf(a[0], func() -> void:
			g.queue_free()
			(a[1] as Callable).call(), false, 30))


func ordner_zeigen(id: String) -> void:
	_ordner_zu()
	var t := _karte(minf(920, os.breit - 40))
	_ordner = t[0]
	var v: Control = t[1]
	var o := UI.zeile(14)
	v.add_child(o)
	var n := LineEdit.new()
	n.text = plan.ordner[id].name
	n.max_length = 24
	n.select_all_on_focus = true
	n.add_theme_font_size_override("font_size", 34)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	var merken := func(_x: String = "") -> void:
		if n.text.strip_edges() and n.text != plan.ordner[id].name:
			_aendern(func(d: Dictionary) -> void: d.ordner[id].name = n.text.strip_edges())
	n.text_submitted.connect(merken)
	n.focus_exited.connect(merken)
	o.add_child(n)
	o.add_child(UI.symbol("zu", _ordner_zu, 64))
	var g := GridContainer.new()
	g.columns = 4 if os.hochkant else 5
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(g)
	for a: String in plan.ordner[id].apps:
		var s := symbol(a, 118, true)
		g.add_child(s)
		if anordnen:
			var w := UI.symbol("zu", func() -> void:
				_aendern(func(d: Dictionary) -> void:
					nehmen(d, a)
					_anhaengen(d.seiten, a, d.spalten * d.zeilen)), 46, Color(0.75, 0.2, 0.18))
			w.position = Vector2(2, -6)
			s.add_child(w)
	if anordnen:
		v.add_child(UI.text("Das x legt eine App zurück auf die Startseite.", 23, 430, UI.LEISE))


func _ordner_zu() -> void:
	if is_instance_valid(_ordner):
		_ordner.queue_free()
	_ordner = null


func _ausgeblendete() -> void:
	var t := _karte(minf(920, os.breit - 40))
	var v: Control = t[1]
	v.add_child(UI.text("Ausgeblendete Apps", 36, 700))
	v.add_child(UI.text("Antippen holt eine App zurück." if plan.aus else "Es ist keine App ausgeblendet.", 25, 450, UI.LEISE))
	var g := GridContainer.new()
	g.columns = 4 if os.hochkant else 5
	v.add_child(g)
	for a: String in plan.aus:
		var s := symbol(a, 118, true)
		var b: BaseButton = s.get_child(0)
		for c: Dictionary in b.pressed.get_connections():
			b.pressed.disconnect(c.callable)
		b.pressed.connect(func() -> void: _aendern(func(d: Dictionary) -> void:
			nehmen(d, a)
			_anhaengen(d.seiten, a, d.spalten * d.zeilen)))
		g.add_child(s)


# ------------------------------------------------------------------ Anordnen
func setze_anordnen(an: bool) -> void:
	anordnen = an
	_vorher.clear()
	if is_instance_valid(widgets) and widgets.am_bearbeiten:
		widgets.setze_bearbeiten(false)
	os._bewegt()
	bauen()


func _aendern(tun: Callable) -> void:
	_vorher.append(plan.duplicate(true))
	if _vorher.size() > 30:
		_vorher.pop_front()
	var d := plan.duplicate(true)
	tun.call(d)
	speichern(os.kennung, normal(d, bekannt()))


func _rueckgaengig() -> void:
	if _vorher:
		speichern(os.kennung, _vorher.pop_back())


func _fang_bauen() -> void:
	_fang = Control.new()
	_fang.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_fang.mouse_filter = MOUSE_FILTER_STOP
	_fang.gui_input.connect(_ziehen)
	_fang.draw.connect(_zeichnen)
	add_child(_fang)
	move_child(punkte, -1)                         # die Knöpfe bleiben erreichbar
	if is_instance_valid(widgets):
		move_child(widgets, -1)


func _zeichnen() -> void:
	for i in int(plan.spalten * plan.zeilen):
		var r := feld_rect(i).grow(-9)
		_fang.draw_style_box(UI.box(Color(1, 1, 1, 0.035), 26, 0, Color(1, 1, 1, 0.10)), r)
	if _ziel.get("art") == "feld":
		_fang.draw_style_box(UI.box(Color(UI.AKZENT, 0.20), 26, 0, UI.AKZENT), feld_rect(_ziel.platz).grow(-6))
	elif _ziel.get("art") == "ordner":
		var k: Control = os._icons.get(_ziel.id)
		if is_instance_valid(k):
			_fang.draw_style_box(UI.box(Color(UI.AKZENT, 0.30), 40, 0, UI.AKZENT), k.get_global_rect().grow(12))
	elif _ziel.get("art") == "leiste":
		var r := leiste_rect(_ziel.platz)
		var quer: bool = plan.leiste_ort in ["unten", "oben"]
		if (plan.leiste as Array).is_empty():
			_fang.draw_style_box(UI.box(Color(UI.AKZENT, 0.25), 40), _dock.grow(-8))
		elif quer:
			_fang.draw_style_box(UI.box(UI.AKZENT, 5), Rect2(r.position.x - 20, r.position.y, 10, r.size.y))
		else:
			_fang.draw_style_box(UI.box(UI.AKZENT, 5), Rect2(r.position.x, r.position.y - 16, r.size.x, 10))
	# Ausblenden-Knöpfe an den Symbolen der sichtbaren Seite und der Leiste
	for id: String in _sichtbare():
		var m := _minus(id)
		if m.has_area():
			_fang.draw_circle(m.get_center(), 21, Color(0.78, 0.22, 0.18), true, -1, true)
			_fang.draw_style_box(UI.box(Color.WHITE, 3), Rect2(m.get_center() - Vector2(10, 2.5), Vector2(20, 5)))


func _sichtbare() -> Array:
	return (plan.seiten[seite].filter(func(x: String) -> bool: return x != "") if seite < plan.seiten.size() else []) + (plan.leiste if _dock.has_area() else [])


func _minus(id: String) -> Rect2:
	var k: Control = os._icons.get(id)
	if id == "einstellungen" or id.begins_with("ordner:") or not is_instance_valid(k) or _zug.get("id") == id:
		return Rect2()
	return Rect2(k.get_global_rect().position - Vector2(16, 16), Vector2(44, 44))


func _unter(p: Vector2) -> String:
	for id: String in _sichtbare():
		var k: Control = os._icons.get(id)
		if is_instance_valid(k) and k.get_global_rect().grow(6).has_point(p):
			return id
	return ""


func _ziel_bei(p: Vector2, id: String) -> Dictionary:
	if _dock.has_area() and _dock.grow(14).has_point(p):
		var n := (plan.leiste as Array).size()
		var quer: bool = plan.leiste_ort in ["unten", "oben"]
		for i in n:
			var r := leiste_rect(i)
			if (p.x < r.get_center().x) if quer else (p.y < r.get_center().y):
				return {"art": "leiste", "platz": i}
		return {"art": "leiste", "platz": n}
	if not _flaeche.has_point(p):
		return {}
	for i in int(plan.spalten * plan.zeilen):
		if feld_rect(i).has_point(p):
			var da: String = plan.seiten[seite][i] if seite < plan.seiten.size() else ""
			if da and da != id and not id.begins_with("ordner:"):
				var k: Control = os._icons.get(da)
				if is_instance_valid(k) and p.distance_to(k.get_global_rect().get_center()) < _symbol * 0.30:
					return {"art": "ordner", "id": da}
			return {"art": "feld", "seite": seite, "platz": i}
	return {}


func _ziehen(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP] and e.pressed:
		_rollen(e)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			for id: String in _sichtbare():
				if _minus(id).has_point(e.position):
					_ausblenden(id)
					return
			var id := _unter(e.position)
			_zug = {"id": id, "von": e.position, "los": false}
		else:
			var id: String = _zug.get("id", "")
			var los: bool = _zug.get("los", false)
			_geist_weg()
			if id and los and _ziel:
				var z := _ziel.duplicate()
				_aendern(func(d: Dictionary) -> void: legen(d, id, z))
			elif id.begins_with("ordner:") and not los:
				ordner_zeigen(id)
			_zug = {}
			_ziel = {}
			_fang.queue_redraw()
	elif e is InputEventMouseMotion and _zug.get("id"):
		var p: Vector2 = e.position
		if not _zug.los and p.distance_to(_zug.von) > 14:
			_zug.los = true
			var k: Control = os._icons[_zug.id]
			k.modulate.a = 0.25
			var g := symbol(_zug.id, k.size.x, false)
			os._icons[_zug.id] = k
			g.modulate.a = 0.9
			g.scale = Vector2.ONE * 1.12
			g.pivot_offset = g.size / 2
			for c: Node in g.find_children("*", "Control", true, false):
				(c as Control).mouse_filter = MOUSE_FILTER_IGNORE
			_fang.add_child(g)
			_zug["geist"] = g
		if _zug.los:
			_zug.geist.position = p - _zug.geist.size / 2
			_ziel = _ziel_bei(p, _zug.id)
			os._bewegt()
			_fang.queue_redraw()


## Das Symbol schrumpft weg, danach ordnet sich die Seite neu
func _ausblenden(id: String) -> void:
	var k: Control = os._icons.get(id)
	if not is_instance_valid(k) or k.has_meta("geht"):
		return
	k.set_meta("geht", true)
	os.fluss(260)
	var tw := k.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(k, "scale", Vector2.ONE * 0.05, 0.16)
	tw.tween_property(k, "modulate:a", 0.0, 0.16)
	await get_tree().create_timer(0.17).timeout
	if is_inside_tree() and id not in plan.aus:
		_aendern(func(d: Dictionary) -> void: legen(d, id, {"art": "aus"}))


func _geist_weg() -> void:
	if is_instance_valid(_zug.get("geist")):
		_zug.geist.queue_free()
	var k: Variant = os._icons.get(_zug.get("id", ""))
	if is_instance_valid(k):
		(k as Control).modulate.a = 1.0


func _process(dt: float) -> void:
	if wischer.schritt(minf(dt, 0.1)):
		_stellen()
		os.fluss()
		if is_instance_valid(_fang):
			_fang.queue_redraw()                # die Knöpfe zum Ausblenden wandern mit
	if not anordnen or not _zug.get("los", false):
		return
	# Am Rand halten blättert
	var x: float = _zug.geist.position.x + _zug.geist.size.x / 2
	var y: float = _zug.geist.position.y + _zug.geist.size.y / 2
	var r := 1 if x > _flaeche.end.x - 46 else -1 if x < _flaeche.position.x + 46 else 0
	if r == 0 or not _flaeche.grow(60).has_point(Vector2(x, y)):
		_rand_seit = 0.0
		return
	_rand_seit += dt
	os._bewegt()
	if _rand_seit > 0.7:
		_rand_seit = -0.5
		blaettern(seite + r)
		_ziel = {}
		_fang.queue_redraw()
