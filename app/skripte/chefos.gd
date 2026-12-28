class_name ChefOS
extends Control
## Das kleine Betriebssystem auf dem Chef-PC: Startbildschirm, Dock, Apps, Tastatur, Mitteilungen.

signal hinsetzen(wo: String)
signal beenden
signal neustart
signal app_gewechselt(id: String)

const APPS := [
	{"id": "steamlink", "name": "Steam Link", "icon": "steamlink", "farbe": Color(0.07, 0.24, 0.38)},
	{"id": "fenster", "name": "Fenster", "icon": "fenster", "farbe": Color(0.2, 0.23, 0.3)},
	{"id": "claude", "name": "Claude", "icon": "claude", "farbe": Color(0.75, 0.35, 0.2)},
	{"id": "ueberwachung", "name": "Überwachung", "icon": "ueberwachung", "farbe": Color(0.24, 0.28, 0.7)},
	{"id": "programme", "name": "Programme", "icon": "programme", "farbe": Color(0.15, 0.16, 0.2)},
	{"id": "desktop", "name": "Desktop", "icon": "desktop", "farbe": Color(0.1, 0.25, 0.5)},
	{"id": "youtube", "name": "YouTube TV", "icon": "youtube", "farbe": Color(0.5, 0.08, 0.1)},
	{"id": "spotify", "name": "Spotify", "icon": "spotify", "farbe": Color(0.08, 0.2, 0.15)},
	{"id": "fruitbasket", "name": "FruitBasket", "icon": "fruitbasket", "farbe": Color(0.8, 0.4, 0.2)},
	{"id": "finanzen", "name": "Finanzen", "icon": "finanzen", "farbe": Color(0.07, 0.38, 0.36)},
	{"id": "insight", "name": "Insight", "icon": "insight", "farbe": Color(0.2, 0.16, 0.45)},
	{"id": "github", "name": "GitHub", "icon": "github", "farbe": Color(0.13, 0.15, 0.2)},
	{"id": "aufgaben", "name": "Taskmanager", "icon": "aufgaben", "farbe": Color(0.1, 0.35, 0.3)},
	{"id": "dateien", "name": "Dateien", "icon": "dateien", "farbe": Color(0.13, 0.37, 0.8)},
	{"id": "notizen", "name": "Notizen", "icon": "notizen", "farbe": Color(0.8, 0.55, 0.1)},
	{"id": "fotos", "name": "Fotos", "icon": "fotos", "farbe": Color(0.08, 0.42, 0.5)},
	{"id": "malen", "name": "Malen", "icon": "malen", "farbe": Color(0.35, 0.2, 0.7)},
	{"id": "wetter", "name": "Wetter", "icon": "wetter", "farbe": Color(0.12, 0.38, 0.75)},
	{"id": "uhr", "name": "Uhr", "icon": "uhr", "farbe": Color(0.1, 0.11, 0.15)},
	{"id": "rechner", "name": "Rechner", "icon": "rechner", "farbe": Color(0.12, 0.13, 0.17)},
	{"id": "schlange", "name": "Neon-Schlange", "icon": "schlange", "farbe": Color(0.05, 0.42, 0.3)},
	{"id": "musik", "name": "Musik", "icon": "musik", "farbe": Color(0.8, 0.15, 0.3)},
	{"id": "licht", "name": "Licht", "icon": "licht", "farbe": Color(0.75, 0.25, 0.08)},
	{"id": "einstellungen", "name": "Einstellungen", "icon": "einstellungen", "farbe": Color(0.34, 0.37, 0.43)},
]
const DOCK := ["steamlink", "claude", "ueberwachung", "fruitbasket", "musik", "licht", "einstellungen"]
const JE_SEITE := 15
const PALETTEN := [
	[Color(0.035, 0.045, 0.095), Color(0.55, 0.20, 0.10), Color(0.10, 0.16, 0.38)],
	[Color(0.02, 0.05, 0.07), Color(0.03, 0.34, 0.33), Color(0.05, 0.13, 0.32)],
	[Color(0.045, 0.025, 0.08), Color(0.42, 0.10, 0.36), Color(0.13, 0.12, 0.44)],
	[Color(0.03, 0.03, 0.035), Color(0.16, 0.16, 0.18), Color(0.08, 0.085, 0.1)],
]

