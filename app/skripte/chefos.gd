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
	{"id": "chatgpt", "name": "ChatGPT", "icon": "chatgpt", "farbe": Color(0.06, 0.4, 0.33)},
	{"id": "claude", "name": "Claude", "icon": "claude", "farbe": Color(0.75, 0.35, 0.2)},
	{"id": "ueberwachung", "name": "Überwachung", "icon": "ueberwachung", "farbe": Color(0.24, 0.28, 0.7)},
	{"id": "programme", "name": "Programme", "icon": "programme", "farbe": Color(0.15, 0.16, 0.2)},
	{"id": "desktop", "name": "Desktop", "icon": "desktop", "farbe": Color(0.1, 0.25, 0.5)},
	{"id": "youtube", "name": "YouTube TV", "icon": "youtube", "farbe": Color(0.5, 0.08, 0.1)},
	{"id": "spotify", "name": "Spotify", "icon": "spotify", "farbe": Color(0.08, 0.2, 0.15)},
	{"id": "fruitbasket", "name": "FruitBasket", "icon": "fruitbasket", "farbe": Color(0.8, 0.4, 0.2)},
	{"id": "finanzen", "name": "Finanzen", "icon": "finanzen", "farbe": Color(0.07, 0.38, 0.36)},
	{"id": "insight", "name": "Insight", "icon": "insight", "farbe": Color(0.2, 0.16, 0.45)},
	{"id": "testraum", "name": "Testraum", "icon": "testraum", "farbe": Color(0.05, 0.3, 0.34)},
	{"id": "kino", "name": "Kino", "icon": "kino", "farbe": Color(0.42, 0.07, 0.1)},
	{"id": "modelle", "name": "Modelle", "icon": "modelle", "farbe": Color(0.06, 0.26, 0.42)},
	{"id": "github", "name": "GitHub", "icon": "github", "farbe": Color(0.13, 0.15, 0.2)},
	{"id": "aufgaben", "name": "Taskmanager", "icon": "aufgaben", "farbe": Color(0.1, 0.35, 0.3)},
	{"id": "dateien", "name": "Dateien", "icon": "dateien", "farbe": Color(0.13, 0.37, 0.8)},
	{"id": "notizen", "name": "Notizen", "icon": "notizen", "farbe": Color(0.8, 0.55, 0.1)},
	{"id": "fotos", "name": "Fotos", "icon": "fotos", "farbe": Color(0.08, 0.42, 0.5)},
	{"id": "poster", "name": "Poster", "icon": "poster", "farbe": Color(0.55, 0.16, 0.36)},
	{"id": "malen", "name": "Malen", "icon": "malen", "farbe": Color(0.35, 0.2, 0.7)},
	{"id": "wetter", "name": "Wetter", "icon": "wetter", "farbe": Color(0.12, 0.38, 0.75)},
	{"id": "uhr", "name": "Uhr", "icon": "uhr", "farbe": Color(0.1, 0.11, 0.15)},
	{"id": "rechner", "name": "Rechner", "icon": "rechner", "farbe": Color(0.12, 0.13, 0.17)},
	{"id": "schlange", "name": "Neon-Schlange", "icon": "schlange", "farbe": Color(0.05, 0.42, 0.3)},
	{"id": "musik", "name": "Musik", "icon": "musik", "farbe": Color(0.8, 0.15, 0.3)},
	{"id": "licht", "name": "Licht", "icon": "licht", "farbe": Color(0.75, 0.25, 0.08)},
	{"id": "einstellungen", "name": "Einstellungen", "icon": "einstellungen", "farbe": Color(0.34, 0.37, 0.43)},
]
## Die Bildschirme im Apartment haben ihre eigenen Bilder
const TAPETEN := {"wohnen": "apartment_see", "atelier07": "apartment_nacht"}
## Monitore, die hochkant stehen. Startseite, Leiste und Tastatur ordnen sich dort neu, Apps stellen ihre Spalten untereinander
## (AppBasis.paar) und werden verkleinert, bis sie in die Breite passen.
const HOCHKANT := ["hochkant07"]
const APP_BREITE := {"programme": 1240.0, "insight": 1500.0, "webapp": 1320.0, "spotify": 1320.0, "chatgpt": 1320.0, "aufgaben": 1240.0}     ## Mindestbreite in Punkten
const APP_BREITE_SONST := 1080.0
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
var _start: Startseite
var _startet := false
var _ebene: Control
var _rueck: ColorRect
var _leiste: Control
var _balken: Button
var _tastatur: Tastatur
var _tast_an := false
var _uhr: Label
var _netz := {}                 ## Name -> Symbol in der Statusleiste
var _hinweise: VBoxContainer
var widgets: WidgetLeiste
var breit := 1920.0             ## Breite der Oberfläche; der gebogene Monitor im Apartment ist breiter als 16:9
var tief := 1080.0              ## Höhe der Oberfläche
var hochkant := false
var _tast_hoch := float(Tastatur.HOEHE)
var kennung := ""               ## welcher Monitor das ist, z. B. "chef", "studio2", "statistik3"; vor add_child setzen
var schlicht := false           ## für viele Monitore: ruhiger Hintergrund, Startseite erst beim Heimgehen, keine Mitteilungen des Teams
var _pfeil: Control
var _letzter_zeiger := 0
var _bewegt_bis := 0
var _fluss_bis := 0
var _hoch := {}                 ## Wischen am unteren Balken: {"von", "zeit", "spur", "los"}


