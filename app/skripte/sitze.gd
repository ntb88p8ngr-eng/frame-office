class_name Sitze
extends Node3D
## Alle Stühle, Sofas, Hocker und Bänke zum Hinsetzen. Zeigt der Laser in die Nähe eines freien Platzes, erscheint dort
## ein dezenter Punkt; sonst ist nichts zu sehen. Draufzeigen und Abzug drücken oder beim Teleport darauf zielen:
## Man sitzt in der richtigen Höhe und schaut richtig herum.

const DATEI := "res://assets/sitze.json"
const UEBER := 0.13                      ## Punkt über der Sitzfläche
const AUGEN := {"stuhl": 0.73, "sofa": 0.70, "hocker": 0.74, "bank": 0.74, "kissen": 0.72, "wc": 0.74}      ## Augen über der Sitzfläche
## Plätze vor einem Bildschirm rücken gleich richtig heran: Raum, Nummer im Raum -> Ort im Grundriss
const HERAN := {"chef": {0: "chef", 1: "studio"}, "kammer": {0: "kammer"}, "wohnen": {3: "wohnung_pc"}}

## Ein Platz: raum, ort (Mitte der Sitzfläche), gier, art, ziel (Fußpunkt unter dem Kopf), auge (Höhe), besetzt
var plaetze: Array[Dictionary] = []
var aktuell := -1                        ## hier sitzt man gerade
var _haupt: Node3D
var _punkte: MultiMeshInstance3D
var _an: PackedFloat32Array = []         ## was gerade gezeigt wird
var _hell: PackedFloat32Array = []
var _frei: PackedByteArray = []          ## 1: hier kann man sich gerade hinsetzen
var _ziel := -1                          ## gerade angepeilt
var _ziel_bis := 0.0
var _taster: Zeigefeld
var _pruefen := 0.0


func _init(h: Node3D) -> void:
	_haupt = h
	name = "Sitze"


func _ready() -> void:
	_laden()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = plaetze.size()
	var s := ShaderMaterial.new()
	s.shader = load("res://shader/sitzpunkt.gdshader")
	s.render_priority = 5
	_punkte = MultiMeshInstance3D.new()
	_punkte.multimesh = mm
	_punkte.material_override = s
	_punkte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_punkte.custom_aabb = AABB(Vector3(-12, 0, -22), Vector3(32, 4, 270))
	add_child(_punkte)
	_an.resize(plaetze.size())
	_hell.resize(plaetze.size())
	_frei.resize(plaetze.size())
	_an.fill(0.0)
	_hell.fill(0.0)
	_frei.fill(0)
	for i in plaetze.size():
		mm.set_instance_transform(i, Transform3D(Basis(), punkt(i)))
		mm.set_instance_custom_data(i, Color(0, 0, i * 0.37, 0))
	_taster = Zeigefeld.new(self)
	add_child(_taster)
	_taster.gedrueckt.connect(func(_h: Hand, _w: Vector3) -> void: setzen(_taster.nummer))
	_haupt.spieler.versetzt.connect(func() -> void: aktuell = -1)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "sitzpunkte":
			_pruefen = 0.0)


func _laden() -> void:
	var zahl := {}
	for a: Array in JSON.parse_string(FileAccess.get_file_as_string(DATEI)):
		var r: String = a[0]
		var nr: int = zahl.get(r, 0)
		zahl[r] = nr + 1
		var t := Transform3D(Basis(Vector3.UP, a[4]), Vector3(a[1], a[2], a[3]))
		for z: Array in {"team": [["team_west", ""], ["team_ost", "team_ost"]], "chef": [["chef", ""], ["chef2", "chef2"]]}.get(r, [[r, ""]]):
			var l: Transform3D = Welt.lage_von(z[1]) * t if z[1] else t
			var p := {"raum": z[0], "ort": l.origin, "gier": l.basis.get_euler().y, "art": a[5], "besetzt": false, "auge": l.origin.y + float(AUGEN[a[5]])}
			p["ziel"] = Vector3(l.origin.x, 0, l.origin.z)
			if HERAN.has(r) and HERAN[r].has(nr):
				var o: Array = Grundriss.orte.get(HERAN[r][nr], Grundriss.APARTMENT.get(HERAN[r][nr]))
				var h := Transform3D(Basis(Vector3.UP, o[2]), o[1])
				if z[1]:
					h = Welt.lage_von(z[1]) * h
				p.ziel = h.origin
				p.gier = h.basis.get_euler().y
			plaetze.append(p)


func punkt(i: int) -> Vector3:
	return plaetze[i].ort + Vector3(0, UEBER, 0)


## Kann man sich hier gerade hinsetzen?
func frei(i: int) -> bool:
	return i >= 0 and i < plaetze.size() and i != aktuell and not plaetze[i].besetzt and _haupt.welt.visible and _haupt.welt.zeigt(plaetze[i].raum)


func setzen(i: int) -> void:
	if not frei(i):
		return
	var p := plaetze[i]
	var sp: Spieler = _haupt.spieler
	sp.springen(p.ziel, p.gier, true, p.auge)
	Klang.spiele("dumpf", p.ort, 0.25, 0.8)
	# springen() dunkelt erst ab: den eigenen Platz erst danach merken
	var merken := func() -> void: aktuell = i
	if sp.vr:
		get_tree().create_timer(0.15).timeout.connect(merken)
	else:
		merken.call()


## Welcher Platz liegt an einem Strahl? [Nummer, Abstand] oder leer
func am_strahl(von: Vector3, richtung: Vector3, weite := 6.0) -> Array:
	var best := []
	for i in plaetze.size():
		if _frei[i] == 0:
			continue
		var d := punkt(i) - von
		var s := d.dot(richtung)
		if s < 0.3 or s > weite or not best.is_empty() and s > best[1]:
			continue
		if (von + richtung * s).distance_to(punkt(i)) < 0.075 + 0.012 * s and frei(i):
			best = [i, s]
	return best


