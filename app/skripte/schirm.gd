class_name Schirm
extends Node3D
## Bildschirm im Raum. Zeigt einen SubViewport und nimmt Zeiger, Berührung und Tasten an.

@export var mass := Vector2(1.7, 0.956)
var ansicht: SubViewport
var material: ShaderMaterial
var helligkeit := 1.0:
	set(w):
		helligkeit = w
		material.set_shader_parameter("helligkeit", w)
var _quad: MeshInstance3D
var _spiegelquad: MeshInstance3D
var _gedrueckt := false
var _letzte := Vector2.ZERO
const FLUSS := 1000.0           ## so viel meldet rate(), solange sich etwas fließend bewegt
var rate := Callable()          ## liefert gewünschte Bilder/s, wenn niemand etwas tut
var kamera := Callable()        ## liefert die Kamera, um Zeichnen außerhalb des Blicks zu sparen
var geschwister: Array[Schirm] = []
var gezeichnet := 0
static var vorrang: Schirm     ## hier läuft gerade ein Video: Die anderen Monitore halten sich zurück
var direkt := Callable()       ## liefert eine Textur, wenn sie den Bildschirm allein füllt (Video), sonst null
var _direkt: Texture2D
static var grenze := 60.0      ## Obergrenze aus der Leistungsregelung
static var faktor := 1.3333    ## Bildpunkte je Punkt der Oberfläche; mehr ist schärfer
var neu_gezeichnet := true     ## für die scharfe Ebene: Inhalt hat sich geändert
var masse := Vector2i.ZERO     ## Größe der Oberfläche, unabhängig von der Schärfe
var nimmt_tasten := true       ## bekommt nach einem Klick die Tastatureingaben
var mehrere_zeiger := false    ## beide Hände dürfen gleichzeitig zeigen (Tastatur)
var _ebene_an := false
var _eigen := false
var _seit := 0.0
var _aktiv_bis := 0


var eigener_faktor := 0.0      ## feste Schärfe, wenn größer 0 (Statistikraum)


func _init(pixel := Vector2i(1920, 1080), mass_ := Vector2(1.7, 0.956), geteilt: SubViewport = null) -> void:
	mass = mass_
	material = ShaderMaterial.new()
	material.shader = load("res://shader/schirm.gdshader")
	if geteilt:
		ansicht = geteilt
	else:
		ansicht = SubViewport.new()
		masse = pixel
		ansicht.size = Vector2i((Vector2(pixel) * faktor).round())
		ansicht.size_2d_override = pixel
		ansicht.size_2d_override_stretch = true
		ansicht.disable_3d = true
		ansicht.gui_embed_subwindows = true
		ansicht.handle_input_locally = false
		ansicht.render_target_update_mode = SubViewport.UPDATE_ONCE
		_eigen = true
		add_child(ansicht)
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = mass
	_quad.mesh = q
	_quad.material_override = material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_quad)


func _ready() -> void:
	material.set_shader_parameter("bild", ansicht.get_texture())
	# Spiegelbild im Boden
	_spiegelquad = _quad.duplicate()
	_spiegelquad.top_level = true
	add_child(_spiegelquad)
	_spiegeln()


func _process(dt: float) -> void:
	if not _eigen or not (is_visible_in_tree() or geschwister.any(func(g: Schirm) -> bool: return g.is_visible_in_tree())):
		return
	if direkt.is_valid():
		_direkt_setzen(direkt.call())
	_seit += dt
	if _direkt:
		return
	var wunsch: float = rate.call() if rate.is_valid() else 10.0
	var soll := 60.0 if Time.get_ticks_msec() <= _aktiv_bis else wunsch
	soll = minf(soll, grenze)
	if vorrang and vorrang != self and Time.get_ticks_msec() > _aktiv_bis and not _angeschaut():
		soll = minf(soll, 6.0)
	if wunsch >= FLUSS:                       # Wischen: jedes Bild der Brille, sonst ruckelt es bei 72 oder 90 Hz
		soll = wunsch
	if not _im_blick():
		soll = minf(soll, 1.0)
	if _seit >= 1.0 / soll - 0.002:
		zeichnen()


func zeichnen() -> void:
	_seit = 0
	gezeichnet += 1
	neu_gezeichnet = true
	for s in geschwister:
		s.neu_gezeichnet = true
	if _direkt == null:
		ansicht.render_target_update_mode = SubViewport.UPDATE_ONCE


## Füllt ein Video den Bildschirm, kommt es ohne Umweg über die Oberfläche auf die Fläche: spart je Bild einen ganzen
## Zeichendurchgang und bleibt schärfer.
func _direkt_setzen(t: Texture2D) -> void:
	if t == _direkt:
		return
	_direkt = t
	for s: Schirm in [self] + geschwister:
		s.material.set_shader_parameter("bild", t if t else ansicht.get_texture())
		s.material.set_shader_parameter("bgr", 1.0 if t else 0.0)
	zeichnen()