signal tastatur_gewuenscht(an: bool)

var nebenan := false            ## Monitor am Studio-Schreibtisch
var offen: AppBasis
var fenster := Fensterspiegel.new()
var _apps := {}
var _icons := {}
var _start: Control
var _seiten: Control
var _band: Control
var _punkte: HBoxContainer
var _seite := 0
var _seitenzahl := 1
var _wisch := 0.0
var _startet := false
var _ebene: Control
var _rueck: ColorRect
var _leiste: Control
var _balken: Button
var _tastatur: Tastatur
var _tast_an := false
var _uhr: Label
var _akku: Label
var _hinweise: VBoxContainer
var widgets: WidgetLeiste
var _widgetwahl: Control
var kennung := ""               ## welcher Monitor das ist, z. B. "chef", "studio2", "statistik3"; vor add_child setzen
var schlicht := false           ## für viele Monitore: ruhiger Hintergrund, Startseite erst beim Heimgehen, keine Mitteilungen des Teams
var _pfeil: Control
var _letzter_zeiger := 0
var _bewegt_bis := 0


func _ready() -> void:
	theme = UI.thema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var h := ColorRect.new()
	h.color = UI.GRUND.lightened(0.03)
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	if not schlicht:
		m.shader = load("res://shader/hintergrund.gdshader")
		h.material = m
		_faerben(m)
	add_child(h)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "hintergrund" and not schlicht:
			_faerben(m)
		elif n == "programme" and _start:
			_raster_bauen())
	add_child(fenster)
	if not schlicht:
		_startseite()
	_rueck = ColorRect.new()
	_rueck.color = UI.GRUND.darkened(0.3)
	_rueck.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_rueck.visible = false
	add_child(_rueck)
	_ebene = Control.new()
	_ebene.set_anchors_preset(PRESET_FULL_RECT)
	_ebene.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ebene)
	_statusleiste()
	_tastatur = Tastatur.new()
	_tastatur.position = Vector2(150, 1090)
	_tastatur.size = Vector2(1620, Tastatur.HOEHE)
	_tastatur.custom_minimum_size = _tastatur.size
	_tastatur.visible = false
	_tastatur.schliessen.connect(func() -> void:
		get_viewport().gui_release_focus()
		_tastatur_zeigen(false))
	add_child(_tastatur)
	_balken = Button.new()
	_balken.focus_mode = FOCUS_NONE
	_balken.size = Vector2(520, 44)
	_balken.position = Vector2(700, 1036)
	for z in ["normal", "hover", "pressed"]:
		_balken.add_theme_stylebox_override(z, StyleBoxEmpty.new())
	_balken.draw.connect(func() -> void:
		var hell := 1.0 if _balken.is_hovered() else 0.62
		_balken.draw_style_box(UI.box(Color(1, 1, 1, hell), 5), Rect2(120, 20, 280, 9)))
	_balken.pressed.connect(nach_hause)
	_balken.visible = false
	add_child(_balken)
	_hinweise = UI.spalte(12)
	_hinweise.position = Vector2(1300, 70)
	_hinweise.custom_minimum_size = Vector2(580, 0)
	_hinweise.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hinweise)
	if not schlicht:
		add_child(TeamMeldungen.new(self))
	get_viewport().gui_focus_changed.connect(_fokus)
	_pfeil = Control.new()
	_pfeil.mouse_filter = MOUSE_FILTER_IGNORE
	_pfeil.z_index = 100
	_pfeil.draw.connect(func() -> void:
		_pfeil.draw_circle(Vector2.ZERO, 11, Color(0, 0, 0, 0.35), true, -1, true)
		_pfeil.draw_circle(Vector2.ZERO, 8, Color.WHITE, true, -1, true))
	_pfeil.visible = false
	add_child(_pfeil)
	var t := Timer.new()
	t.wait_time = 1
	t.autostart = true
	t.timeout.connect(_sekunde)
	add_child(t)
	_sekunde()
	_start_app_oeffnen.call_deferred()


