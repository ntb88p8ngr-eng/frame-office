class_name Zigarette
extends Ding
## Zigarette: anzünden, ziehen, ausatmen, abaschen, ausdrücken. Sie wird beim Brennen kürzer.
## Am Mund losgelassen bleibt sie zwischen den Lippen, bis man sie wieder nimmt. Dort zieht man von selbst alle paar Sekunden.

const LANG := 0.058
const FILTER := 0.024
const AM_MUND := 0.11              ## m: so nah am Mund losgelassen bleibt sie dort
const ASCHE_MAX := 0.013           ## längere Asche fällt von selbst ab
const PAUSE := 7.0                 ## s zwischen zwei Zügen im Mund
const ZUG := 1.6
static var mundstueck: Zigarette   ## die im Mund, höchstens eine
var im_mund := false
var asche := 0.0                   ## Länge der Asche, die noch dran hängt
var _paff := 0.0
var _ueber := false                ## Spitze ist gerade über dem Aschenbecher
var an := false
var rest := LANG
var glut := 0.0
var zuege := 0
var _papier: MeshInstance3D
var _glut: MeshInstance3D
var _asche: MeshInstance3D
var _zug := 0.0
var _heiz := 0.0
var _atem := 0.0
var _atem_menge := 0.0
var _rauch := 0.0
var _stumm := 0.0
var _knistern: AudioStreamPlayer3D


func _init(raum_ := "chef") -> void:
	super("zigarette", raum_)


func _bild_bauen() -> void:
	bild = Lager.bild("zig_filter", raum, self)
	_papier = Lager.bild("zig_papier", raum, bild, Vector3(0, FILTER, 0))
	_asche = Lager.bild("zig_asche", raum, bild)
	_glut = Lager.bild("zig_glut", raum, bild)
	_gr = Vector2(0.012, 0.012)
	_laenge()
	set_process(false)


func _laenge() -> void:
	_papier.scale = Vector3(1, maxf(rest, 0.001), 1)
	_glut.position.y = FILTER + rest - 0.0016
	_asche.position.y = FILTER + rest + (0.0030 if an else 0.0)
	_asche.visible = asche > 0.0005
	_asche.scale = Vector3(1, clampf(asche / 0.005, 0.3, 2.4), 1)
	_glut.visible = an
	_glut.set_instance_shader_parameter("toenung", Vector4(1, 1, 1, 0.55 + glut * 1.6))


func spitze() -> Vector3:
	return sicht() * Vector3(0, FILTER + rest, 0)


## Flamme an der Spitze
func heizen(dt: float) -> void:
	if an or rest < 0.006:
		return
	_heiz += dt * (2.0 if spitze_am_mund() else 1.0)
	if _heiz > 0.45:
		an = true
		_heiz = 0
		glut = 1.0
		set_process(true)
		Klang.spiele("glut", spitze(), 0.4)
		for h in haende:
			h.puls(0.35, 0.05)


func spitze_am_mund() -> bool:
	return im_mund or not haende.is_empty() and (sicht().origin).distance_to(Lebendig.mund()) < 0.085


# ------------------------------------------------------------------ Im Mund
func losgelassen(h: Hand) -> void:
	super(h)
	if not is_queued_for_deletion() and not is_instance_valid(mundstueck) and sicht().origin.distance_to(Lebendig.mund()) < AM_MUND:
		_in_den_mund(h)


## Hängt am Kopf, damit sie ohne Verzögerung mitgeht
func _in_den_mund(h: Hand) -> void:
	im_mund = true
	mundstueck = self
	_paff = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = true
	collision_layer = 0                    # stört weder Gläser noch das Feuerzeug, die Hand findet sie trotzdem
	collision_mask = 0
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	var k: Node3D = Lebendig._ich.haupt.spieler.kamera
	reparent(k)
	var y := Vector3(0.10, -0.16, -1.0).normalized()
	var x := y.cross(Vector3.UP).normalized()
	transform = Transform3D(Basis(x, y, x.cross(y)), Vector3(0.006, -0.075, -0.080))
	if _platz >= 0 and is_instance_valid(Flecken.liste):
		Flecken.liste.kein_schatten(_platz)
	set_process(true)
	h.puls(0.25, 0.02)


