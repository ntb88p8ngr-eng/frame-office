class_name HelferFigur
extends Node3D
## Dieselbe Figur im Büro und im Auswahlbild. Die Schlüssel bleiben für frühere Spielstände erhalten.

enum { PIP, BOLT, KITE }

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
var _typ := PIP
var _erste_pose := true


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
		if _typ == KITE:
			fluegel.append(figur.find_child("fluegel%d" % i, true, false))
		if _typ == BOLT:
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
			jet.rotation.z = (-0.07 if i == 0 else 0.07) if _typ == BOLT else 0.0
			duese.add_child(jet)
			strahlen.append(jet)


func beleuchten(raum: String) -> void:
	if _raum == raum:
		return
	_raum = raum
	for m in _netze:
		Lager.beleuchten(m, raum)


## Der Schwebeschritt gehört nur zur Figur. Der im Blickfeld abgelegte Punkt bleibt unverändert.
func schweben(t: float) -> float:
	match _typ:
		BOLT:
			return 0.0019 * sin(t * 1.24 + 2.4)
		KITE:
			return 0.0040 * sin(t * 1.74 + 1.3) + 0.0007 * sin(t * 3.48)
	return 0.0032 * sin(t * 1.52) + 0.0006 * sin(t * 3.04 + 0.7)


func bewegen(t: float, dt: float, schub: float, sitzt: bool, zustand: String, blick: Vector2, landet := false) -> void:
	_strahl.set_shader_parameter("schub", schub)
	for jet in strahlen:
		jet.visible = not sitzt and schub > 0.03
	var weich := 1.0 if _erste_pose else 1.0 - exp(-10.0 * dt)
	_erste_pose = false
	var schwer := _typ == BOLT
	var phase := t * (1.24 if schwer else 1.74 if _typ == KITE else 1.52) + _typ * 1.3
	var ruhe := sin(phase)
	var impuls := sin(phase * 2.7) * (0.55 + 0.45 * sin(t * 2.17))
	var kopf := Vector3(0.021 * ruhe, 0.042 * sin(phase * 0.63), 0.019 * sin(phase - 0.8))
	var beugen := 0.0
	var spreizen := 0.0
	match zustand:
		"hoert":
			kopf = Vector3(0.042 + ruhe * 0.014, 0, 0.085)
			beugen = 0.10
			spreizen = 0.04
		"denkt":
			kopf = Vector3(-0.082, 0.115 * sin(t * 1.16), -0.037)
			beugen = 0.055
		"redet":
			kopf = Vector3(0.084 * impuls, 0.048 * ruhe, 0.032 * sin(phase + 0.45))
			beugen = 0.12 + 0.07 * impuls
			spreizen = 0.06 + 0.025 * impuls
		"fragt":
			kopf = Vector3(-0.04, 0.032, -0.154)
			beugen = 0.14
			spreizen = 0.09
		"schlaeft":
			kopf = Vector3(0.14 + 0.012 * ruhe, 0, 0.02)
			blick = Vector2.ZERO
	if schwer:
		kopf *= Vector3(0.65, 0.80, 0.40)
	kopf += Vector3(-blick.y * (0.5 if sitzt else 0.20), blick.x * 0.3, 0)
	_kopf.rotation = _kopf.rotation.lerp(kopf, weich)

	# Oberarme bleiben unten. Im Anflug auf den Tisch die Unterarme nach vorn anwinkeln.
	var auflegen := sitzt or landet
	var schwingen := 0.018 if schwer else 0.064 if _typ == KITE else 0.043
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var takt := sin(phase + s * 0.32)
		var arm := Vector3(schwingen * takt, 0, s * (0.018 + schwingen * 0.53 * ruhe + spreizen))
		var elle := Vector3(-beugen - schwingen * sin(phase - 0.65), 0, 0)
		var hand := Vector3(0.02 * sin(phase - 1.1), s * 0.018 * takt, 0)
		if auflegen:
			arm = Vector3(-0.10, 0, s * 0.045)
			elle.x = -0.81 if _typ == KITE else -0.63
			hand = Vector3(-0.08, 0, 0)
		arme[i].rotation = arme[i].rotation.lerp(arm, weich)
		ellen[i].rotation = ellen[i].rotation.lerp(elle, weich)
		haende[i].rotation = haende[i].rotation.lerp(hand, weich)
		if fluegel:
			var winkel := -0.17 if auflegen else 0.074 * sin(phase - 0.45) + spreizen + 0.10 * (schub - 0.35)
			fluegel[i].rotation.z = lerpf(fluegel[i].rotation.z, s * winkel, weich)
		if zangen:
			var spalt := 0.04 * beugen if auflegen else 0.24 * beugen
			zangen[i * 2].rotation.z = lerpf(zangen[i * 2].rotation.z, -spalt, weich)
			zangen[i * 2 + 1].rotation.z = lerpf(zangen[i * 2 + 1].rotation.z, spalt, weich)