# ------------------------------------------------------------------ App beim Start
## Was dieser Monitor beim Start öffnet, als [App, Ziel]. Leer heißt Startseite. Liegt im Einst-Schlüssel "start_apps".
static func start_app(k: String) -> Array:
	var a: Variant = (Einst.hole("start_apps") as Dictionary).get(k)
	if a is Array and a.size() == 2:
		return a if a[0] else []
	if k.begins_with("statistik"):               # der Statistikraum zeigt von Anfang an etwas
		var l := ziele("insight").map(func(z: Array) -> Array: return ["insight", z[0]])
		l.append_array([["github", "commits"], ["ueberwachung", ""]])
		return l[posmod(int(k.trim_prefix("statistik")) - 1, l.size())]
	return []


static func setze_start_app(k: String, app: String, ziel := "") -> void:
	var d: Dictionary = (Einst.hole("start_apps") as Dictionary).duplicate()
	d[k] = [app, ziel]
	Einst.setze("start_apps", d)


## Ansichten, die eine App direkt öffnen kann: [[Ziel, Name], …], aus ihrer Konstante ZIELE
static func ziele(app: String) -> Array:
	var p := "res://skripte/apps/%s.gd" % app
	return (load(p) as GDScript).get_script_constant_map().get("ZIELE", []) if ResourceLoader.exists(p) else []


## Name des Monitors für die Einstellungen
static func monitorname(k: String) -> String:
	var nr := k.lstrip("abcdefghijklmnopqrstuvwxyz_-")
	if k == "chef2":
		return "Zweites Chefbüro"
	return {"chef": "Chef-PC", "studio": "Studio-Monitor %s" % nr, "schwebend": "Schwebendes Chef-OS", "wald": "Platz im Wald", "medi": "Projektor im Meditationsraum", "kammer": "Gaming-Kammer", "statistik": "Statistikraum, Monitor %s" % nr}.get(k.trim_suffix(nr), k.capitalize() if k else "Dieser Monitor")


func _start_app_oeffnen() -> void:
	var a := start_app(kennung)
	if a and info(a[0]) and offen == null:
		oeffnen(a[0], a[1] if a[1] else null)
	elif _start == null and offen == null:
		_startseite()


func _faerben(m: ShaderMaterial) -> void:
	var p: Array = PALETTEN[clampi(Einst.hole("hintergrund"), 0, PALETTEN.size() - 1)]
	for i in 3:
		m.set_shader_parameter("c%d" % i, p[i])


func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_letzter_zeiger = Time.get_ticks_msec()
		_pfeil.visible = true
		_pfeil.position = e.position
	elif e is InputEventKey and e.pressed and not e.has_meta("schirm"):
		if _tast_an and e.keycode != KEY_ESCAPE:
			_tastatur_zeigen(false)          # echte Tastatur im Einsatz
		if e.keycode == KEY_ESCAPE and offen and not (offen.info.id in ["steamlink", "fenster"] and fenster.laeuft()):
			nach_hause()
			accept_event()


func _process(_dt: float) -> void:
	if _pfeil.visible and Time.get_ticks_msec() - _letzter_zeiger > 2500:
		_pfeil.visible = false
		if offen and offen.rate < 1.0:       # steht das Bild sonst still, muss der Zeiger noch verschwinden
			_bewegt(60)


## Gewünschte Bilder pro Sekunde ohne Eingaben: ruhige Flächen kosten so fast nichts
func bildrate() -> float:
	if Time.get_ticks_msec() < _bewegt_bis:
		return 60.0
	return offen.rate if offen else 3.0 if nebenan else 8.0


func _bewegt(ms := 450) -> void:
	_bewegt_bis = maxi(_bewegt_bis, Time.get_ticks_msec() + ms)


