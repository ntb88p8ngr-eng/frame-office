class_name Meditation
extends Node3D
## Leben im Meditationsraum: Räucherstäbchen, Kerzen, Gong, Klangschale, Brunnen und der Traumfänger mit seinem Geheimnis.

signal traum                          ## der Traumfänger wurde berührt

const FLAMME := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
uniform float eigen = 0.0;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 x = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float f = 0.86 + 0.10 * sin(TIME * 9.0 + eigen * 17.0) + 0.06 * sin(TIME * 23.0 + eigen * 5.0);
	float neig = 0.18 * sin(TIME * 2.1 + eigen * 9.0) * (VERTEX.y / 0.05);
	VERTEX = (VIEW_MATRIX * vec4(o + x * (VERTEX.x + neig * 0.012) + vec3(0.0, VERTEX.y * f, 0.0), 1.0)).xyz;
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float b = sqrt(max(p.y, 0.0)) * (1.0 - p.y) * 1.65;
	float k = smoothstep(b, b * 0.35, abs(p.x)) * smoothstep(0.0, 0.10, p.y);
	vec3 c = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.82, 0.42), smoothstep(0.75, 0.1, p.y + abs(p.x)));
	ALBEDO = c * k * 1.5 + vec3(0.05, 0.12, 0.45) * smoothstep(0.25, 0.0, p.y) * k;
}"

var _haupt: Node3D
var _spitzen: Array[Vector3] = []
var _rauch := 0.0
var _faenger: Node3D
var _schwung := 0.0
var _brunnen: AudioStreamPlayer3D
var _strahl: MeshInstance3D
var _gong: Node3D
var _gong_kraft := 0.0


func _init(h: Node3D) -> void:
	_haupt = h


func _ort(n: String) -> Transform3D:
	return _haupt.welt.lage(n)


func _ready() -> void:
	name = "Meditation"
	_raeucherstaebchen()
	_kerzen()
	_gong_bauen()
	_schale()
	_brunnen_bauen()
	_traumfaenger()


