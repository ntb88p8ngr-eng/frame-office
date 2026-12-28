class_name Tischmaus
extends Ding
## Echte Maus auf dem Schreibtisch: Hand auflegen oder mit der Greiftaste fassen und schieben. Der Zeiger auf dem Bildschirm des Tisches läuft mit.
## Abzug = links, A oder X = rechts, Stick = Rad. Angehoben (Greiftaste halten, Hand hoch) wird sie ein gewöhnliches Ding.

const RUECKEN := Vector3(0, 0.0395, 0.012)      ## höchster Punkt
const HANDFLAECHE := Vector3(0, 0.0330, 0.034)  ## hier ruht die Mitte der Handfläche
const WEG := Vector2(0.17, 0.14)                ## so weit darf sie vom Platz weg (m)
const BREITE := 0.115                           ## Handweg für die ganze Bildbreite bei mittlerem Tempo

var ziel: Schirm
var hand: Hand
var geklickt := 0                                ## für die Prüfung
var _teile := {}
var _gefasst := false
var _griff_an := false                           ## mit der Greiftaste, sonst nur aufgelegt
var _p := Vector3.ZERO
var _ort := Vector3.ZERO                         ## eigene Lage: die Physik meldet eingefrorene Körper mit Verzögerung zurück
var _dreh := 0.0
var _rest := Vector2.ZERO
var _gier := 0.0
var _hoch := 0.0
var _links_an := false
var _rechts_an := false
var _rechts_war := false
var _rad := 0.0
var _klick_ab := 0
var _klick_wo := Vector2.ZERO
var _pause := 0
var _gemeldet := 0


func _init(raum_ := "chef") -> void:
	Tischtastatur.laden()
	super("maus", raum_)
	collision_mask &= ~Kollision.FAUST
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC


func _bild_bauen() -> void:
	super()
	for n: String in ["maus_links", "maus_rechts", "maus_rad"]:
		var k := MeshInstance3D.new()
		k.mesh = Tischtastatur._netze[n][0]
		k.position = Tischtastatur._netze[n][1]
		bild.add_child(k)
		Lager.beleuchten(k, raum)
		faerben(k)
		_teile[n] = k


func _ready() -> void:
	super()
	if is_instance_valid(Lebendig._ich) and Lebendig._ich.greifer and self not in Lebendig._ich.greifer.griffe:
		Lebendig._ich.greifer.griffe.append(self)


func _notification(was: int) -> void:
	if was == NOTIFICATION_PREDELETE and is_instance_valid(Lebendig._ich) and is_instance_valid(Lebendig._ich.greifer):
		Lebendig._ich.greifer.griffe.erase(self)
	elif was == NOTIFICATION_DISABLED and hand != null:
		_ende()


## Steht sie auf dem Tisch, bereit zum Schieben?
func steht() -> bool:
	return haende.is_empty() and not kaputt and fliegt_zu == null and is_visible_in_tree() and global_basis.y.y > 0.96 and global_position.distance_to(heim.origin) < 0.32 and absf(global_position.y - heim.origin.y) < 0.03 \
		and (freeze or linear_velocity.length() < 0.05)


func greifbar(h: Hand) -> bool:
	return h.maus or not steht()


# ------------------------------------------------------------------ Griff (Greifer.griffe)
func griffweite(p: Vector3) -> float:
	if not steht() or hand != null and _griff_an:
		return INF
	var d := p.distance_to(global_transform * RUECKEN)
	return d if d < 0.085 else INF


func griffstrahl(_von: Vector3, _nach: Vector3) -> float:
	return -1.0


func packen(h: Hand) -> void:
	if hand != null and hand != h:
		_ende()
	_griff_an = true
	if hand == null:
		_anfang(h)


func fuehren(h: Hand, dt: float) -> void:
	if hand == h:
		_schieben(dt)


func lassen(h: Hand) -> void:
	if hand == h:
		_griff_an = false
		_pause = Time.get_ticks_msec() + 350     # Hand liegt noch auf: gleich weiter, wenn sie bleibt
		_ende()


# ------------------------------------------------------------------ Hand auf der Maus
static func flaeche(h: Hand) -> Vector3:
	var m: HandModell = h.quelle.modell
	return m.global_transform * (HandModell.neigung * Vector3(0.0108, 0.0, 0.0))


static func _nach_unten(h: Hand) -> float:
	var m: HandModell = h.quelle.modell
	return -(m.global_basis * (HandModell.neigung.basis * Vector3(-1, 0, 0))).normalized().y


