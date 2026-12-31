class_name Betrachter
extends Control
## Zeigt das gespiegelte Fenster und gibt Zeiger und Tasten weiter.
## Oben liegt eine Leiste: Sie kommt, sobald der Laser an den oberen Rand zeigt, auch wenn das Programm die Controller hat.

var os: ChefOS
var appmodus := false
var ohne_rahmen := false
var _bild: TextureRect
var _rand: ColorRect                ## schwarz, wo das Fenster ein anderes Format hat
var _leiste: PanelContainer
var _info: Label
var _ruhe := 0.0
var _sagt: Label
var _sagt_noch := 0.0
var _ecke: HBoxContainer            ## Zurück und Raus, immer da, sobald sich der Laser im Bild bewegt
var _ecke_noch := 0.0
var _letzte := Vector2(-999, -999)
var _arten := {}                    ## "", "fern", "pad" -> Knopf


func _init(os_: ChefOS) -> void:
	os = os_
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	_rand = ColorRect.new()
	_rand.color = UI.GRUND if appmodus else Color.BLACK
	_rand.set_anchors_preset(PRESET_FULL_RECT)
	_rand.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_rand)
	_bild = UI.bildflaeche(os.fenster.textur)
	_bild.set_anchors_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/bgr.gdshader")
	_bild.material = m
	add_child(_bild)
	os.fenster.flaechen.append(self)
	focus_mode = FOCUS_ALL
	set_meta("tasten", true)
	if appmodus:
		return
	_leiste = PanelContainer.new()
	_leiste.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.065, 0.085, 0.94), 40, 14))
	_leiste.set_anchors_preset(PRESET_CENTER_TOP)
	_leiste.position.y = 22
	_leiste.grow_horizontal = GROW_DIRECTION_BOTH
	add_child(_leiste)
	var v := UI.spalte(6)
	_leiste.add_child(v)
	var z := UI.zeile(14)
	v.add_child(z)
	_sagt = UI.text("", 23, 480, UI.LEISE)          # unter den Knöpfen, damit nichts sie verdeckt
	_sagt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sagt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sagt.custom_minimum_size.x = 1200              # ohne feste Breite bricht er nach jedem Wort um und die Leiste deckt das Bild zu
	_sagt.mouse_filter = MOUSE_FILTER_IGNORE
	_sagt.visible = false
	v.add_child(_sagt)
	_info = UI.text("", 24, 560)
	_info.custom_minimum_size.x = 250
	z.add_child(_info)
	for a: String in Steuerung.NAMEN:
		var k := UI.knopf(Steuerung.NAMEN[a], func() -> void: Steuerung.jetzt.waehlen(os.fenster, a), false, 24)
		_arten[a] = k
		z.add_child(k)
	z.add_child(UI.knopf("Tastatur", func() -> void: SchwebeTastatur.jetzt.umschalten(), false, 24))
	z.add_child(UI.knopf("Wechseln", func() -> void: os.oeffnen("fenster", "liste"), false, 24))
	z.add_child(UI.knopf("Trennen", func() -> void: os.fenster.trennen("Stream getrennt. Er läuft in seinem Tab weiter."), false, 24))
	z.add_child(UI.knopf("Raus", _raus, true, 24))
	_ecke = UI.zeile(14)
	_ecke.position = Vector2(28, 24)
	for k: Array in [["zu", _raus], ["zurueck", func() -> void: Steuerung.jetzt.zurueck(os.fenster)]]:
		var b := UI.symbol(k[0], k[1], 84, Color(0.06, 0.065, 0.085, 0.82))
		b.mouse_filter = MOUSE_FILTER_STOP
		_ecke.add_child(b)
	add_child(_ecke)
	Steuerung.jetzt.geaendert.connect(_beschriften)
	_beschriften()


func _raus() -> void:
	Steuerung.jetzt.hinaus(os.fenster)


## Der Laser hat sich im Bild bewegt oder ein Knopf wurde gedrückt: Knöpfe zeigen. Liegt er still, stören sie kein Video.
func _regung(p: Vector2) -> void:
	if p.distance_squared_to(_letzte) > 200.0:
		_letzte = p
		_ecke_noch = 2.5


