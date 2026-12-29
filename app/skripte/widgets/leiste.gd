class_name WidgetLeiste
extends Control
## Widgets links auf der Startseite: Seiten mit 2 x 3 Feldern, wischen blättert, langes Drücken oder "Anpassen" bearbeitet.
## Die Auswahl liegt im Einst-Schlüssel "widgets" als Liste aus [Art, Größe]. Ein Monitor im Hochformat hat 2 x 2 Felder über den
## Symbolen und seine eigene Auswahl in "widgets_hoch".

signal bearbeiten(an: bool)

const ARTEN := {
	"uhr": {"name": "Uhr", "groessen": ["klein", "mittel", "gross"]},
	"wetter": {"name": "Wetter", "groessen": ["klein", "mittel"]},
	"musik": {"name": "Musik", "groessen": ["klein", "mittel", "gross"]},
	"finanzen": {"name": "Finanzen", "groessen": ["klein", "mittel", "gross"]},
	"kalender": {"name": "Kalender", "groessen": ["klein", "gross"]},
	"notiz": {"name": "Notiz", "groessen": ["klein", "mittel", "gross"]},
	"system": {"name": "System", "groessen": ["klein", "mittel"]},
	"agents": {"name": "Agents", "groessen": ["klein", "mittel"]},
	"schnell": {"name": "Schnellschalter", "groessen": ["klein", "mittel"]},
	"commits": {"name": "Commits", "groessen": ["mittel", "gross"]},
	"weltuhr": {"name": "Weltuhr", "groessen": ["mittel", "gross"]},
	"foto": {"name": "Foto", "groessen": ["klein", "mittel", "gross"]},
}
const FELD := Vector2i(2, 3)
const MASS := {"klein": Vector2i(1, 1), "mittel": Vector2i(2, 1), "gross": Vector2i(2, 2)}
const NAMEN := {"klein": "Klein", "mittel": "Mittel", "gross": "Groß"}
const LUECKE := 20.0
const FUSS := 72.0

var os: ChefOS
var felder := FELD
var schluessel := "widgets"
var seite := 0
var seiten := 1
var am_bearbeiten := false
var widgets: Array[WidgetBasis] = []
var _fenster := Control.new()
var wischer := Wischer.new()
var _band: Control
var _rad := 0
var _fuss: HBoxContainer
var _von := Vector2.ZERO
var _gedrueckt := false
var _lang: Timer


func _init(os_: ChefOS) -> void:
	os = os_
	if os.hochkant:
		felder.y = 2
		schluessel = "widgets_hoch"


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	gui_input.connect(_eingabe.bind(null))
	_fenster.clip_contents = true
	_fenster.mouse_filter = MOUSE_FILTER_PASS
	_fenster.position = Vector2(-8, -8)
	_fenster.size = Vector2(size.x + 16, size.y - FUSS + 8)
	add_child(_fenster)
	_fuss = UI.zeile(4)
	_fuss.position = Vector2(0, size.y - FUSS + 4)
	_fuss.custom_minimum_size = Vector2(size.x, 64)
	add_child(_fuss)
	_lang = Timer.new()
	_lang.one_shot = true
	_lang.wait_time = 0.65
	_lang.timeout.connect(func() -> void:
		if _gedrueckt and not am_bearbeiten:
			_gedrueckt = false
			setze_bearbeiten(true))
	add_child(_lang)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == schluessel:
			bauen())
	bauen()


## Nur gültige Einträge, auch wenn die Einstellungen von einer anderen Version stammen
static func plan(aus := "widgets") -> Array:
	var l := []
	for w: Variant in Einst.hole(aus):
		if w is Array and w.size() == 2 and ARTEN.has(w[0]):
			l.append([w[0], w[1] if w[1] in ARTEN[w[0]].groessen else ARTEN[w[0]].groessen[0]])
	return l


## Verteilt die Widgets der Reihe nach auf Seiten. Rückgabe je Widget: Seite und Feld.
static func verteilen(l: Array, raster := FELD) -> Array[Vector3i]:
	var erg: Array[Vector3i] = []
	var s := 0
	var belegt := {}
	for w: Array in l:
		var m: Vector2i = MASS[w[1]]
		var ort := _luecke(belegt, m, raster)
		if ort.x < 0:
			s += 1
			belegt = {}
			ort = Vector2i.ZERO
		for x in m.x:
			for y in m.y:
				belegt[ort + Vector2i(x, y)] = true
		erg.append(Vector3i(s, ort.x, ort.y))
	return erg


static func _luecke(belegt: Dictionary, m: Vector2i, raster: Vector2i) -> Vector2i:
	for y in raster.y - m.y + 1:
		for x in raster.x - m.x + 1:
			var frei := true
			for a in m.x:
				for b in m.y:
					frei = frei and not belegt.has(Vector2i(x + a, y + b))
			if frei:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _feld() -> Vector2:
	return Vector2((size.x + LUECKE) / felder.x, (size.y - FUSS - 8 + LUECKE) / felder.y)


