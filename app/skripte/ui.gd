class_name UI
extends RefCounted
## Gemeinsame Bausteine für das Chef-OS.

const TEXT := Color(0.96, 0.965, 0.98)
const LEISE := Color(0.96, 0.965, 0.98, 0.56)
const GRUND := Color(0.047, 0.052, 0.068)
const KARTE := Color(1, 1, 1, 0.075)
const KARTE_HELL := Color(1, 1, 1, 0.14)
const LINIE := Color(1, 1, 1, 0.09)
static var AKZENT := Color(1.0, 0.52, 0.20)        ## einstellbar, siehe farbe()
const GRUEN := Color(0.20, 0.80, 0.50)
const ROT := Color(0.98, 0.33, 0.30)

static var _schriften := {}
static var _thema: Theme
static var _haupt := {}              ## Flächen der Hauptknöpfe, geteilt: eine neue Farbe wirkt überall sofort


static func schrift(gewicht := 400) -> Font:
	if not _schriften.has(gewicht):
		var basis: FontFile = load("res://assets/inter.woff2")
		if basis.fallbacks.is_empty():
			basis.fallbacks = [load("res://assets/inter_ext.woff2")] as Array[Font]
		var f := FontVariation.new()
		f.base_font = basis
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): gewicht}
		_schriften[gewicht] = f
	return _schriften[gewicht]


