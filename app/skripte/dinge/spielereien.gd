class_name Spielereien
extends RefCounted
## Die vielen Kleinigkeiten: Kugelpendel, Lampe, Lavalampe, Radio, Ente, Papierball, Uhr, Aquarium, Server, Flugzeuge, Spielautomat, Umgebungston.


class Kugelpendel:
	extends Node3D
	const L := 0.095
	const AB := 0.0211
	var _kugeln: Array[MeshInstance3D] = []
	var _w: PackedFloat32Array = [0, 0]      # links, rechts (nach außen positiv)
	var _v: PackedFloat32Array = [0, 0]
	var _n: PackedInt32Array = [1, 1]
	var klicks := 0
	var _hand: Hand

	func _init(raum: String) -> void:
		name = "Kugelpendel"
		Lager.bild("kugelpendel", raum, self)
		for i in 5:
			_kugeln.append(Lager.bild("pendelkugel", raum, self, Vector3((i - 2) * AB, 0.138, 0)))
		var t := Taster.neu(self, Vector3(0, 0.055, 0), Vector3(0.15, 0.09, 0.08), Callable())
		t.gedrueckt.connect(_packen)
		t.gezogen.connect(func(_h: Hand, wo: Vector3) -> void: _ziehen(wo.x))
		t.losgelassen.connect(func(_h: Hand) -> void: _hand = null)
		set_process(false)

	func _packen(h: Hand, wo: Vector3) -> void:
		_hand = h
		_ziehen(wo.x)
		if not h.has_meta("finger"):
			anstossen(0 if wo.x < 0 else 1, 0.75)

	func anstossen(seite: int, winkel: float, anzahl := 1) -> void:
		_w[seite] = winkel
		_v[seite] = 0
		_n[seite] = anzahl
		_w[1 - seite] = 0
		_v[1 - seite] = 0
		set_process(true)

	func _ziehen(x: float) -> void:
		var s := 0 if x < 0 else 1
		var w := clampf((absf(x) - AB * 2) / L, 0.0, 0.9)
		if w > 0.05 and _hand and _hand.has_meta("finger"):
			anstossen(s, w)

	func _process(dt: float) -> void:
		dt = minf(dt, 0.04) / 4
		for k in 4:
			for s in 2:
				_v[s] -= sin(_w[s]) * 9.81 / L * dt
				_v[s] *= 1.0 - 0.16 * dt
				_w[s] += _v[s] * dt
				if _w[s] < 0:                      # Stoß durch die Reihe
					_w[s] = 0
					var u := -_v[s] * 0.985
					_v[s] = 0
					if u > 0.12:
						_v[1 - s] = u
						_n[1 - s] = _n[s]
						klicks += 1
						Klang.spiele("pendel", global_position + Vector3(0, 0.05, 0), clampf(u * 0.05, 0.02, 0.45), randf_range(0.98, 1.03))
		for i in 5:
			var a := 0.0
			if i < _n[0]:
				a = -_w[0]
			if i > 4 - _n[1] and _w[1] > 0:
				a = _w[1]
			_kugeln[i].rotation.z = a
		if maxf(_w[0], _w[1]) < 0.012 and maxf(absf(_v[0]), absf(_v[1])) < 0.13:
			for i in 5:
				_kugeln[i].rotation.z = 0
			set_process(false)