func _ready() -> void:
	var g := get_viewport_rect().size
	hochkant = kennung in HOCHKANT
	breit = g.x if hochkant else maxf(1920.0, g.x)
	tief = g.y if hochkant else 1080.0
	UI.farbe(Einst.hole("os_farbe"))
	theme = UI.thema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var h := ColorRect.new()
	h.color = UI.GRUND.lightened(0.03)
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	if TAPETEN.has(kennung):
		var t := TextureRect.new()
		t.texture = load("res://assets/%s.jpg" % TAPETEN[kennung])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.set_anchors_preset(PRESET_FULL_RECT)
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.modulate = Color(0.68, 0.68, 0.72)       # damit die Namen unter den Symbolen lesbar bleiben
		h.add_child(t)
	elif hochkant:                             # die Farben, die dieser Monitor im Originalmodell hat
		var t := TextureRect.new()
		var v := GradientTexture2D.new()
		v.gradient = Gradient.new()
		v.gradient.offsets = [0.0, 1.0]
		v.gradient.colors = [Color8(16, 18, 49), Color8(57, 40, 116)]
		v.fill_to = Vector2(0, 1)
		v.width = 4
		v.height = 512
		t.texture = v
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.set_anchors_preset(PRESET_FULL_RECT)
		t.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(t)
	elif not schlicht:
		m.shader = load("res://shader/hintergrund.gdshader")
		h.material = m
		_faerben(m)
	add_child(h)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "hintergrund" and m.shader:
			_faerben(m)
		elif n == "os_farbe":
			UI.farbe(Einst.hole("os_farbe")))
	add_child(fenster)
	if not schlicht:
		_startseite()
	_rueck = ColorRect.new()
	_rueck.color = UI.GRUND.darkened(0.3)
	_rueck.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_rueck.visible = false
	_rueck.visibility_changed.connect(func() -> void: h.visible = not _rueck.visible)      # verdeckt: nicht bei jedem Videobild mitrechnen
	add_child(_rueck)
	_ebene = Control.new()
	_ebene.set_anchors_preset(PRESET_FULL_RECT)
	_ebene.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ebene)
	_statusleiste()
	_tastatur = Tastatur.new()
	_tastatur.size = Vector2(1620, Tastatur.HOEHE)
	if hochkant:                               # höhere Tasten, dafür im Ganzen verkleinert
		_tastatur.size.y = 700
		_tastatur.scale = Vector2.ONE * (breit - 28.0) / 1620.0
		_tast_hoch = 700.0 * _tastatur.scale.y
	_tastatur.position = Vector2(breit / 2 - 810 * _tastatur.scale.x, tief + 10)
	_tastatur.custom_minimum_size = _tastatur.size
	_tastatur.visible = false
	_tastatur.schliessen.connect(func() -> void:
		get_viewport().gui_release_focus()
		_tastatur_zeigen(false))
	add_child(_tastatur)
	_balken = Button.new()
	_balken.focus_mode = FOCUS_NONE
	_balken.size = Vector2(520, 44)
	_balken.position = Vector2(breit / 2 - 260, tief - 44)
	for z in ["normal", "hover", "pressed"]:
		_balken.add_theme_stylebox_override(z, StyleBoxEmpty.new())
	_balken.draw.connect(func() -> void:
		var hell := 1.0 if _balken.is_hovered() else 0.62
		_balken.draw_style_box(UI.box(Color(1, 1, 1, hell), 5), Rect2(120, 20, 280, 9)))
	_balken.pressed.connect(nach_hause)
	_balken.gui_input.connect(_balken_ziehen)
	_balken.visible = false
	add_child(_balken)
	_hinweise = UI.spalte(12)
	_hinweise.position = Vector2(breit - 620, 70) if not hochkant else Vector2(breit / 2 - 290, 70)
	_hinweise.custom_minimum_size = Vector2(580, 0)
	_hinweise.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hinweise)
	if not schlicht:
		add_child(TeamMeldungen.new(self))
	if kennung == "chef":
		Testraum.neue_fassung.connect(func(e: Dictionary, was: String) -> void:
			hinweis("Neue Fassung zum Testen", "%s: %s" % [e.name, was], "Ansehen", func() -> void: oeffnen("testraum", e.kennung), 14.0))
		Galerie.neues_modell.connect(func(e: Dictionary) -> void:
			hinweis("3D-Modell fertig" if e.stand == "fertig" else "Neues 3D-Modell, noch in Arbeit", String(e.titel), "Ansehen", func() -> void: Galerie.vor_ort(e), 20.0))
		Kino.neuer_film.connect(func(e: Dictionary) -> void:
			hinweis("Der Film ist fertig" if e.stand == "fertig" else "Ein Zwischenstand liegt im Kino", String(e.titel), "Ins Kino", func() -> void: Kino.im_saal(e), 20.0))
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
	if k in ["test1", "test2"]:                  # im Container die Auswahl, an der Werkbank das Protokoll
		return ["testraum", "spiele" if k == "test1" else "protokoll"]
	if k == "schnitt1":
		return ["kino", "programm"]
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
	return {"wohnen": "Fernseher im Atelier 07", "atelier": "PC im Atelier %s" % nr, "hochkant": "Hochkant-Monitor im Atelier %s" % nr, "chef": "Chef-PC", "studio": "Studio-Monitor %s" % nr, "schwebend": "Schwebendes Chef-OS", "wald": "Platz im Wald", "medi": "Projektor im Meditationsraum", "kammer": "Gaming-Kammer", "test": "Testraum, Schirm %s" % nr, "schnitt": "Schnittplatz im Animationsstudio", "statistik": "Statistikraum, Monitor %s" % nr}.get(k.trim_suffix(nr), k.capitalize() if k else "Dieser Monitor")


