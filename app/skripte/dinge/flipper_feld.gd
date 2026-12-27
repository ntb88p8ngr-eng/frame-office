class_name FlipperFeld
extends RefCounted
## Kugelphysik des Flippers „Aufzug 42“: Bewegung in der Ebene mit kleinen Schritten, Rampen als Schienen im Raum.
## Kennt keine Szene. Der Plan kommt aus blender/flipper_plan.py (assets/flipper.json).

enum { STRECKE, BOGEN, KREIS }
enum { WAND, AUSSEN, GUMMI, SCHLEUDER, ZIEL, FALL, BUMPER }
const ARTEN := {"wand": WAND, "bogen": AUSSEN, "gummi": GUMMI, "schleuder": SCHLEUDER, "ziel": ZIEL, "fall": FALL, "bumper": BUMPER}
const FEDERN: PackedFloat32Array = [0.42, 0.22, 0.70, 0.55, 0.45, 0.35, 0.60]
const ZELLE := 0.03
const G := 1.35                    ## Hangabtrieb in m/s²
const VMAX := 3.5
const ROLLEN := 0.045
const HUB := 0.045                 ## Weg des Abschusskolbens

class Kugel:
	var nr := 0
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var h := 0.0
	var bahn := -1
	var s := 0.0
	var sv := 0.0
	var gezaehlt := false
	var gefangen := false          ## sitzt im Aufzug
	var fahrt := -1.0              ## 0..1 beim Hochfahren
	var ruht := 0.0
	var anker := Vector2.ZERO
	var suche := 0
	var lage := Basis()            ## nur fürs Auge
	var lauf := 0.0

## ereignis(art, id, kugel, kraft)
signal ereignis(art: String, id: String, k: Kugel, kraft: float)

var plan: Dictionary
var kugeln: Array[Kugel] = []
var r := 0.0135
var kolben := 0.0                  ## 0 vorn, 1 ganz gezogen
var an := true                     ## Strom: Flipper, Bumper und Schleudern arbeiten
var hebel: Array[bool] = [false, false]
var winkel: PackedFloat32Array = [0, 0]
var dreh: PackedFloat32Array = [0, 0]
var drehkreuz := 0.0               ## Winkel
var drehkreuz_v := 0.0
var schritte := 0
var bahnen: Array[Dictionary] = []
var _typ := PackedInt32Array()
var _art := PackedInt32Array()
var _a := PackedVector2Array()
var _b := PackedVector2Array()
var _r := PackedFloat32Array()
var _id: Array[String] = []
var _aktiv := PackedByteArray()
var _zellen: Array[PackedInt32Array] = []
var _nx := 0
var _ny := 0
var _sensoren: Array = []
var _sz: Array[PackedInt32Array] = []
var _in_sensor := {}
var _tor_a := Vector2.ZERO
var _tor_b := Vector2.ZERO
var _tor_n := Vector2.ZERO
var _dp: PackedVector2Array = [Vector2.ZERO, Vector2.ZERO]
var _fl: Dictionary
var _nr := 0
var _zufall := RandomNumberGenerator.new()


func _init(plan_: Dictionary) -> void:
	plan = plan_
	r = plan.kugel
	_nx = ceili((float(plan.breite) + 0.06) / ZELLE)
	_ny = ceili((float(plan.laenge) + 0.14) / ZELLE)
	_zellen.resize(_nx * _ny)
	_sz.resize(_nx * _ny)
	for i in _zellen.size():
		_zellen[i] = PackedInt32Array()
		_sz[i] = PackedInt32Array()
	for e: Array in plan.strecken:
		_neu(STRECKE, e[5], Vector2(e[0], e[1]), Vector2(e[2], e[3]), e[4], e[6])
	for e: Array in plan.boegen:
		_neu(BOGEN, e[6], Vector2(e[0], e[1]), Vector2(deg_to_rad(e[3]), deg_to_rad(e[4])), e[2], e[7])
	for e: Array in plan.kreise:
		_neu(KREIS, e[3], Vector2(e[0], e[1]), Vector2.ZERO, e[2], e[4])
	for e: Array in plan.sensoren:
		var i := _sensoren.size()
		_sensoren.append([Vector2(e[0], e[1]), float(e[2]), String(e[3])])
		_zellen_fuer(Rect2(e[0], e[1], 0, 0).grow(e[2] + ZELLE), func(c: int) -> void: _sz[c].append(i))
	_tor_a = Vector2(plan.tor[0], plan.tor[1])
	_tor_b = Vector2(plan.tor[2], plan.tor[3])
	_tor_n = (_tor_b - _tor_a).orthogonal().normalized()
	if _tor_n.y < 0:
		_tor_n = -_tor_n
	_fl = plan.flipper
	_dp = [Vector2(_fl.x, _fl.y), Vector2(2 * float(plan.mitte) - float(_fl.x), _fl.y)]
	winkel = [_fl.ruhe, _fl.ruhe]
	for b: Dictionary in plan.bahnen:
		var kurve := Curve3D.new()
		var pk: Array = b.punkte
		for i in pk.size():
			var q := Vector3(pk[i][0], pk[i][1], pk[i][2])
			var vor: Array = pk[maxi(i - 1, 0)]
			var nach: Array = pk[mini(i + 1, pk.size() - 1)]
			var t := (Vector3(nach[0], nach[1], nach[2]) - Vector3(vor[0], vor[1], vor[2])) / 6.0
			kurve.add_point(q, -t, t)
		kurve.bake_interval = 0.004
		bahnen.append({"name": b.name, "kurve": kurve, "lang": kurve.get_baked_length(), "ein": b.ein})
	_zufall.seed = 42


