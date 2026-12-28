class_name Griffform
extends RefCounted
## Passt ein Ding in die Hand: legt es an die Handfläche und schließt die Finger, bis sie es berühren.
## Gerechnet wird einmal beim Zugreifen mit den Abständen zu den Kollisionsformen, ein Finger je Bild.

## Punkte auf der Handfläche im Griff-Bezug der rechten Hand (x = Handrücken): Mitte, Fingeransatz, Daumen- und Kleinfingerballen
const FLAECHE: Array[Vector3] = [Vector3(0.0105, 0.024, 0.0), Vector3(0.0108, 0.004, -0.016), Vector3(0.0108, 0.004, 0.016), Vector3(0.0125, -0.022, -0.018), Vector3(0.0135, -0.024, 0.006),
	Vector3(0.0100, -0.014, 0.026), Vector3(-0.0030, 0.030, -0.024), Vector3(0.0045, 0.033, 0.022)]
const DICKE: Array[float] = [0.0088, 0.0077, 0.0066]      ## Fingerradien je Glied
const KLEIN := 0.036                                    ## darunter: Griff mit den Fingerspitzen
const AUF: Array[float] = [-4, 3, 2]
const ZU: Array[float] = [84, 100, 62]
const DAUMEN_AUF: Array[Array] = [[-10, 0, 0, 14, -20], [-18, -2, 0, 6, -12], [-18, 0, 0, -6, -6], [-14, 0, 0, -18, 0], [-6, 0, 0, -28, 4]]      ## immer weiter abgespreizt
const DAUMEN_DICKE: Array[float] = [0.0120, 0.0098, 0.0084]
const DAUMEN_ZU: Array[float] = [33, 50, 46, -14, -32]
const DAUMEN_STANGE: Array = [40, 15, 66, -27, -40]       ## um eine Hantelstange herum
const DAUMEN_FEUER: Array[float] = [-22, 50, 62, -24, -22]      ## oben auf dem Rädchen

var modell: HandModell
var ding: Ding
var lage: Transform3D            ## Ding im Griff-Bezug
var links := false
var haltung: PackedFloat32Array
var fertig := false
var _um: Transform3D
var _finger := 0
var _daumen_von: Array


## Abstand eines Punkts (im Ding) zur Oberfläche, negativ = innen
static func abstand(d: Ding, p: Vector3) -> float:
	var best := INF
	for f: Array in Ding._form(d._grundart()):
		var q: Vector3 = (f[1] as Transform3D).affine_inverse() * p
		var s: Shape3D = f[0]
		var a := INF
		if s is BoxShape3D:
			var v := q.abs() - (s as BoxShape3D).size / 2
			a = v.max(Vector3.ZERO).length() + minf(maxf(v.x, maxf(v.y, v.z)), 0.0)
		elif s is CylinderShape3D:
			var v := Vector2(Vector2(q.x, q.z).length() - (s as CylinderShape3D).radius, absf(q.y) - (s as CylinderShape3D).height / 2)
			a = v.max(Vector2.ZERO).length() + minf(maxf(v.x, v.y), 0.0)
		elif s is SphereShape3D:
			a = q.length() - (s as SphereShape3D).radius
		else:
			a = q.length() - d.bild.get_aabb().size.x * 0.47
		best = minf(best, a)
	return best


static func ist_klein(d: Ding) -> bool:
	var g := d.bild.get_aabb().size
	return maxf(g.x, maxf(g.y, g.z)) < KLEIN


## Neue Lage des Dings im Griff: Oberfläche an der Handfläche, Kleines zwischen den Fingerspitzen
static func anlegen(d: Ding, h: Hand, t: Transform3D, modell_: HandModell) -> Transform3D:
	var s := -1.0 if h.links else 1.0
	var l := h.lage.affine_inverse() * t
	if ist_klein(d):
		var m := d.bild.get_aabb().get_center()
		var o := modell_.prise()
		l.origin += Vector3(o.x * s, o.y, o.z) - l * m
		return l
	if not d.info.has("achse"):                      # Längliches nicht durch die Handfläche stecken, sondern quer in die Faust legen
		var m := d.bild.get_aabb().size
		var lang := m.max_axis_index()
		var a: Vector3 = l.basis[lang]
		if m[lang] > 1.8 * (m.x + m.y + m.z - m[lang] - m[m.min_axis_index()]) and absf(a.x) > 0.7:
			l.basis = Basis(Quaternion(a.normalized(), Vector3(0, 0, -1 if a.z <= 0 else 1))) * l.basis
	var g := l * (t.affine_inverse() * d.griffpunkt(h.lage.origin) if d.info.has("lang") else d.info.g as Vector3)
	l.origin -= Vector3(g.x, g.y, g.z - clampf(g.z, -0.03, 0.03))
	for i in 20:
		var um := l.affine_inverse()
		var a := INF
		for p in FLAECHE:
			var q := HandModell.neigung * p
			a = minf(a, abstand(d, um * Vector3(q.x * s, q.y, q.z)))
		if absf(a) < 0.0006:
			break
		l.origin.x += clampf(a, -0.12, 0.05) * s
	return l


