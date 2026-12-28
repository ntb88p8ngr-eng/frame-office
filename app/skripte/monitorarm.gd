class_name Monitorarm
extends RefCounted
## Halterung für die Monitore am Studio-Schreibtisch: Tischklemme, Säule, Gelenkarme und VESA-Platten.
## planen() legt fest, wo etwas steht. Alles bleibt hinter den Monitoren: Die Arme laufen auf einer Linie, die jedem Monitor
## im selben Abstand folgt und erst hinter den Kanten zum nächsten knickt. bauen() macht daraus Netze.

const KANTE := -0.475              ## Hinterkante der Tischplatte, von der Tischmitte aus
const DICKE := 0.044               ## Stärke der Tischplatte
const SCHALE := 0.043              ## Tiefe des Monitorgehäuses
const KIPP := 0.095                ## Kippachse hinter der Bildfläche
const DREH := 0.140                ## Drehachse hinter der Bildfläche
const LUFT := 0.03                 ## so weit bleibt die Säule von jedem Monitor weg
const STUFE := 0.046               ## Höhe eines Armgelenks


## Ergebnis: saeulen [{x, z, r, oben}], arme [{nr, punkte, hoehe, kipp, saeule}], traversen [{von, bis, r}], platte (Kantenlänge)
static func planen(lagen: Array[Transform3D], reihen: Array, b: float) -> Dictionary:
	var h := b * 9.0 / 16.0
	var spalten: int = reihen[0]
	var zwei := spalten == 3 and (b > 0.88 or b > 0.78 and reihen.size() > 1)       # große Bildschirme: zwei Säulen mit Traverse
	var r := 0.030 if b > 0.78 or reihen.size() > 1 else 0.024
	var kopf: Array[Dictionary] = []
	for l in lagen:
		var vor := Vector3(-l.basis.z.x, 0, -l.basis.z.z).normalized()               # waagerecht vom Platz weg
		var kipp := l * Vector3(0, 0, -KIPP)
		kopf.append({"vor": vor, "kipp": kipp, "dreh": kipp + vor * (DREH - KIPP)})
	# Säulen: in der Mitte, oder zwei hinter den Fugen der unteren Reihe
	var xs := [0.0]
	if zwei:
		var ecke := _ecke(kopf[1], kopf[2])
		xs = [-ecke.x, ecke.x]
	var oben := 0.0
	for k in kopf:
		oben = maxf(oben, k.dreh.y)
	oben += STUFE + 0.07
	var z := KANTE - 0.024 - r
	for k in kopf:
		for x: float in xs:
			if absf(k.dreh.x - x) < 0.06 or zwei and absf(k.dreh.x) < 0.06:
				z = minf(z, k.dreh.z - 0.062 - (r - 0.024))
	for n in 200:
		if xs.all(func(x: float) -> bool: return _abstand(Vector3(x, -0.1, z), Vector3(x, oben, z), lagen, b) > r + LUFT):
			break
		z -= 0.005
	var plan := {"saeulen": [], "arme": [], "traversen": [], "platte": 0.118 if b < 0.70 else 0.218, "reihen": reihen, "zwei": zwei}
	for x: float in xs:
		plan.saeulen.append({"x": x, "z": z, "r": r, "oben": oben})
	var nr := 0
	for reihe in reihen.size():
		var n: int = reihen[reihe]
		var erste := nr
		for i in n:
			var k: Dictionary = kopf[nr]
			var p: Vector3 = k.dreh
			var s := 0
			if zwei:
				s = 0 if p.x < 0.0 else 1
			var c := Vector3(xs[s], p.y, z)
			var arm := {"nr": nr, "kopf": k, "saeule": s, "versatz": 0.0, "punkte": PackedVector3Array()}
			if zwei and absf(p.x) < 0.06:                       # Mitte: sitzt auf der Traverse zwischen den Säulen
				plan.traversen.append({"von": Vector3(xs[0], p.y, z), "bis": Vector3(xs[1], p.y, z), "r": 0.026})
				arm["saeule"] = -1
				arm.punkte = PackedVector3Array([Vector3(p.x, p.y, z), p])
			else:
				var weg := PackedVector3Array([c])
				# Knick hinter der Fuge, wenn zwischen Säule und Monitor noch ein anderer steht
				var innen := i + (1 if p.x < 0.0 else -1)
				if absf(p.x - c.x) > 0.06 and innen >= 0 and innen < n:
					var e := _ecke(kopf[erste + innen], k)
					e.y = p.y
					if Vector2(e.x - c.x, e.z - c.z).length() > 0.13 and absf(e.x - c.x) < absf(p.x - c.x):
						weg.append(e)
				weg.append(p)
				if weg.size() == 2:
					weg = _gelenk(c, p, k.vor, 1.0 if (reihe + (0 if p.x < 0.0 else 1)) % 2 == 0 else -1.0)
				if n == 3 and not zwei and absf(p.x) > 0.06 or n == 2 and not zwei:
					arm.versatz = STUFE * (1.0 if p.x < 0.0 else -1.0) * (1.0 if n == 3 else 0.5)
				arm.punkte = weg
			plan.arme.append(arm)
			nr += 1
	return plan