# ------------------------------------------------------------------ Startseite
func _startseite() -> void:
	_start = Control.new()
	_start.set_anchors_preset(PRESET_FULL_RECT)
	_start.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_start)
	if _rueck:
		move_child(_start, _rueck.get_index())    # später gebaut: trotzdem unter den Apps
	widgets = WidgetLeiste.new(self)
	widgets.position = Vector2(96, 96)
	widgets.size = Vector2(500, 760)
	widgets.bearbeiten.connect(_widgets_bearbeiten)
	_start.add_child(widgets)
	# App-Seiten rechts
	_seiten = Control.new()
	_seiten.position = Vector2(670, 100)
	_seiten.size = Vector2(1200, 700)
	_seiten.clip_contents = true
	_seiten.gui_input.connect(_wischen)
	_start.add_child(_seiten)
	_punkte = UI.zeile(16)
	_punkte.position = Vector2(670, 804)
	_punkte.custom_minimum_size = Vector2(1200, 30)
	_punkte.alignment = BoxContainer.ALIGNMENT_CENTER
	_start.add_child(_punkte)
	_raster_bauen()
	# Dock
	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.13), 48, 20))
	var z := UI.zeile(30)
	dock.add_child(z)
	for d in DOCK:
		z.add_child(_appknopf(info(d), 128, false))
	dock.position = Vector2(1920 / 2.0 - (128 * DOCK.size() + 30 * (DOCK.size() - 1) + 40) / 2.0, 862)
	_start.add_child(dock)


## Eigene Apps und hinzugefügte Linux-Programme, verteilt auf Seiten
func _raster_bauen() -> void:
	UI.leeren(_seiten)
	UI.leeren(_punkte)
	var alle := []
	for a: Dictionary in APPS:
		if a.id not in DOCK:
			alle.append(_appknopf(a, 150, true))
	for p: Dictionary in Programme.auf_startseite():
		alle.append(_programmknopf(p, 150))
	_seitenzahl = maxi(1, ceili(alle.size() / float(JE_SEITE)))
	_seite = clampi(_seite, 0, _seitenzahl - 1)
	_band = Control.new()
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	_band.position.x = -_seite * 1200.0
	_seiten.add_child(_band)
	for s in _seitenzahl:
		var g := GridContainer.new()
		g.columns = 5
		g.position = Vector2(s * 1200 + 20, 14)
		g.mouse_filter = MOUSE_FILTER_IGNORE
		g.add_theme_constant_override("h_separation", 56)
		g.add_theme_constant_override("v_separation", 26)
		_band.add_child(g)
		for k: Control in alle.slice(s * JE_SEITE, (s + 1) * JE_SEITE):
			g.add_child(k)
		if _seitenzahl > 1:
			var b := Button.new()
			b.focus_mode = FOCUS_NONE
			b.custom_minimum_size = Vector2(34, 34)
			for z in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(z, StyleBoxEmpty.new())
			b.draw.connect(func() -> void: b.draw_circle(Vector2(17, 17), 8, Color(1, 1, 1, 0.95 if s == _seite else 0.35), true, -1, true))
			b.pressed.connect(func() -> void: blaettern(s))
			_punkte.add_child(b)


func blaettern(s: int) -> void:
	_seite = clampi(s, 0, _seitenzahl - 1)
	_bewegt()
	create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_property(_band, "position:x", -_seite * 1200.0, 0.3)
	for p: Control in _punkte.get_children():
		p.queue_redraw()


func _wischen(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_wisch = e.position.x
			elif absf(e.position.x - _wisch) > 90:
				blaettern(_seite + (1 if e.position.x < _wisch else -1))
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			blaettern(_seite + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))


## Symbol eines Linux-Programms. Kurz tippen öffnet es, halten zeigt die Auswahl.
func _programmknopf(p: Dictionary, d: int) -> Control:
	var v := _appknopf({"id": "linux:" + String(p.id), "name": p.name, "icon": "fenster"}, d, true)
	var b: TextureButton = v.get_child(0)
	b.texture_normal = Programme.bild(p.symbol)
	for c: Dictionary in b.pressed.get_connections():
		b.pressed.disconnect(c.callable)
	var seit := [0]
	b.button_down.connect(func() -> void: seit[0] = Time.get_ticks_msec())
	b.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - seit[0] > 550:
			_programmwahl(p)
		else:
			programm(p, false))
	return v