## Schärfe der Oberfläche ändern: gleiche Aufteilung, mehr Bildpunkte
func schaerfen() -> void:
	if _eigen and masse.x > 0:
		ansicht.size = Vector2i((Vector2(masse) * (eigener_faktor if eigener_faktor > 0.0 else faktor)).round())
		zeichnen()


## Beschreibt die Fläche für Scharf. Leer, wenn sie sich nicht als Ebene eignet, etwa die unsichtbaren Klickziele der Figuren:
## die lägen sonst als schwarzes Viereck auf ihnen.
func ebenenmass() -> Dictionary:
	if not _quad.visible:
		return {}
	return {"textur": _direkt if _direkt else ansicht.get_texture(), "mass": mass, "lage": _quad.global_transform, "radius": INF, "bgr": 1.0 if _direkt else 0.0, "hell": helligkeit}


## Als Ebene zeigt die Brille das Bild selbst, die Fläche im Raum bleibt leer
func als_ebene(an: bool) -> void:
	_ebene_an = an
	_quad.transparency = 0.0
	_quad.layers = 0 if an else 1
	neu_gezeichnet = true


## Ist diese Fläche gerade wirklich zu sehen, samt dem Raum, in dem ihr Bildschirm hängt? Beim Start entstehen alle Räume auf einmal,
## da soll noch niemand Filme oder Modelle lesen.
static func zeigt(k: Control) -> bool:
	if not k.is_visible_in_tree():
		return false
	var s := k.get_viewport().get_parent() as Schirm
	var h := Kino.haupt
	if s == null or h == null:
		return true
	return not (h.welt.sichtbar as Dictionary).is_empty() and (s.is_visible_in_tree() or s.geschwister.any(func(g: Schirm) -> bool: return g.is_visible_in_tree()))


func wecken(ms := 1200) -> void:
	_aktiv_bis = maxi(_aktiv_bis, Time.get_ticks_msec() + ms)


func _im_blick() -> bool:
	if not kamera.is_valid():
		return true
	var k: Camera3D = kamera.call()
	for s: Schirm in [self] + geschwister:
		if s.is_visible_in_tree() and (-k.global_basis.z).dot((s.global_position - k.global_position).normalized()) > 0.35:
			return true
	return false


## Schaut man gerade auf diesen Bildschirm? Dann bremst ihn auch ein Video nebenan nicht.
func _angeschaut() -> bool:
	if not kamera.is_valid():
		return false
	var k: Camera3D = kamera.call()
	for s: Schirm in [self] + geschwister:
		if s.is_visible_in_tree() and s.blickwinkel(k) < 5.0:
			return true
	return false


## Grad zwischen Blickrichtung und der nächsten Stelle der Bildfläche; 0, wenn man draufschaut
func blickwinkel(k: Camera3D) -> float:
	var t := _quad.global_transform
	var o := t.affine_inverse() * k.global_position
	var d := (t.basis.inverse() * -k.global_basis.z).normalized()
	var p := Vector3.ZERO
	if o.z > 0.0 and d.z < -0.01:
		p = o - d * (o.z / d.z)
		p = Vector3(clampf(p.x, -mass.x / 2, mass.x / 2), clampf(p.y, -mass.y / 2, mass.y / 2), 0)
	return rad_to_deg((-k.global_basis.z).angle_to(t * p - k.global_position))


func _notification(was: int) -> void:
	if was == NOTIFICATION_TRANSFORM_CHANGED or was == NOTIFICATION_VISIBILITY_CHANGED:
		_spiegeln()


func _enter_tree() -> void:
	set_notify_transform(true)


func _spiegeln() -> void:
	if _spiegelquad and is_inside_tree():
		_spiegelquad.global_transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.ZERO) * _quad.global_transform


func groesse(faktor: float) -> void:
	_quad.scale = Vector3(faktor, faktor, 1)
	_spiegeln()


## Schnittpunkt eines Strahls mit der Bildfläche. Leeres Dictionary, wenn daneben.
func treffer(von: Vector3, richtung: Vector3) -> Dictionary:
	if not is_visible_in_tree():
		return {}
	var t := _quad.global_transform.affine_inverse()
	var o := t * von
	var d := t.basis * richtung
	if o.z <= 0.0 or d.z >= -1e-6:
		return {}
	var s := -o.z / d.z
	var p := o + d * s
	if absf(p.x) > mass.x / 2 or absf(p.y) > mass.y / 2:
		return {}
	return {"abstand": s, "punkt": _quad.global_transform * p, "pixel": _pixel(p)}