## Schnittpunkt der Armlinien zweier Nachbarn, von oben gesehen: liegt immer hinter ihren Kanten
static func _ecke(a: Dictionary, b: Dictionary) -> Vector3:
	var p := Vector2(a.dreh.x, a.dreh.z)
	var q := Vector2(b.dreh.x, b.dreh.z)
	var u := Vector2(-a.vor.z, a.vor.x)
	var v := Vector2(-b.vor.z, b.vor.x)
	var s: Variant = Geometry2D.line_intersects_line(p, u, q, v)
	var m: Vector2 = s if s != null else (p + q) / 2
	return Vector3(m.x, a.dreh.y, m.y)


## Kurze Strecken bekommen einen gefalteten Arm, lange einen leichten Knick nach hinten
static func _gelenk(c: Vector3, p: Vector3, vor: Vector3, seite: float) -> PackedVector3Array:
	var d := p - c
	var weit := d.length()
	if weit < 0.14:
		return PackedVector3Array([c, p])
	if weit < 0.34:
		var glied := maxf(0.165, weit * 0.56)
		var quer := Vector3(-d.z, 0, d.x).normalized() * seite
		return PackedVector3Array([c, c + d / 2 + quer * sqrt(maxf(glied * glied - weit * weit / 4, 0.0)), p])
	return PackedVector3Array([c, c + d * 0.48 + vor * 0.06, p])


## Kleinster Abstand einer Strecke zu den Gehäusen aller Monitore
static func _abstand(von: Vector3, bis: Vector3, lagen: Array[Transform3D], b: float, ausser := -1) -> float:
	var h := b * 9.0 / 16.0
	var halb := Vector3(b / 2 + 0.009, h / 2 + 0.009, SCHALE / 2)
	var n := maxi(2, ceili(von.distance_to(bis) / 0.02))
	var best := INF
	for i in lagen.size():
		if i == ausser:
			continue
		var t := lagen[i].affine_inverse()
		for k in n + 1:
			var q := (t * von.lerp(bis, float(k) / n) + Vector3(0, 0, SCHALE / 2)).abs() - halb
			best = minf(best, q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0))
	return best


## Für den Selbsttest: Was berührt einen Monitor, steht vor ihm oder im Tisch? Leer heißt alles frei.
static func fehler(plan: Dictionary, lagen: Array[Transform3D], b: float) -> String:
	for s: Dictionary in plan.saeulen:
		if s.z + s.r > KANTE - 0.01:
			return "Säule steckt im Tisch"
		if _abstand(Vector3(s.x, -0.1, s.z), Vector3(s.x, s.oben, s.z), lagen, b) < s.r + 0.02:
			return "Säule zu nah am Monitor"
		if s.z < KANTE - 0.45:
			return "Säule zu weit hinter dem Tisch"
	for t: Dictionary in plan.traversen:
		if _abstand(t.von, t.bis, lagen, b) < 0.045:
			return "Traverse zu nah am Monitor"
	for a: Dictionary in plan.arme:
		var w: PackedVector3Array = a.punkte
		for i in w.size() - 1:
			var y := Vector3(0, a.versatz, 0) if i == 0 and w.size() > 2 else Vector3.ZERO
			var d := _abstand(w[i] + y, w[i + 1] + y, lagen, b)
			if d < 0.034:
				return "Arm %d, Glied %d: nur %.3f m Luft" % [a.nr, i, d]
			if minf(w[i].y, w[i + 1].y) + y.y < 0.05:
				return "Arm %d liegt auf dem Tisch" % a.nr
	return ""