class Lampe:
	extends Ding
	var an := true
	var _schirm: MeshInstance3D
	var _schein: MeshInstance3D

	func _init(raum_ := "chef") -> void:
		super("tischlampe", raum_)

	func _bild_bauen() -> void:
		super()
		_schirm = Lager.bild("tischlampe_schirm", raum, bild)
		_schein = MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(0.95, 0.95)
		_schein.mesh = q
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_add;
#include \"res://shader/gemeinsam.gdshaderinc\"
void fragment() { float r = length(UV * 2.0 - 1.0); ALBEDO = tonwert(vec3(1.0, 0.66, 0.36) * 0.16 * pow(max(1.0 - r, 0.0), 2.2) * smoothstep(0.02, 0.2, r)); }"
		_schein.material_override = m
		_schein.position.y = 0.0016
		_schein.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bild.add_child(_schein)
		var t := Taster.neu(self, Vector3(0.046, 0.018, 0.030), Vector3(0.05, 0.05, 0.03), func(h: Hand, _p: Vector3) -> void: schalten(h))
		t.rotation.x = -PI / 2
		var o := Taster.neu(self, Vector3(0, 0.248, 0), Vector3(0.19, 0.12, 0.19), func(h: Hand, _p: Vector3) -> void:
			if not h.has_meta("finger"):
				schalten(h))
		o.weite = 2.5

	func schalten(_h: Hand = null) -> void:
		an = not an
		Klang.spiele("schalter_an" if an else "schalter_aus", global_position, 0.5, 1.15)
		_zeigen()

	func benutzen(h: Hand, an_: bool) -> void:
		if an_:
			schalten(h)

	func _zeigen() -> void:
		_schirm.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.30 if an else 0.0) if not an else Vector4(1, 1, 1, 0.42))
		_schein.visible = an and global_basis.y.y > 0.97
		for d in Ding.alle:
			if d != self and is_instance_valid(d.bild):
				var w := d.global_position.distance_to(global_position) if d.is_inside_tree() else 9.0
				if w < 0.6 or d.has_meta("lampe"):
					d.set_meta("lampe", true)
					d.bild.set_instance_shader_parameter("zusatz", Vector3(1.0, 0.66, 0.36) * (0.28 * clampf(1.0 - w / 0.6, 0, 1) if an else 0.0))
		bild.set_instance_shader_parameter("zusatz", Vector3(1.0, 0.66, 0.36) * (0.25 if an else 0.0))

	func _ready() -> void:
		super()
		_zeigen.call_deferred()

	func ruht() -> void:
		_zeigen()

	func im_griff_neu(h: Hand) -> void:
		super(h)
		_schein.visible = false


class Lavalampe:
	extends Ding
	var an := true
	var _glas: MeshInstance3D

	func _init(raum_ := "chef") -> void:
		super("lavalampe", raum_)

	func _bild_bauen() -> void:
		super()
		_glas = Lager.bild("lava_glas", raum, bild)
		Taster.neu(self, Vector3(0, 0.05, 0), Vector3(0.11, 0.09, 0.12), func(_h: Hand, _p: Vector3) -> void: schalten())

	func schalten() -> void:
		an = not an
		Klang.spiele("schalter_an" if an else "schalter_aus", global_position, 0.4, 1.2)
		create_tween().tween_method(func(k: float) -> void: _glas.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, k)), 0.0 if an else 1.0, 1.0 if an else 0.0, 1.2)

	func benutzen(_h: Hand, an_: bool) -> void:
		if an_:
			schalten()


class Radio:
	extends Ding
	var an := false
	var _ton: AudioStreamPlayer3D

	func _init(raum_ := "chef") -> void:
		super("radio", raum_)

	func _ready() -> void:
		super()
		_ton = Klang.schleife("radio", self, 0.55, 2.2)
		Taster.neu(self, Vector3(0, 0.085, 0.055), Vector3(0.26, 0.15, 0.03), func(_h: Hand, _p: Vector3) -> void: schalten(not an))
		schalten(false, true)

	func schalten(an_: bool, still := false) -> void:
		an = an_
		if not still:
			Klang.spiele("schalter_an", global_position, 0.5, 0.85)
		Klang.dauer(_ton, an)
		bild.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.5 if an else 0.0))

	func benutzen(_h: Hand, an_: bool) -> void:
		if an_:
			schalten(not an)

	func zerfallen(_wo: Vector3) -> void:
		schalten(false, true)


