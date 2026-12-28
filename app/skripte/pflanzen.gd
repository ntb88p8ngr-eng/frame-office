class_name Pflanzen
extends Node3D
## Alle Pflanzen und Bonsais. Die Orte stehen in pflanzen.json (blender/pflanzen_setzen.py), die Modelle teilen sich ein Material je Raum.

const ZWILLING := {"team": ["team_west", "team_ost"], "chef": ["chef", "chef2"]}
const ZIMMER := {"gang": ["lobby", "gang_sued", "gang_nord"], "lobby": ["lobby", "gang_sued", "gang_nord", "chef"]}

var _netze := {}
var _gruppen := {}                 ## Raum -> Node3D
var _stoffe := {}


func aufbauen(welt: Welt) -> void:
	var g := (load("res://assets/pflanzen.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		_netze[String(m.name)] = m.mesh
	g.free()
	var liste: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/pflanzen.json"))
	for i in liste.size():
		var p: Dictionary = liste[i]
		var raum: String = "lobby" if p.raum == "chef" and p.ort[0] > 5.0 else p.raum
		for r: String in ZWILLING.get(raum, [raum]):
			_setzen(p, r, welt, i)
	welt.sicht_geaendert.connect(func(_s: Dictionary) -> void: _sicht(welt))
	welt.licht_geaendert.connect(func(r: String) -> void: _licht(welt, r))
	for r: String in _gruppen:
		_licht(welt, "gang" if r == "lobby" else r)
	_sicht(welt)


func _setzen(p: Dictionary, raum: String, welt: Welt, nr: int) -> void:
	if not _gruppen.has(raum):
		var n := Node3D.new()
		n.name = raum
		add_child(n)
		_gruppen[raum] = n
		var s := ShaderMaterial.new()
		s.shader = load("res://shader/pflanze_neu.gdshader")
		s.set_shader_parameter("blaetter", load("res://assets/pflanzen.png"))
		_stoffe[raum] = s
	var m := MeshInstance3D.new()
	m.mesh = _netze[p.art]
	m.material_override = _stoffe[raum]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.transform = Welt.lage_von(raum) * Transform3D(Basis(Vector3.UP, p.dreh).scaled(Vector3.ONE * float(p.mass)), Vector3(p.ort[0], p.ort[1], p.ort[2]))
	# Kleines sieht man von weitem nicht: spart im langen Flur viel Arbeit
	var gross: bool = p.art in ["palme", "geigenfeige", "monstera"]
	m.visibility_range_end = 26.0 if gross else clampf(9.0 * float(p.mass) * (1.0 if String(p.art).begins_with("bonsai") else 2.2), 7.0, 14.0)
	m.visibility_range_end_margin = 0.6
	var l: Array = welt.raumlicht("gang" if raum == "lobby" else raum, false)
	for k in 3:
		m.set_instance_shader_parameter(["licht_a", "licht_b", "licht_c"][k], (l[k] as Vector3) * float(p.licht[k]) * [1.75, 1.1, 2.4][k])
	m.set_instance_shader_parameter("eigen", fmod(nr * 0.618, 1.0))
	(_gruppen[raum] as Node3D).add_child(m)


func _licht(welt: Welt, raum: String) -> void:
	for r: String in [raum, "lobby"] if raum == "gang" else [raum]:
		if _stoffe.has(r):
			(_stoffe[r] as ShaderMaterial).set_shader_parameter("schalter", welt.schalter(raum))


func _sicht(welt: Welt) -> void:
	for r: String in _gruppen:
		var z: Array = ZIMMER.get(r, [r])
		(_gruppen[r] as Node3D).visible = z.any(func(x: String) -> bool: return welt.zeigt(x)) or welt.sichtbar.is_empty()
