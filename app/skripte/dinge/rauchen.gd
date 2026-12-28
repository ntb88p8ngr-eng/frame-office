class_name Zigarette
extends Ding
## Zigarette: anzünden, ziehen, ausatmen, ausdrücken. Sie wird beim Brennen kürzer.

const LANG := 0.058
const FILTER := 0.024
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
	_asche.visible = rest < LANG - 0.0005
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
	return not haende.is_empty() and (sicht().origin).distance_to(Lebendig.mund()) < 0.085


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
	if not an:
		if _atem <= 0:
			set_process(false)
		return
	var am_mund := spitze_am_mund()
	if am_mund:
		_zug += dt
		glut = move_toward(glut, 1.0, dt * 2.5)
		rest -= 0.0042 * dt
		if not is_instance_valid(_knistern):
			_knistern = Klang.schleife("glut", self, 0.5)
		Klang.dauer(_knistern, true, 0.4 + glut * 0.5)
		if Engine.get_process_frames() % 8 == 0:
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


func _in_den_ascher(dt: float) -> void:
	var s := spitze()
	for d in Ding.alle:
		if d.art == "aschenbecher" and not d.kaputt:
			var l := d.global_transform.affine_inverse() * s
			if Vector2(l.x, l.z).length() < 0.055 and l.y > -0.02 and l.y < 0.026:
				_heiz += dt
				if haende and _heiz > 0.22:
					ausmachen(true)
				return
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
	an = false
	_laenge()