func _start_app_oeffnen() -> void:
	var a := [] if Waechter.sicher else start_app(kennung)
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
		if e.keycode == KEY_ESCAPE and offen and not (offen.info.id in ["steamlink", "fenster", "spotify", "chatgpt", "webapp"] and fenster.laeuft()):
			nach_hause()
			accept_event()


func _process(_dt: float) -> void:
	if _pfeil.visible and Time.get_ticks_msec() - _letzter_zeiger > 2500:
		_pfeil.visible = false
		if offen and offen.rate < 1.0:       # steht das Bild sonst still, muss der Zeiger noch verschwinden
			_bewegt(60)


## Gewünschte Bilder pro Sekunde ohne Eingaben: ruhige Flächen kosten so fast nichts
func bildrate() -> float:
	if Time.get_ticks_msec() < _fluss_bis:
		return Schirm.FLUSS
	if Time.get_ticks_msec() < _bewegt_bis:
		return 60.0
	return offen.rate if offen else 3.0 if nebenan else 8.0


## Das Bild eines Programms, wenn es gerade allein zu sehen ist: ohne Leiste, Mitteilung, Tastatur oder Übergang darüber
func direkt() -> Texture2D:
	if offen == null or not fenster.laeuft() or fenster.textur.get_width() < 8:
		return null
	var b: Betrachter
	for f in fenster.flaechen:
		if f is Betrachter and is_instance_valid(f) and f.is_visible_in_tree():
			b = f
	if b == null or not b.allein() or _rahmen(offen).scale != Vector2.ONE or _rahmen(offen).modulate.a < 1.0:
		return null
	for i in range(_ebene.get_index() + 1, get_child_count()):
		var k := get_child(i) as Control
		if k and k.visible and k != _pfeil and (k != _hinweise or k.get_child_count() > 0):
			return null
	for k in get_viewport().get_children():
		if k is Window and k.visible or k is Control and k != self and k.visible:       # Menü zum Rechtsklick und Ähnliches
			return null
	return fenster.textur