class Ente:
	extends Ding
	var gequietscht := 0

	func _init(raum_ := "chef") -> void:
		super("ente", raum_)

	func quietschen(kraft: float) -> void:
		gequietscht += 1
		Klang.spiele("quietsch", global_position, kraft, randf_range(0.92, 1.12))
		var tw := create_tween()
		tw.tween_property(bild, "scale", Vector3(1.10, 0.80, 1.10), 0.06)
		tw.tween_property(bild, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK)

	func benutzen(h: Hand, an_: bool) -> void:
		if an_:
			quietschen(0.8)
			h.puls(0.35, 0.05)

	func aufprall(v: float, _wo: Vector3) -> void:
		if v > 0.9:
			quietschen(clampf(v / 4.0, 0.2, 0.9))


class Papierball:
	extends Ding
	static var im_korb := 0
	var _von := Vector3.ZERO

	func _init(raum_ := "chef") -> void:
		super("papierball", raum_)

	func losgelassen(h: Hand) -> void:
		super(h)
		_von = global_position

	func ruht() -> void:
		super()
		if _von == Vector3.ZERO:
			return
		for d in Ding.alle:
			if d.art != "papierkorb" or not d.is_inside_tree():
				continue
			var l := d.global_transform.affine_inverse() * global_position
			if Vector2(l.x, l.z).length() < 0.125 and l.y > 0 and l.y < 0.32:
				im_korb += 1
				var weit := Vector2(_von.x - d.global_position.x, _von.z - d.global_position.z).length()
				var text := "%d" % im_korb if weit < 1.2 else "%d   %s m" % [im_korb, String.num(weit, 1).replace(".", ",")]
				Hinweis.zeigen(text, d.global_position + Vector3(0, 0.45, 0), 0.0016, 2.0)
				Klang.spiele("fl_ding" if weit > 1.2 else "fl_punkt", d.global_position, 0.45)
				if weit > float(Einst.hole("rekord_papier")):
					Einst.setze("rekord_papier", snappedf(weit, 0.1))
				_von = Vector3.ZERO
				get_tree().create_timer(3.5).timeout.connect(func() -> void:
					if is_instance_valid(self) and haende.is_empty():
						zurueck())
				return
		_von = Vector3.ZERO


class Eiswuerfel:
	extends Ding
	var _rest := 90.0

	func _init(raum_ := "chef") -> void:
		super("eiswuerfel", raum_)

	func _process(dt: float) -> void:
		_rest -= dt                      # schmilzt
		if haende.is_empty() and fliegt_zu == null and not freeze:
			for g in Gefaess.gefaesse:
				if g.offen and not g.kaputt and g.global_basis.y.y > 0.7:
					var l := g.sicht().affine_inverse() * global_position
					if Vector2(l.x, l.z).length() < g.mund_r + 0.012 and l.y > 0.03 and l.y < g.mund_y + 0.03:
						if g.eis_hinein():
							queue_free()
							return
		if _rest < 0:
			if haende.is_empty():
				Flecken.liste.nass(2, global_position, 0.03, 30)
				queue_free()


class Uhr:
	extends Node3D
	var _z: Array[Node3D] = []
	var _s := -1

	func _init(raum: String) -> void:
		name = "Uhr"
		Lager.bild("uhr", raum, self)
		for i in 3:
			_z.append(Lager.bild(["uhr_stunde", "uhr_minute", "uhr_sekunde"][i], raum, self, Vector3(0, 0, 0.0205 + i * 0.003)))

	func _process(_dt: float) -> void:
		var t := Time.get_time_dict_from_system()
		if t.second == _s:
			return
		_s = t.second
		_z[0].rotation.z = -(t.hour % 12 + t.minute / 60.0) * TAU / 12
		_z[1].rotation.z = -(t.minute + t.second / 60.0) * TAU / 60
		_z[2].rotation.z = -t.second * TAU / 60
		var k := get_viewport().get_camera_3d()
		if k and k.global_position.distance_to(global_position) < 2.6:
			Klang.spiele("tick", global_position, 0.10)


class Aquarium:
	extends Node3D
	const FISCH := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
