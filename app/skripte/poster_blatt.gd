class_name PosterBlatt
extends Control
## Zeichnet ein Plakat in beliebiger Größe: eigenes Bild oder gezeichnete Vorlage, dazu Titel und Text.

const VORLAGEN := [["sonne", "Retro-Sonne"], ["wellen", "Wellen"], ["kreise", "Formen"], ["neon", "Neonraster"], ["blaupause", "Blaupause"], ["sterne", "Sternenhimmel"], ["streifen", "Streifen"], ["schlicht", "Schlicht"]]
const FORMATE := [["original", "Wie das Bild", 0.0], ["hoch", "Hoch 2:3", 0.6667], ["a", "A-Format", 0.7071], ["quadrat", "Quadrat", 1.0], ["quer", "Quer 3:2", 1.5], ["breit", "16:9", 1.7778], ["panorama", "Panorama 3:1", 3.0]]
const FILTER := [["normal", "Normal"], ["grau", "Schwarzweiß"], ["sepia", "Sepia"], ["warm", "Warm"], ["kuehl", "Kühl"], ["kraeftig", "Kräftig"]]
const STANDARD := {"pfad": "", "vorlage": "sonne", "titel": "", "text": "", "farbe1": "ff8533", "farbe2": "2b1b4d", "schrift": "fff4e4", "format": "hoch", "fuellen": true, "filter": "normal", "ort": "unten", "schriftmass": 1.0, "rand": false,
	"rahmen": "schwarz", "breite": 0.7, "leuchtet": false, "raum": "", "lage": Transform3D()}
const FARBWERT := "shader_type canvas_item;
uniform int art = 0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	if (art == 1) { c.rgb = vec3(smoothstep(0.02, 0.98, g)); }
	else if (art == 2) { c.rgb = mix(c.rgb, vec3(g) * vec3(1.10, 0.92, 0.70) + vec3(0.04, 0.02, 0.0), 0.88); }
	else if (art == 3) { c.rgb *= vec3(1.08, 1.0, 0.86); }
	else if (art == 4) { c.rgb *= vec3(0.88, 1.0, 1.10); }
	else if (art == 5) { c.rgb = clamp(mix(vec3(g), c.rgb, 1.35) * 1.04 - 0.02, 0.0, 1.0); }
	COLOR = c;
}"

var d := STANDARD.duplicate()
var _bild: BildFeld
var _farbwert: ShaderMaterial


## Nur bekannte Angaben mit passender Art, alles andere wie im Standard
static func normal(roh: Dictionary) -> Dictionary:
	var e := STANDARD.duplicate()
	for k: String in STANDARD:
		if roh.has(k) and (typeof(roh[k]) == typeof(STANDARD[k]) or roh[k] is int and STANDARD[k] is float):
			e[k] = roh[k]
	for a: Array in [["vorlage", VORLAGEN], ["format", FORMATE], ["filter", FILTER]]:
		if not (a[1] as Array).any(func(x: Array) -> bool: return x[0] == e[a[0]]):
			e[a[0]] = STANDARD[a[0]]
	e.titel = String(e.titel).left(80)
	e.text = String(e.text).left(240)
	e.breite = clampf(e.breite, 0.1, 5.0)
	e.schriftmass = clampf(e.schriftmass, 0.4, 2.0)
	return e


## Breite durch Höhe. "Wie das Bild" braucht das geladene Bild.
static func verhaeltnis(e: Dictionary, bild: Texture2D = null) -> float:
	for f: Array in FORMATE:
		if f[0] == e.format and f[2] > 0.0:
			return f[2]
	return clampf(float(bild.get_width()) / bild.get_height(), 0.2, 5.0) if bild else 0.6667


func _init(breite := 1024) -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_bild = BildFeld.new(breite, true)
	_farbwert = ShaderMaterial.new()
	_farbwert.shader = Shader.new()
	_farbwert.shader.code = FARBWERT
	_bild.material = _farbwert
	_bild.show_behind_parent = true
	add_child(_bild)
	resized.connect(_ordnen)


func bild() -> Texture2D:
	return _bild.texture