# ------------------------------------------------------------------ Netze
## Sammelt Ecken einer Oberfläche. Der Farbton steckt in den Ecken und ist nach oben heller: Das ersetzt das Licht auf mattem Lack.
class Koerperteil:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func ecke(p: Vector3, m: Vector3, ton: float) -> int:
		v.append(p)
		n.append(m)
		var t := ton * (0.62 + 0.38 * m.y)
		c.append(Color(t, t, t))
		return v.size() - 1

	func felder() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		if v.is_empty():
			ecke(Vector3.ZERO, Vector3.UP, 0.0)
			i.append_array([0, 0, 0])
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		return a


## Körper mit beliebigem Umriss (x, z) und Höhe entlang y, Kanten gefast. t legt ihn in den Raum.
static func koerper(m: Koerperteil, t: Transform3D, umriss: PackedVector2Array, richtung: PackedVector2Array, hoch: float, fase: float, ton := 1.0) -> void:
	var k := umriss.size()
	fase = minf(fase, hoch * 0.49)
	var ringe := [[-hoch / 2, fase], [-hoch / 2 + fase, 0.0], [hoch / 2 - fase, 0.0], [hoch / 2, fase]]
	for s in 3:
		var neig: float = [-0.75, 0.0, 0.75][s]
		var start := m.v.size()
		for e in 2:
			var ring: Array = ringe[s + e]
			for q in k:
				var p := umriss[q] - richtung[q] * float(ring[1])
				m.ecke(t * Vector3(p.x, ring[0], p.y), (t.basis * Vector3(richtung[q].x, neig, richtung[q].y)).normalized(), ton)
		for q in k:
			var w := (q + 1) % k
			m.i.append_array([start + q, start + w, start + k + q, start + w, start + k + w, start + k + q])
	for e in 2:
		var auf := t.basis * Vector3(0, -1.0 if e == 0 else 1.0, 0)
		var mitte := m.ecke(t * Vector3(0, ringe[e * 3][0], 0), auf, ton)
		for q in k:
			var p := umriss[q] - richtung[q] * fase
			m.ecke(t * Vector3(p.x, ringe[e * 3][0], p.y), auf, ton)
		for q in k:
			var w := (q + 1) % k
			m.i.append_array([mitte, mitte + 1 + w, mitte + 1 + q] if e == 0 else [mitte, mitte + 1 + q, mitte + 1 + w])


static func kreis(r: float, seg := 20) -> Array:
	var u := PackedVector2Array()
	var d := PackedVector2Array()
	for q in seg:
		var a := TAU * q / seg
		d.append(Vector2(cos(a), sin(a)))
		u.append(d[q] * r)
	return [u, d]


## Rechteck mit runden Ecken
static func rechteck(b: float, h: float, r: float, seg := 4) -> Array:
	var u := PackedVector2Array()
	var d := PackedVector2Array()
	for e in 4:
		var m := Vector2((b / 2 - r) * [1, -1, -1, 1][e], (h / 2 - r) * [1, 1, -1, -1][e])
		for q in seg + 1:
			var a := PI / 2 * (e + float(q) / seg)
			d.append(Vector2(cos(a), sin(a)))
			u.append(m + d[-1] * r)
	return [u, d]


## Langloch: zwei Halbkreise im Abstand lang, von Gelenk zu Gelenk
static func langloch(lang: float, r1: float, r2: float, seg := 9) -> Array:
	var u := PackedVector2Array()
	var d := PackedVector2Array()
	for q in seg + 1:
		var a := -PI / 2 + PI * q / seg
		d.append(Vector2(cos(a), sin(a)))
		u.append(Vector2(lang / 2, 0) + d[-1] * r2)
	for q in seg + 1:
		var a := PI / 2 + PI * q / seg
		d.append(Vector2(cos(a), sin(a)))
		u.append(Vector2(-lang / 2, 0) + d[-1] * r1)
	return [u, d]


## Achse von Punkt zu Punkt als y-Richtung
static func achse(von: Vector3, bis: Vector3) -> Transform3D:
	var y := (bis - von).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (von + bis) / 2)