func _programmwahl(p: Dictionary) -> void:
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.6)
	g.set_anchors_preset(PRESET_FULL_RECT)
	var m := CenterContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	g.add_child(m)
	var k := UI.karte(36, Color(0.13, 0.14, 0.18), 40)
	k.custom_minimum_size.x = 640
	m.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	v.add_child(UI.text(p.name, 38, 700))
	for a: Array in [["Auf diesem Monitor öffnen", programm.bind(p, false)], ["Im Raum schweben lassen", programm.bind(p, true)], ["Von der Startseite entfernen", Programme.entfernen.bind(p.id)], ["Abbrechen", Callable()]]:
		v.add_child(UI.knopf(a[0], func() -> void:
			g.queue_free()
			if a[1].is_valid():
				a[1].call(), false, 30))
	add_child(g)


## Startet ein Linux-Programm und zeigt es hier oder schwebend
func programm(p: Dictionary, schwebend: bool) -> void:
	if _startet:
		return
	_startet = true
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.72)
	g.set_anchors_preset(PRESET_FULL_RECT)
	var m := CenterContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	g.add_child(m)
	var v := UI.spalte(20)
	v.custom_minimum_size.x = 900
	m.add_child(v)
	var i := UI.bildflaeche(Programme.bild(p.symbol))
	i.custom_minimum_size = Vector2(130, 130)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.add_child(i)
	var t := UI.text("%s startet …" % p.name, 42, 700)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var u := UI.text("", 27, 450, UI.LEISE)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(u)
	var z := UI.zeile(16)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(z)
	z.add_child(UI.knopf("Abbrechen", Programme.abbrechen, false, 28))
	add_child(g)
	var seit := Time.get_ticks_msec()
	var takt := Timer.new()
	takt.wait_time = 0.5
	takt.autostart = true
	takt.timeout.connect(func() -> void:
		_bewegt(700)
		u.text = "%s · %d Sekunden" % [Programme.schritt, (Time.get_ticks_msec() - seit) / 1000])
	g.add_child(takt)
	var f: Dictionary = await Programme.starten(p)
	_startet = false
	takt.queue_free()
	if f.is_empty() and Programme.fehler:
		t.text = "%s zeigt kein Fenster" % p.name
		u.text = "Vielleicht läuft es schon in einem anderen Tab: Sieh in der App Fenster nach. Die letzten Meldungen beim Start:"
		var k := UI.karte(22, Color(1, 1, 1, 0.07), 20)
		var l := UI.text(Programme.fehler.left(1200), 21, 430, Color(1, 0.8, 0.65))
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.custom_minimum_size.x = 860
		k.add_child(l)
		v.add_child(k)
		v.move_child(k, 3)
		UI.leeren(z)
		z.add_child(UI.knopf("Schließen", g.queue_free, true, 28))
		z.add_child(UI.knopf("Nochmal", func() -> void:
			g.queue_free()
			programm(p, schwebend), false, 28))
		z.add_child(UI.knopf("Fenster ansehen", func() -> void:
			g.queue_free()
			oeffnen("fenster"), false, 28))
		return
	g.queue_free()
	if f.is_empty():
		return
	if schwebend:
		Programme.schweben_gewuenscht.emit(f, p)
	else:
		oeffnen("fenster", f)
		Steuerung.jetzt.wie_immer(fenster, p)


func info(id: String) -> Dictionary:
	for a in APPS:
		if a.id == id:
			return a
	return {}


## Beim Anpassen liegt die Auswahl der Widgets über den App-Symbolen
func _widgets_bearbeiten(an: bool) -> void:
	_seiten.visible = not an
	_punkte.visible = not an
	if is_instance_valid(_widgetwahl):
		_widgetwahl.queue_free()
	if an:
		_widgetwahl = widgets.auswahl()
		_widgetwahl.position = Vector2(670, 96)
		_widgetwahl.custom_minimum_size = Vector2(1180, 0)
		_start.add_child(_widgetwahl)