func nehmen(h: Hand) -> void:
	if im_mund:
		im_mund = false
		mundstueck = null
		freeze = false
		physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
	super(h)


func greifbar(h: Hand) -> bool:
	return not im_mund or h.maus or mitte().distance_to(h.lage.origin) < 0.13


func mitte() -> Vector3:
	return sicht() * Vector3(0, (FILTER + rest) / 2, 0)


## Abzug beim Halten: Asche abklopfen
func benutzen(h: Hand, an_: bool) -> void:
	if an_ and asche > 0.001:
		abaschen(_ascher())
		h.puls(0.3, 0.02)


func im_griff_neu(h: Hand) -> void:
	super(h)
	if h.maus:
		return
	var modell: HandModell = h.quelle.get("modell")
	if modell:                       # zwischen Zeige- und Mittelfinger, Filter zur Handfläche
		modell.laesst()
		var l := modell.zigarette()
		if h.links:
			l = Transform3D(Basis(Vector3(-l.basis.x.x, l.basis.x.y, l.basis.x.z), Vector3(-l.basis.y.x, l.basis.y.y, l.basis.y.z), Vector3(l.basis.z.x, -l.basis.z.y, -l.basis.z.z)), l.origin * Vector3(-1, 1, 1))
		griff_setzen(h, l)
		return
	var y := (h.richtung * 0.9 + Vector3.UP * 0.35).normalized()
	var x := y.cross(Vector3.UP).normalized()
	griffe[haende.find(h)] = h.lage.affine_inverse() * Transform3D(Basis(x, y, x.cross(y)), h.von - y * 0.035 + Vector3(0, 0.02, 0))


func im_griff(h: Hand, dt: float) -> void:
	super(h, dt)
	if h.maus and h.haelt == self and h.druck and not an:       # am Bildschirm: Klick zündet mit dem nächsten Feuerzeug
		Feuerzeug.zuenden_mit(self, dt)


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if _atem > 0:
		_ausatmen(dt)
	if im_mund and Engine.get_process_frames() % 40 == 0:      # Licht des Raums, durch den man geht
		var r := Lager.raum_von(global_position)
		if r and r != raum:
			umziehen(r)
	if not an:
		if _atem <= 0 and not im_mund:
			set_process(false)
		return
	var am_mund := spitze_am_mund()
	if im_mund:
		_paff = fmod(_paff + dt, ZUG + PAUSE)
		am_mund = _paff < ZUG
	var vorher := rest
	if am_mund:
		_zug += dt
		glut = move_toward(glut, 1.0, dt * 2.5)
		rest -= 0.0042 * dt
		if not is_instance_valid(_knistern):
			_knistern = Klang.schleife("glut", self, 0.5)
		Klang.dauer(_knistern, true, 0.4 + glut * 0.5)
		if haende and Engine.get_process_frames() % 8 == 0:
			haende[0].puls(0.10 + 0.12 * glut, 0.012)
	else:
		glut = move_toward(glut, 0.25, dt * 0.8)
		rest -= 0.00016 * dt
		if is_instance_valid(_knistern):
			Klang.dauer(_knistern, false)
		if _zug > 0.35:
			zuege += 1
			_atem = 0.35 + minf(_zug, 2.5) * 0.5 + 0.25
			_atem_menge = minf(_zug, 2.5)
			_stumm = 0.25
		_zug = 0.0
	asche += vorher - rest
	if asche > ASCHE_MAX:
		abaschen(_ascher())
	_rauch -= dt
	if _rauch <= 0:
		_rauch = 0.13
		Dunst.aus(Dunst.RAUCH, spitze(), Vector3(randf_range(-0.01, 0.01), 0.085, randf_range(-0.01, 0.01)), 0.0080, 3.0, 0.44, Color(0.72, 0.76, 0.84))
	if rest <= 0.004:
		ausmachen(false)
	_in_den_ascher(dt)
	_laenge()