## Abstand einer Fingerspitze vor der Bildfläche; INF, wenn sie nicht darüber ist.
func finger(spitze: Vector3) -> Dictionary:
	var p := _quad.global_transform.affine_inverse() * spitze
	if absf(p.x) > mass.x / 2 or absf(p.y) > mass.y / 2 or p.z > 0.12 or p.z < -0.06:
		return {}
	return {"tiefe": p.z, "pixel": _pixel(p), "punkt": _quad.global_transform * Vector3(p.x, p.y, 0)}


func _pixel(p: Vector3) -> Vector2:
	return Vector2(p.x / mass.x + 0.5, 0.5 - p.y / mass.y) * Vector2(ansicht.size_2d_override if ansicht.size_2d_override_stretch else ansicht.size)


## Breite der Fläche in den Einheiten von treffer().pixel
func spanne() -> float:
	return float(ansicht.size_2d_override.x if ansicht.size_2d_override_stretch else ansicht.size.x)


func zeigen(pixel: Vector2) -> void:
	# Ohne diese Meldung verwirft Godot jede Zeigerbewegung, die nicht zu einem Klick gehört: Nichts leuchtet auf, und
	# in Linux-Programmen steht die Maus still.
	if not ansicht.get_meta("drin", false):
		ansicht.set_meta("drin", true)
		ansicht.notification(NOTIFICATION_VP_MOUSE_ENTER)
	if pixel.distance_squared_to(_letzte) > 2.0:
		_wecken()
	var e := InputEventMouseMotion.new()
	e.position = pixel
	e.global_position = pixel
	e.relative = pixel - _letzte
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _gedrueckt else 0 as MouseButtonMask
	_letzte = pixel
	ansicht.push_input(e, true)


## Kein Strahl liegt mehr auf dem Bildschirm: nichts bleibt hervorgehoben
func verlassen() -> void:
	if ansicht.get_meta("drin", false) and not _gedrueckt:
		_wecken()
		ansicht.set_meta("drin", false)
		ansicht.notification(NOTIFICATION_VP_MOUSE_EXIT)


func druecken(an: bool, pixel := _letzte, doppelt := false) -> void:
	if an == _gedrueckt:
		return
	_wecken()
	_gedrueckt = an
	_letzte = pixel
	_taste(MOUSE_BUTTON_LEFT, an, pixel, doppelt)


## Rechte Maustaste an der letzten Zeigerstelle. Über einem Textfeld öffnet sie das Menü zum Einfügen und Diktieren.
func rechts(an: bool) -> void:
	_wecken()
	var k := ansicht.gui_get_hovered_control()
	if k is LineEdit or k is TextEdit:
		if an and k.editable:
			TextMenue.oeffnen(ansicht, k, _letzte)
		return
	if an and not (k is Betrachter):
		var t := TextMenue.text_unter(ansicht, _letzte)          # jeder Text im Chef-OS lässt sich kopieren
		if t:
			TextMenue.kopieren_oeffnen(ansicht, t, _letzte)
			return
	_taste(MOUSE_BUTTON_RIGHT, an, _letzte, false)


func rollen(richtung: float) -> void:
	_wecken()
	var k := MOUSE_BUTTON_WHEEL_UP if richtung > 0 else MOUSE_BUTTON_WHEEL_DOWN
	_taste(k, true, _letzte, false, absf(richtung))
	_taste(k, false, _letzte, false, absf(richtung))


## Waagerecht rollen, > 0 ist rechts
func rollen_quer(richtung: float) -> void:
	_wecken()
	var k := MOUSE_BUTTON_WHEEL_RIGHT if richtung > 0 else MOUSE_BUTTON_WHEEL_LEFT
	_taste(k, true, _letzte, false, absf(richtung))
	_taste(k, false, _letzte, false, absf(richtung))


func _taste(knopf: MouseButton, an: bool, pixel: Vector2, doppelt: bool, kraft := 1.0) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = knopf
	e.pressed = an
	e.position = pixel
	e.global_position = pixel
	e.double_click = doppelt
	e.factor = kraft
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _gedrueckt else 0 as MouseButtonMask
	ansicht.push_input(e, true)


func _wecken() -> void:
	(self if _eigen else geschwister[0]).wecken()


## Tippt der Nutzer hier gerade? Dann gehören W, A, S, D dem Text und nicht dem Laufen.
func schreibt() -> bool:
	var f := ansicht.gui_get_focus_owner()
	return f is LineEdit or f is TextEdit or (f != null and f.has_meta("tasten"))


func taste(e: InputEvent) -> void:
	_wecken()
	ansicht.push_input(e, true)