func _beschriften() -> void:
	var jetzt := Steuerung.jetzt.an(os.fenster)
	for a: String in _arten:
		var an: bool = a == jetzt
		_arten[a].add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.85) if an else UI.KARTE_HELL, 22, 18))
		_arten[a].add_theme_color_override("font_color", Color(0.09, 0.04, 0) if an else UI.TEXT)
	_ruhe = 0
	if Steuerung.jetzt.meldung and is_visible_in_tree():
		_sagt.text = Steuerung.jetzt.meldung.strip_edges()
		_sagt_noch = 9.0
	else:
		_sagt_noch = 0.0


## Nichts liegt über dem Bild, und es füllt die Fläche
func allein() -> bool:
	return (ohne_rahmen if appmodus else not _leiste.visible and not _ecke.visible) and not _rand.visible


func zeigen() -> void:
	visible = true
	_ecke_noch = 4.0
	_ruhe = 0
	grab_focus()
	os.fenster.aktivieren()
	os.leiste_zeigen(appmodus)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var m := os.fenster.fenstermass
	_rand.visible = not os.fenster.bereit() or absf(m.x * size.y - m.y * size.x) > size.x * 2.0
	if appmodus:
		return
	_sagt_noch -= dt
	if _sagt.visible != (_sagt_noch > 0.0):
		_sagt.visible = _sagt_noch > 0.0
		_leiste.reset_size.call_deferred()
	_ruhe = 0.0 if _sagt.visible else _ruhe + dt
	_leiste.modulate.a = move_toward(_leiste.modulate.a, 1.0 if _ruhe < 3.0 else 0.0, dt * 5)
	_leiste.visible = _leiste.modulate.a > 0.01
	_ecke_noch -= dt
	var ueber := _ecke.get_children().any(func(b: Button) -> bool: return b.is_hovered())
	_ecke.modulate.a = move_toward(_ecke.modulate.a, 1.0 if _ecke_noch > 0.0 or _leiste.visible or ueber else 0.0, dt * 6)
	_ecke.visible = _ecke.modulate.a > 0.01
	(_ecke.get_child(1) as Control).visible = os.fenster.vollbild or os.fenster.get_meta("web", false) or os.fenster.get_meta("art", "") == "video"
	var e := os.fenster.eintrag
	if e and _leiste.visible:
		var f := os.fenster
		_info.text = "%d Bilder/s  ·  %s ms%s" % [roundi(f.bilder_pro_s), ("%.0f" % f.abgriff_ms), "" if f.fein >= 100 else "  ·  %d %%" % f.fein]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventKey:
		os.fenster.taste(e)
		accept_event()
		return
	if not e is InputEventMouse:
		return
	var tex := os.fenster.fenstermass
	if tex.x < 1 or tex.y < 1 or size.x < 1 or size.y < 1 or not os.fenster.bereit():
		return
	_regung(e.position)
	# oberer Rand holt die Leiste hervor; gehört der Controller dem Spiel, ist er großzügiger
	var pad := Steuerung.jetzt.an(os.fenster) == "pad" and not os.fenster.dialog_offen()
	if not appmodus and (e.position.y < (110 if pad else 40) or (_leiste.visible and e.position.y < 150)):
		_ruhe = 0
	if pad:
		return
	var k := minf(size.x / tex.x, size.y / tex.y)
	var p: Vector2 = (e.position - (size - tex * k) / 2) / (tex * k)
	if not Rect2(0, 0, 1, 1).has_point(p):
		if e is InputEventMouseButton and not e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			os.fenster.klick(1 if e.button_index == MOUSE_BUTTON_LEFT else 3, false)
		return
	if e is InputEventMouseMotion:
		os.fenster.zeiger(p)
	elif e is InputEventMouseButton:
		os.fenster.zeiger(p, true)
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				os.fenster.klick(1, e.pressed)
			MOUSE_BUTTON_RIGHT:
				os.fenster.klick(3, e.pressed)
			MOUSE_BUTTON_WHEEL_UP when e.pressed:
				os.fenster.rad(true)
			MOUSE_BUTTON_WHEEL_DOWN when e.pressed:
				os.fenster.rad(false)
			MOUSE_BUTTON_WHEEL_LEFT when e.pressed:
				os.fenster.rad_quer(false)
			MOUSE_BUTTON_WHEEL_RIGHT when e.pressed:
				os.fenster.rad_quer(true)