func _neu(typ: int, art: String, a: Vector2, b: Vector2, rad: float, id: String) -> void:
	var i := _typ.size()
	_typ.append(typ)
	_art.append(ARTEN[art])
	_a.append(a)
	_b.append(b)
	_r.append(rad)
	_id.append(id)
	_aktiv.append(1)
	var weit := r + ZELLE * 0.75 + 0.004
	for c in _zellen.size():
		@warning_ignore("integer_division")
		var m := Vector2((c % _nx + 0.5) * ZELLE - 0.03, (c / _nx + 0.5) * ZELLE - 0.07)
		var d := 0.0
		match typ:
			STRECKE:
				d = m.distance_to(Geometry2D.get_closest_point_to_segment(m, a, b)) - rad
			KREIS:
				d = m.distance_to(a) - rad
			BOGEN:
				d = absf(m.distance_to(a) - rad) if _im_bogen(m - a, b, 0.2) else 1.0
				if ARTEN[art] == AUSSEN and m.distance_to(a) > rad and m.y > a.y:
					d = 0.0            # auch dahinter: holt eine Kugel notfalls zurück
		if d < weit:
			_zellen[c].append(i)


func _zellen_fuer(f: Rect2, tun: Callable) -> void:
	for y in range(maxi(int((f.position.y + 0.07) / ZELLE), 0), mini(int((f.end.y + 0.07) / ZELLE), _ny - 1) + 1):
		for x in range(maxi(int((f.position.x + 0.03) / ZELLE), 0), mini(int((f.end.x + 0.03) / ZELLE), _nx - 1) + 1):
			tun.call(y * _nx + x)


static func _im_bogen(d: Vector2, b: Vector2, rand := 0.0) -> bool:
	var w := fposmod(d.angle(), TAU)
	if w > PI * 1.5:
		w -= TAU
	return w >= b.x - rand and w <= b.y + rand


func fallziel(nr: int, steht: bool) -> void:
	var i := _id.find("zug%d" % nr)
	_aktiv[i] = 1 if steht else 0


func fallziel_steht(nr: int) -> bool:
	return _aktiv[_id.find("zug%d" % nr)] == 1


## Neue Kugel vor dem Kolben
func neue_kugel() -> Kugel:
	var k := Kugel.new()
	k.nr = _nr
	_nr += 1
	k.p = Vector2(plan.abschuss[0], float(plan.abschuss[1]) + kugeln.filter(func(q: Kugel) -> bool: return in_bahn(q)).size() * 2.05 * r)
	kugeln.append(k)
	return k


func in_bahn(k: Kugel) -> bool:
	return k.bahn < 0 and k.p.x > 0.473 and k.p.y < 0.72


func wartet() -> Kugel:
	for k in kugeln:
		if in_bahn(k) and k.v.length() < 0.25 and k.p.y < 0.12:
			return k
	return null


## Kolben loslassen. Gibt die Kraft zurück.
func abschuss(kraft := -1.0) -> float:
	var z := kolben if kraft < 0 else kraft
	kolben = 0
	if z < 0.04:
		return 0.0
	for k in kugeln:
		if in_bahn(k) and k.p.y < 0.075 + kugeln.size() * 0.028:
			k.v = Vector2(0, 0.55 + 2.35 * z)
	return z