func _bewegt(ms := 450) -> void:
	_bewegt_bis = maxi(_bewegt_bis, Time.get_ticks_msec() + ms)


## Eine Bewegung läuft: so lange wird für jedes Bild der Brille neu gezeichnet
func fluss(ms := 120) -> void:
	_fluss_bis = maxi(_fluss_bis, Time.get_ticks_msec() + ms)


# ------------------------------------------------------------------ Startseite
func _startseite() -> void:
	_start = Startseite.new(self)
	add_child(_start)
	if _rueck:
		move_child(_start, _rueck.get_index())    # später gebaut: trotzdem unter den Apps


## Startet ein Linux-Programm und zeigt es hier oder schwebend
func programm(p: Dictionary, schwebend: bool) -> void:
	if (p.get("web") or p.get("id") == "youtube") and not schwebend:
		webapp(p)
		return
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
	var auftrag := {}
	z.add_child(UI.knopf("Abbrechen", func() -> void: auftrag.abbruch = true, false, 28))
	add_child(g)
	var seit := Time.get_ticks_msec()
	var takt := Timer.new()
	takt.wait_time = 0.5
	takt.autostart = true
	takt.timeout.connect(func() -> void:
		_bewegt(700)
		u.text = "%s · %d Sekunden" % [auftrag.schritt, (Time.get_ticks_msec() - seit) / 1000])
	g.add_child(takt)
	var f: Dictionary = await Programme.starten(p, "", auftrag)
	_startet = false
	takt.queue_free()
	if f.is_empty() and auftrag.fehler:
		t.text = "%s zeigt kein Fenster" % p.name
		u.text = "Prüfe die offenen Fenster oder versuche es erneut."
		var k := UI.karte(22, Color(1, 1, 1, 0.07), 20)
		var l := UI.text(auftrag.fehler.left(1200), 21, 430, Color(1, 0.8, 0.65))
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
			oeffnen("fenster", "liste"), false, 28))
		return
	g.queue_free()
	if f.is_empty():
		return
	if schwebend:
		Programme.schweben_gewuenscht.emit(f, p)
	else:
		oeffnen("fenster", f)
		Steuerung.jetzt.wie_immer(fenster, p)


## Web-Apps bleiben im Chef-OS. Der Wechsel über den Taskmanager geht an dieselbe App.
func webapp(p: Dictionary, f := {}) -> void:
	var id: String = {"web:spotify-web": "spotify", "web:chatgpt": "chatgpt"}.get(p.id, "webapp")
	oeffnen(id, {"programm": p, "fenster": f})


func anzeigen(f: Dictionary) -> void:
	var ziel := Programme.zuordnen(f)
	var p: Dictionary = ziel.get("app", {})
	if p.get("web") or p.get("id") == "youtube":
		webapp(p, ziel)
	else:
		oeffnen("fenster", ziel)
		if fenster.laeuft() and Steuerung.jetzt:
			Steuerung.jetzt.wie_immer(fenster, p)


func info(id: String) -> Dictionary:
	if id == "webapp":
		return {"id": id, "name": "Web-App", "icon": "fenster", "farbe": UI.GRUND}
	for a in APPS:
		if a.id == id:
			return a
	return {}


const MONATE := ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]


