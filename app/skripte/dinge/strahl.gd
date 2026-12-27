class_name Strahl
extends MeshInstance3D
## Dünner Flüssigkeitsstrahl als Wurfbahn. Füllt Gefäße, in die er fällt, sonst gibt es eine Pfütze.

const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_premul_alpha, cull_disabled, skip_vertex_transform;
#include \"res://shader/gemeinsam.gdshaderinc\"
uniform vec2 schalter = vec2(1.0);
instance uniform vec3 von = vec3(0.0);
instance uniform vec3 tempo = vec3(0.0);
instance uniform vec4 farbe : source_color = vec4(0.6, 0.8, 1.0, 0.5);
instance uniform vec2 mass = vec2(0.3, 0.003);
varying vec3 n;
void vertex() {
	float t = UV.y * mass.x;
	vec3 p = von + tempo * t + vec3(0.0, -4.9 * t * t, 0.0);
	vec3 v = normalize(tempo + vec3(0.0, -9.8 * t, 0.0) + vec3(1e-4, 0.0, 1e-4));
	vec3 a = normalize(cross(v, vec3(0.31, 0.12, 0.94)));
	vec3 b = cross(v, a);
	float r = mass.y * (1.0 - 0.35 * UV.y) * (1.0 + 0.18 * sin(UV.y * 26.0 - TIME * 31.0) * UV.y);
	n = a * VERTEX.x + b * VERTEX.z;
	VERTEX = (VIEW_MATRIX * vec4(p + n * r, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * n;
}
void fragment() {
	float rand = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	vec3 licht = vec3(0.34, 0.30, 0.25) * warm_staerke * schalter.x + akzent_licht * schalter.y * 0.16 + vec3(0.05, 0.05, 0.08);
	float a = clamp(farbe.a * 0.8 + rand * 0.3, 0.0, 1.0);
	ALBEDO = tonwert(farbe.rgb * licht * (0.8 + 1.0 * rand) + vec3(0.22) * rand * licht) * a;
	ALPHA = a;
}"
static var _netz: ArrayMesh
static var _stoff: ShaderMaterial
var _ab := 0.0
var trifft: Gefaess
var ziel := Vector3.ZERO


func _init() -> void:
	if _netz == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 15:
			for k in 7:
				st.set_uv(Vector2(k / 6.0, i / 14.0))
				st.add_vertex(Vector3(cos(k * TAU / 6), 0, sin(k * TAU / 6)))
		for i in 14:
			for k in 6:
				var a := i * 7 + k
				for q in [a, a + 7, a + 1, a + 1, a + 7, a + 8]:
					st.add_index(q)
		_netz = st.commit()
		_stoff = ShaderMaterial.new()
		_stoff.shader = Shader.new()
		_stoff.shader.code = CODE
		_stoff.render_priority = 5
		Lager.mitschalten(_stoff, "hier")
	mesh = _netz
	material_override = _stoff
	custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 8, 120))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


## Zeigt den Strahl für dieses Bild und lässt menge Liter ankommen. unten: tiefster Punkt, falls bekannt (Becken).
func fliessen(von: Vector3, v: Vector3, dicke: float, stoff: Dictionary, menge: float, dt: float, ohne: Gefaess = null, unten := -INF) -> void:
	visible = true
	var f: Color = stoff.farbe
	trifft = null
	var beste := 1.2
	for g in Gefaess.gefaesse:
		if g == ohne or g.kaputt or not g.offen or not g.is_visible_in_tree():
			continue
		var t := g.sicht()
		if t.basis.y.y < 0.55:
			continue
		var o := t * Vector3(0, g.mund_y, 0)
		if o.y > von.y - 0.004:
			continue
		var zeit := _fallzeit(von.y - o.y, v.y)
		var p := von + v * zeit + Vector3(0, -4.9 * zeit * zeit, 0)
		if zeit < beste and Vector2(p.x - o.x, p.z - o.z).length() < g.mund_r + 0.006:
			beste = zeit
			trifft = g
	if trifft:
		trifft.fuellen(menge, stoff)
		beste += 0.03
	else:
		var p := von
		var welt := get_world_3d()
		var raus: Array[RID] = []
		if ohne:
			raus.append(ohne.get_rid())
		for i in 10:
			var t := (i + 1) * 0.075
			var q := von + v * t + Vector3(0, -4.9 * t * t, 0)
			if q.y < unten:
				beste = _fallzeit(von.y - unten, v.y)
				ziel = Vector3(q.x, unten, q.z)
				break
			var s := Kollision.strahl(welt, p, q, Kollision.WELT | Kollision.DINGE, raus)
			if s:
				beste = lerpf(t - 0.075, t, p.distance_to(s.position) / maxf(p.distance_to(q), 0.0001))
				ziel = s.position
				_ab -= dt
				if _ab <= 0 and unten == -INF:
					_ab = 0.12
					if (s.normal as Vector3).y > 0.6:
						Flecken.liste.nass(2, s.position, clampf(0.012 + menge * 6, 0.012, 0.03), 45)
					Dunst.spritzer(s.position, 2, f.lightened(0.2), 0.5)
				break
			p = q
	set_instance_shader_parameter("von", von)
	set_instance_shader_parameter("tempo", v)
	set_instance_shader_parameter("mass", Vector2(beste, dicke))
	set_instance_shader_parameter("farbe", f)


static func _fallzeit(h: float, vy: float) -> float:
	return (vy + sqrt(maxf(vy * vy + 19.6 * h, 0.0))) / 9.8