uniform float schreck = 0.0;
varying vec3 farbe;
varying float oben;
vec3 bahn(float t, vec4 c) {
	float s = c.x * 6.2831;
	return vec3(sin(t + s) * 0.72 + sin(t * 2.3 + s) * 0.08, c.y * 0.52 - 0.24 + sin(t * 1.7 + s) * 0.03, cos(t * 1.31 + s * 1.7) * 0.13);
}
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = TIME * c.z * 0.55 + schreck * 1.4 * sin(c.x * 40.0);
	vec3 p = bahn(t, c);
	vec3 v = normalize(bahn(t + 0.05, c) - p);
	v.y *= 0.4;
	v = normalize(v);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), v));
	vec3 y = cross(v, x);
	vec3 q = VERTEX;
	q.x += sin(TIME * (7.0 + 5.0 * c.z) + c.x * 50.0 + q.z * 5.5) * 0.10 * smoothstep(-0.4, 0.6, q.z);
	VERTEX = p + (x * q.x + y * q.y - v * q.z) * c.w;
	vec3 n = x * NORMAL.x + y * NORMAL.y - v * NORMAL.z;
	oben = n.y * 0.5 + 0.5;
	farbe = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 licht = vec3(0.42, 0.62, 0.70) * warm_staerke * schalter.x * mix(0.25, 1.2, oben) + akzent_licht * schalter.y * 0.12 + vec3(0.03, 0.05, 0.07);
	ALBEDO = tonwert(farbe * licht + farbe * 0.02);
}"
	const BLASEN := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_add, skip_vertex_transform;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
varying float hell;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = fract(TIME * c.y * 0.22 + c.x);
	vec3 p = vec3(c.z + sin(t * 17.0 + c.x * 30.0) * 0.012, -0.29 + t * 0.58, c.w + cos(t * 15.0 + c.x * 20.0) * 0.012);
	vec3 o = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	float s = 0.0028 + 0.0045 * fract(c.x * 7.3) * (0.5 + t);
	VERTEX = (VIEW_MATRIX * vec4(o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s, 1.0)).xyz;
	hell = smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.97, t);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = smoothstep(1.0, 0.86, r) * smoothstep(0.55, 0.92, r) * 0.7 + 0.8 * smoothstep(0.28, 0.0, length(p - vec2(-0.35, -0.35)));
	ALBEDO = tonwert(vec3(0.40, 0.60, 0.70) * (warm_staerke * schalter.x + 0.12) + akzent_licht * schalter.y * 0.08) * a * hell;
}"
	const WASSER := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
