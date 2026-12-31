class_name Scharf
extends Node
## Zeigt die nächsten Bildschirme als eigene OpenXR-Ebenen. SteamVR rechnet sie dann direkt auf die Linsen um,
## ohne den Umweg über das gerenderte Bild: so scharf, wie die Brille es kann.
## Im Raum bleibt an der Stelle ein Loch, damit Hände und Dinge davor weiter davor sind.

const HOECHSTENS := 6
const WEITE := 5.5

var spieler: Spieler
var _plaetze: Array[Platz] = []
var _laser: Array[Laser] = []
var _zuteilen := 0.0
static var _rund := -1


## Zeichnet eine Bildfläche nur bei Bedarf, aber nie mit UPDATE_ONCE: Das hält Godot bei Ebenen für ein Standbild und legt jedes Mal
## einen neuen Puffer an. Bis der fertig ist, fehlt das Bild, der Bildschirm flackert.
class Zeichner:
	extends RefCounted
	const BILDER := 2                      ## das zweite fängt auf, wenn die Vorlage erst nach der Kopie fertig wurde
	var flaeche: SubViewport
	var _noch := 0

	func _init(v: SubViewport) -> void:
		flaeche = v
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED

	func neu() -> void:
		_noch = BILDER

	func aus() -> void:
		_noch = 0
		schritt()

	## Einmal je Bild
	func schritt() -> void:
		var m := SubViewport.UPDATE_ALWAYS if _noch > 0 else SubViewport.UPDATE_DISABLED
		_noch = maxi(_noch - 1, 0)
		if flaeche.render_target_update_mode != m:
			flaeche.render_target_update_mode = m


class Platz:
	extends RefCounted
	var kopie := SubViewport.new()
	var bild := TextureRect.new()
	var flach := OpenXRCompositionLayerQuad.new()
	var rund := OpenXRCompositionLayerCylinder.new()
	var schirm: Schirm
	var belegt := false
	var _bgr := ShaderMaterial.new()
	var _zeichner: Zeichner

	func _init(eltern: Node3D) -> void:
		kopie.disable_3d = true
		kopie.size = Vector2i(64, 64)
		_zeichner = Zeichner.new(kopie)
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
		_zeichner.aus()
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
			_zeichner.aus()
			return
		if kopie.size != g:
			kopie.size = g
			_zeichner.neu()
		bild.texture = tex
		_bgr.set_shader_parameter("bgr", q.bgr)
		_bgr.set_shader_parameter("helligkeit", q.hell)
		var e: OpenXRCompositionLayer = rund if q.radius < INF else flach
		var a: OpenXRCompositionLayer = flach if e == rund else rund
		if e.layer_viewport != kopie:
			a.visible = false
			a.layer_viewport = null
			e.layer_viewport = kopie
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
		if not e.visible:                  # beim Ausblenden hat Godot den Puffer weggeworfen
			e.visible = true
			_zeichner.neu()
		if schirm.neu_gezeichnet:
			schirm.neu_gezeichnet = false
			_zeichner.neu()
		_zeichner.schritt()


## Strahl und Zeigepunkt einer Hand als eigene Ebenen vor den Bildschirmen. Im gerenderten Bild lägen sie dahinter.
class Laser:
	extends RefCounted
	const BREIT := 0.005
	const PUNKT := 0.018
	var strahl: OpenXRCompositionLayerQuad
	var punkt: OpenXRCompositionLayerQuad
	var _zeichner := {}                    ## Ebene -> Zeichner

	func _init(eltern: Node3D) -> void:
		strahl = _ebene(eltern, Vector2i(16, 64), 1, Color(1, 0.62, 0.32, 0.7), false)
		punkt = _ebene(eltern, Vector2i(64, 64), 2, Color(1, 0.8, 0.6, 1), true)

	## Jede Ebene braucht ihre eigene Bildfläche. Sie wird nur beim Einschalten gezeichnet.
	func _ebene(eltern: Node3D, g: Vector2i, folge: int, farbe: Color, rund: bool) -> OpenXRCompositionLayerQuad:
		var v := SubViewport.new()
		v.disable_3d = true
		v.transparent_bg = true
		v.size = g
		var stift := Zeichner.new(v)
		var weg := Color(farbe, 0.0)
		var verlauf := Gradient.new()
		verlauf.offsets = PackedFloat32Array([0.0, 0.7, 0.95] if rund else [0.05, 0.35, 0.65, 0.95])
		verlauf.colors = PackedColorArray([farbe, farbe, weg] if rund else [weg, farbe, farbe, weg])
		var t := GradientTexture2D.new()
		t.gradient = verlauf
		t.width = g.x
		t.height = g.y
		if rund:
			t.fill = GradientTexture2D.FILL_RADIAL
			t.fill_from = Vector2(0.5, 0.5)
			t.fill_to = Vector2(1.0, 0.5)
		var b := TextureRect.new()
		b.texture = t
		b.size = g
		v.add_child(b)
		eltern.add_child(v)
		var e := OpenXRCompositionLayerQuad.new()
		e.alpha_blend = true
		e.sort_order = folge
		e.visible = false
		e.layer_viewport = v
		eltern.add_child(e)
		_zeichner[e] = stift
		return e

	## da: Diese Hand zeigt gerade. Sonst bleibt die Ebene winzig unter dem Boden, damit ihr Puffer erhalten bleibt.
	func _zeigen(e: OpenXRCompositionLayerQuad, an: bool, da: bool) -> void:
		if an and not da:
			e.quad_size = Vector2(0.001, 0.001)
			e.transform = Transform3D(Basis(), Vector3(0, -50, 0))
		if an and not e.visible:
			_zeichner[e].neu()
		e.visible = an
		_zeichner[e].schritt()

	## an: Es liegen gerade Bildschirme auf den Linsen. Sonst zeichnet der Raum den Laser wie immer.
	func folgen(h: Dictionary, ursprung: Node3D, auge: Vector3, an: bool) -> void:
		var s: MeshInstance3D = h.strahl
		var p: MeshInstance3D = h.punkt
		s.layers = 0 if an else 1
		p.layers = 0 if an else 1
		var her := ursprung.global_transform.affine_inverse()
		var da := an and s.is_visible_in_tree()
		if da:
			var t := s.global_transform
			var y := t.basis.y.normalized()
			var z := auge - t.origin
			z -= y * z.dot(y)                      # flach zum Auge gedreht, ohne die Richtung zu verlassen
			da = z.length() > 0.001
			if da:
				z = z.normalized()
				strahl.quad_size = Vector2(BREIT, maxf(t.basis.y.length() / ursprung.global_basis.get_scale().x, 0.001))
				strahl.transform = (her * Transform3D(Basis(y.cross(z), y, z), t.origin)).orthonormalized()
		_zeigen(strahl, an, da)
		da = an and p.is_visible_in_tree()
		if da:
			var z := (auge - p.global_position).normalized()
			var x := (Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT).cross(z).normalized()
			punkt.quad_size = Vector2(PUNKT, PUNKT)
			punkt.transform = (her * Transform3D(Basis(x, z.cross(x), z), p.global_position + z * 0.004)).orthonormalized()
		_zeigen(punkt, an, da)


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
	_laser_folgen()


func _laser_folgen() -> void:
	var an := anzahl() > 0
	if _laser.is_empty():
		if not an:
			return
		for h in spieler._haende:
			_laser.append(Laser.new(spieler.ursprung))
	for i in _laser.size():
		_laser[i].folgen(spieler._haende[i], spieler.ursprung, spieler.kamera.global_position, an)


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
