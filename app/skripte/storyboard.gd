class_name Storyboard
extends MitTastatur
## Große Wand im Animationsstudio: die Bilder des Films in der Reihenfolge, in der sie entstanden sind. Antippen vergrößert.

const SPALTEN := 4
const REIHEN := 3

var _kopf: Label
var _name: Label
var _seite: Label
var _gitter: GridContainer
var _leer: Control
var _nr := 0
var _stand := ""


func aufbauen() -> void:
	var r := rand(44, 34)
	var v := UI.spalte(20)
	r.add_child(v)
	var z := UI.zeile(16)
	v.add_child(z)
	_name = UI.text("Storyboard", 46, 740)
	z.add_child(_name)
	_kopf = UI.text("", 30, 460, UI.LEISE)
	_kopf.clip_text = true
	_kopf.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	z.add_child(UI.dehnen(_kopf))
	z.add_child(UI.symbol("zurueck", func() -> void: _blaettern(-1), 62))
	_seite = UI.text("", 28, 560)
	_seite.custom_minimum_size.x = 90
	_seite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	z.add_child(_seite)
	z.add_child(UI.symbol("vor", func() -> void: _blaettern(1), 62))
	_gitter = GridContainer.new()
	_gitter.columns = SPALTEN
	_gitter.size_flags_horizontal = SIZE_EXPAND_FILL
	_gitter.size_flags_vertical = SIZE_EXPAND_FILL
	_gitter.add_theme_constant_override("h_separation", 20)
	_gitter.add_theme_constant_override("v_separation", 20)
	v.add_child(_gitter)
	Team.bild_neu.connect(func(_m: Mitarbeiter, _p: String) -> void:
		_nr = 1 << 20
		_zeigen())
	Team.projekt_geaendert.connect(func() -> void:
		_nr = 0
		_zeigen())
	_zeigen()


func _bilder() -> Array[String]:
	if Team.im_studio():
		return Projekt.bilder(Team.projekt)
	return []


func _blaettern(um: int) -> void:
	_nr += um
	_zeigen()


func _zeigen() -> void:
	var l := _bilder()
	var je := SPALTEN * REIHEN
	var seiten := maxi(1, ceili(l.size() / float(je)))
	_nr = clampi(_nr, 0, seiten - 1)
	var s := JSON.stringify([l.slice(_nr * je, _nr * je + je), _nr, seiten, Team.projekt.get("name", ""), Team.art()])
	if s == _stand:
		return
	_stand = s
	_kopf.text = "  " + String(Team.projekt.get("name", "")) if Team.im_studio() else ""
	_name.text = "Modellwand" if Team.art() == "modell" else "Storyboard"
	_seite.text = "%d / %d" % [_nr + 1, seiten]
	UI.leeren(_gitter)
	if _leer:
		_leer.queue_free()
		_leer = null
	for i in je:
		var k := _nr * je + i
		_gitter.add_child(_feld(k, l[k] if k < l.size() else ""))
	if l.is_empty():
		_leer = CenterContainer.new()
		_leer.set_anchors_preset(PRESET_FULL_RECT)
		_leer.mouse_filter = MOUSE_FILTER_IGNORE
		var p := UI.karte(44, Color(0.07, 0.075, 0.09, 0.96), 36)
		var v := UI.spalte(16)
		p.add_child(v)
		for x: Array in [["Hier wachsen eure Entwürfe" if Team.im_studio() else "Noch nichts in Arbeit", 44, 700, UI.TEXT], ["Sobald jemand ein Bild liefert, hängt es an dieser Wand." if Team.im_studio() else "Setz ein Ziel und wähle „Animation“ oder „3D-Modelle“. Dann zieht das Team hier ein.", 29, 440, UI.LEISE]]:
			var w := UI.text(x[0], x[1], x[2], x[3])
			w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(w)
		if not Team.im_studio():
			var b := UI.knopf("Film anfangen", func() -> void: ZielEingabe.oeffnen(flaeche, 1240, 34, Callable(), "film"), true, 32)
			b.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.add_child(b)
		_leer.add_child(p)
		flaeche.add_child(_leer)
	zeichnen.emit()


func _feld(nr: int, pfad: String) -> Control:
	var p := Button.new()
	p.focus_mode = FOCUS_NONE
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	p.disabled = pfad.is_empty()
	for z: Array in [["normal", 0.05], ["hover", 0.14], ["pressed", 0.2], ["disabled", 0.025]]:
		p.add_theme_stylebox_override(z[0], UI.box(Color(1, 1, 1, z[1]), 20))
	if pfad.is_empty():
		return p
	var b := BildFeld.new(640)
	b.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	p.add_child(b)
	b.zeige(pfad)
	var n := UI.text(str(nr + 1), 24, 700)
	n.position = Vector2(20, 12)
	n.add_theme_constant_override("outline_size", 10)
	n.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	n.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(n)
	p.pressed.connect(func() -> void: _gross(pfad))
	return p


func _gross(pfad: String) -> void:
	var h := Button.new()
	h.focus_mode = FOCUS_NONE
	h.set_anchors_preset(PRESET_FULL_RECT)
	for z in ["normal", "hover", "pressed"]:
		h.add_theme_stylebox_override(z, UI.box(Color(0.02, 0.022, 0.03, 0.97), 0))
	var b := BildFeld.new(1600)
	b.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 40)
	h.add_child(b)
	b.zeige(pfad)
	h.pressed.connect(func() -> void:
		h.queue_free()
		bewegt())
	flaeche.add_child(h)
	bewegt(900)