varying vec3 q;
varying vec3 n;
void vertex() { q = VERTEX; n = NORMAL; }
void fragment() {
	float w = sin(q.x * 31.0 + sin(q.y * 23.0 + TIME * 1.3) * 1.4 + TIME * 0.9) * sin(q.y * 27.0 - TIME * 1.1 + sin(q.x * 19.0 - TIME) * 1.3);
	float k = pow(max(w, 0.0), 5.0) * 0.35;
	float rand = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 4.0);
	vec3 licht = vec3(0.35, 0.60, 0.72) * warm_staerke * schalter.x + akzent_licht * schalter.y * 0.05 + vec3(0.02, 0.04, 0.06);
	float tiefe = 0.10 + 0.10 * smoothstep(0.3, -0.3, q.y);
	ALBEDO = tonwert(vec3(0.05, 0.42, 0.50) * licht * (0.35 + k * 1.2) + licht * rand * 0.5) * (0.35 + rand * 0.5 + step(0.5, n.y) * 0.4);
	ALPHA = clamp(tiefe + rand * 0.25 + step(0.5, n.y) * 0.25, 0.0, 1.0);
}"
	var schreck := 0.0
	var _stoff: ShaderMaterial
	var _ton: AudioStreamPlayer3D

	func _init(_raum: String) -> void:
		name = "Aquarium"
		var saat := RandomNumberGenerator.new()
		saat.seed = 7
		var fische := _viele(Lager.netz("fisch"), FISCH, 16, 0)
		_stoff = fische.material_override
		for i in 16:
			fische.multimesh.set_instance_transform(i, Transform3D())
			fische.multimesh.set_instance_custom_data(i, Color(saat.randf(), saat.randf_range(0.10, 0.95), saat.randf_range(0.5, 1.5), saat.randf_range(0.060, 0.115)))
			var f: Color = [Color(1, 1, 1), Color(0.45, 0.85, 1.2), Color(1.1, 1.0, 0.35), Color(1, 0.55, 0.75)][i % 4]
			fische.multimesh.set_instance_color(i, f)
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		var blasen := _viele(q, BLASEN, 34, 2)
		for i in 34:
			blasen.multimesh.set_instance_transform(i, Transform3D())
			blasen.multimesh.set_instance_custom_data(i, Color(saat.randf(), saat.randf_range(0.7, 1.5), -0.55 if i < 22 else 0.42, 0.06 if i < 22 else -0.08))
		var w := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.835, 0.60, 0.455)
		w.mesh = b
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = WASSER
		Lager.mitschalten(m, "kantine")
		m.render_priority = 3
		w.material_override = m
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)
		for s: float in [1.0, -1.0]:
			var t := Taster.neu(self, Vector3(0, 0, 0.232 * s), Vector3(1.8, 0.60, 0.012), func(_h: Hand, p: Vector3) -> void: klopfen(p), 0.0 if s > 0 else PI)
			t.weite = 2.5
		_ton = Klang.schleife("aquarium", self, 0.30, 1.2)
		_ton.ready.connect(func() -> void: Klang.dauer(_ton, true))
		visibility_changed.connect(func() -> void: Klang.dauer(_ton, is_visible_in_tree()))

	func _viele(netz: Mesh, code: String, n: int, rang: int) -> MultiMeshInstance3D:
		var k := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = netz
		mm.instance_count = n
		k.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = code
		Lager.mitschalten(m, "kantine")
		m.render_priority = rang
		k.material_override = m
		k.custom_aabb = AABB(Vector3(-0.95, -0.35, -0.25), Vector3(1.9, 0.7, 0.5))
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(k)
		return k

	func klopfen(p: Vector3) -> void:
		Klang.spiele("glas_klopf", global_transform * p, 0.5, 0.6)
		schreck = 1.0
		create_tween().tween_method(func(w: float) -> void:
			schreck = w
			_stoff.set_shader_parameter("schreck", w), 1.0, 0.0, 2.6).set_ease(Tween.EASE_OUT)


class Server:
	extends MultiMeshInstance3D
	const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include \"res://shader/gemeinsam.gdshaderinc\"
varying flat vec4 w;
void vertex() { w = INSTANCE_CUSTOM; }
void fragment() {
	float t = TIME * (1.5 + 7.0 * w.y) + w.x * 40.0;
	float an = step(0.45, fract(sin(floor(t) * 12.9898 + w.x * 78.233) * 43758.5453));
	vec3 c = w.z < 0.62 ? vec3(0.05, 1.0, 0.35) : w.z < 0.86 ? vec3(0.10, 0.50, 1.0) : vec3(1.0, 0.45, 0.05);
	ALBEDO = tonwert(c * (0.06 + 1.5 * an));
}"
	var _ton: AudioStreamPlayer3D

	func _init() -> void:
		name = "Server"
		var b := BoxMesh.new()
		b.size = Vector3(0.007, 0.005, 0.002)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = CODE
		b.material = m
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = b
		multimesh.instance_count = 96
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var r := RandomNumberGenerator.new()
		r.seed = 3
		for i in 96:
			@warning_ignore("integer_division")
			var reihe := i / 6
			multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(0.10 + (i % 6) * 0.018, -0.84 + reihe * 0.103, 0.006)))
			multimesh.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), 0))

	func _ready() -> void:
		_ton = Klang.schleife("server", self, 0.22, 1.0)
		Klang.dauer(_ton, is_visible_in_tree())
		visibility_changed.connect(func() -> void: Klang.dauer(_ton, is_visible_in_tree()))