func _init(modell_: HandModell, d: Ding, l: Transform3D, links_: bool) -> void:
	modell = modell_
	ding = d
	lage = l
	links = links_
	haltung = modell.soll.duplicate()
	_um = lage.affine_inverse()
	if links:
		_um = _um * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)


## Ein Finger je Aufruf
func schritt() -> void:
	if fertig or not is_instance_valid(ding):
		fertig = true
		return
	if _finger < 4:
		_schliessen(_finger)
	else:
		_daumen()
		fertig = true
	_finger += 1


func _frei(p: Array, glied: int) -> bool:
	var a: Vector3 = p[glied]
	var b: Vector3 = p[glied + 1]
	var r := DICKE[glied]
	return abstand(ding, _um * b) > r and abstand(ding, _um * ((a + b) * 0.5)) > r


func _setzen(f: int, w: Array[float]) -> void:
	for g in 3:
		haltung[f * 4 + g] = w[g]


func _schliessen(f: int) -> void:
	var w: Array[float] = AUF.duplicate()
	var fest: Array[bool] = [false, false, false]
	var schritte := 14
	haltung[f * 4 + 3] = [-2.0, 0.0, 0.0, 2.0][f]
	var ab := 0
	var best := -INF
	for k0: int in [0, 4, 7, 10]:                     # steckt der gestreckte Finger im Ding, gekrümmt anfangen
		var probe0: Array[float] = []
		for g in 3:
			probe0.append(lerpf(AUF[g], ZU[g], float(k0) / schritte))
		_setzen(f, probe0)
		var p0 := modell.finger(f, haltung)
		var luft := INF
		for g in 3:
			luft = minf(luft, minf(abstand(ding, _um * p0[g + 1]), abstand(ding, _um * ((p0[g] + p0[g + 1]) * 0.5))) - DICKE[g])
		if luft > best:
			best = luft
			ab = k0
			w = probe0
		if best > -0.0015:
			break
	for k in range(ab, schritte):
		if fest[2]:
			break
		var neu: Array[float] = w.duplicate()
		for g in 3:
			if not fest[g]:
				neu[g] = lerpf(AUF[g], ZU[g], (k + 1.0) / schritte)
		_setzen(f, neu)
		var p := modell.finger(f, haltung)
		var an := -1
		for g in 3:
			if not _frei(p, g):
				an = g
		if an >= 0:                                    # genauer: zwischen frei und berührt halbieren
			var u := 0.0
			var o := 1.0
			var probe: Array[float] = neu.duplicate()
			for n in 3:
				var m := (u + o) / 2
				for g in 3:
					probe[g] = lerpf(w[g], neu[g], m)
				_setzen(f, probe)
				if _frei(modell.finger(f, haltung), an):
					u = m
				else:
					o = m
			for g in 3:
				neu[g] = lerpf(w[g], neu[g], u)
				if g <= an:
					fest[g] = true
		w = neu
	_setzen(f, w)


## Abstand des Daumens zum Ding (Mittel- und Endglied)
func _daumen_luft() -> float:
	var p := modell.finger(4, haltung)
	var a := INF
	for g: int in [1, 2]:
		for z: float in [0.5, 1.0]:
			a = minf(a, abstand(ding, _um * p[g].lerp(p[g + 1], z)) - DAUMEN_DICKE[g])
	return a


func _daumen() -> void:
	if ding is Feuerzeug:
		for g in 5:
			haltung[16 + g] = DAUMEN_FEUER[g]
		return
	var best := -INF
	var von_wo: Array[Array] = DAUMEN_AUF.duplicate()
	if ding.info.has("achse"):
		von_wo.push_front(DAUMEN_STANGE)
	for von: Array in von_wo:                    # Anfang suchen, bei dem der Daumen frei ist
		var alt := _daumen_von
		_daumen_von = von
		_daumen_bei(0.0)
		var l := _daumen_luft()
		if l > best:
			best = l
		else:
			_daumen_von = alt
		if best > -0.002:
			break
	var u := 0.0
	var o := -1.0
	for k in 13:
		_daumen_bei((k + 1.0) / 13)
		if _daumen_luft() > 0.0:
			u = (k + 1.0) / 13
		else:
			o = (k + 1.0) / 13
			break
	if o >= 0:
		for n in 3:
			var m := (u + o) / 2
			_daumen_bei(m)
			if _daumen_luft() > 0.0:
				u = m
			else:
				o = m
	_daumen_bei(u)


func _daumen_bei(t: float) -> void:
	for g in 5:
		haltung[16 + g] = lerpf(_daumen_von[g], DAUMEN_ZU[g], t)