static func _netz(prim: PrimitiveMesh, farbe: Color, ort: Vector3, eltern: Node3D, leucht := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _gefaerbt(prim, farbe, leucht)
	m.position = ort
	eltern.add_child(m)
	Lager.beleuchten(m, "medi")
	return m


## Grundform mit der Farbe, wie sie der Shader der Dinge erwartet
static func _gefaerbt(prim: Mesh, farbe: Color, leucht := 0.0, rau := 0.6, metall := 0.0) -> ArrayMesh:
	var a := prim.surface_get_arrays(0)
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	c.resize(n)
	u.resize(n)
	u2.resize(n)
	c.fill(Color(farbe.r, farbe.g, farbe.b, 1.0))
	u.fill(Vector2(rau, metall))
	u2.fill(Vector2(leucht, 0))
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = u2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _raeucherstaebchen() -> void:
	var t := _ort("raeucher")
	var h := Node3D.new()
	h.transform = t
	add_child(h)
	var brett := BoxMesh.new()
	brett.size = Vector3(0.26, 0.012, 0.045)
	_netz(brett, Color(0.42, 0.26, 0.15), Vector3(0, 0.006, 0), h)
	for i in 3:
		var s := CylinderMesh.new()
		s.top_radius = 0.0012
		s.bottom_radius = 0.0014
		s.height = 0.17 - i * 0.022
		s.radial_segments = 6
		var m := _netz(s, Color(0.36, 0.22, 0.14), Vector3.ZERO, h)
		var fuss := Vector3(-0.07 + i * 0.07, 0.012, 0)
		var neig := Vector3(0.16 + i * 0.05, 1, 0.06 * (i - 1)).normalized()
		m.basis = Basis(Quaternion(Vector3.UP, neig))
		m.position = fuss + neig * s.height / 2
		var spitze := fuss + neig * s.height
		_spitzen.append(h.global_transform * spitze)
		var g := SphereMesh.new()
		g.radius = 0.0026
		g.height = 0.006
		g.radial_segments = 8
		g.rings = 4
		var glut := MeshInstance3D.new()
		glut.mesh = g
		glut.material_override = Lager.additiv(Color(1.0, 0.30, 0.06))
		glut.position = spitze
		h.add_child(glut)


func _kerzen() -> void:
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(0.026, 0.05)
		q.center_offset = Vector3(0, 0.022, 0)
		var m := MeshInstance3D.new()
		m.mesh = q
		var s := ShaderMaterial.new()
		s.shader = Shader.new()
		s.shader.code = FLAMME
		s.set_shader_parameter("eigen", i * 0.37)
		s.render_priority = 5
		m.material_override = s
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		m.global_position = _ort("kerze%d" % i).origin + Vector3(0, 0.006, 0)


func _gong_bauen() -> void:
	var t := _ort("gong")
	_gong = Node3D.new()
	add_child(_gong)
	_gong.global_transform = Transform3D(t.basis, t.origin + Vector3(0, 0.50, 0))      # Drehpunkt oben an der Stange
	var s := CylinderMesh.new()
	s.top_radius = 0.33
	s.bottom_radius = 0.35
	s.height = 0.035
	s.radial_segments = 40
	var m := MeshInstance3D.new()
	m.mesh = _gefaerbt(s, Color(0.78, 0.58, 0.28), 0.0, 0.35, 1.0)
	m.rotation.x = PI / 2
	m.position.y = -0.50
	_gong.add_child(m)
	Lager.beleuchten(m, "medi")
	var k := SphereMesh.new()
	k.radius = 0.075
	k.height = 0.05
	var b := MeshInstance3D.new()
	b.mesh = _gefaerbt(k, Color(0.88, 0.68, 0.34), 0.0, 0.3, 1.0)
	b.position = Vector3(0, -0.50, 0.018)
	b.rotation.x = PI / 2
	_gong.add_child(b)
	Lager.beleuchten(b, "medi")
	Taster.neu(_gong, Vector3(0, -0.50, 0.02), Vector3(0.68, 0.68, 0.05), func(h: Hand, _w: Vector3) -> void:
		_gong_kraft = 1.0
		h.puls(0.8, 0.12)
		Klang.spiele("gong", _gong.global_position + Vector3(0, -0.5, 0), 1.0))


func _schale() -> void:
	var t := _ort("klangschale")
	var s := CylinderMesh.new()
	s.top_radius = 0.075
	s.bottom_radius = 0.045
	s.height = 0.06
	s.cap_top = false
	s.radial_segments = 28
	var m := MeshInstance3D.new()
	m.mesh = _gefaerbt(s, Color(0.80, 0.62, 0.32), 0.0, 0.35, 1.0)
	add_child(m)
	m.global_transform = Transform3D(Basis(), t.origin + Vector3(0, 0.045, 0))
	Lager.beleuchten(m, "medi")
	var kissen := CylinderMesh.new()
	kissen.top_radius = 0.06
	kissen.bottom_radius = 0.07
	kissen.height = 0.018
	_netz(kissen, Color(0.55, 0.16, 0.22), Vector3.ZERO, self).global_position = t.origin + Vector3(0, 0.009, 0)
	Taster.neu(m, Vector3(0, 0.0, 0), Vector3(0.16, 0.09, 0.16), func(h: Hand, _w: Vector3) -> void:
		h.puls(0.4, 0.2)
		Klang.spiele("klangschale", m.global_position, 0.9, randf_range(0.98, 1.03)))


func _brunnen_bauen() -> void:
	var o := _ort("brunnen").origin
	_brunnen = Klang.schleife("bach", self, 0.22, 1.2)
	_brunnen.global_position = o
	var c := CylinderMesh.new()
	c.top_radius = 0.008
	c.bottom_radius = 0.012
	c.height = 0.19
	c.radial_segments = 8
	c.cap_top = false
	c.cap_bottom = false
	_strahl = MeshInstance3D.new()
	_strahl.mesh = c
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled, fog_disabled, blend_add, depth_draw_never;\nvoid fragment() {\n\tfloat s = 0.5 + 0.5 * sin(UV.y * 26.0 - TIME * 22.0 + sin(UV.x * 12.0) * 1.5);\n\tALBEDO = vec3(0.30, 0.34, 0.38) * (0.25 + 0.55 * s);\n}"
	_strahl.material_override = m
	_strahl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strahl)
	_strahl.global_position = o + Vector3(0, -0.095, 0)