static func walze(m: Koerperteil, von: Vector3, bis: Vector3, r: float, fase := 0.002, ton := 1.0, seg := 20) -> void:
	var k := kreis(r, seg)
	koerper(m, achse(von, bis), k[0], k[1], von.distance_to(bis), fase, ton)


static func platte(m: Koerperteil, t: Transform3D, b: float, h: float, d: float, r: float, fase: float, ton := 1.0) -> void:
	var k := rechteck(b, h, r)
	koerper(m, t * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO), k[0], k[1], d, fase, ton)


## Kabel als dünner Schlauch durch die Punkte, weich gerundet
static func kabel(m: Koerperteil, p: PackedVector3Array, r: float, ton: float) -> void:
	var l := PackedVector3Array()
	for i in p.size() - 1:
		var a := p[maxi(i - 1, 0)]
		var z := p[mini(i + 2, p.size() - 1)]
		var n := clampi(ceili(p[i].distance_to(p[i + 1]) / 0.05), 2, 10)
		for q in n:
			l.append(p[i].cubic_interpolate(p[i + 1], a, z, float(q) / n))
	l.append(p[-1])
	var start := m.v.size()
	for i in l.size():
		var y := (l[mini(i + 1, l.size() - 1)] - l[maxi(i - 1, 0)]).normalized()
		var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var w := x.cross(y)
		for q in 6:
			var d := x * cos(TAU * q / 6) + w * sin(TAU * q / 6)
			m.ecke(l[i] + d * r, d, ton)
	for i in l.size() - 1:
		for q in 6:
			var a := start + i * 6 + q
			var b := start + i * 6 + (q + 1) % 6
			m.i.append_array([a, a + 6, b, b, a + 6, b + 6])


## Ein Glied: heller Holm mit dunkler Einlage, an beiden Enden rund ums Gelenk
static func _glied(alu: Koerperteil, dunkel: Koerperteil, von: Vector3, bis: Vector3, r1 := 0.023, r2 := 0.020) -> void:
	var d := bis - von
	var x := d.normalized()
	var t := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (von + bis) / 2)
	var k := langloch(d.length(), r1, r2)
	koerper(alu, t, k[0], k[1], 0.030, 0.005)
	if d.length() > 0.13:
		var e := langloch(d.length() - 0.095, 0.011, 0.010)
		koerper(dunkel, t, e[0], e[1], 0.0335, 0.0015, 1.3)


## Alle Netze als Felder: 0 Lack (Rahmen), 1 Aluminium, 2 dunkler Kunststoff, 3 Lichtlinien. Darf in einem anderen Faden laufen.
static func bauen(plan: Dictionary, lagen: Array[Transform3D], b: float) -> Array:
	var h := b * 9.0 / 16.0
	var lack := Koerperteil.new()
	var alu := Koerperteil.new()
	var dunkel := Koerperteil.new()
	var licht := Koerperteil.new()
	var vesa: float = plan.platte
	for l in lagen:
		platte(lack, l * Transform3D(Basis(), Vector3(0, 0, -0.0125)), b + 0.018, h + 0.018, 0.022, 0.010, 0.004)
		platte(dunkel, l * Transform3D(Basis(), Vector3(0, 0, -0.030)), b * 0.66, h * 0.66, 0.026, 0.030, 0.014)
		platte(licht, l * Transform3D(Basis(), Vector3(0, -h * 0.27, -0.0425)), b * 0.42, 0.006, 0.003, 0.0028, 0.0005)
		for s: float in [-1.0, 1.0]:                             # Lüftungsschlitze
			for q in 9:
				platte(lack, l * Transform3D(Basis(), Vector3(s * (b * 0.20 + q * 0.0095), h * 0.20, -0.0430)), 0.0042, h * 0.13, 0.002, 0.002, 0.0004, 0.4)
	for s: Dictionary in plan.saeulen:
		_saeule(plan, s, alu, dunkel)
	for t: Dictionary in plan.traversen:
		var k := rechteck(0.052, 0.034, 0.008)
		var e := Vector3(0.05, 0, 0)
		koerper(alu, Transform3D(Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK), (t.von + t.bis) / 2), k[0], k[1], t.von.distance_to(t.bis) + 0.10, 0.003)
		for p: Vector3 in [t.von - e * signf(t.bis.x - t.von.x), t.bis + e * signf(t.bis.x - t.von.x)]:
			platte(dunkel, Transform3D(Basis(Vector3.UP, PI / 2), p), 0.036, 0.054, 0.006, 0.009, 0.002)
	for a: Dictionary in plan.arme:
		_arm(plan, a, lagen[a.nr], vesa, alu, dunkel, h)
	return [lack.felder(), alu.felder(), dunkel.felder(), licht.felder()]