func zeige(e: Dictionary) -> void:
	d = normal(e)
	_bild.zeige(d.pfad)
	_bild.visible = d.pfad != ""
	_bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if d.fuellen else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for i in FILTER.size():
		if FILTER[i][0] == d.filter:
			_farbwert.set_shader_parameter("art", i)
	_ordnen()


func _ordnen() -> void:
	var r := _rand()
	_bild.position = Vector2(r, r)
	_bild.size = size - Vector2(r, r) * 2
	queue_redraw()


func _rand() -> float:
	return minf(size.x, size.y) * 0.07 if d.rand else 0.0


func _draw() -> void:
	var a := Color(d.farbe1)
	var b := Color(d.farbe2)
	var r := _rand()
	if d.rand:
		for q: Rect2 in [Rect2(0, 0, size.x, r), Rect2(0, size.y - r, size.x, r), Rect2(0, 0, r, size.y), Rect2(size.x - r, 0, r, size.y)]:
			draw_rect(q, Color(0.955, 0.945, 0.92))
	draw_set_transform(Vector2(r, r))
	var g := size - Vector2(r, r) * 2
	if d.pfad == "":
		_vorlage(g, a, b)
	elif not d.fuellen:
		pass
	_beschriften(g)
	draw_set_transform(Vector2.ZERO)


func _verlauf(q: Rect2, oben: Color, unten: Color) -> void:
	draw_polygon([q.position, q.position + Vector2(q.size.x, 0), q.end, q.position + Vector2(0, q.size.y)], [oben, oben, unten, unten])