func _anfang(h: Hand) -> void:
	hand = h
	freeze = true
	_p = flaeche(h)
	_hoch = _p.y
	_ort = global_position
	_dreh = global_rotation.y
	_gier = _handgier(h) - _dreh
	_rest = Vector2.ZERO
	_links_an = h.druck
	_rechts_war = true
	h.belegt = true
	h.auf_maus = true
	h.quelle["ruht"] = true
	h.quelle.ziel.set_meta("maus", true)
	Lebendig._ich.haupt.spieler.stick_belegt[0 if h.links else 1] = true
	ziel = Tischtastatur.ziel_bei(global_position)
	if ziel and ziel._letzte == Vector2.ZERO:
		ziel.zeigen(Vector2(0.5, 0.5 * ziel.mass.y / ziel.mass.x) * ziel.spanne())
	_klick_ab = 0
	h.puls(0.2, 0.015)
	_melden(Vector2.ZERO)


func _ende() -> void:
	var h := hand
	hand = null
	if h:
		h.belegt = false
		h.auf_maus = false
		h.quelle.erase("ruht")
		h.quelle.modell.auflage = Vector3.ZERO
		h.quelle.ziel.remove_meta("maus")
		Lebendig._ich.haupt.spieler.stick_belegt[0 if h.links else 1] = false
	if is_instance_valid(ziel):
		if _links_an:
			ziel.druecken(false)
		if _rechts_an:
			ziel.rechts(false)
	_links_an = false
	_rechts_an = false
	global_transform = Transform3D(Basis(Vector3.UP, _dreh), _ort)
	reset_physics_interpolation()
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = true


static func _handgier(h: Hand) -> float:
	var v := h.quelle.modell.global_basis * Vector3(0, -1, 0) as Vector3
	return atan2(-v.x, -v.z)


func _schieben(dt: float) -> void:
	var h := hand
	var p := flaeche(h)
	if not h.da or p.y - _hoch > (0.10 if _griff_an else 0.045) or p.distance_to(_p) > 0.25:
		var greift := _griff_an and h.da
		_griff_an = false
		_ende()
		_pause = Time.get_ticks_msec() + 400
		if greift:                               # angehoben: ab jetzt ein Ding in der Hand
			h.griff = null
			nehmen(h)
		return
	_hoch = minf(_hoch, p.y)
	var weg := p - _p
	_p = p
	# Zittern der Hand schlucken: kleine Wege sammeln sich, bis sie zählen
	_rest += Vector2(weg.x, weg.z)
	var nimm := _rest * clampf(_rest.length() / 0.0012, 0.0, 1.0)
	_rest -= nimm
	var l := heim.affine_inverse() * (_ort + Vector3(nimm.x, 0, nimm.y))
	l.x = clampf(l.x, -WEG.x, WEG.x)
	l.z = clampf(l.z, -WEG.y, WEG.y)
	l.y = 0
	_ort = heim * l
	_dreh = lerp_angle(_dreh, heim.basis.get_euler().y + clampf(wrapf(_handgier(h) - _gier - heim.basis.get_euler().y, -PI, PI), -0.5, 0.5), clampf(dt * 14, 0, 1))
	global_transform = Transform3D(Basis(Vector3.UP, _dreh), _ort)
	h.quelle.modell.auflage = global_transform * HANDFLAECHE - p
	# Zeiger: Bewegung im Bezug des Tisches, schneller geschoben kommt er weiter
	var d := heim.basis.inverse() * Vector3(nimm.x, 0, nimm.y)
	var v := nimm.length() / maxf(dt, 0.004)
	_melden(Vector2(d.x, d.z) * clampf(0.40 + v * 5.0, 0.40, 2.2))
	_knoepfe(dt)


func _melden(d: Vector2) -> void:
	if not is_instance_valid(ziel) or not ziel.is_visible_in_tree():
		ziel = Tischtastatur.ziel_bei(global_position)
		if ziel == null:
			return
	var jetzt := Time.get_ticks_msec()
	if d == Vector2.ZERO and jetzt - _gemeldet < 1500:
		return
	_gemeldet = jetzt
	var gross := Vector2(ziel.spanne(), ziel.spanne() * ziel.mass.y / ziel.mass.x)
	var pixel: Vector2 = ziel._letzte + d / BREITE * 1920.0 * float(Einst.hole("maus_tempo")) * (gross.x / 1920.0)
	if not _links_an and not Rect2(Vector2.ZERO, gross).has_point(pixel):
		pixel = _hinueber(pixel, gross)
		gross = Vector2(ziel.spanne(), ziel.spanne() * ziel.mass.y / ziel.mass.x)
	ziel.zeigen(pixel.clamp(Vector2.ZERO, gross - Vector2.ONE))