static func box(farbe: Color, radius := 22, innen := 0, rand := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.set_content_margin_all(innen)
	if rand.a > 0:
		s.border_color = rand
		s.set_border_width_all(2)
	return s


static func thema() -> Theme:
	if _thema:
		return _thema
	var t := Theme.new()
	t.default_font = schrift(450)
	t.default_font_size = 28
	for k in ["Label", "Button", "LineEdit", "TextEdit", "RichTextLabel", "CheckButton"]:
		t.set_color("font_color", k, TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	for z: Array in [["normal", KARTE_HELL], ["hover", Color(1, 1, 1, 0.21)], ["pressed", Color(1, 1, 1, 0.30)], ["disabled", Color(1, 1, 1, 0.05)]]:
		var b := box(z[1], 20)
		b.content_margin_left = 28
		b.content_margin_right = 28
		b.content_margin_top = 14
		b.content_margin_bottom = 14
		t.set_stylebox(z[0], "Button", b)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", k, box(Color(1, 1, 1, 0.08), 18, 18))
		t.set_stylebox("focus", k, box(Color(1, 1, 1, 0.03), 18, 18, Color(AKZENT, 0.8)))
		t.set_stylebox("read_only", k, box(Color(1, 1, 1, 0.05), 18, 18))
		t.set_color("caret_color", k, AKZENT)
		t.set_color("selection_color", k, Color(AKZENT, 0.35))
		t.set_color("font_placeholder_color", k, Color(1, 1, 1, 0.38))
	t.set_constant("caret_width", "LineEdit", 3)
	t.set_constant("caret_width", "TextEdit", 3)
	t.set_constant("line_spacing", "TextEdit", 10)
	var leer := StyleBoxEmpty.new()
	for k in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", k, box(Color(0, 0, 0, 0), 6, 5))
		t.set_stylebox("scroll_focus", k, leer)
		t.set_stylebox("grabber", k, box(Color(1, 1, 1, 0.22), 6))
		t.set_stylebox("grabber_highlight", k, box(Color(1, 1, 1, 0.35), 6))
		t.set_stylebox("grabber_pressed", k, box(Color(1, 1, 1, 0.45), 6))
	t.set_stylebox("focus", "ScrollContainer", leer)
	var bahn := box(Color(1, 1, 1, 0.16), 8)
	bahn.content_margin_top = 8
	bahn.content_margin_bottom = 8
	t.set_stylebox("slider", "HSlider", bahn)
	t.set_stylebox("grabber_area", "HSlider", box(AKZENT, 8))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(AKZENT.lightened(0.15), 8))
	var knauf := kreis(40, Color.WHITE)
	for z in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(z, "HSlider", knauf)
	_thema = t
	return t


## Neue Akzentfarbe für alle Oberflächen, als Farbtext wie "ff8533"
static func farbe(t: String) -> void:
	var c := Color.from_string(t, Color(1.0, 0.52, 0.20))
	if c.is_equal_approx(AKZENT):
		return
	AKZENT = c
	_faerben()


static func _faerben() -> void:
	if _haupt:
		(_haupt.normal as StyleBoxFlat).bg_color = AKZENT.darkened(0.06)
		(_haupt.hover as StyleBoxFlat).bg_color = AKZENT.lightened(0.1)
		(_haupt.pressed as StyleBoxFlat).bg_color = AKZENT.darkened(0.2)
	var t := thema()
	(t.get_stylebox("grabber_area", "HSlider") as StyleBoxFlat).bg_color = AKZENT
	(t.get_stylebox("grabber_area_highlight", "HSlider") as StyleBoxFlat).bg_color = AKZENT.lightened(0.15)
	for k in ["LineEdit", "TextEdit"]:
		(t.get_stylebox("focus", k) as StyleBoxFlat).border_color = Color(AKZENT, 0.8)
		t.set_color("caret_color", k, AKZENT)
		t.set_color("selection_color", k, Color(AKZENT, 0.35))


static func kreis(d: int, f: Color) -> Texture2D:
	var b := Image.create_empty(d, d, false, Image.FORMAT_RGBA8)
	for y in d:
		for x in d:
			var r := Vector2(x + 0.5 - d / 2.0, y + 0.5 - d / 2.0).length()
			b.set_pixel(x, y, Color(f, clampf(d / 2.0 - r, 0, 1)))
	return ImageTexture.create_from_image(b)


static func text(inhalt: String, groesse := 28, gewicht := 450, farbe := TEXT) -> Label:
	var l := Label.new()
	l.text = inhalt
	l.add_theme_font_override("font", schrift(gewicht))
	l.add_theme_font_size_override("font_size", groesse)
	l.add_theme_color_override("font_color", farbe)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func knopf(inhalt: String, tun: Callable, haupt := false, groesse := 28) -> Button:
	var b := Button.new()
	b.text = inhalt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", schrift(600))
	b.add_theme_font_size_override("font_size", groesse)
	if haupt:
		if _haupt.is_empty():
			for z in ["normal", "hover", "pressed"]:
				_haupt[z] = thema().get_stylebox(z, "Button").duplicate()
			_faerben()
		for z: String in _haupt:
			b.add_theme_stylebox_override(z, _haupt[z])
		b.add_theme_color_override("font_color", Color(0.09, 0.04, 0.0))
		b.add_theme_color_override("font_hover_color", Color(0.09, 0.04, 0.0))
		b.add_theme_color_override("font_pressed_color", Color(0.09, 0.04, 0.0))
	if tun.is_valid():
		b.pressed.connect(tun)
	return b


static func symbol(name_: String, tun: Callable, d := 72, farbe := KARTE_HELL) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = load("res://icons/z_%s.svg" % name_)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(d, d)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for z: Array in [["normal", farbe], ["hover", farbe.lerp(Color.WHITE, 0.12)], ["pressed", farbe.lerp(Color.WHITE, 0.25)], ["disabled", Color(farbe, farbe.a * 0.5)]]:
		b.add_theme_stylebox_override(z[0], box(z[1], d / 2, int(d * 0.26)))
	b.pressed.connect(tun)
	return b


static func karte(innen := 28, farbe := KARTE, radius := 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(farbe, radius, innen))
	return p


static func spalte(abstand := 16) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", abstand)
	return v


static func zeile(abstand := 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", abstand)
	return h


static func rolle(kind: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(kind)
	return s


static func dehnen(k: Control) -> Control:
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return k


static func leeren(k: Node) -> void:
	for c in k.get_children():
		k.remove_child(c)
		c.queue_free()


static func regler(von: float, bis: float, wert: float, tun: Callable, schritt := 0.01) -> HSlider:
	var s := HSlider.new()
	s.min_value = von
	s.max_value = bis
	s.step = schritt
	s.value = wert
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	s.custom_minimum_size = Vector2(320, 56)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(tun)
	return s


static func schalter(an: bool, tun: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = an
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(104, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var leer := StyleBoxEmpty.new()
	for z in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(z, leer)
	b.set_meta("x", 1.0 if an else 0.0)
	b.draw.connect(func() -> void:
		var x: float = b.get_meta("x")
		b.draw_style_box(box(Color(1, 1, 1, 0.2).lerp(GRUEN, x), 30), Rect2(Vector2.ZERO, b.size))
		b.draw_circle(Vector2(lerpf(30, b.size.x - 30, x), b.size.y / 2), 25, Color.WHITE, true, -1, true))
	b.toggled.connect(func(w: bool) -> void:
		var tw := b.create_tween()
		tw.tween_method(func(x: float) -> void:
			b.set_meta("x", x)
			b.queue_redraw(), b.get_meta("x"), 1.0 if w else 0.0, 0.16)
		tun.call(w))
	return b


static func trenner() -> ColorRect:
	var c := ColorRect.new()
	c.color = LINIE
	c.custom_minimum_size = Vector2(0, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Verhältnis Bild im Rechteck
static func bildflaeche(tex: Texture2D = null) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func zeit(s: float) -> String:
	var n := maxi(int(s), 0)
	@warning_ignore("integer_division")
	return "%d:%02d:%02d" % [n / 3600, n / 60 % 60, n % 60] if n >= 3600 else "%d:%02d" % [n / 60, n % 60]