## Säule hinter der Tischkante, von einer Klemme gehalten
static func _saeule(plan: Dictionary, s: Dictionary, alu: Koerperteil, dunkel: Koerperteil) -> void:
	var o := Vector3(s.x, 0, s.z)
	var r: float = s.r
	walze(alu, o + Vector3(0, -0.105, 0), o + Vector3(0, s.oben, 0), r, 0.002, 1.0, 28)
	walze(dunkel, o + Vector3(0, s.oben - 0.004, 0), o + Vector3(0, s.oben + 0.010, 0), r + 0.002, 0.004, 1.0, 28)
	# Klemme: Platte oben, Rücken, Backe unten mit Spindel
	var flach := Basis(Vector3.RIGHT, -PI / 2)
	var breit := 0.15 if r < 0.028 else 0.19
	platte(alu, Transform3D(flach, Vector3(s.x, 0.006, KANTE + 0.040)), breit, 0.115, 0.011, 0.014, 0.003)
	platte(alu, Transform3D(Basis(), Vector3(s.x, -0.058, KANTE - 0.0085)), breit, 0.139, 0.011, 0.010, 0.003)
	platte(alu, Transform3D(flach, Vector3(s.x, -0.122, KANTE + 0.030)), breit * 0.62, 0.088, 0.011, 0.012, 0.003)
	for x: float in [-1.0, 1.0]:
		walze(dunkel, Vector3(s.x + x * breit * 0.36, 0.0105, KANTE + 0.055), Vector3(s.x + x * breit * 0.36, 0.0145, KANTE + 0.055), 0.0065, 0.0015, 1.0, 12)
	var sp := Vector3(s.x, 0, KANTE + 0.052)
	walze(dunkel, sp + Vector3(0, -DICKE - 0.012, 0), sp + Vector3(0, -DICKE - 0.001, 0), 0.021, 0.002)
	walze(alu, sp + Vector3(0, -0.165, 0), sp + Vector3(0, -DICKE - 0.010, 0), 0.006, 0.001, 1.0, 10)
	walze(dunkel, sp + Vector3(0, -0.185, 0), sp + Vector3(0, -0.160, 0), 0.019, 0.005, 1.0, 10)
	# Ausleger von der Klemme zur Säule, falls sie weiter hinten steht
	var luecke: float = KANTE - 0.014 - s.z
	if luecke > 0.0:
		platte(alu, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(s.x, -0.055, s.z + luecke / 2)), luecke + 0.01, 0.086, 0.046, 0.004, 0.003)
	walze(dunkel, o + Vector3(0, -0.108, 0), o + Vector3(0, -0.002, 0), r + 0.012, 0.005, 1.0, 28)
	walze(dunkel, o + Vector3(r + 0.008, -0.055, 0), o + Vector3(r + 0.034, -0.055, 0), 0.012, 0.004, 1.0, 10)