func _ausatmen(dt: float) -> void:
	if _stumm > 0:                   # kurz halten, dann ausatmen
		_stumm -= dt
		if _stumm <= 0:
			Klang.spiele("ausatmen", Lebendig.mund(), 0.45, randf_range(0.95, 1.05))
		return
	_atem -= dt
	var k := Lebendig.kopf()
	var vorn := -k.basis.z
	if Engine.get_process_frames() % 2 == 0 or dt > 0.03:
		Dunst.aus(Dunst.RAUCH, Lebendig.mund() + vorn * 0.03, vorn * randf_range(0.55, 0.85) + Vector3(randf_range(-0.07, 0.07), randf_range(-0.10, 0.04), randf_range(-0.07, 0.07)), 0.024, randf_range(1.6, 2.6), 0.16 + 0.09 * _atem_menge, Color(0.80, 0.80, 0.83))


## Aschenbecher unter der Spitze
func _ascher(hoch := 0.075) -> Ding:
	var s := spitze()
	for d in Ding.alle:
		if d.art == "aschenbecher" and not d.kaputt:
			var l := d.global_transform.affine_inverse() * s
			if Vector2(l.x, l.z).length() < 0.055 and l.y > -0.02 and l.y < hoch:
				return d
	return null


## Asche fällt ab: in den Aschenbecher, sonst zerstäubt sie
func abaschen(in_: Ding) -> void:
	if in_:
		var alt := in_.bild.get_children().filter(func(k: Node) -> bool: return k.is_in_group("asche") and not k.is_queued_for_deletion())
		if alt.size() >= 14:
			alt[0].queue_free()
		var l := in_.global_transform.affine_inverse() * spitze()
		var o := Vector2(l.x, l.z).limit_length(0.040)
		var k := Lager.bild("zig_asche", in_.raum, in_.bild, Vector3(o.x, 0.0125, o.y), randf() * TAU)
		k.rotation.x = PI / 2
		k.scale = Vector3(1, clampf(asche / 0.005, 0.5, 2.4), 1)
		k.add_to_group("asche")
		Klang.spiele("papier", spitze(), 0.15)
	Dunst.staub(spitze(), 4, 0.006, Color(0.55, 0.55, 0.56))
	asche = 0.0
	_laenge()


## Kurz antippen streift die Asche ab, hineindrücken und halten macht sie aus
func _in_den_ascher(dt: float) -> void:
	if im_mund:
		return
	var ueber := _ascher(0.034)
	if ueber and not _ueber and asche > 0.0005:
		abaschen(ueber)
		for h in haende:
			h.puls(0.25, 0.02)
	_ueber = ueber != null
	if _ascher(0.026):
		_heiz += dt
		if haende and _heiz > 0.8:
			ausmachen(true)
		return
	var s := spitze()
	for g in Gefaess.gefaesse:
		if g.menge > 0.02 and g.offen and s.distance_to(g.global_position + g.global_basis.y * 0.04) < 0.035:
			ausmachen(true)
			return
	_heiz = 0


func ausmachen(gedrueckt: bool) -> void:
	an = false
	_heiz = 0
	glut = 0
	if is_instance_valid(_knistern):
		Klang.dauer(_knistern, false)
	if gedrueckt:
		Klang.spiele("ausdruecken", spitze(), 0.6)
		for i in 5:
			Dunst.aus(Dunst.RAUCH, spitze(), Vector3(randf_range(-0.05, 0.05), 0.08, randf_range(-0.05, 0.05)), 0.010, 1.4, 0.22)
		for h in haende:
			h.puls(0.3, 0.06)
	if _atem <= 0 and _zug > 0.35:
		_atem = 0.8
		_atem_menge = 1.0
		_stumm = 0.1
		set_process(true)
	_zug = 0
	_laenge()


func zum_mund(_k: Camera3D, _m: float) -> Array:
	var n := -1.45
	var r := Basis(Vector3.UP, _k.global_rotation.y) * Basis(Vector3.RIGHT, n)
	return [Lebendig.mund() - _k.global_basis.z * 0.035 + r * (info.g as Vector3), n]


func erneuert() -> void:
	rest = LANG
	asche = 0.0
	an = false
	_laenge()
