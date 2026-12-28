class_name Scharf
extends Node
## Zeigt die nächsten Bildschirme als eigene OpenXR-Ebenen. SteamVR rechnet sie dann direkt auf die Linsen um,
## ohne den Umweg über das gerenderte Bild: so scharf, wie die Brille es kann.
## Im Raum bleibt an der Stelle ein Loch, damit Hände und Dinge davor weiter davor sind.

const HOECHSTENS := 6
const WEITE := 5.5

var spieler: Spieler
var _plaetze: Array[Platz] = []
var _zuteilen := 0.0
static var _rund := -1


class Platz:
	extends RefCounted
	var kopie := SubViewport.new()
	var bild := TextureRect.new()
	var flach := OpenXRCompositionLayerQuad.new()
	var rund := OpenXRCompositionLayerCylinder.new()
	var schirm: Schirm
	var belegt := false
	var _bgr := ShaderMaterial.new()

	func _init(eltern: Node3D) -> void:
		kopie.disable_3d = true
		kopie.size = Vector2i(64, 64)
		kopie.render_target_update_mode = SubViewport.UPDATE_DISABLED
		bild.set_anchors_preset(Control.PRESET_FULL_RECT)
		bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bild.stretch_mode = TextureRect.STRETCH_SCALE
		_bgr.shader = load("res://shader/ebene.gdshader")
		bild.material = _bgr
		kopie.add_child(bild)
		eltern.add_child(kopie)
		for e: OpenXRCompositionLayer in [flach, rund]:
			e.enable_hole_punch = true
			e.sort_order = -1
			e.visible = false
			eltern.add_child(e)

	## Zeigt der Platz noch etwas, obwohl sein Bildschirm geschlossen ist?
	func verwaist() -> bool:
		return belegt and not is_instance_valid(schirm)

	func nehmen(s: Schirm) -> void:
		if schirm == s and belegt == (s != null):
			return
		if is_instance_valid(schirm):
			schirm.als_ebene(false)
		schirm = s
		belegt = s != null
		bild.texture = null
		for e: OpenXRCompositionLayer in [flach, rund]:
			e.visible = false
			e.layer_viewport = null
		kopie.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if s:
			s.als_ebene(true)

	func folgen(ursprung: Node3D) -> void:
		if not is_instance_valid(schirm):
			nehmen(null)
			return
		var q: Dictionary = schirm.ebenenmass()
		if q.is_empty():
			nehmen(null)
			return
		var tex: Texture2D = q.textur
		var g := Vector2i(tex.get_size())
		if g.x < 8 or not schirm.is_visible_in_tree():
			flach.visible = false
			rund.visible = false
			return
		if kopie.size != g:
			kopie.size = g
		bild.texture = tex
		_bgr.set_shader_parameter("bgr", q.bgr)
		_bgr.set_shader_parameter("helligkeit", q.hell)
		var e: OpenXRCompositionLayer = rund if q.radius < INF else flach
		var a: OpenXRCompositionLayer = flach if e == rund else rund
		if e.layer_viewport != kopie:
			a.visible = false
			a.layer_viewport = null
			e.layer_viewport = kopie
			kopie.render_target_update_mode = SubViewport.UPDATE_ONCE
		var t: Transform3D = ursprung.global_transform.affine_inverse() * q.lage
		var m := t.basis.get_scale()
		t = t.orthonormalized()
		if e == rund:
			rund.radius = q.radius * m.x
			rund.central_angle = q.mass.x / q.radius
			rund.aspect_ratio = q.mass.x / q.mass.y
			rund.transform = t * Transform3D(Basis(), Vector3(0, 0, q.radius * m.x))
		else:
			flach.quad_size = Vector2(q.mass.x * m.x, q.mass.y * m.y)
			flach.transform = t
		e.visible = true
		if schirm.neu_gezeichnet:
			schirm.neu_gezeichnet = false
			kopie.render_target_update_mode = SubViewport.UPDATE_ONCE


func _init(s: Spieler) -> void:
	spieler = s
	process_priority = 100              # nach allen, die Schirme bewegen


static func moeglich() -> bool:
	var x := XRServer.find_interface("OpenXR")
	return x != null and x.is_initialized()


static func _rund_geht() -> bool:
	if _rund < 0:
		var e := OpenXRCompositionLayerCylinder.new()
		_rund = 1 if e.is_natively_supported() else 0
		e.free()
	return _rund == 1


func _process(dt: float) -> void:
	_zuteilen -= dt
	if _zuteilen <= 0:
		_zuteilen = 0.3
		_verteilen()
	for p in _plaetze:
		if p.verwaist():                    # Fenster geschlossen: seine scharfe Kopie muss mit weg
			p.nehmen(null)
		elif p.schirm != null:
			p.folgen(spieler.ursprung)


func _verteilen() -> void:
	var gut: Array = []
	if Einst.hole("schirm_ebenen") and Waechter.ebenen_frei and spieler.vr and moeglich():
		var k := spieler.kamera.global_transform
		for s in spieler.schirme:
			if not is_instance_valid(s) or not s.is_visible_in_tree():
				continue
			var mass := s.ebenenmass()
			if mass.is_empty() or mass.radius < INF and not _rund_geht():     # SteamVR auf der Frame kennt nur flache Ebenen
				continue
			var d := s.global_position - k.origin
			if d.length() > WEITE or (-k.basis.z).dot(d.normalized()) < 0.1 or s.global_basis.z.dot(d) > 0:
				continue
			gut.append([d.length() * (0.8 if s._ebene_an else 1.0), s])
		gut.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var soll := gut.slice(0, HOECHSTENS).map(func(x: Array) -> Schirm: return x[1])
	for p in _plaetze:
		if p.schirm != null and p.schirm not in soll:
			p.nehmen(null)
	for s: Schirm in soll:
		if _plaetze.any(func(p: Platz) -> bool: return p.schirm == s):
			continue
		var frei: Platz
		for p in _plaetze:
			if p.schirm == null:
				frei = p
		if frei == null:
			frei = Platz.new(spieler.ursprung)
			_plaetze.append(frei)
		frei.nehmen(s)


func anzahl() -> int:
	return _plaetze.filter(func(p: Platz) -> bool: return p.schirm != null).size()