## Stoß gegen das Gehäuse
func stossen(d: Vector2) -> void:
	for k in kugeln:
		if k.bahn < 0 and not k.gefangen:
			k.v += d.limit_length(0.5) * _zufall.randf_range(0.8, 1.2)


func aufzug_frei() -> bool:
	return not kugeln.any(func(k: Kugel) -> bool: return k.gefangen)


## Schickt die Kugel im Aufzug nach oben auf die Schiene
func aufzug_fahren() -> void:
	for k in kugeln:
		if k.gefangen and k.fahrt < 0:
			k.fahrt = 0.0


func kabine() -> float:
	for k in kugeln:
		if k.gefangen:
			return maxf(k.fahrt, 0.0)
	return 0.0


func lauf(dt: float) -> void:
	dt = minf(dt, 0.05)
	while dt > 1e-6:
		var v := 0.3
		for k in kugeln:
			v = maxf(v, maxf(absf(k.v.x), absf(k.v.y)) if k.bahn < 0 else 0.0)
		var h := clampf(0.0042 / v, 1.0 / 1200, 1.0 / 260)
		if dreh[0] != 0 or dreh[1] != 0:
			h = minf(h, 1.0 / 900)
		h = minf(h, dt)
		dt -= h
		_schritt(h)
	drehkreuz += drehkreuz_v * 0.016
	drehkreuz_v = move_toward(drehkreuz_v, 0, 0.35)


func _schritt(dt: float) -> void:
	schritte += 1
	for i in 2:
		var hoch: float = _fl.hoch
		var tief: float = _fl.ruhe
		if hebel[i] and an:
			if winkel[i] < hoch:
				dreh[i] = minf(maxf(dreh[i], 0) + 2600 * dt, 31.0)
		elif winkel[i] > tief:
			dreh[i] = maxf(minf(dreh[i], 0) - 1500 * dt, -20.0)
		if dreh[i] != 0:
			winkel[i] += rad_to_deg(dreh[i] * dt)
			if winkel[i] >= hoch or winkel[i] <= tief:
				winkel[i] = clampf(winkel[i], tief, hoch)
				dreh[i] = 0
	var n := kugeln.size()
	for i in range(n - 1, -1, -1):
		var k := kugeln[i]
		if k.gefangen:
			_im_aufzug(k, dt)
		elif k.bahn >= 0:
			_auf_schiene(k, dt)
		else:
			_im_feld(k, dt)
			if k.p.y < -0.02 or not k.p.is_finite():
				kugeln.remove_at(i)
				ereignis.emit("aus", "", k, 0.0)
	n = kugeln.size()
	if n > 1:
		for i in n:
			for j in range(i + 1, n):
				_paar(kugeln[i], kugeln[j])


func _paar(a: Kugel, b: Kugel) -> void:
	if a.bahn >= 0 or b.bahn >= 0 or a.gefangen or b.gefangen:
		return
	var d := b.p - a.p
	var l := d.length()
	if l > 2 * r:
		return
	var n := d / l if l > 1e-5 else Vector2.UP
	var tiefe := (2 * r - l) / 2
	a.p -= n * tiefe
	b.p += n * tiefe
	var v := (b.v - a.v).dot(n)
	if v < 0:
		a.v += n * v * 0.95
		b.v -= n * v * 0.95
		if v < -0.2:
			ereignis.emit("klick", "", a, -v)


func _im_aufzug(k: Kugel, dt: float) -> void:
	k.p = Vector2(plan.aufzug[0], plan.aufzug[1])
	if k.fahrt < 0:
		return
	k.fahrt += dt / 1.9
	k.h = smoothstep(0.0, 1.0, k.fahrt) * 0.092
	if k.fahrt >= 1.0:
		k.gefangen = false
		k.fahrt = -1.0
		k.bahn = 1
		k.s = 0.0
		k.sv = 0.62
		k.gezaehlt = true
		ereignis.emit("schiene", "aufzug", k, 0.0)


