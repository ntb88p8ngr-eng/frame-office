class_name Betrachter
extends Control
## Zeigt das gespiegelte Fenster und gibt Zeiger und Tasten weiter.

var os: ChefOS
var _bild: TextureRect
var _leiste: PanelContainer
var _info: Label
var _ruhe := 0.0
var _eingabe: Button


func _init(os_: ChefOS) -> void:
	os = os_
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	var s := ColorRect.new()
	s.color = Color.BLACK
	s.set_anchors_preset(PRESET_FULL_RECT)
	s.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(s)
	_bild = UI.bildflaeche(os.fenster.textur)
	_bild.set_anchors_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/bgr.gdshader")
	_bild.material = m
	add_child(_bild)
	focus_mode = FOCUS_ALL
	set_meta("tasten", true)
	_leiste = PanelContainer.new()
	_leiste.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.065, 0.085, 0.94), 40, 14))
	_leiste.set_anchors_preset(PRESET_CENTER_TOP)
	_leiste.position.y = 22
	_leiste.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_leiste)
	var z := UI.zeile(14)
	_leiste.add_child(z)
	_info = UI.text("", 25, 560)
	_info.custom_minimum_size.x = 330
	z.add_child(_info)
	_eingabe = UI.knopf("", func() -> void:
		Einst.setze("eingaben", not Einst.hole("eingaben"))
		_beschriften(), false, 24)
	z.add_child(_eingabe)
	z.add_child(UI.knopf("Tastatur", func() -> void: SchwebeTastatur.jetzt.umschalten(), false, 24))
	var st := UI.knopf("Controller", func() -> void: Steuerung.jetzt.weiter(os.fenster), false, 24)
	st.custom_minimum_size.x = 190
	z.add_child(st)
	Steuerung.jetzt.geaendert.connect(func() -> void:
		st.text = "Controller" if Steuerung.jetzt.an(os.fenster) == "" else Steuerung.jetzt.text()
		_ruhe = 0
		if Steuerung.jetzt.meldung:
			os.hinweis("Controller", Steuerung.jetzt.meldung))
	z.add_child(UI.knopf("Trennen", func() -> void: os.fenster.trennen("Stream getrennt. Er läuft in seinem Tab weiter."), false, 24))
	z.add_child(UI.knopf("Startseite", os.nach_hause, true, 24))
	_beschriften()


func _beschriften() -> void:
	_eingabe.text = "Eingaben: an" if Einst.hole("eingaben") else "Eingaben: aus"


func zeigen() -> void:
	visible = true
	_ruhe = 0
	grab_focus()
	os.leiste_zeigen(false)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_ruhe += dt
	_leiste.modulate.a = move_toward(_leiste.modulate.a, 1.0 if _ruhe < 3.0 else 0.0, dt * 5)
	_leiste.visible = _leiste.modulate.a > 0.01
	var e := os.fenster.eintrag
	if e:
		_info.text = "%s  ·  %d×%d  ·  %d Bilder/s" % [String(e.titel).left(18), os.fenster.textur.get_width(), os.fenster.textur.get_height(), roundi(os.fenster.bilder_pro_s)]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventKey:
		os.fenster.taste(e)
		accept_event()
		return
	if not e is InputEventMouse:
		return
	var tex := Vector2(os.fenster.textur.get_size())
	if tex.x < 1:
		return
	# oberer Rand holt die Leiste hervor
	if e.position.y < 26 or (_leiste.visible and e.position.y < 130):
		_ruhe = 0
	var k := minf(size.x / tex.x, size.y / tex.y)
	var p: Vector2 = (e.position - (size - tex * k) / 2) / (tex * k)
	if not Rect2(0, 0, 1, 1).has_point(p):
		return
	if e is InputEventMouseMotion:
		os.fenster.zeiger(p)
	elif e is InputEventMouseButton:
		os.fenster.zeiger(p)
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				os.fenster.klick(1, e.pressed)
			MOUSE_BUTTON_RIGHT:
				os.fenster.klick(3, e.pressed)
			MOUSE_BUTTON_WHEEL_UP when e.pressed:
				os.fenster.rad(true)
			MOUSE_BUTTON_WHEEL_DOWN when e.pressed:
				os.fenster.rad(false)
