class_name Teleport
extends Node3D
## Bogen und Zielring zum Versetzen.

var ziel: Variant = null
var sitz := -1                     ## Nummer des Sitzplatzes, auf den der Bogen zeigt, oder -1
var gier := 0.0                    ## Blickrichtung nach dem Sprung
var _punkte: MultiMeshInstance3D
var _ring: MeshInstance3D
var _stoff: ShaderMaterial
var _farbe: StandardMaterial3D
const N := 26
const RING := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 farbe : source_color;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), k = fwidth(r) * 1.5;
	float a = smoothstep(k, 0.0, abs(r - 0.62) - 0.045) + 0.22 * (1.0 - smoothstep(0.0, 0.6, r));
	vec2 q = vec2(abs(p.x), -p.y);
	a = max(a, smoothstep(k, 0.0, max(q.x * 1.25 + (q.y - 0.96), 0.72 - q.y)));
	ALBEDO = pow(farbe.rgb, vec3(2.2)) * 1.6;
	ALPHA = clamp(a, 0.0, 1.0) * farbe.a;
}"


func _ready() -> void:
	top_level = true
	var kugel := SphereMesh.new()
	kugel.radius = 0.012
	kugel.height = 0.024
	kugel.radial_segments = 8
	kugel.rings = 4
	_farbe = StandardMaterial3D.new()
	_farbe.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	kugel.material = _farbe
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kugel
	mm.instance_count = N
	_punkte = MultiMeshInstance3D.new()
	_punkte.multimesh = mm
	_punkte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_punkte.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 10, 80))
	add_child(_punkte)
	_ring = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(0.95, 0.95)
	_ring.mesh = q
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stoff = ShaderMaterial.new()
	_stoff.shader = Shader.new()
	_stoff.shader.code = RING
	_ring.material_override = _stoff
	add_child(_ring)
	visible = false


func zielen(von: Vector3, richtung: Vector3, blick: float, sitze: Sitze = null) -> void:
	var b := Grundriss.bahn(von, richtung)
	ziel = b.ziel
	gier = blick
	sitz = -1
	var hoch := 0.012
	if sitze and Einst.hole("sitzpunkte"):
		var s := sitze.am_bogen(b.punkte)
		if s:                                    # der Bogen rastet auf dem Stuhl ein
			sitz = s[0]
			var p: Dictionary = sitze.plaetze[sitz]
			b.punkte = (b.punkte as PackedVector3Array).slice(0, s[1])
			b.punkte.append(p.ort)
			ziel = Vector3(p.ort.x, 0, p.ort.z)
			hoch = p.ort.y + 0.02
			gier = p.gier
			blick = p.gier
			sitze.zeigen(sitz)
	visible = true
	var f := Color(1.0, 0.55, 0.22) if ziel != null else Color(0.75, 0.16, 0.14)
	_farbe.albedo_color = f
	_stoff.set_shader_parameter("farbe", f)
	var p: PackedVector3Array = b.punkte
	var lauf := fmod(Time.get_ticks_msec() / 260.0, 1.0)      # Punkte wandern zum Ziel
	for i in N:
		var t := (i + lauf) / N * (p.size() - 1)
		var k := mini(int(t), maxi(p.size() - 2, 0))
		var o := p[k].lerp(p[mini(k + 1, p.size() - 1)], t - k)
		_punkte.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.5, 1.15, float(i) / N)), o))
	_ring.visible = ziel != null
	if ziel != null:
		_ring.global_transform = Transform3D(Basis(Vector3.UP, blick), (ziel as Vector3) + Vector3(0, hoch, 0)).scaled_local(Vector3.ONE * (0.55 if sitz >= 0 else 1.0))


func beenden() -> Variant:
	visible = false
	var z: Variant = ziel
	ziel = null
	sitz = -1
	return z