func _auf_schiene(k: Kugel, dt: float) -> void:
	var b := bahnen[k.bahn]
	var c: Curve3D = b.kurve
	var p := c.sample_baked(k.s)
	var q := c.sample_baked(minf(k.s + 0.004, b.lang))
	if k.s + 0.004 > b.lang:
		p = c.sample_baked(float(b.lang) - 0.004)
	var t := (q - p).normalized()
	k.sv += (-G * t.y - 7.0 * t.z) * dt
	k.sv -= k.sv * 0.35 * dt
	k.sv = clampf(k.sv, -VMAX, 1.5 if k.gezaehlt else VMAX)
	if absf(k.sv) < 0.02 and absf(t.y) + absf(t.z) < 0.05:
		k.sv = 0.06                # flache Stelle: nie stehen bleiben
	k.s += k.sv * dt
	k.lauf += absf(k.sv) * dt
	if not k.gezaehlt and k.s > float(b.lang) * 0.42:
		k.gezaehlt = true
		ereignis.emit("rampe", b.name, k, k.sv)
	if k.s <= 0 and k.bahn == 1:
		k.s = 0.0                  # Aufzugsschiene kennt nur vorwärts
		k.sv = 0.62
	elif k.s <= 0:
		k.bahn = -1
		k.h = 0
		k.p = Vector2(p.x, p.y - 0.002)
		k.v = Vector2(_zufall.randf_range(-0.03, 0.03), -absf(k.sv))
		return
	if k.s >= b.lang:
		k.bahn = -1
		k.h = 0
		k.p = Vector2(q.x, q.y)
		k.v = Vector2(0, -minf(absf(k.sv), 0.55))
		ereignis.emit("fall", b.name, k, 0.3)
		return
	k.h = p.z
	k.p = Vector2(p.x, p.y)
	k.v = Vector2(t.x, t.y) * k.sv


func _im_feld(k: Kugel, dt: float) -> void:
	k.v.y -= G * dt
	k.v *= 1.0 - ROLLEN * dt
	var tempo := k.v.length()
	if tempo > VMAX:
		k.v *= VMAX / tempo
	k.p += k.v * dt
	k.lauf += tempo * dt
	var p := k.p
	# Rampe hinauf
	if k.v.y > 0 and p.y > 0.518 and p.y < 0.54 and absf(p.x - float(plan.rampe[0])) < 0.0125 and k.v.y > 0.12:
		k.bahn = 0
		k.s = maxf(p.y - 0.520, 0.001)
		k.sv = k.v.length() * 0.97
		k.gezaehlt = false
		return
	var c := clampi(int((p.y + 0.07) / ZELLE), 0, _ny - 1) * _nx + clampi(int((p.x + 0.03) / ZELLE), 0, _nx - 1)
	for i in _zellen[c]:
		if _aktiv[i] == 0:
			continue
		var n: Vector2
		var tief: float
		match _typ[i]:
			STRECKE:
				var ab := _b[i] - _a[i]
				var t := clampf((p - _a[i]).dot(ab) / ab.length_squared(), 0, 1)
				n = p - (_a[i] + ab * t)
				var l := n.length()
				tief = r + _r[i] - l
				if tief <= 0:
					continue
				n = n / l if l > 1e-6 else ab.orthogonal().normalized()
			KREIS:
				n = p - _a[i]
				var l := n.length()
				tief = r + _r[i] - l
				if tief <= 0:
					continue
				n = n / l if l > 1e-6 else Vector2.DOWN
			_:
				n = p - _a[i]
				var l := n.length()
				if _art[i] == AUSSEN:
					tief = l + r - _r[i]
					if tief <= 0 or p.y < _a[i].y:
						continue
					n = -n / l
				else:
					tief = r + 0.0025 - absf(l - _r[i])
					if tief <= 0 or not _im_bogen(n, _b[i]):
						continue
					n = n / l * (1.0 if l > _r[i] else -1.0)
		p += n * tief
		_abprall(k, n, i)
	k.p = p
	if p.y < 0.27:
		_flipper(k, 0)
		_flipper(k, 1)
	# Klappe am Ende der Abschussbahn
	if p.x > 0.45 and p.y > 0.7 and p.y < 0.86 and k.v.dot(_tor_n) < 0:
		var q := Geometry2D.get_closest_point_to_segment(k.p, _tor_a, _tor_b)
		var d := (k.p - q).dot(_tor_n)
		if d > 0 and d < r and k.p.distance_to(q) < r:
			k.p += _tor_n * (r - d)
			k.v -= _tor_n * k.v.dot(_tor_n) * 1.2
	# Kolben
	if k.p.x > 0.474 and k.p.y < 0.2:
		var unten := float(plan.abschuss[1]) - HUB * kolben
		if k.p.y < unten:
			k.p.y = unten
			if k.v.y < 0:
				k.v.y = 0.0 if k.v.y > -0.15 else -k.v.y * 0.25
	for i in _sz[c]:
		var s: Array = _sensoren[i]
		var drin := k.p.distance_to(s[0]) < (s[1] as float)
		var key := k.nr * 64 + i
		if drin and not _in_sensor.has(key):
			_in_sensor[key] = true
			if s[2] == "aufzug":
				if aufzug_frei() and an:
					k.gefangen = true
					k.fahrt = -1.0
					k.v = Vector2.ZERO
					_in_sensor.erase(key)
					ereignis.emit("aufzug", "", k, 0.0)
					return
			else:
				if s[2] == "drehkreuz":
					drehkreuz_v = clampf(k.v.y * 26.0, -45, 45)
				ereignis.emit("sensor", s[2], k, k.v.length())
		elif not drin and k.p.distance_to(s[0]) > (s[1] as float) + 0.006:
			_in_sensor.erase(key)
	_ruhe(k, dt)