func _vorlage(g: Vector2, a: Color, b: Color) -> void:
	var m := minf(g.x, g.y)
	var z := RandomNumberGenerator.new()
	z.seed = 7
	match d.vorlage:
		"sonne":
			_verlauf(Rect2(Vector2.ZERO, g), b.darkened(0.35), b.lerp(a, 0.55))
			var c := Vector2(g.x * 0.5, g.y * 0.40)
			var h := m * 0.30
			draw_circle(c, h, a.lightened(0.18), true, -1, true)
			for i in 6:                                    # Schlitze werden nach unten breiter
				var y := c.y + h * (0.10 + i * 0.16)
				draw_rect(Rect2(c.x - h * 1.1, y, h * 2.2, h * (0.025 + i * 0.013)), b.lerp(a, 0.10 + 0.05 * i))
			for lage in 3:
				var p := PackedVector2Array()
				for i in 41:
					var x := i / 40.0
					var y := 0.58 + lage * 0.11 - 0.10 * absf(sin(x * (5.0 + lage * 2.0) + lage * 1.7)) - 0.03 * sin(x * 19.0 + lage)
					p.append(Vector2(x * g.x, y * g.y))
				p.append(Vector2(g.x, g.y))
				p.append(Vector2(0, g.y))
				draw_colored_polygon(p, b.darkened(0.15 + lage * 0.28))
		"wellen":
			draw_rect(Rect2(Vector2.ZERO, g), a.lightened(0.55))
			for i in 9:
				var p := PackedVector2Array()
				for k in 49:
					var x := k / 48.0
					p.append(Vector2(x * g.x, g.y * (0.22 + i * 0.09 + 0.035 * sin(x * TAU * 1.1 + i * 0.8) + 0.02 * sin(x * TAU * 2.3 - i))))
				p.append(g)
				p.append(Vector2(0, g.y))
				draw_colored_polygon(p, a.lerp(b, i / 8.0))
		"kreise":
			draw_rect(Rect2(Vector2.ZERO, g), Color(0.94, 0.91, 0.84))
			var s := m / 4.0
			for y in ceili(g.y / s):
				for x in ceili(g.x / s):
					var o := Vector2(x, y) * s
					var f: Color = [a, b, a.lightened(0.45), b.lightened(0.35), Color(0.94, 0.91, 0.84)][z.randi() % 5]
					var u: Color = [a, b, Color(0.94, 0.91, 0.84), a.darkened(0.3)][z.randi() % 4]
					draw_rect(Rect2(o, Vector2(s, s)), f)
					match z.randi() % 4:
						0: draw_circle(o + Vector2(s, s) / 2, s * 0.38, u, true, -1, true)
						1: draw_colored_polygon([o, o + Vector2(s, 0), o + Vector2(0, s)], u)
						2: draw_circle(o + Vector2(s, s) / 2, s * 0.30, u, false, s * 0.12, true)
						3: draw_rect(Rect2(o + Vector2(0, s * 0.35), Vector2(s, s * 0.3)), u)
		"neon":
			_verlauf(Rect2(Vector2.ZERO, g), b.darkened(0.75), b.darkened(0.25))
			var hz := g.y * 0.56
			for i in 15:
				var f := i / 14.0
				var y := hz + (g.y - hz) * f * f
				draw_line(Vector2(0, y), Vector2(g.x, y), Color(a, 0.35 + 0.5 * f), m * 0.0016 + m * 0.004 * f, true)
			for i in 23:
				draw_line(Vector2(g.x * 0.5 + (i - 11) * g.x * 0.035, hz), Vector2(g.x * 0.5 + (i - 11) * g.x * 0.26, g.y), Color(a, 0.7), m * 0.003, true)
			for i in 5:
				draw_circle(Vector2(g.x * 0.5, hz * 0.62), m * (0.20 + i * 0.018), Color(a, 0.9 if i == 0 else 0.16 - i * 0.03), false, m * 0.012, true)
		"blaupause":
			draw_rect(Rect2(Vector2.ZERO, g), b)
			for i in ceili(maxf(g.x, g.y) / (m * 0.04)) + 1:
				var s := i * m * 0.04
				var w := Color(1, 1, 1, 0.14 if i % 5 == 0 else 0.05)
				draw_line(Vector2(s, 0), Vector2(s, g.y), w, m * 0.0015)
				draw_line(Vector2(0, s), Vector2(g.x, s), w, m * 0.0015)
			var c := g * Vector2(0.5, 0.40)
			for i in 5:
				draw_circle(c, m * (0.08 + i * 0.065), Color(1, 1, 1, 0.75), false, m * 0.0035, true)
			for i in 12:
				var v := Vector2.from_angle(i * PI / 6)
				draw_line(c + v * m * 0.08, c + v * m * (0.36 if i % 3 else 0.42), Color(1, 1, 1, 0.6), m * 0.0028, true)
				draw_circle(c + v * m * 0.275, m * 0.018, a, true, -1, true)
			draw_rect(Rect2(g * 0.04, g * 0.92), Color(1, 1, 1, 0.7), false, m * 0.004)
		"sterne":
			_verlauf(Rect2(Vector2.ZERO, g), b.darkened(0.7), b.lerp(a, 0.25).darkened(0.2))
			for i in 420:
				var p := Vector2(z.randf(), pow(z.randf(), 1.25)) * g
				draw_circle(p, m * (0.0008 + 0.0035 * pow(z.randf(), 6.0)), Color(1, 1, 1, z.randf_range(0.35, 1.0)), true, -1, true)
			var vor := Vector2.ZERO
			for i in 7:
				var p := Vector2(0.18 + 0.105 * i, 0.32 + 0.12 * sin(i * 1.9)) * g
				if i:
					draw_line(vor, p, Color(a, 0.75), m * 0.003, true)
				draw_circle(p, m * 0.010, a.lightened(0.35), true, -1, true)
				vor = p
			var berg := PackedVector2Array([Vector2(0, g.y)])
			for i in 33:
				berg.append(Vector2(i / 32.0 * g.x, g.y * (0.86 - 0.07 * absf(sin(i * 0.61)) - 0.03 * z.randf())))
			berg.append(g)
			draw_colored_polygon(berg, b.darkened(0.85))
		"streifen":
			draw_rect(Rect2(Vector2.ZERO, g), Color(0.95, 0.90, 0.80))
			for i in 5:
				var x := g.x * 0.18 + i * m * 0.115
				var w := m * 0.085
				draw_colored_polygon([Vector2(x + g.y * 0.35, 0), Vector2(x + w + g.y * 0.35, 0), Vector2(x + w - g.y * 0.35, g.y), Vector2(x - g.y * 0.35, g.y)], a.lerp(b, i / 4.0))
		_:
			draw_rect(Rect2(Vector2.ZERO, g), b)
			draw_rect(Rect2(g.x * 0.08, g.y * 0.08, g.x * 0.84, m * 0.02), a)


