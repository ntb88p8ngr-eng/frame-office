class_name Welt
extends Node3D
## Lädt das in Blender gebaute Büro und verteilt Shader und vorberechnetes Licht.

const RAUHEIT := {
	"matt": [0.9, 0.0, 0.02, "glatt", 0.0, 1.0], "satin": [0.42, 0.0, 0.04, "glatt", 0.0, 1.0],
	"gloss": [0.05, 0.0, 0.06, "glatt", 0.0, 1.0], "leder": [0.38, 0.0, 0.045, "leder", 0.5, 2.2],
	"stoff": [0.95, 0.0, 0.02, "stoff", 0.55, 1.6], "holz": [0.34, 0.0, 0.045, "holz", 0.75, 1.3],
	"beton": [0.72, 0.0, 0.03, "beton", 0.8, 0.35], "stahl": [0.42, 0.0, 0.05, "glatt", 0.0, 1.0],
	"metall": [0.30, 0.85, 0.05, "beton", 0.25, 1.0], "chrom": [0.06, 1.0, 0.05, "glatt", 0.0, 1.0],
	"tischholz": [0.62, 0.0, 0.022, "holz", 0.8, 1.1],
	"stamm": [0.8, 0.0, 0.02, "holz", 0.5, 4.0],
}

var anker: Dictionary
var stadt: Texture2D
static var _karten := {}
var _spiegel: Node3D
var _boden: ShaderMaterial


func _ready() -> void:
	anker = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anker.json"))
	stadt = load("res://assets/stadt.jpg")
	_himmel()
	var buero: Node3D = (load("res://assets/buero.glb") as PackedScene).instantiate()
	buero.name = "Buero"
	_einrichten(buero, false)
	add_child(buero)
	# Zweite, nach unten gespiegelte Kopie: ergibt die Spiegelung im polierten Boden
	_spiegel = buero.duplicate()
	_spiegel.name = "Spiegelung"
	_spiegel.scale = Vector3(1, -1, 1)
	_einrichten(_spiegel, true)
	add_child(_spiegel)


## 2: ganzer Raum spiegelt sich, 1: ohne Pflanzen, 0: nur Näherung aus dem Spiegelbild
func spiegelung(stufe: int) -> void:
	_spiegel.visible = stufe > 0
	for p in _spiegel.find_children("pflanze", "MeshInstance3D", true, false):
		p.visible = stufe > 1
	_boden.set_shader_parameter("planar", 1.0 if stufe > 0 else 0.0)


func ort(name_: String) -> Vector3:
	var a: Array = anker[name_]
	return Vector3(a[0], a[1], a[2])


func _himmel() -> void:
	var himmel := ShaderMaterial.new()
	himmel.shader = load("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("stadt", stadt)
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.86, 0.72)
	e.ambient_light_energy = 0.75
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)


static func karte(name_: String) -> Texture2D:
	if not _karten.has(name_):
		_karten[name_] = ImageTexture.create_from_image(load("res://assets/%s.res" % name_) as Image)
	return _karten[name_]


func _material(gruppe: String, art: String, gespiegelt: bool) -> Material:
	var m := ShaderMaterial.new()
	match gruppe:
		"boden":
			m.shader = load("res://shader/boden.gdshader")
			m.set_shader_parameter("licht_a", karte("licht_boden_a"))
			m.set_shader_parameter("licht_b", karte("licht_boden_b"))
			m.set_shader_parameter("struktur", load("res://assets/struktur_boden.png"))
			m.set_shader_parameter("spiegel_a", karte("spiegel_a"))
			m.set_shader_parameter("spiegel_b", karte("spiegel_b"))
			m.render_priority = -10
			_boden = m
		"pflanze":
			m.shader = load("res://shader/pflanze.gdshader")
		"licht_warm", "licht_akzent":
			m.shader = load("res://shader/leuchte.gdshader")
			m.set_shader_parameter("art", 2.0 if art == "kern" else 1.0 if gruppe == "licht_akzent" else 0.0)
		"glas":
			if gespiegelt:
				if art != "glas_aussen":
					return null
				m.shader = load("res://shader/glas_spiegelung.gdshader")
				m.set_shader_parameter("stadt", stadt)
			else:
				m.shader = load("res://shader/glas.gdshader")
				m.set_shader_parameter("spiegel_a", karte("spiegel_a"))
				m.set_shader_parameter("spiegel_b", karte("spiegel_b"))
				m.set_shader_parameter("glanz", 0.06 if art == "glas_aussen" else 0.045)
		_:
			var w: Array = RAUHEIT.get(art, RAUHEIT["matt"])
			m.shader = load("res://shader/raum.gdshader")
			m.set_shader_parameter("licht_a", karte("licht_%s_a" % gruppe))
			m.set_shader_parameter("licht_b", karte("licht_%s_b" % gruppe))
			m.set_shader_parameter("spiegel_a", karte("spiegel_a"))
			m.set_shader_parameter("spiegel_b", karte("spiegel_b"))
			m.set_shader_parameter("rauheit", w[0])
			m.set_shader_parameter("metall", w[1])
			m.set_shader_parameter("glanz", w[2])
			m.set_shader_parameter("struktur", load("res://assets/struktur_%s.png" % w[3]))
			m.set_shader_parameter("struktur_kraft", w[4])
			m.set_shader_parameter("struktur_mass", w[5])
			m.set_shader_parameter("gespiegelt", 1.0 if gespiegelt else 0.0)
	return m


func _einrichten(wurzel: Node, gespiegelt: bool) -> void:
	for k: MeshInstance3D in wurzel.find_children("*", "MeshInstance3D", true, false):
		var gruppe := String(k.name)
		if gespiegelt and gruppe == "boden":
			k.visible = false
			continue
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in k.mesh.get_surface_count():
			var alt := k.mesh.surface_get_material(i)
			var art := alt.resource_name if alt else ""
			var neu := _material(gruppe, art, gespiegelt)
			if neu == null:
				k.set_surface_override_material(i, _unsichtbar())
			else:
				k.set_surface_override_material(i, neu)


func _unsichtbar() -> Material:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.albedo_color = Color(0, 0, 0, 0)
	return m