func _statusleiste() -> void:
	_leiste = Control.new()
	_leiste.set_anchors_preset(PRESET_TOP_WIDE)
	_leiste.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_leiste)
	_uhr = UI.text("", 27, 650)
	_uhr.position = Vector2(56, 18)
	_leiste.add_child(_uhr)
	var r := UI.zeile(16)
	r.position = Vector2(breit - 450, 10)
	r.custom_minimum_size = Vector2(394, 48)
	r.alignment = BoxContainer.ALIGNMENT_END
	for n in ["flug", "wlan"]:
		var i := UI.bildflaeche(load("res://icons/z_%s.svg" % n))
		i.custom_minimum_size = Vector2(42, 42)
		i.size_flags_vertical = SIZE_SHRINK_CENTER
		_netz[n] = i
		r.add_child(i)
	r.add_child(AkkuSymbol.new(46.0))
	Strom.geaendert.connect(_strom_zeigen)
	_strom_zeigen()
	_leiste.add_child(r)


func _strom_zeigen() -> void:
	_netz.flug.visible = Strom.flug
	_netz.wlan.visible = not Strom.flug
	if _leiste.visible:
		_bewegt(60)


static func akku() -> int:
	return Strom.prozent


func _sekunde() -> void:
	var t := Time.get_datetime_dict_from_system()
	var alt := _uhr.text
	_uhr.text = "%02d:%02d" % [t.hour, t.minute]
	if widgets:
		widgets.takt()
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
		rahmen.add_child(Lupe.new(a, APP_BREITE.get(id, APP_BREITE_SONST)) if hochkant else a)
		_ebene.add_child(rahmen)
		_apps[id] = a
		a.bauen()
	offen = _apps[id]
	var r: Control = _rahmen(offen)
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
	var k: Control = _icons.get(id, _start)
	var mitte := k.global_position + k.size / 2
	r.position = Vector2.ZERO
	r.pivot_offset = mitte
	r.scale = Vector2.ONE * 0.12
	r.modulate.a = 0
	fluss(400)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "scale", Vector2.ONE, 0.32)
	tw.tween_property(r, "modulate:a", 1.0, 0.14)
	tw.tween_property(_start, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		_start.visible = offen == null
		_rueck.visible = offen != null)
	offen.gezeigt(ziel)
	app_gewechselt.emit(id)


## Der Rahmen einer App: Er wächst aus dem Symbol und folgt beim Wischen der Hand
func _rahmen(a: AppBasis) -> Control:
	return a.get_parent().get_parent() if hochkant else a.get_parent()


func nach_hause() -> void:
	if _start == null:
		_startseite()
	if offen:
		_schliessen(true)
		app_gewechselt.emit("")


func _schliessen(animiert: bool) -> void:
	_bewegt()
	var a := offen
	if fenster.laeuft() and not fenster.flaechen.filter(func(f: Control) -> bool: return is_instance_valid(f) and f.is_visible_in_tree()).is_empty():
		Steuerung.jetzt.anhalten(fenster)
		fenster.ruhen()
	offen = null
	get_viewport().gui_release_focus()
	_tastatur_zeigen(false)
	a.verborgen()
	leiste_zeigen(true)
	var r := _rahmen(a)
	if not animiert:
		r.visible = false
		return
	_balken.visible = false
	_rueck.visible = false
	_start.visible = true
	fluss(350)
	var k: Control = _icons.get(a.info.id, _start)
	var neu := k.global_position + k.size / 2
	r.position += (r.pivot_offset - neu) * (Vector2.ONE - r.scale)        # aus der gewischten Lage weiter, ohne Sprung
	r.pivot_offset = neu
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "position", Vector2.ZERO, 0.28)
	tw.tween_property(r, "scale", Vector2.ONE * 0.1, 0.28)
	tw.tween_property(r, "modulate:a", 0.0, 0.2)
	tw.tween_property(_start, "modulate:a", 1.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		if offen != a:
			r.visible = false)