func _beschriften(g: Vector2) -> void:
	if d.titel == "" and d.text == "":
		return
	var f := UI.schrift(800)
	var f2 := UI.schrift(520)
	var breit := g.x * 0.86
	var titel_g := _passt(f, d.titel, breit, minf(g.x, g.y) * 0.17 * d.schriftmass, minf(g.x, g.y) * 0.035)
	var text_g := int(minf(g.x, g.y) * 0.045 * d.schriftmass)
	var h1 := f.get_multiline_string_size(d.titel, HORIZONTAL_ALIGNMENT_CENTER, breit, titel_g).y if d.titel else 0.0
	var h2 := f2.get_multiline_string_size(d.text, HORIZONTAL_ALIGNMENT_CENTER, breit, text_g).y if d.text else 0.0
	var h := h1 + h2 + (text_g * 0.5 if h1 and h2 else 0.0)
	var y: float = {"oben": g.y * 0.06, "mitte": (g.y - h) / 2}.get(d.ort, g.y * 0.94 - h)
	if d.pfad:                                     # auf Fotos dunkelt ein weicher Verlauf den Grund ab
		var ab := h + g.y * 0.16
		if d.ort == "oben":
			_verlauf(Rect2(0, 0, g.x, ab), Color(0, 0, 0, 0.65), Color(0, 0, 0, 0))
		elif d.ort == "mitte":
			draw_rect(Rect2(0, y - g.y * 0.03, g.x, h + g.y * 0.06), Color(0, 0, 0, 0.42))
		else:
			_verlauf(Rect2(0, g.y - ab, g.x, ab), Color(0, 0, 0, 0), Color(0, 0, 0, 0.70))
	var c := Color(d.schrift)
	if d.titel:
		draw_multiline_string(f, Vector2((g.x - breit) / 2, y + f.get_ascent(titel_g)), d.titel, HORIZONTAL_ALIGNMENT_CENTER, breit, titel_g, -1, c)
	if d.text:
		draw_multiline_string(f2, Vector2((g.x - breit) / 2, y + h1 + (text_g * 0.5 if h1 else 0.0) + f2.get_ascent(text_g)), d.text, HORIZONTAL_ALIGNMENT_CENTER, breit, text_g, -1, Color(c, 0.9))


## Größte Schrift, bei der kein Wort breiter als der Platz ist
static func _passt(f: Font, t: String, breit: float, gross: float, klein: float) -> int:
	var g := int(gross)
	while g > klein:
		var gut := true
		for w in t.split(" "):
			gut = gut and f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, g).x <= breit
		if gut:
			break
		g = int(g * 0.92)
	return maxi(g, 8)


## Rechnet das Plakat einmal in ein Bild mit Verkleinerungsstufen
static func malen(e: Dictionary, eltern: Node, lang := 1536) -> ImageTexture:
	var n := normal(e)
	var geladen := [n.pfad == "", null]
	if n.pfad:
		BildFeld.hole(n.pfad, 2048, func(t: Texture2D) -> void:
			geladen[1] = t
			geladen[0] = true)
	while not geladen[0]:
		await eltern.get_tree().process_frame
	var v := verhaeltnis(n, geladen[1])
	var s := SubViewport.new()
	s.disable_3d = true
	s.size = Vector2i(lang, maxi(int(lang / v), 16)) if v >= 1.0 else Vector2i(maxi(int(lang * v), 16), lang)
	s.render_target_update_mode = SubViewport.UPDATE_ONCE
	var b := PosterBlatt.new(2048)
	b.size = s.size
	s.add_child(b)
	eltern.add_child(s)
	b.zeige(n)
	await RenderingServer.frame_post_draw
	s.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var i := s.get_texture().get_image()
	s.queue_free()
	if i == null or i.is_empty():
		return null
	i.convert(Image.FORMAT_RGB8)
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)