## Teleportbogen: der erste Platz, dem der Bogen nahe kommt. Liefert [Nummer, Index im Bogen] oder leer.
func am_bogen(punkte: PackedVector3Array) -> Array:
	if punkte.size() < 3:
		return []
	for k in range(2, punkte.size()):
		var q := punkte[k]
		if q.y > 1.6:
			continue
		var best := -1
		var weit := 0.42
		for i in plaetze.size():
			var o: Vector3 = plaetze[i].ort
			if absf(o.x - q.x) > 0.42 or absf(o.z - q.z) > 0.42 or q.y > o.y + 0.30:
				continue
			var d := Vector2(o.x - q.x, o.z - q.z).length()
			if d < weit and frei(i):
				weit = d
				best = i
		if best >= 0:
			return [best, k]
	return []


## Hebt einen Platz kurz hervor, zum Beispiel vom Teleportbogen aus
func zeigen(i: int) -> void:
	_ziel = i
	_ziel_bis = Time.get_ticks_msec() + 120.0


func _process(dt: float) -> void:
	_pruefen -= dt
	if _pruefen <= 0.0:
		_pruefen = 0.4
		_belegung()
	# Zeigt ein Strahl auf einen Punkt?
	var j := _ziel if Time.get_ticks_msec() < _ziel_bis else -1
	var l := _strahlen() if _taster.bereit() else []
	if j < 0:
		for s: Array in l:
			var t := am_strahl(s[0], s[1])
			if t and t[1] < s[2]:
				j = t[0]
				break
	var bogen: Variant = _haupt.spieler._teleport.ziel if _taster.bereit() else null
	var mm := _punkte.multimesh
	var etwas := false
	for i in plaetze.size():
		var da := i == j
		if not da and _frei[i]:
			da = l.any(func(s: Array) -> bool: return angepeilt(i, s[0], s[1], s[2], _an[i] > 0.0)) \
				or bogen != null and Vector2(bogen.x - plaetze[i].ort.x, bogen.z - plaetze[i].ort.z).length() < 2.2
		var a := move_toward(_an[i], 1.0 if da else 0.0, dt * (6.0 if da else 3.5))
		var h := move_toward(_hell[i], 1.0 if i == j else 0.0, dt * 7.0)
		if a != _an[i] or h != _hell[i]:
			_an[i] = a
			_hell[i] = h
			mm.set_instance_custom_data(i, Color(a, h, i * 0.37, 0))
		etwas = etwas or a > 0.0
	_punkte.visible = etwas


## Zeigt der Strahl in die Nähe dieses Platzes? Wer schon zu sehen ist, bleibt es etwas länger, damit nichts flackert.
func angepeilt(i: int, von: Vector3, richtung: Vector3, weite: float, schon := false) -> bool:
	var d := punkt(i) - von
	var s := d.dot(richtung)
	if s < 0.2 or s > minf(weite + 0.4, 8.0):
		return false
	return (d - richtung * s).length() < (0.34 + 0.055 * s) * (1.3 if schon else 1.0)


## Zeigestrahlen beider Hände oder der Maus: [von, richtung, höchstens so weit]
func _strahlen() -> Array:
	var l := []
	var sp: Spieler = _haupt.spieler
	if sp.vr:
		for h: Dictionary in sp._haende:
			var c: XRController3D = h.ziel
			if c.get_is_active():
				l.append([c.global_position, -c.global_basis.z, h.abstand if h.get("schirm") != null else 9.0])
	else:
		var s := sp.strahl()
		l.append([s[0], s[1], 9.0])
	return l


func _belegung() -> void:
	var an: bool = Einst.hole("sitzpunkte") and _haupt.welt.visible
	var leute := []
	if _haupt.einrichtung and _haupt.einrichtung.belegschaft:
		for p: Variant in _haupt.einrichtung.belegschaft.leute.values():
			leute.append((p.figur as Node3D).global_position)
			leute.append((p.sitzplatz as Transform3D).origin)       # der eigene Schreibtisch bleibt auch in der Pause vergeben
	if aktuell >= 0:                                              # aufgestanden und weggegangen?
		var k: Vector3 = _haupt.spieler.kamera.global_position - plaetze[aktuell].ziel
		if Vector2(k.x, k.z).length() > 0.6:
			aktuell = -1
	for i in plaetze.size():
		var p := plaetze[i]
		p.besetzt = leute.any(func(f: Vector3) -> bool: return Vector2(f.x - p.ort.x, f.z - p.ort.z).length_squared() < 0.16)
		_frei[i] = 1 if an and frei(i) else 0


## Nimmt den Abzug an, wenn ein Strahl auf einem der Punkte liegt. Ein Feld für alle Plätze.
class Zeigefeld:
	extends Taster
	var sitze: Sitze
	var nummer := -1

	func _init(s: Sitze = null) -> void:
		sitze = s
		weite = 6.0
		haptik = 0.35

	func bereit() -> bool:
		return an and sitze != null and Einst.hole("sitzpunkte") and sitze._haupt.welt.visible

	func nahe(_p: Vector3) -> bool:
		return false

	func finger(_p: Vector3, _los := false) -> Variant:
		return null

	func strahl(von: Vector3, richtung: Vector3) -> float:
		var t := sitze.am_strahl(von, richtung.normalized(), weite)
		if t.is_empty():
			return -1.0
		nummer = t[0]
		return t[1]

	func punkt(_von: Vector3, _richtung: Vector3) -> Vector3:
		return Vector3.ZERO
