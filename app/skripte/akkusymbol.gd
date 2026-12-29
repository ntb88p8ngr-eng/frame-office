class_name AkkuSymbol
extends Control
## Batterie, deren Füllung der echten Ladung entspricht. Grün mit Blitz: lädt. Gelb: Stromsparmodus. Rot: fast leer. Zahl steht darin.

var hoehe := 36.0
var _teile: Array[Control] = []


func _init(h := 36.0) -> void:
	hoehe = h
	custom_minimum_size = Vector2(h * 2.25, h)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	for i in 2:                          # Schrift auf der Füllung dunkel, daneben hell: zwei Ausschnitte derselben Schrift
		var a := Control.new()
		a.clip_contents = true
		a.mouse_filter = MOUSE_FILTER_IGNORE
		var t := Control.new()
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.draw.connect(_schrift.bind(t, i == 0))
		a.add_child(t)
		add_child(a)
		_teile.append(a)
	Strom.geaendert.connect(queue_redraw)


static func farbe() -> Color:
	if Strom.prozent < 0:
		return Color(1, 1, 1, 0.85)
	if Strom.laedt:
		return Color("34c759")
	if Strom.sparen():
		return Color("ffcc00")
	return Color("ff453a") if Strom.prozent <= 20 else Color.WHITE


func _draw() -> void:
	var h := hoehe
	var y := (size.y - h) / 2.0
	var b := h * 2.05
	var f := farbe()
	var r := int(h * 0.30)
	draw_style_box(_kasten(Color(1, 1, 1, 0.20), r), Rect2(0, y, b, h))
	draw_style_box(_kasten(Color(1, 1, 1, 0.45), int(h * 0.09)), Rect2(b + h * 0.06, y + h * 0.33, h * 0.10, h * 0.34))
	var p := Strom.prozent if Strom.prozent >= 0 else 100
	var breite := b * p / 100.0
	if p > 0:                                    # links rund, rechts erst am Ende: so stimmt die Länge auf den Punkt
		var k := _kasten(f, r)
		if breite < b - r:
			k.corner_radius_top_right = 0
			k.corner_radius_bottom_right = 0
		breite = maxf(breite, r * 0.7)
		draw_style_box(k, Rect2(0, y, breite, h))
	_teile[0].position = Vector2(0, y)
	_teile[0].size = Vector2(breite, h)
	_teile[1].position = Vector2(breite, y)
	_teile[1].size = Vector2(b - breite, h)
	_teile[1].get_child(0).position.x = -breite
	for t in _teile:
		t.get_child(0).queue_redraw()


func _schrift(auf: Control, voll: bool) -> void:
	var h := hoehe
	var f := Color(0.05, 0.05, 0.06) if voll and farbe().get_luminance() > 0.35 else Color.WHITE
	var t := str(Strom.prozent) if Strom.prozent >= 0 else "Netz"
	var g := int(h * (0.72 if Strom.prozent >= 0 else 0.56))
	var s := UI.schrift(740)
	var blitz := h * 0.42 if Strom.laedt else 0.0
	var w := s.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, g).x
	var x := (h * 2.05 - w - blitz) / 2.0
	auf.draw_string(s, Vector2(x, h / 2.0 + g * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, g, f)
	if blitz > 0.0:
		var pk := PackedVector2Array()
		for q: Vector2 in [Vector2(0.32, 0), Vector2(0.0, 0.56), Vector2(0.24, 0.56), Vector2(0.16, 1.0), Vector2(0.52, 0.40), Vector2(0.28, 0.40), Vector2(0.42, 0)]:
			pk.append(Vector2(x + w + h * 0.06, h * 0.18) + q * h * 0.64)
		auf.draw_colored_polygon(pk, f)


static func _kasten(f: Color, r: int) -> StyleBoxFlat:
	var k := StyleBoxFlat.new()
	k.bg_color = f
	k.set_corner_radius_all(r)
	k.anti_aliasing_size = 0.6
	return k