static func neu(art_: String, groesse_: String, os_: ChefOS, probe_ := false) -> WidgetBasis:
	var w: WidgetBasis = load("res://skripte/widgets/%s.gd" % art_).new()
	w.art = art_
	w.groesse = groesse_
	w.os = os_
	w.probe = probe_
	w.clip_contents = true
	w.mouse_filter = MOUSE_FILTER_PASS
	w.flaeche(Color(0.03, 0.035, 0.05, 0.55))
	return w


func bauen() -> void:
	UI.leeren(_fenster)
	widgets.clear()
	var l := plan(schluessel)
	var orte := verteilen(l, felder)
	seiten = maxi(1, orte[-1].x + 1 if orte else 1)
	seite = clampi(seite, 0, seiten - 1)
	_band = Control.new()
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	wischer.einrichten(_schritt(), seiten, seite)
	_band.position = Vector2(8 - wischer.ort, 8)
	_fenster.add_child(_band)
	var f := _feld()
	for i in l.size():
		var w := neu(l[i][0], l[i][1], os)
		var m: Vector2i = MASS[l[i][1]]
		w.position = Vector2(orte[i].x * _schritt() + orte[i].y * f.x, orte[i].z * f.y)
		w.custom_minimum_size = Vector2(m.x * f.x - LUECKE, m.y * f.y - LUECKE)
		w.size = w.custom_minimum_size
		_band.add_child(w)
		w.bauen()
		w.gui_input.connect(_eingabe.bind(w))
		widgets.append(w)
		if am_bearbeiten:
			_griffe(w, i, l)
	if l.is_empty() and not am_bearbeiten:
		var t := UI.text("Keine Widgets.\nTippe auf Anpassen.", 28, 480, UI.LEISE)
		t.position = Vector2(20, 60)
		_band.add_child(t)
	_fusszeile()
	_sichtbarkeit()
	takt()


func _schritt() -> float:
	return size.x + 24


func _fusszeile() -> void:
	UI.leeren(_fuss)
	if seiten > 1:
		for s in seiten:
			var b := Button.new()
			b.focus_mode = FOCUS_NONE
			b.custom_minimum_size = Vector2(44, 64)
			for z in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(z, StyleBoxEmpty.new())
			b.draw.connect(func() -> void:
				var nah := clampf(1.0 - absf(wischer.stelle() - s), 0.0, 1.0)
				b.draw_circle(Vector2(22, 32), lerpf(7.0, 9.0, nah), Color(1, 1, 1, lerpf(0.35, 0.95, nah)), true, -1, true))
			b.pressed.connect(func() -> void: blaettern(s))
			_fuss.add_child(b)
	var d := Control.new()
	d.size_flags_horizontal = SIZE_EXPAND_FILL
	d.mouse_filter = MOUSE_FILTER_IGNORE
	_fuss.add_child(d)
	var k := UI.knopf("Fertig" if am_bearbeiten else "Anpassen", func() -> void: setze_bearbeiten(not am_bearbeiten), am_bearbeiten, 25)
	k.custom_minimum_size.y = 64
	_fuss.add_child(k)


func blaettern(s: int) -> void:
	_sichtbarkeit(true)
	wischer.federn(s)
	seite = wischer.seite
	os.fluss()
	takt()


func alle_zeigen() -> void:
	_sichtbarkeit(true)
	takt()


## Der Zeiger gehört jetzt dem Wischen: kein Tippen und kein langes Drücken mehr
func loslassen() -> void:
	_gedrueckt = false
	_lang.stop()


func _process(dt: float) -> void:
	if not wischer.schritt(minf(dt, 0.1)):
		return
	os.fluss()
	_band.position.x = 8 - wischer.ort
	for p: Node in _fuss.get_children():
		if p is Button and (p as Button).custom_minimum_size.x == 44.0:
			(p as Button).queue_redraw()
	if not wischer.in_bewegung():
		seite = wischer.seite
		_sichtbarkeit()
		takt()


## Widgets auf anderen Seiten sind ausgeblendet und fragen deshalb nichts ab
func _sichtbarkeit(alle := false) -> void:
	var l := plan(schluessel)
	var orte := verteilen(l, felder)
	for i in mini(widgets.size(), orte.size()):
		widgets[i].visible = alle or orte[i].x == seite


func takt() -> void:
	if not is_inside_tree() or not WidgetBasis.gesehen(self):
		return
	var s := int(Time.get_unix_time_from_system())
	for w in widgets:
		if w.is_visible_in_tree():
			w.takt(s)


