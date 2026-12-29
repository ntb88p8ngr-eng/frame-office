class_name Filmplakat
extends MitTastatur
## Plakat im Schaukasten vor dem Kino: Standbild und Titel eines Films. Antippen bringt einen in den Saal.

var nr := 0
var _stand := "-"


func _init(nr_ := 0) -> void:
	nr = nr_
	eigene_tastatur = false


func aufbauen() -> void:
	Kino.geaendert.connect(_zeigen)
	Kino.bild_da.connect(func(_p: String) -> void: _zeigen())
	Team.projekt_geaendert.connect(_zeigen)
	Kino.haupt.welt.sicht_geaendert.connect(func(_s: Dictionary) -> void: _zeigen())
	_zeigen()


func _zeigen() -> void:
	if not Schirm.zeigt(self):
		return
	var l := Kino.filme().filter(func(e: Dictionary) -> bool: return e.stand in ["fertig", "zwischen", "haus", "eigen"])
	var e: Dictionary = l[nr] if nr < l.size() else {}
	var t := Kino.bild(e) if e else null
	var s := JSON.stringify([e, t != null])
	if s == _stand:
		return
	_stand = s
	UI.leeren(flaeche)
	if e.is_empty():
		var c := CenterContainer.new()
		c.set_anchors_preset(PRESET_FULL_RECT)
		var v := UI.spalte(12)
		for x: Array in [["Demnächst", 58, 720, UI.TEXT], ["Hier hängt der nächste Film\naus deinem Studio", 27, 460, UI.LEISE]]:
			var w := UI.text(x[0], x[1], x[2], x[3])
			w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(w)
		c.add_child(v)
		flaeche.add_child(c)
		zeichnen.emit()
		return
	if t:
		# unten verschwommen in groß, oben das Bild selbst
		var h := UI.bildflaeche(t)
		h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		h.set_anchors_preset(PRESET_FULL_RECT)
		h.modulate = Color(0.55, 0.55, 0.6)
		h.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		flaeche.add_child(h)
	var g := TextureRect.new()
	var vl := GradientTexture2D.new()
	vl.gradient = Gradient.new()
	vl.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	vl.gradient.colors = PackedColorArray([Color(0.02, 0.015, 0.03, 0.75), Color(0.02, 0.015, 0.03, 0.05), Color(0.02, 0.015, 0.03, 0.96)])
	vl.fill_to = Vector2(0, 1)
	g.texture = vl
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.set_anchors_preset(PRESET_FULL_RECT)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	flaeche.add_child(g)
	var o := UI.text({"fertig": "JETZT IM KINO", "zwischen": "IN ARBEIT", "haus": "VORFILM", "eigen": "JETZT IM KINO"}[e.stand], 26, 700, Color(1, 0.86, 0.6))
	o.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	o.offset_top = 34
	o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flaeche.add_child(o)
	var u := UI.spalte(10)
	u.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	u.offset_left = 34
	u.offset_right = -34
	u.offset_bottom = -40
	u.grow_vertical = GROW_DIRECTION_BEGIN
	u.mouse_filter = MOUSE_FILTER_IGNORE
	var n := UI.text(e.titel, 64 if String(e.titel).length() < 16 else 48, 820)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	u.add_child(n)
	var p := Projekt.finden(e.projekt) if e.projekt else {}
	var wer := ", ".join((p.get("leute", []) as Array).map(func(x: Dictionary) -> String: return String(x.get("name", ""))).slice(0, 6)) if p else ""
	if p and p.id == Team.projekt.get("id", "") and wer.is_empty():
		wer = ", ".join(Team.leute.map(func(m: Mitarbeiter) -> String: return m.name).slice(0, 6))
	var w := UI.text("Ein Film von " + wer if wer else "Aus deinem Studio" if e.projekt else String(e.projektname), 25, 480, Color(1, 1, 1, 0.78))
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	u.add_child(w)
	flaeche.add_child(u)
	var b := Button.new()
	b.set_anchors_preset(PRESET_FULL_RECT)
	b.focus_mode = FOCUS_NONE
	for z in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(z, UI.box(Color(1, 1, 1, 0.0 if z == "normal" else 0.09), 0))
	b.pressed.connect(func() -> void: Kino.im_saal(e))
	flaeche.add_child(b)
	zeichnen.emit()