## Vom unteren Balken nach oben ziehen: Die App wird kleiner und folgt der Hand. Weit genug oder mit Schwung geht es auf die Startseite.
func _balken_ziehen(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_hoch = {"von": e.global_position, "spur": [[Time.get_ticks_usec(), e.global_position.y]], "los": false}
		elif _hoch.get("los", false):
			var s: Array = _hoch.spur
			var weg: float = _hoch.von.y - e.global_position.y
			var dt := (int(s[-1][0]) - int(s[0][0])) / 1e6
			var tempo := (float(s[0][1]) - float(s[-1][1])) / dt if dt > 0.004 and Time.get_ticks_usec() - int(s[-1][0]) < 70000 else 0.0
			_hoch = {}
			if offen and (tempo > 500.0 or weg > 190.0 and tempo > -200.0):
				nach_hause()
			elif offen:
				_zurueckfedern()
		else:
			_hoch = {}
	elif e is InputEventMouseMotion and _hoch and offen and _start:
		var d: Vector2 = e.global_position - _hoch.von
		if not _hoch.los:
			if d.length() < 24.0:
				return
			_hoch.los = true
			_hoch.von = e.global_position
			d = Vector2.ZERO
			_balken.disabled = true                 # sonst zählt das Loslassen als Tippen
			_balken.disabled = false
			_start.visible = true
			_rueck.visible = false
		_hoch.spur.append([Time.get_ticks_usec(), e.global_position.y])
		while _hoch.spur.size() > 2 and int(_hoch.spur[-1][0]) - int(_hoch.spur[0][0]) > 100000:
			_hoch.spur.pop_front()
		var r: Control = _rahmen(offen)
		var hoch := maxf(-d.y, 0.0)
		r.pivot_offset = Vector2(r.size.x / 2, r.size.y)
		r.scale = Vector2.ONE * (1.0 - 0.62 * hoch / (hoch + 620.0))
		r.position = Vector2(d.x * 0.75 * clampf(hoch / 160.0, 0.0, 1.0), -hoch * 0.42)
		_start.modulate.a = clampf(hoch / 420.0, 0.0, 1.0)
		fluss()


func _zurueckfedern() -> void:
	fluss(350)
	var r: Control = _rahmen(offen)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "scale", Vector2.ONE, 0.28)
	tw.tween_property(r, "position", Vector2.ZERO, 0.28)
	tw.tween_property(_start, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		_start.visible = offen == null
		_rueck.visible = offen != null)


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
	tw.tween_property(_tastatur, "position:y", tief - _tast_hoch - 48 if an else tief + 10, 0.25)
	tw.tween_property(_ebene, "offset_bottom", -(_tast_hoch + 40.0) if an else 0.0, 0.25)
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
	var ti := UI.text(titel, 28, 680)
	ti.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ti)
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


## Hochkant: Die App rechnet mit der Breite, die ihr Inhalt braucht, und wird auf den Monitor verkleinert
class Lupe extends Control:
	const LEISTE := 70.0                       # so weit reicht die Statuszeile
	var _a: AppBasis
	var _breite: float

	func _init(a: AppBasis, breite: float) -> void:
		_a = a
		_breite = breite
		clip_contents = true
		mouse_filter = MOUSE_FILTER_IGNORE
		a.set_anchors_preset(PRESET_TOP_LEFT)
		a.child_entered_tree.connect(_neu)
		a.child_exiting_tree.connect(func(_c: Node) -> void: passen.call_deferred())
		resized.connect(passen)
		add_child(a)

	func _neu(c: Node) -> void:
		if c is Container and not c.minimum_size_changed.is_connected(passen):
			c.minimum_size_changed.connect(passen, CONNECT_DEFERRED)
			c.visibility_changed.connect(passen, CONNECT_DEFERRED)

	func passen() -> void:
		var w := _breite
		for c in _a.get_children():
			if c is Container and c.visible and not c.is_queued_for_deletion():
				w = maxf(w, c.get_combined_minimum_size().x)
		w = minf(ceilf(w / 40.0) * 40.0, 2600.0)                # in Stufen, damit nichts zappelt
		var f := size.x / w
		if f <= 0.0:
			return
		_a.scale = Vector2.ONE * f
		_a.position.y = maxf(0.0, LEISTE - 84.0 * f)            # stark verkleinert rückte der Titel unter die Uhrzeit
		_a.size = Vector2(w, (size.y - _a.position.y) / f)