## Reif mit gewebtem Netz, Perlen und Federn
## liegend: die Bänder fallen nicht gerade herunter, sondern liegen kürzer und aufgefächert da
static func traumfaenger_netz(r := 0.36, liegend := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ecke := [0]
	var rohr := func(p: PackedVector3Array, dick: float, f: Color, n: int, zu: bool) -> void:
		var o: int = ecke[0]
		for i in p.size():
			var a := p[(i + 1) % p.size()] if zu or i < p.size() - 1 else p[i]
			var b := p[i - 1] if zu or i > 0 else p[i]
			var t := (a - b).normalized()
			var u := t.cross(Vector3(0.13, 0.2, 1)).normalized()
			var v := t.cross(u)
			for k in n:
				var w := k * TAU / n
				var q := u * cos(w) + v * sin(w)
				st.set_color(f)
				st.set_normal(q)
				st.set_uv(Vector2(0.7, 0))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(p[i] + q * dick)
		ecke[0] += p.size() * n
		for i in (p.size() if zu else p.size() - 1):
			for k in n:
				var a0 := o + i * n + k
				var a1 := o + i * n + (k + 1) % n
				var b0 := o + ((i + 1) % p.size()) * n + k
				var b1 := o + ((i + 1) % p.size()) * n + (k + 1) % n
				for q in [a0, b0, a1, a1, b0, b1]:
					st.add_index(q)
	var ring := PackedVector3Array()
	for i in 56:
		ring.append(Vector3(cos(i * TAU / 56), sin(i * TAU / 56), 0) * r)
	rohr.call(ring, 0.011, Color(0.62, 0.38, 0.22), 8, true)
	# Netz: jede Runde hängt in der Mitte der vorigen
	var runde := PackedVector3Array()
	for i in 14:
		runde.append(Vector3(cos(i * TAU / 14 + 0.2), sin(i * TAU / 14 + 0.2), 0) * r)
	for tiefe in 7:
		var neu := PackedVector3Array()
		var faden := PackedVector3Array()
		for i in 14:
			var a := runde[i]
			var b := runde[(i + 1) % 14]
			var m := (a + b) / 2 * (0.93 if tiefe == 0 else 0.90)
			neu.append(m)
			faden.append(a)
			faden.append(m)
		rohr.call(faden, 0.0016, Color(0.93, 0.88, 0.76), 4, true)
		runde = neu
	for i in 7:
		var p := Vector3(cos(i * 2.4), sin(i * 2.4), 0) * r * (0.35 + 0.08 * i)
		rohr.call(PackedVector3Array([p + Vector3(0, -0.007, 0), p + Vector3(0, 0.007, 0)]), 0.008, [Color(0.20, 0.62, 0.62), Color(0.90, 0.45, 0.20), Color(0.85, 0.72, 0.30)][i % 3], 7, false)
	# Bänder mit Federn
	for i in 5:
		var x := (i - 2) * r * 0.42
		var y0 := -sqrt(maxf(r * r - x * x, 0))
		var l := (0.20 + 0.09 * (2 - absi(i - 2))) * (0.45 if liegend else 1.0)
		var lage := Transform3D()
		if liegend:
			lage = Transform3D(Basis(Vector3.BACK, [-0.62, -0.22, 0.10, 0.36, 0.52][i]), Vector3(x, y0, 0)) * Transform3D(Basis(), Vector3(-x, -y0, 0))
		rohr.call(lage * PackedVector3Array([Vector3(x, y0, 0), Vector3(x + (0.012 if liegend else 0.0), y0 - l * 0.5, 0.002), Vector3(x, y0 - l, 0.004)]), 0.002, Color(0.55, 0.36, 0.22), 4, false)
		rohr.call(lage * PackedVector3Array([Vector3(x, y0 - l + 0.012, 0), Vector3(x, y0 - l - 0.006, 0)]), 0.009, [Color(0.90, 0.45, 0.20), Color(0.20, 0.62, 0.62)][i % 2], 7, false)
		var o: int = ecke[0]
		var fl := 0.17
		for k in 9:                              # Feder
			var t := k / 8.0
			var b := 0.024 * pow(sin(PI * minf(t * 0.92 + 0.06, 1.0)), 0.7) * (1.0 + 0.12 * sin(k * 2.3))
			for s in [-1.0, 0.0, 1.0]:
				st.set_color(Color(0.92, 0.88, 0.80).lerp([Color(0.30, 0.18, 0.12), Color(0.15, 0.40, 0.44)][i % 2], clampf(t * 1.6 - 0.75, 0, 1)) * (1.0 if s == 0.0 else 0.93))
				st.set_normal(Vector3(s * 0.4, 0, 1).normalized())
				st.set_uv(Vector2(0.9, 0))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(lage * Vector3(x + s * b, y0 - l - t * fl, 0.008 * sin(t * 3.0) - absf(s) * 0.004))
		ecke[0] += 27
		for k in 8:
			for s in 2:
				var a := o + k * 3 + s
				for q in [a, a + 1, a + 3, a + 1, a + 4, a + 3, a, a + 3, a + 1, a + 1, a + 3, a + 4]:
					st.add_index(q)
	return st.commit()


func _traumfaenger() -> void:
	var t := _ort("traumfaenger")
	_faenger = Node3D.new()
	add_child(_faenger)
	_faenger.global_transform = Transform3D(t.basis, t.origin + Vector3(0, 0.36, 0))
	var m := MeshInstance3D.new()
	m.mesh = traumfaenger_netz()
	m.position.y = -0.0
	_faenger.add_child(m)
	Lager.beleuchten(m, "medi")
	Taster.neu(_faenger, Vector3(0, -0.12, 0), Vector3(0.75, 1.05, 0.10), func(h: Hand, _w: Vector3) -> void: beruehren(h))


func beruehren(h: Hand = null) -> void:
	if _schwung > 3.0:
		return
	_schwung = 9.0
	Wald.vorladen()
	if h:
		h.puls(0.5, 0.3)
	var o := _faenger.global_position
	Klang.spiele("windspiel", o, 1.0)
	for i in 26:
		var w := i * TAU / 26
		var p := o + _faenger.global_basis * (Vector3(cos(w), sin(w), 0) * 0.36)
		Dunst.aus(Dunst.FUNKE, p, _faenger.global_basis * Vector3(cos(w + 1.4), sin(w + 1.4), 0.6) * 0.9, 0.007, randf_range(0.6, 1.3), 1.0, Color(0.45, 1.0, 0.75) if i % 2 else Color(1.0, 0.8, 0.4))
	await get_tree().create_timer(1.5).timeout
	traum.emit()


func _process(dt: float) -> void:
	var da := is_visible_in_tree()
	Klang.dauer(_brunnen, da, 1.0)
	if not da:
		return
	_rauch -= dt
	if _rauch <= 0:
		_rauch = 0.16
		var p := _spitzen[randi() % _spitzen.size()]
		Dunst.aus(Dunst.RAUCH, p, Vector3(randf_range(-0.01, 0.01), 0.17, randf_range(-0.01, 0.01)), 0.009, randf_range(2.4, 3.6), 0.34, Color(0.75, 0.74, 0.76))
	_schwung = maxf(_schwung - dt * 3.0, 0.0)
	_faenger.rotate_y(_schwung * dt)
	if _schwung < 0.05:
		_faenger.rotation.y = lerp_angle(_faenger.rotation.y, _ort("traumfaenger").basis.get_euler().y + 0.12 * sin(Time.get_ticks_msec() * 0.0006), dt)
	_gong_kraft = maxf(_gong_kraft - dt * 0.28, 0.0)
	_gong.rotation.x = sin(Time.get_ticks_msec() * 0.0042) * 0.10 * _gong_kraft