func _appknopf(a: Dictionary, d: int, mit_name: bool) -> Control:
	var v := UI.spalte(10)
	var b := TextureButton.new()
	b.texture_normal = load("res://icons/%s.svg" % a.icon)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.custom_minimum_size = Vector2(d, d)
	b.focus_mode = FOCUS_NONE
	b.pivot_offset = Vector2(d, d) / 2
	b.mouse_entered.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE * 1.05, 0.1))
	b.mouse_exited.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1))
	b.button_down.connect(func() -> void: b.modulate = Color(0.72, 0.72, 0.72))
	b.button_up.connect(func() -> void: b.modulate = Color.WHITE)
	b.pressed.connect(func() -> void: oeffnen(a.id))
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	_icons[a.id] = b
	v.add_child(b)
	if mit_name:
		var l := UI.text(a.name, 25, 560)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(d + 24, 0)
		v.add_child(l)
	return v


const MONATE := ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]


func _statusleiste() -> void:
	_leiste = Control.new()
	_leiste.set_anchors_preset(PRESET_TOP_WIDE)
	_leiste.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_leiste)
	_uhr = UI.text("", 27, 650)
	_uhr.position = Vector2(56, 18)
	_leiste.add_child(_uhr)
	var r := UI.zeile(14)
	r.position = Vector2(1690, 18)
	r.custom_minimum_size = Vector2(174, 0)
	r.alignment = BoxContainer.ALIGNMENT_END
	for s in ["wlan", "akku"]:
		var i := UI.bildflaeche(load("res://icons/z_%s.svg" % s))
		i.custom_minimum_size = Vector2(34, 34)
		if s == "akku":
			_akku = UI.text("", 24, 600)
			r.add_child(i)
			r.add_child(_akku)
		else:
			r.add_child(i)
	_leiste.add_child(r)


static func akku() -> int:
	var d := DirAccess.open("/sys/class/power_supply")
	if d:
		for n in d.get_directories():
			var p := "/sys/class/power_supply/%s/" % n
			if FileAccess.get_file_as_string(p + "type").strip_edges() == "Battery" and FileAccess.file_exists(p + "capacity"):
				return int(FileAccess.get_file_as_string(p + "capacity"))
	return -1


func _sekunde() -> void:
	var t := Time.get_datetime_dict_from_system()
	var alt := _uhr.text
	_uhr.text = "%02d:%02d" % [t.hour, t.minute]
	if widgets:
		widgets.takt()
	if t.second % 20 == 0 or _akku.text.is_empty():
		var a := akku()
		_akku.text = "%d %%" % a if a >= 0 else "Netz"
	if alt != _uhr.text and _leiste.visible and offen and offen.rate < 1.0:
		_bewegt(60)


# ------------------------------------------------------------------ Apps
func oeffnen(id: String, ziel: Variant = null) -> void:
	_bewegt()
	if offen and offen.info.id == id:
		offen.gezeigt(ziel)
		return
	if offen:
		_schliessen(false)
	if widgets:
		widgets.setze_bearbeiten(false)
	if not _apps.has(id):
		var a: AppBasis = load("res://skripte/apps/%s.gd" % id).new()
		a.os = self
		a.info = info(id)
		a.set_anchors_preset(PRESET_FULL_RECT)
		var rahmen := PanelContainer.new()
		rahmen.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		rahmen.set_anchors_preset(PRESET_FULL_RECT)
		rahmen.clip_contents = true
		var g := Panel.new()
		g.add_theme_stylebox_override("panel", UI.box(UI.GRUND, 0))
		rahmen.add_child(g)
		rahmen.add_child(a)
		_ebene.add_child(rahmen)
		_apps[id] = a
		a.bauen()
	offen = _apps[id]
	var r: Control = offen.get_parent()
	r.visible = true
	_ebene.move_child(r, -1)
	_balken.visible = true
	if _start == null:                       # schlichter Monitor ohne Startseite: ohne Umweg zeigen
		r.scale = Vector2.ONE
		r.modulate.a = 1.0
		_rueck.visible = true
		offen.gezeigt(ziel)
		app_gewechselt.emit(id)
		return
	var k: Control = _icons[id]
	var mitte := k.global_position + k.size / 2
	r.pivot_offset = mitte
	r.scale = Vector2.ONE * 0.12
	r.modulate.a = 0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "scale", Vector2.ONE, 0.32)
	tw.tween_property(r, "modulate:a", 1.0, 0.14)
	tw.tween_property(_start, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		_start.visible = offen == null
		_rueck.visible = offen != null)
	offen.gezeigt(ziel)
	app_gewechselt.emit(id)


