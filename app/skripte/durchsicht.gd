class_name Durchsicht
extends Node3D
## Blendet das Büro aus und zeigt die echte Umgebung, schwebende Fenster und das Handmenü bleiben.
## Bild von SteamVR (sofort, kleinste Verzögerung) oder unser Klarbild aus den Rohbildern der Kameras (schärfer, Versuch).

signal geaendert

var an := false
var kamera: Kamerabild
var hinweis := ""
var _haupt: Node3D
var _versteckt: Array[Node3D] = []
var _netz: MeshInstance3D
var _stoff: ShaderMaterial
var _deckung := 0.0
var _system := false                    # kann SteamVR das Kamerabild dahinterlegen?


func _init(h: Node3D) -> void:
	_haupt = h
	name = "Durchsicht"


func _ready() -> void:
	set_process(false)
	kamera = Kamerabild.new()
	kamera.kopf_quelle = func() -> Transform3D: return _haupt.spieler.kamera.global_transform
	kamera.boden_quelle = func() -> float: return _haupt.spieler.ursprung.global_position.y
	add_child(kamera)
	_netz = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(2, 2)
	p.subdivide_width = Klarbild.TIEFE.x - 1
	p.subdivide_depth = Klarbild.TIEFE.y - 1
	_netz.mesh = p
	_netz.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	_netz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_netz.top_level = true
	_stoff = ShaderMaterial.new()
	_stoff.shader = load("res://shader/durchsicht.gdshader")
	_stoff.render_priority = -128
	_netz.material_override = _stoff
	_netz.visible = false
	add_child(_netz)
	Einst.geaendert.connect(_eingestellt)
	(_haupt.spieler as Spieler).versetzt.connect(func() -> void:
		if an:                                   # irgendwohin gereist: dann ist das Büro wieder da
			_aus())


func umschalten() -> void:
	var sp: Spieler = _haupt.spieler
	sp.mit_blende(_aus if an else _an)


## Bietet die Brille an, das Kamerabild hinter die App zu legen?
static func system_kann() -> bool:
	var x := XRServer.find_interface("OpenXR")
	return x != null and x.is_initialized() and XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in x.get_supported_environment_blend_modes()


func _an() -> void:
	if an:
		return
	var sp: Spieler = _haupt.spieler
	_system = system_kann()
	hinweis = ""
	if not _system and not _will_klar():
		hinweis = "SteamVR bietet hier keine Durchsicht an. Unter Einstellungen → Durchsicht kannst du das Klarbild versuchen."
		_haupt.os_im_blick().hinweis("Durchsicht", hinweis, "Ansehen", func() -> void: _haupt.os_im_blick().oeffnen("einstellungen", "durchsicht"), 12)
		return
	if _haupt.wald and _haupt.wald.drin:
		_haupt.wald.verlassen()
	an = true
	sp.fest = true
	var bleiben: Array = [sp, self, sp.menue_tafel, _haupt.tastatur, _haupt.helfer, _haupt.welt] + _haupt.schwebende
	for k in _haupt.get_children():
		if k is Node3D and k not in bleiben and k.visible:
			_versteckt.append(k)
			k.visible = false
	_haupt.welt.draussen(true)
	_haupt.welt.durchsichtig(true)
	get_viewport().transparent_bg = true
	if _system:
		XRServer.find_interface("OpenXR").environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
	sp.haende_zeigen(Einst.hole("durchsicht_haende"))
	_haupt.helfer.begleiten = true
	var k := sp.kamera.global_position
	if not _haupt.schwebende.any(func(s: SchwebeSchirm) -> bool: return s.global_position.distance_to(k) < 3.5):
		_haupt.os_fenster("", "durchsicht")
	if _will_klar():
		_klar_an()
	set_process(true)
	geaendert.emit()


func _aus() -> void:
	if not an:
		return
	an = false
	set_process(false)
	_klar_aus()
	if _system:
		XRServer.find_interface("OpenXR").environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
	get_viewport().transparent_bg = false
	_haupt.welt.durchsichtig(false)
	_haupt.welt.draussen(false)
	for k in _versteckt:
		if is_instance_valid(k):
			k.visible = true
	_versteckt.clear()
	_haupt.spieler.haende_zeigen(true)
	_haupt.spieler.fest = false
	_haupt.helfer.begleiten = false
	geaendert.emit()


func _will_klar() -> bool:
	return Einst.hole("durchsicht_bild") == "klar" and not Waechter.sicher


func _klar_an() -> void:
	Waechter.probieren("klarbild")
	kamera.starten()


func _klar_aus() -> void:
	kamera.beenden()
	_netz.visible = false
	_deckung = 0.0


func _eingestellt(n: String) -> void:
	if n.begins_with("klar_") and kamera.stand != "aus":
		if n == "klar_fein":
			_klar_aus()
			_klar_an()
		else:
			kamera.regler()
	elif an and n == "durchsicht_bild":
		if _will_klar():
			_klar_an()
		else:
			_klar_aus()
	elif an and n == "durchsicht_haende":
		_haupt.spieler.haende_zeigen(Einst.hole(n))


func _process(dt: float) -> void:
	var k := kamera.klar
	var frisch := k != null and k.bereit and kamera.letztes >= 0 and kamera.letztes < 0.25
	_deckung = move_toward(_deckung, 1.0 if frisch else 0.0, dt * (4.0 if frisch else 8.0))
	_netz.visible = _deckung > 0.001 and k != null and k.bereit
	if not _netz.visible:
		return
	var m := k.mass
	for a: Array in [["tiefe", k.tiefe], ["bild_l", k.bilder[0]], ["bild_r", k.bilder[1]], ["welt_l", k.kopf[0]], ["welt_r", k.kopf[1]],
		["kam_l", m.kopf_aus[0].affine_inverse()], ["kam_r", m.kopf_aus[1].affine_inverse()], ["fc_l", m.fc[0]], ["fc_r", m.fc[1]], ["k_l", m.k[0]], ["k_r", m.k[1]],
		["mass", m.mass], ["deckung", _deckung], ["toenung", {"warm": Vector3(1.0, 0.90, 0.76), "gruen": Vector3(0.62, 1.0, 0.66)}.get(Einst.hole("klar_ton"), Vector3.ONE)]]:
		_stoff.set_shader_parameter(a[0], a[1])
