class_name Kinoprogramm
extends ScrollContainer
## Kacheln mit allen Filmen: Standbild, Titel, Länge, Stand. Für die App Kino und für die Leinwand, solange nichts läuft.

signal gewaehlt(e: Dictionary)

const FARBEN := {"fertig": Color("34c759"), "zwischen": Color("ffb340"), "szene": Color(1, 1, 1, 0.45), "eigen": Color("5ac8fa"), "haus": Color("c58bff")}

var spalten := 3
var schrift := 30
var _gitter: GridContainer
var _stand := ""


func _init(spalten_ := 3, schrift_ := 30) -> void:
	spalten = spalten_
	schrift = schrift_


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	_gitter = GridContainer.new()
	_gitter.columns = spalten
	_gitter.size_flags_horizontal = SIZE_EXPAND_FILL
	_gitter.add_theme_constant_override("h_separation", 28)
	_gitter.add_theme_constant_override("v_separation", 28)
	add_child(_gitter)
	Kino.geaendert.connect(func() -> void:
		if Schirm.zeigt(self):
			auflisten())
	Kino.bild_da.connect(func(_p: String) -> void:
		if Schirm.zeigt(self):
			_stand = ""
			auflisten())
	visibility_changed.connect(func() -> void:
		if Schirm.zeigt(self):
			auflisten())
	if Kino.haupt:
		Kino.haupt.welt.sicht_geaendert.connect(func(_s: Dictionary) -> void:
			if Schirm.zeigt(self):
				auflisten())
	if Schirm.zeigt(self):
		auflisten()


func leer() -> bool:
	return _gitter.get_child_count() == 0


func auflisten() -> void:
	var l := Kino.filme().slice(0, 60)
	var s := JSON.stringify([l, Kino.gewaehlt.get("pfad", "")])
	if s == _stand:
		return
	_stand = s
	UI.leeren(_gitter)
	for e in l:
		_gitter.add_child(_kachel(e))
	var sch := get_viewport().get_parent() as Schirm
	if sch:
		sch.wecken(400)


func _kachel(e: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = schrift * 11.6
	for z: Array in [["normal", Color(1, 1, 1, 0.07)], ["hover", Color(1, 1, 1, 0.16)], ["pressed", Color(1, 1, 1, 0.24)]]:
		b.add_theme_stylebox_override(z[0], UI.box(z[1], 26))
	b.pressed.connect(func() -> void: gewaehlt.emit(e))
	var v := UI.spalte(6)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(v)
	var rahmen := Control.new()
	rahmen.size_flags_vertical = SIZE_EXPAND_FILL
	rahmen.clip_contents = true
	rahmen.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(rahmen)
	var t := Kino.bild(e)
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.45)
	g.set_anchors_preset(PRESET_FULL_RECT)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	rahmen.add_child(g)
	if t:
		var i := UI.bildflaeche(t)
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		i.set_anchors_preset(PRESET_FULL_RECT)
		rahmen.add_child(i)
	var d := Kino.laenge(e)
	if d > 0.0:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.7), 14, 8))
		p.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 10)
		p.grow_horizontal = GROW_DIRECTION_BEGIN
		p.grow_vertical = GROW_DIRECTION_BEGIN
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(UI.text(UI.zeit(d), int(schrift * 0.72), 640))
		rahmen.add_child(p)
	var n := UI.text(e.titel, schrift, 680)
	var u := UI.zeile(10)
	u.mouse_filter = MOUSE_FILTER_IGNORE
	var punkt := Control.new()
	punkt.custom_minimum_size = Vector2(16, 16)
	punkt.size_flags_vertical = SIZE_SHRINK_CENTER
	punkt.mouse_filter = MOUSE_FILTER_IGNORE
	punkt.draw.connect(func() -> void: punkt.draw_circle(Vector2(8, 8), 7, FARBEN.get(e.stand, Color.WHITE), true, -1, true))
	u.add_child(punkt)
	var w := UI.text("  ·  ".join([Kino.standname(e), String(e.projektname) if e.projektname != Kino.standname(e) and e.stand not in ["haus", "eigen"] else ""].filter(func(x: String) -> bool: return x != "")), int(schrift * 0.78), 460, UI.LEISE)
	u.add_child(UI.dehnen(w))
	for x: Label in [n, w]:
		x.clip_text = true
		x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		x.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(n)
	v.add_child(u)
	return b