func nach_hause() -> void:
	if _start == null:
		_startseite()
	if offen:
		_schliessen(true)
		app_gewechselt.emit("")


func _schliessen(animiert: bool) -> void:
	_bewegt()
	var a := offen
	offen = null
	get_viewport().gui_release_focus()
	_tastatur_zeigen(false)
	a.verborgen()
	leiste_zeigen(true)
	var r: Control = a.get_parent()
	if not animiert:
		r.visible = false
		return
	_balken.visible = false
	_rueck.visible = false
	_start.visible = true
	var k: Control = _icons[a.info.id]
	r.pivot_offset = k.global_position + k.size / 2
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "scale", Vector2.ONE * 0.1, 0.28)
	tw.tween_property(r, "modulate:a", 0.0, 0.2)
	tw.tween_property(_start, "modulate:a", 1.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		if offen != a:
			r.visible = false)


func leiste_zeigen(an: bool) -> void:
	_leiste.visible = an
	_balken.visible = an and offen != null


# ------------------------------------------------------------------ Tastatur
func _fokus(k: Control) -> void:
	var feld: bool = (k is LineEdit and k.editable) or (k is TextEdit and k.editable)
	_tastatur_zeigen(feld and Time.get_ticks_msec() - _letzter_zeiger < 1500)


static func schwebende_tastatur() -> bool:
	return Einst.hole("tastatur_art") == "schwebend" and SchwebeTastatur.jetzt != null and SchwebeTastatur.jetzt.spieler.vr


func _tastatur_zeigen(an: bool) -> void:
	if schwebende_tastatur():
		tastatur_gewuenscht.emit(an)
		return
	if an == _tast_an:
		return
	_tast_an = an
	_bewegt()
	_tastatur.visible = true
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(_tastatur, "position:y", 1080.0 - Tastatur.HOEHE - 48 if an else 1090.0, 0.25)
	tw.tween_property(_ebene, "offset_bottom", -float(Tastatur.HOEHE + 40) if an else 0.0, 0.25)
	if not an:
		tw.chain().tween_callback(func() -> void: _tastatur.visible = _tast_an)


# ------------------------------------------------------------------ Mitteilungen
func hinweis(titel: String, inhalt: String, aktion := "", tun := Callable(), dauer := 6.0) -> void:
	_bewegt()
	var k := UI.karte(24, Color(0.13, 0.14, 0.18, 0.97), 30)
	k.custom_minimum_size = Vector2(580, 0)
	var z := UI.zeile(20)
	var v := UI.spalte(2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(UI.text(titel, 28, 680))
	var t := UI.text(inhalt, 24, 420, UI.LEISE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	z.add_child(v)
	k.add_child(z)
	var weg := func() -> void:
		if is_instance_valid(k):
			var tw := k.create_tween()
			tw.tween_property(k, "modulate:a", 0.0, 0.2)
			tw.tween_callback(k.queue_free)
	if aktion:
		z.add_child(UI.knopf(aktion, func() -> void:
			tun.call()
			weg.call(), true, 24))
	k.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			weg.call())
	# Höchstens drei auf einmal, sonst verdecken sie die Bedienung. Bleibende Fragen des Teams zählen nicht.
	k.set_meta("kurz", true)
	var da := _hinweise.get_children().filter(func(x: Node) -> bool: return x.has_meta("kurz"))
	for x: Node in da.slice(0, maxi(0, da.size() - 2)):
		_hinweise.remove_child(x)
		x.queue_free()
	_hinweise.add_child(k)
	k.modulate.a = 0
	k.create_tween().tween_property(k, "modulate:a", 1.0, 0.2)
	var frist := k.create_tween()               # endet mit der Karte, falls sie vorher weggetippt wird
	frist.tween_interval(dauer)
	frist.tween_callback(weg)