func _abprall(k: Kugel, n: Vector2, i: int) -> void:
	var vn := k.v.dot(n)
	if vn >= 0:
		return
	var art := _art[i]
	var e := FEDERN[art] / (1.0 + 0.16 * -vn)
	if vn > -0.07:
		e = 0.0
	k.v -= n * vn * (1.0 + e)
	k.v -= (k.v - n * k.v.dot(n)) * (0.0 if art == AUSSEN else 0.012)
	if vn > -0.10 and art != BUMPER:
		return
	match art:
		SCHLEUDER:
			if an and vn < -0.16:
				k.v += n * 1.25 + Vector2(0, 0.12)
				ereignis.emit("schleuder", _id[i], k, 1.0)
				return
		BUMPER:
			if an:
				k.v = k.v.limit_length(1.2) + n * _zufall.randf_range(1.0, 1.25)
				ereignis.emit("bumper", _id[i], k, 1.0)
				return
		ZIEL:
			ereignis.emit("ziel", _id[i], k, -vn)
			return
		FALL:
			if an and vn < -0.12:
				_aktiv[i] = 0
				ereignis.emit("ziel", _id[i], k, -vn)
				return
	ereignis.emit("gummi" if art == GUMMI or art == SCHLEUDER or art == BUMPER else "wand", _id[i], k, -vn)


## Spitze des Flippers im Feld
func spitze(i: int) -> Vector2:
	var w := deg_to_rad(winkel[i])
	return _dp[i] + Vector2(cos(w) * (1.0 if i == 0 else -1.0), sin(w)) * float(_fl.l)


func _flipper(k: Kugel, i: int) -> void:
	var a := _dp[i]
	if k.p.distance_squared_to(a) > 0.0121:
		return
	var ab := spitze(i) - a
	var t := clampf((k.p - a).dot(ab) / ab.length_squared(), 0, 1)
	var q := a + ab * t
	var n := k.p - q
	var l := n.length()
	var rad := lerpf(_fl.r0, _fl.r1, t)
	var tief := r + rad - l
	if tief <= 0:
		return
	n = n / l if l > 1e-6 else Vector2.UP
	if dreh[i] > 1 and n.y < 0 and t > 0.05:
		n = -n                     # nie unter den hochschlagenden Flipper drücken
		tief = r + rad + l
	k.p += n * tief
	var w := dreh[i] * (1.0 if i == 0 else -1.0)
	var arm := q + n * rad - a
	var vk := Vector2(-arm.y, arm.x) * w
	var vn := (k.v - vk).dot(n)
	if vn >= 0:
		return
	var e := 0.5 / (1.0 + 0.25 * -vn)
	if vn > -0.10:
		e = 0.0
	elif dreh[i] == 0 and hebel[i]:
		e *= 0.55                  # gehaltener Flipper fängt weich
	k.v -= n * vn * (1.0 + e)
	if vn < -0.25:
		ereignis.emit("flipper", str(i), k, -vn)


## Ballsuche: liegt eine Kugel irgendwo fest, rüttelt der Automat
func _ruhe(k: Kugel, dt: float) -> void:
	if k.p.distance_squared_to(k.anker) > 0.0004:
		k.anker = k.p
		k.ruht = 0
		return
	if in_bahn(k) or (k.p.y < 0.27 and (hebel[0] or hebel[1])):
		k.ruht = 0
		return
	k.ruht += dt
	if k.ruht < 1.6 + k.suche * 0.4:
		return
	k.ruht = 0
	k.suche += 1
	if k.suche > 5:
		k.suche = 0
		k.p = Vector2(plan.abschuss[0], plan.abschuss[1])
		k.v = Vector2.ZERO
		ereignis.emit("zurueck", "", k, 0.0)
		return
	k.v += Vector2(_zufall.randf_range(-1, 1), _zufall.randf_range(0.2, 1)).normalized() * (0.35 + 0.35 * k.suche)
	ereignis.emit("suche", "", k, 0.0)
