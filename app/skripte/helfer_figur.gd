class_name HelferFigur
extends Node3D
## Dieselbe Figur im Büro und im Auswahlbild. Die Schlüssel bleiben für frühere Spielstände erhalten.

const MODELLE := [["funke", "PIP", "helfer", Color("26eaff")], ["kugel", "BOLT", "helfer_kugel", Color("ff9c27")], ["geist", "KITE", "helfer_geist", Color("ff378b")]]

var gesicht := ShaderMaterial.new()
var farbe: Color
var arme: Array[Node3D] = []
var ellen: Array[Node3D] = []
var haende: Array[Node3D] = []
var fluegel: Array[Node3D] = []
var zangen: Array[Node3D] = []
var strahlen: Array[MeshInstance3D] = []
var _kopf: Node3D
var _strahl := ShaderMaterial.new()
var _netze: Array[MeshInstance3D] = []
var _raum := ""
var _typ := 0


func _init(art: String) -> void:
	for i in MODELLE.size():
		if MODELLE[i][0] == art:
			_typ = i
	var modell: Array = MODELLE[_typ]
	farbe = modell[3]
	var szene := load("res://assets/%s.glb" % modell[2]) as PackedScene
	var figur := szene.instantiate() as Node3D
	add_child(figur)
	_kopf = figur.find_child("kopf", true, false)
	gesicht.shader = load("res://shader/helfer_gesicht.gdshader")
	gesicht.set_shader_parameter("typ", _typ)
	gesicht.set_shader_parameter("farbe", Vector3(farbe.r, farbe.g, farbe.b))
	for m: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.name == &"visier":
			m.material_override = gesicht
		else:
			_netze.append(m)
	beleuchten("chef")
	_strahl.shader = load("res://shader/plasma.gdshader")
	_strahl.set_shader_parameter("aussen", Vector3(farbe.r, farbe.g, farbe.b))
	_strahl.set_shader_parameter("innen", Vector3.ONE.lerp(Vector3(farbe.r, farbe.g, farbe.b), 0.23))
	for i in 2:
		arme.append(figur.find_child("arm%d" % i, true, false))
		ellen.append(figur.find_child("elle%d" % i, true, false))
		haende.append(figur.find_child("hand%d" % i, true, false))
		if _typ == 2:
			fluegel.append(figur.find_child("fluegel%d" % i, true, false))
		if _typ == 1:
			for j in 2:
				zangen.append(figur.find_child("zange%d%d" % [i, j], true, false))
		var duese := figur.find_child("duese%d" % i, true, false) as Node3D
		if duese:
			var q := QuadMesh.new()
			q.size = Vector2(0.064, 0.078)
			q.center_offset = Vector3(0, -q.size.y / 2.0, 0)
			var jet := MeshInstance3D.new()
			jet.mesh = q
			jet.material_override = _strahl
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			jet.custom_aabb = AABB(Vector3(-0.06, -0.15, -0.06), Vector3(0.12, 0.16, 0.12))
			jet.rotation.z = (-0.07 if i == 0 else 0.07) if _typ == 1 else 0.0
			duese.add_child(jet)
			strahlen.append(jet)


func beleuchten(raum: String) -> void:
	if _raum == raum:
		return
	_raum = raum
	for m in _netze:
		Lager.beleuchten(m, raum)


func bewegen(t: float, dt: float, schub: float, sitzt: bool, winkt: bool, zustand: String, blick: Vector2) -> void:
	_strahl.set_shader_parameter("schub", schub)
	for jet in strahlen:
		jet.visible = not sitzt and schub > 0.03
	var weich := minf(1.0, dt * 10.0)
	var nicken := 0.08 * sin(t * 6.5) if zustand == "redet" else 0.035 * sin(t * 2.1)
	var neigen := 0.18 if zustand == "fragt" else 0.07 * sin(t * 1.78 + _typ)
	_kopf.rotation = Vector3(nicken - blick.y * (0.50 if sitzt else 0.20), blick.x * 0.3, neigen)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var takt := sin(t * 2.2 + i * 2.0)
		var arm := 0.04 * takt
		var elle := 0.06 * takt
		var hand := 0.06 * sin(t * 3.2 + i)
		if _typ == 0 and i == 0:
			elle += 0.56                      # PIP hebt die Hand zum Gruß
		if i == 0 and winkt:
			arm += 0.18
			elle = 0.0 if _typ == 0 else 1.05
			hand += 0.46 * sin(t * 13.0)
		elif zustand == "hoert":
			arm += 0.24
			elle += 0.31
		elif zustand == "denkt" and i == 1:
			elle += 0.44
			hand -= 0.36
		elif zustand == "redet":
			arm += 0.16 + 0.16 * sin(t * 4.1 + i * 1.7)
		# Bei der Landung die Greifer oberhalb der Tischplatte halten.
		if sitzt:
			if _typ == 1:
				arm += 0.80
			elif (_typ == 0 and i == 1) or (_typ == 2 and i == 0):
				arm += 0.54
		arme[i].rotation.z = lerpf(arme[i].rotation.z, s * arm, weich)
		ellen[i].rotation.z = lerpf(ellen[i].rotation.z, s * elle, weich)
		haende[i].rotation.z = lerpf(haende[i].rotation.z, s * hand, weich)
		if fluegel:
			fluegel[i].rotation.z = s * (0.06 * sin(t * (2.5 + schub)) - (0.16 if sitzt else 0.0))
		if zangen:
			var offen := 0.08 + 0.14 * sin(t * 2.2 + i)
			zangen[i * 2].rotation.z = -offen
			zangen[i * 2 + 1].rotation.z = offen