class Luftverkehr:
	extends MultiMeshInstance3D
	const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_add, skip_vertex_transform;
#include \"res://shader/gemeinsam.gdshaderinc\"
varying flat vec4 w;
varying float hell;
void vertex() {
	w = INSTANCE_CUSTOM;
	vec3 von = MODEL_MATRIX[3].xyz;
	vec3 nach = von + MODEL_MATRIX[0].xyz * 170.0;
	float t = fract(TIME * w.y + w.x);
	vec3 p = mix(von, nach, t) + vec3(0.0, sin(t * 6.28) * 1.5, 0.0) + normalize(nach - von) * w.z * 1.2;
	float takt = fract(TIME * 0.8 + w.x * 3.0);
	hell = w.w < 0.5 ? step(0.5, takt) : w.w < 1.5 ? step(takt, 0.06) + step(abs(takt - 0.14), 0.03) : 1.0;
	hell *= smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.92, t);
	float s = length(p - CAMERA_POSITION_WORLD) * (w.w > 0.5 && w.w < 1.5 ? 0.0042 : 0.0026);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(VERTEX.xy * s, 0.0);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	vec3 c = w.w < 0.5 ? vec3(1.0, 0.07, 0.04) : w.w < 1.5 ? vec3(1.0, 0.97, 0.92) * 1.8 : vec3(1.0, 0.85, 0.55) * 0.6;
	ALBEDO = tonwert(c * pow(max(1.0 - r, 0.0), 2.0) * 1.6 * hell);
}"

	func _init() -> void:
		name = "Luftverkehr"
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = CODE
		q.material = m
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = q
		# Start, Ziel, Dauer in s: nach Westen, Norden und Osten sichtbar
		var wege := [[Vector3(-150, 26, -120), Vector3(-120, 44, 110), 95.0], [Vector3(-110, 16, 90), Vector3(-160, 22, -90), 70.0], [Vector3(-90, 38, -150), Vector3(120, 52, -140), 120.0],
			[Vector3(110, 20, -130), Vector3(-80, 12, -150), 85.0], [Vector3(150, 30, -90), Vector3(140, 42, 110), 100.0], [Vector3(-130, 7, 30), Vector3(-125, 12, -70), 48.0]]
		multimesh.instance_count = wege.size() * 3
		for i in wege.size():
			var a: Vector3 = wege[i][0]
			var d := ((wege[i][1] as Vector3) - a) / 170.0
			for k in 3:
				multimesh.set_instance_transform(i * 3 + k, Transform3D(Basis(d, Vector3.UP, Vector3.BACK), a))
				multimesh.set_instance_custom_data(i * 3 + k, Color(fmod(i * 0.37, 1.0), 1.0 / float(wege[i][2]), [0.0, 0.7, -0.9][k], k))
		custom_aabb = AABB(Vector3(-170, -5, -170), Vector3(340, 80, 340))
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Spielautomat: Neon-Schlange auf eigenem Bildschirm, Stick lenkt
class Automat:
	extends Schirm
	const FELD := Vector2(1920, 1476)
	var app: AppBasis
	var _greifer: Greifer
	var am_spielen := false

	func _init(g: Greifer = null) -> void:
		super(Vector2i(960, 738), Vector2(0.52, 0.40))
		_greifer = g
		name = "Automat"
		ansicht.size_2d_override = Vector2i(FELD)
		ansicht.size_2d_override_stretch = true

	func _ready() -> void:
		super()
		rate = func() -> float: return maxf(app.rate, 1.0) if _nah() or am_spielen else 1.0
		var grund := ColorRect.new()
		grund.color = Color(0.012, 0.03, 0.035)
		grund.set_anchors_preset(Control.PRESET_FULL_RECT)
		grund.theme = UI.thema()
		ansicht.add_child(grund)
		app = load("res://skripte/apps/schlange.gd").new()
		app.size = Vector2(1920, 1080)
		app.position = Vector2(0, 150)
		app.custom_minimum_size = app.size
		grund.add_child(app)
		app.bauen()
		for z: Array in [["LEVEL 42 ARCADE", 40, 92, Color(0.25, 0.95, 0.7)], ["Abzug startet, Stick lenkt", 1290, 44, UI.LEISE]]:
			var l := UI.text(z[0], z[2], 800, z[3])
			l.position = Vector2(0, z[1])
			l.size = Vector2(1920, 110)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grund.add_child(l)

	func _pixel(p: Vector3) -> Vector2:
		return Vector2(p.x / mass.x + 0.5, 0.5 - p.y / mass.y) * FELD

	## Steht jemand davor?
	func _nah() -> bool:
		if _greifer == null or not is_visible_in_tree():
			return false
		var l := global_transform.affine_inverse() * _greifer.spieler.kamera.global_position
		return l.z > 0.15 and l.z < 1.15 and absf(l.x) < 0.6

	## Gibt Hände und Sticks frei. Auch wenn der Raum schlafen geht, weil man sich mitten im Spiel woandershin versetzt.
	func _aufhoeren() -> void:
		if not am_spielen:
			return
		am_spielen = false
		for h in _greifer.haende:
			h.belegt = false
		_greifer.spieler.stick_belegt = [false, false]
		if app._laeuft:
			app._ende("Bis zum nächsten Mal")

	func _notification(was: int) -> void:
		if was == NOTIFICATION_DISABLED:
			_aufhoeren()

	func _process(dt: float) -> void:
		super(dt)
		var nah := _nah()
		var laeuft: bool = app._laeuft
		if am_spielen and (not laeuft or not nah):
			_aufhoeren()
		if not nah:
			return
		if not laeuft:
			for h in _greifer.haende:
				if h.druck_neu and h.haelt == null and not h.maus:
					app._start()
					am_spielen = true
					h.puls(0.5, 0.03)
			return
		am_spielen = true
		wecken()
		_greifer.spieler.stick_belegt = [true, true]
		for h in _greifer.haende:
			h.belegt = true
			if h.stick.length() > 0.35:
				app._ziel = app._weg[0] + Vector2(h.stick.x, -h.stick.y).normalized() * 220
				app._maus = true