static func _arm(plan: Dictionary, a: Dictionary, l: Transform3D, vesa: float, alu: Koerperteil, dunkel: Koerperteil, h: float) -> void:
	var w: PackedVector3Array = a.punkte
	var auf := Vector3(0, a.versatz, 0) if w.size() > 2 else Vector3.ZERO
	var halb := Vector3(0, STUFE / 2 - 0.002, 0)
	var r: float = plan.saeulen[0].r
	if a.saeule >= 0:                       # Manschette mit Klemmhebel
		walze(dunkel, w[0] + auf - halb, w[0] + auf + halb, r + 0.011, 0.004, 1.0, 28)
		var hin := (w[1] - w[0]).normalized()
		var hebel := Vector3(-hin.z, 0, hin.x)
		walze(dunkel, w[0] + auf - hin * (r + 0.004) + hebel * 0.004, w[0] + auf - hin * (r + 0.030) + hebel * 0.004, 0.009, 0.003, 1.0, 10)
	else:                                   # Schlitten auf der Traverse
		platte(dunkel, Transform3D(Basis(), w[0]), 0.11, 0.066, 0.046, 0.010, 0.004)
	for i in w.size() - 1:
		var y := auf if i == 0 else Vector3.ZERO
		_glied(alu, dunkel, w[i] + y, w[i + 1] + y)
		if i > 0:                            # Gelenk zwischen zwei Gliedern
			walze(dunkel, w[i] + Vector3(0, minf(auf.y, 0.0) - 0.020, 0), w[i] + Vector3(0, maxf(auf.y, 0.0) + 0.020, 0), 0.0165, 0.003)
			walze(alu, w[i] + Vector3(0, maxf(auf.y, 0.0) + 0.019, 0), w[i] + Vector3(0, maxf(auf.y, 0.0) + 0.0225, 0), 0.011, 0.001)
	# Kopf: drehen, kippen, VESA-Platte
	var p: Vector3 = a.kopf.dreh
	var k: Vector3 = a.kopf.kipp
	var ende := l * Vector3(0, 0, -SCHALE - 0.006)
	walze(dunkel, p - Vector3(0, 0.026, 0), p + Vector3(0, 0.026, 0), 0.0175, 0.003)
	platte(alu, Transform3D(Basis(l.basis.x, Vector3.UP, l.basis.x.cross(Vector3.UP)), (p + k) / 2), 0.030, 0.034, p.distance_to(k), 0.006, 0.002)
	walze(dunkel, k - l.basis.x * 0.034, k + l.basis.x * 0.034, 0.0165, 0.003)
	for s: float in [-1.0, 1.0]:
		walze(alu, k + l.basis.x * s * 0.033, k + l.basis.x * s * 0.0375, 0.010, 0.001, 1.0, 12)
	walze(alu, k, ende, 0.0155, 0.001)
	platte(dunkel, l * Transform3D(Basis(), Vector3(0, 0, -SCHALE - 0.011)), 0.062, 0.062, 0.012, 0.012, 0.004, 1.2)
	platte(alu, l * Transform3D(Basis(), Vector3(0, 0, -SCHALE - 0.004)), vesa, vesa, 0.006, 0.012, 0.0015)
	var loch := 0.05 if vesa < 0.2 else 0.10
	for q in 4:
		var o := Vector3([-1, 1, 1, -1][q] * loch, [-1, -1, 1, 1][q] * loch, 0)
		walze(dunkel, l * (o + Vector3(0, 0, -SCHALE - 0.006)), l * (o + Vector3(0, 0, -SCHALE - 0.0095)), 0.0058, 0.0012, 0.8, 10)
	# Kabel: aus dem Monitor, unter den Gliedern entlang, an der Säule hinunter in die Kabelwanne
	var s: Dictionary = plan.saeulen[maxi(a.saeule, 0)]
	var zur: Array[Vector3] = [l * Vector3(0.03, -minf(h * 0.24, 0.16), -SCHALE + 0.002), l * Vector3(0.03, -minf(h * 0.22, 0.13), -SCHALE - 0.035)]
	var unten := Vector3(0, -0.026, 0)
	zur.append(p + unten + a.kopf.vor * 0.012)
	for i in range(w.size() - 2, 0, -1):
		zur.append(w[i] + unten + Vector3(0, minf(auf.y, 0.0), 0) + a.kopf.vor * 0.006)
	var hinten := Vector3(s.x, 0, s.z) + Vector3((float(a.nr) - 2.5) * 0.008, 0, -(s.r + 0.016))
	if a.saeule < 0:
		zur.append(w[0] + Vector3(-0.08, -0.036, 0))
	zur.append(Vector3(hinten.x, w[0].y - 0.10, hinten.z))
	zur.append(Vector3(hinten.x, 0.03, hinten.z))
	zur.append(Vector3(hinten.x, -0.12, hinten.z + 0.004))
	zur.append(Vector3(hinten.x * 0.98, -0.165, KANTE + 0.0))
	zur.append(Vector3(hinten.x * 0.96, -0.150, KANTE + 0.14))
	kabel(dunkel, PackedVector3Array(zur), 0.0034, 0.5)
