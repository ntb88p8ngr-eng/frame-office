class_name Feuerzeug
extends Ding
## Feuerzeug: Abzug halten, solange die Flamme brennen soll.

const DOCHT := Vector3(-0.004, 0.050, 0)
const CODE := "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, blend_add, cull_disabled, skip_vertex_transform;
#include \"res://shader/gemeinsam.gdshaderinc\"
instance uniform float kraft = 1.0;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz) + vec3(1e-5));
	VERTEX = (VIEW_MATRIX * vec4(o + x * VERTEX.x + vec3(0.0, VERTEX.y, 0.0), 1.0)).xyz;
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float h = p.y / max(kraft, 0.05);
	p.x += 0.22 * h * sin(TIME * 13.0 + h * 5.0) + 0.10 * h * sin(TIME * 29.0 + h * 9.0);
	float breit = 0.30 * sqrt(max(h, 0.0)) * (1.0 - h) * 2.4;
	float f = smoothstep(breit, breit * 0.25, abs(p.x)) * step(0.0, h) * step(h, 1.0);
	float schein = exp(-dot(vec2(p.x * 1.1, p.y - 0.4), vec2(p.x * 1.1, p.y - 0.4)) * 5.0) * 0.22 * kraft;
	vec3 c = mix(vec3(0.15, 0.30, 1.0) * 0.8, mix(vec3(1.0, 0.86, 0.45), vec3(1.0, 0.42, 0.08), smoothstep(0.35, 1.0, h)) * 2.6, smoothstep(0.03, 0.22, h));
	ALBEDO = tonwert(c * f + vec3(1.0, 0.50, 0.16) * schein);
}"
static var zuletzt: Feuerzeug
var brennt := false
var flammen := 0.0
var _deckel: MeshInstance3D
var _flamme: MeshInstance3D
var _will := false
var _warte := 0.0
var _summ: AudioStreamPlayer3D


func _init(raum_ := "chef") -> void:
	super("feuerzeug", raum_)


func _bild_bauen() -> void:
	super()
	_deckel = Lager.bild("feuerzeug_deckel", raum, bild, Vector3(-0.018, 0.036, 0))
	_flamme = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.040, 0.046)
	q.center_offset = Vector3(0, 0.020, 0)
	_flamme.mesh = q
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	m.render_priority = 7
	_flamme.material_override = m
	_flamme.position = DOCHT
	_flamme.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flamme.custom_aabb = AABB(Vector3(-0.05, -0.05, -0.05), Vector3(0.1, 0.15, 0.1))
	_flamme.visible = false
	bild.add_child(_flamme)


func _ready() -> void:
	super()
	zuletzt = self
	set_process(false)


func benutzen(h: Hand, an: bool) -> void:
	_will = an
	set_process(true)
	if an:
		Klang.spiele("feuerzeug_auf", global_position, 0.55)
		h.puls(0.4, 0.02)
		_warte = 0.16
	elif brennt:
		h.puls(0.15, 0.01)


func losgelassen(h: Hand) -> void:
	super(h)
	_will = false


func _process(dt: float) -> void:
	var offen := move_toward(_deckel.rotation.z, 2.15 if _will else 0.0, dt * 16.0)
	if offen == 0.0 and _deckel.rotation.z > 0.0:
		Klang.spiele("feuerzeug_zu", global_position, 0.5)
	_deckel.rotation.z = offen
	if _warte > 0:
		_warte -= dt
		if _warte <= 0 and _will:
			Klang.spiele("feuerzeug_rad", global_position, 0.7)
			Dunst.funken(flamme(), 5, 0.6)
			for h in haende:
				h.puls(0.6, 0.03)
			brennt = randf() < 0.88          # manchmal braucht es einen zweiten Versuch
	if not _will:
		brennt = false
	flammen = move_toward(flammen, 1.0 if brennt else 0.0, dt * 7.0)
	_flamme.visible = flammen > 0.01
	_flamme.set_instance_shader_parameter("kraft", flammen * (0.92 + 0.08 * sin(Time.get_ticks_msec() * 0.02)))
	var gluehen := Vector3(1.0, 0.5, 0.18) * flammen * 0.8
	bild.set_instance_shader_parameter("zusatz", gluehen)
	_deckel.set_instance_shader_parameter("zusatz", gluehen)
	if brennt:
		if not is_instance_valid(_summ):
			_summ = Klang.schleife("flamme", self, 0.25)
		Klang.dauer(_summ, true)
		var f := flamme() + Vector3(0, 0.012, 0)
		for d in Ding.alle:
			if d is Zigarette and (d as Zigarette).spitze().distance_to(f) < (0.060 if (d as Zigarette).im_mund else 0.030):      # vor dem eigenen Gesicht sieht man schlecht hin
				(d as Zigarette).heizen(dt)
			elif d.art in ["papierball", "seite"] and d.global_position.distance_to(f) < 0.04 and not d.kaputt:
				Dunst.aus(Dunst.RAUCH, d.global_position, Vector3(0, 0.15, 0), 0.02, 1.2, 0.3)
	elif is_instance_valid(_summ):
		Klang.dauer(_summ, false)
	if not _will and flammen <= 0 and offen <= 0:
		set_process(false)


func flamme() -> Vector3:
	return sicht() * DOCHT


## Bildschirm hat nur eine Hand: ein liegendes Feuerzeug in Reichweite zündet mit
static func zuenden_mit(z: Zigarette, dt: float) -> void:
	if not is_instance_valid(zuletzt) or zuletzt.kaputt:
		return
	if z.global_position.distance_to(zuletzt.global_position) < 2.5:
		if not z.has_meta("rad"):
			z.set_meta("rad", true)
			Klang.spiele("feuerzeug_rad", z.spitze(), 0.7)
			Dunst.funken(z.spitze(), 5, 0.5)
		z.heizen(dt)