## Über den Rand hinaus: weiter auf dem Nachbarbildschirm, wenn dort einer steht
func _hinueber(pixel: Vector2, gross: Vector2) -> Vector2:
	var seite := Vector2(1.0 if pixel.x >= gross.x else (-1.0 if pixel.x < 0 else 0.0), 0)
	if seite.x == 0:
		seite.y = 1.0 if pixel.y < 0 else -1.0
	var t := ziel.global_transform.affine_inverse()
	var best: Schirm = null
	var weit := INF
	for s in Tischtastatur.schirme_bei(global_position):
		if s == ziel or s.ansicht == ziel.ansicht:
			continue
		var q := t * s.global_position
		var laengs := q.x * seite.x + q.y * seite.y
		var quer := absf(q.y) if seite.x != 0 else absf(q.x)
		if laengs > 0.1 and quer < (ziel.mass.y if seite.x != 0 else ziel.mass.x) * 0.6 and laengs < weit:
			weit = laengs
			best = s
	if best == null:
		return pixel
	ziel = best
	Lebendig._ich.haupt.spieler.aktiv = best
	var neu := Vector2(best.spanne(), best.spanne() * best.mass.y / best.mass.x)
	var teil := pixel / gross
	if seite.x != 0:
		return Vector2(2.0 if seite.x > 0 else neu.x - 3.0, clampf(teil.y, 0, 1) * neu.y)
	return Vector2(clampf(teil.x, 0, 1) * neu.x, neu.y - 3.0 if seite.y > 0 else 2.0)


func _knoepfe(dt: float) -> void:
	var h := hand
	var c: XRController3D = h.quelle.ziel
	var rechts := c.is_button_pressed("ax_button")
	if is_instance_valid(ziel):
		if h.druck_neu:
			var jetzt := Time.get_ticks_msec()
			var doppelt := jetzt - _klick_ab < 380 and ziel._letzte.distance_to(_klick_wo) < ziel.spanne() * 0.012
			_klick_ab = 0 if doppelt else jetzt
			_klick_wo = ziel._letzte
			Lebendig._ich.haupt.spieler.aktiv = ziel
			ziel.druecken(true, ziel._letzte, doppelt)
			_klick(h)
			_links_an = true
		elif h.los_neu and _links_an:
			ziel.druecken(false)
			_links_an = false
			Klang.spiele("taste", global_position, 0.16, 1.75)
		if rechts and not _rechts_war:
			ziel.rechts(true)
			_klick(h)
			_rechts_an = true
		elif not rechts and _rechts_an:
			ziel.rechts(false)
			_rechts_an = false
		_rechts_war = rechts
		if absf(h.stick.y) > 0.25:
			_rad += dt * absf(h.stick.y) * 14.0
			if _rad > 1.0:
				_rad = 0.0
				ziel.rollen(signf(h.stick.y))
				_teile.maus_rad.rotate_x(-signf(h.stick.y) * TAU / 14)
				h.puls(0.12, 0.008)
				Klang.spiele("taste", global_position, 0.08, 2.2)
	_teile.maus_links.rotation.x = -0.024 * float(_links_an)
	_teile.maus_rechts.rotation.x = -0.024 * float(_rechts_an)


func _klick(h: Hand) -> void:
	geklickt += 1
	h.puls(0.3, 0.012)
	Klang.spiele("taste", global_position, 0.30, 1.55)


func _process(dt: float) -> void:
	if not is_instance_valid(Lebendig._ich) or Lebendig._ich.greifer == null:
		return
	if hand != null:
		if haende:
			_ende()
		elif not _griff_an:
			_schieben(dt)
		return
	if Lebendig._ich.greifer.maus and Lebendig._ich.greifer.haende.size() == 1:
		set_process(false)
		return
	if Time.get_ticks_msec() < _pause or not steht():
		return
	for h in Lebendig._ich.greifer.haende:       # Hand auflegen
		if h.maus or not h.da or h.haelt or h.griff or h.belegt or h.greift or not h.quelle.has("modell") or h.quelle.modell.global_position.distance_squared_to(global_position) > 0.04:
			continue
		var q := flaeche(h) - global_transform * HANDFLAECHE
		if Vector2(q.x, q.z).length() < 0.045 and q.y > -0.03 and q.y < 0.025 and _nach_unten(h) > 0.75 and h.tempo.length() < 0.5:
			_griff_an = false
			_anfang(h)
			return


func losgelassen(h: Hand) -> void:
	super(h)
	collision_mask &= ~Kollision.FAUST
	_pause = Time.get_ticks_msec() + 600


func woanders() -> bool:
	return super() or haende.is_empty() and hand == null and (global_position.distance_to(heim.origin) > 0.01 or global_basis.y.y < 0.99)


func zurueck() -> void:
	if hand:
		_griff_an = false
		_ende()
	super()