# ------------------------------------------------------------------ Tippen, wischen, lange drücken
func _eingabe(e: InputEvent, w: WidgetBasis) -> void:
	if e is InputEventMouseMotion and _gedrueckt and e.global_position.distance_to(_von) > 30:
		_lang.stop()
	if not e is InputEventMouseButton:
		return
	var b: InputEventMouseButton = e
	if b.button_index == MOUSE_BUTTON_LEFT:
		if b.pressed:
			_von = b.global_position
			_gedrueckt = true
			_lang.start()
		elif _gedrueckt:
			_gedrueckt = false
			_lang.stop()
			var weg := b.global_position - _von
			if w and weg.length() < 40 and not am_bearbeiten:
				var z := w.oeffnet()
				if z:
					os.oeffnen(z[0], z[1] if z.size() > 1 else null)
		accept_event()
	elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		if Time.get_ticks_msec() - _rad > 260:
			_rad = Time.get_ticks_msec()
			blaettern(seite + (1 if b.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
		accept_event()


# ------------------------------------------------------------------ Bearbeiten
func setze_bearbeiten(an: bool) -> void:
	if an == am_bearbeiten:
		return
	am_bearbeiten = an
	os._bewegt()
	bauen()
	bearbeiten.emit(an)


func _setze(l: Array) -> void:
	Einst.setze(schluessel, l)


## Knöpfe über einem Widget: weg, nach vorn, nach hinten, Größe
func _griffe(w: WidgetBasis, i: int, l: Array) -> void:
	var g := Panel.new()
	g.add_theme_stylebox_override("panel", UI.box(Color(0.03, 0.035, 0.05, 0.80), 36, 0, Color(1, 1, 1, 0.3)))
	g.position = w.position
	g.size = w.size
	g.mouse_filter = MOUSE_FILTER_PASS
	g.gui_input.connect(_eingabe.bind(w))
	_band.add_child(g)
	var m := CenterContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	g.add_child(m)
	var r := GridContainer.new()
	r.columns = 2 if l[i][1] == "klein" else 4
	r.add_theme_constant_override("h_separation", 14)
	r.add_theme_constant_override("v_separation", 14)
	m.add_child(r)
	var tausch := func(wohin: int) -> void:
		var n := l.duplicate(true)
		var x: Array = n[i]
		n.remove_at(i)
		n.insert(wohin, x)
		_setze(n)
	var ga: Array = ARTEN[l[i][0]].groessen
	var knoepfe := [
		UI.symbol("zu", func() -> void:
			var n := l.duplicate(true)
			n.remove_at(i)
			_setze(n), 78, Color(UI.ROT, 0.75)),
		UI.symbol("zurueck", tausch.bind(i - 1), 78),
		UI.symbol("vor", tausch.bind(i + 1), 78),
		UI.symbol("groesse", func() -> void:
			var n := l.duplicate(true)
			n[i][1] = ga[(ga.find(l[i][1]) + 1) % ga.size()]
			_setze(n), 78, Color(UI.AKZENT, 0.8))]
	knoepfe[1].disabled = i == 0
	knoepfe[2].disabled = i == l.size() - 1
	knoepfe[3].disabled = ga.size() < 2
	for k: Button in knoepfe:
		if k.disabled:
			k.modulate.a = 0.3
		r.add_child(k)


## Auswahl neuer Widgets, liegt beim Bearbeiten über den App-Symbolen
func auswahl() -> Control:
	var k := UI.karte(36, Color(0.07, 0.078, 0.10, 0.97), 24 if os.hochkant else 40)
	var v := UI.spalte(20)
	k.add_child(v)
	v.add_child(UI.text("Widgets hinzufügen", 40, 700))
	var t := UI.text("Antippen fügt eins hinzu. %s kannst du verschieben, die Größe ändern und entfernen." % ("Oben" if os.hochkant else "Links"), 25, 440, UI.LEISE)
	if os.hochkant:
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10 if os.hochkant else 18)
	g.add_theme_constant_override("v_separation", 18)
	v.add_child(g)
	for a: String in ARTEN:
		var b := UI.knopf(ARTEN[a].name, func() -> void:
			var l := plan(schluessel)
			l.append([a, "mittel" if "mittel" in ARTEN[a].groessen else ARTEN[a].groessen[0]])
			seite = 99
			_setze(l), false, 29)
		b.icon = load("res://icons/w_%s.svg" % a)
		b.add_theme_constant_override("icon_max_width", 54)
		b.add_theme_constant_override("h_separation", 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(356, 108)
		if os.hochkant:
			b.custom_minimum_size.x = 236
			b.add_theme_font_size_override("font_size", 25)
			b.add_theme_constant_override("icon_max_width", 36)
			b.add_theme_constant_override("h_separation", 8)
		g.add_child(b)
	return k