class Umgebung:
	extends Node
	var _raum: AudioStreamPlayer
	var _stadt: AudioStreamPlayer
	var _spieler: Spieler
	var _ort := Vector3.ZERO
	var _weg := 0.0
	var _links := false
	var schritte := 0

	func _init(s: Spieler) -> void:
		name = "Umgebung"
		_spieler = s

	func _ready() -> void:
		_raum = _neu("raumton")
		_stadt = _neu("stadt")
		Einst.geaendert.connect(func(n: String) -> void:
			if n == "umgebung":
				_laut())
		_laut()

	func _neu(t: String) -> AudioStreamPlayer:
		var p := AudioStreamPlayer.new()
		p.stream = Klang.ton(t, true)
		add_child(p)
		return p

	func _laut() -> void:
		var u: float = Einst.hole("umgebung")
		for z: Array in [[_raum, 0.16], [_stadt, 0.12]]:
			var p: AudioStreamPlayer = z[0]
			p.volume_db = linear_to_db(maxf(u * z[1], 0.0001))
			if u > 0.01 and not p.playing:
				p.play()
			elif u <= 0.01:
				p.stop()

	func _process(_dt: float) -> void:
		var o := _spieler.kamera.global_position
		var d := Vector2(o.x - _ort.x, o.z - _ort.z).length()
		_ort = o
		if d > 0.4 or not Einst.hole("schritte"):
			return
		_weg += d if d > 0.003 else -_weg * 0.02
		if _weg > 0.72:
			_weg = 0
			_links = not _links
			schritte += 1
			Klang.spiele("schritt1" if _links else "schritt2", Vector3(o.x, 0.05, o.z), 0.22, randf_range(0.93, 1.07))
