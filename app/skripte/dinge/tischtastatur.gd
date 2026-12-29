class_name Tischtastatur
extends Ding
## Echte Tastatur auf dem Schreibtisch. Tippen mit der Fingerkuppe (beide Hände), mit Zeigen und Abzug oder mit der Maus am Bildschirm.
## Die Tasten gehen als InputEventKey an den Bildschirm des Tisches, also auch an Linux-Programme darin. Belegung: Tastenlayout.

const U := 0.01905
const LUFT := 0.003                 ## Abstand unter der F-Reihe
const FELD := Vector2(16 * U, 6 * U + LUFT)
const MITTE := 0.0115               ## Tastenebene in der Mitte, siehe blender/tastatur.py
const NEIGUNG := 0.06966
const OBEN := 0.0048                ## Kappe über der Tastenebene
const KUPPE := 0.0064               ## Dicke der Fingerkuppe
const PX := 128                     ## Schriftbild: Bildpunkte je Taste
const TAKT := 36
const DUNKEL := Color(0.030, 0.031, 0.036)
const HELL := Color(0.062, 0.064, 0.072)
const AKZENT := Color(0.40, 0.125, 0.030)

static var warten := 440            ## ms bis zur Wiederholung; im Selbsttest länger, dort sind die Bilder langsam
static var _netze := {}
static var _bilder := {}            ## Belegung -> Schriftbild
static var _malt := false

var tasten: Array[Dictionary] = []  ## {"t": Taste, "r": Rect2 in der Ebene, "mm": MultiMesh, "i": Nummer darin}
var getippt := 0                    ## Anschläge, für die Prüfung
var _ebene: Node3D
var _kappen: Array[MultiMeshInstance3D] = []
var _stoff: ShaderMaterial
var _tast: Taster
var _regt := false
var _druck := PackedFloat32Array()
var _soll := PackedFloat32Array()
var _unten := {}                    ## Nummer -> {"seit", "wieder", "z", "halter", "ziel"}
var _sonder := {}                   ## Code -> {"unten": Anzahl, "haftet": 0 aus, 1 einmal, 2 dauerhaft, "benutzt"}
var _fest := false
var _tot := ""
var _finger := {}                   ## Hand und Finger -> Nummer der Taste, solange die Kuppe unten ist
var _gezeigt := {}                  ## Hand -> Taste unter dem Zeigestrahl
var _auflage := {}


class Flaeche:
	extends Taster
	var halter: Tischtastatur

	func finger(_p: Vector3, _los := false) -> Variant:
		return null                         # Finger wertet die Tastatur selbst aus, je Taste

	func nahe(p: Vector3) -> bool:
		return halter.ueber(p, 0.09)


static func laden() -> void:
	if _netze:
		return
	Lager._laden()
	var g: Node = (load("res://assets/tastatur.glb") as PackedScene).instantiate()
	for k: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		_netze[String(k.name)] = [k.mesh, k.position]
		if String(k.name) in ["tastatur", "maus", "matte"]:
			Lager._netze[String(k.name)] = k.mesh
	g.free()


## Filzmatte, auf der sie steht: 3 mm dick, mit fester Fläche
static func matte(raum_: String, lage: Transform3D) -> Node3D:
	laden()
	var k := StaticBody3D.new()
	k.collision_layer = Kollision.WELT
	k.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(0.472, 0.003, 0.164)
	c.position.y = 0.0015
	k.add_child(c)
	Lager.bild("matte", raum_, k)
	k.transform = lage
	return k


func _init(raum_ := "chef") -> void:
	laden()
	super("tastatur", raum_)
	collision_mask &= ~Kollision.FAUST          # beim Tippen schiebt keine Faust sie weg


func _bild_bauen() -> void:
	super()
	_ebene = Node3D.new()
	_ebene.transform = Transform3D(Basis(Vector3.RIGHT, NEIGUNG), Vector3(0, MITTE, 0))
	bild.add_child(_ebene)
	_stoff = ShaderMaterial.new()
	_stoff.shader = load("res://shader/tasten.gdshader")
	_stoff.set_shader_parameter("feld", FELD)
	for n: String in ["kappe", "enter"]:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = _netze[n][0]
		var k := MultiMeshInstance3D.new()
		k.multimesh = m
		k.material_override = _stoff
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.custom_aabb = AABB(Vector3(-FELD.x / 2, -0.01, -FELD.y / 2), Vector3(FELD.x, 0.02, FELD.y))
		_ebene.add_child(k)
		_kappen.append(k)
	_tast = Flaeche.new()
	(_tast as Flaeche).halter = self
	_tast.mass = Vector3(FELD.x, FELD.y, 0.010)
	_tast.weite = 2.5
	_tast.transform = _ebene.transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, OBEN / 2, 0))
	add_child(_tast)
	_tast.gedrueckt.connect(func(h: Hand, wo: Vector3) -> void:
		var n := taste_bei(Vector2(wo.x, -wo.y))
		_gezeigt[h] = n
		druecken(n, h))
	_tast.losgelassen.connect(func(h: Hand) -> void:
		los(_gezeigt.get(h, -1))
		_gezeigt.erase(h))
	umziehen(raum)
	bauen()


func _ready() -> void:
	super()
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "tastatur_layout":
			bauen()
		elif n == "tastatur_licht":
			_licht())
	_licht()
	_beschriften()


func umziehen(r: String) -> void:
	super(r)
	if _stoff == null:
		return
	var l: Dictionary = Lager.raeume.get(r, Lager.raeume.chef)
	Lager.mitschalten(_stoff, r)
	for k in _kappen:
		for n: String in ["a", "b", "c"]:
			k.set_instance_shader_parameter("licht_" + n, l[n])


func hervorheben(w: float) -> void:
	super(w)
	for k in _kappen:
		k.set_instance_shader_parameter("hervor", w)


func _licht() -> void:
	var an: bool = Einst.hole("tastatur_licht")
	_stoff.set_shader_parameter("licht_an", 1.0 if an else 0.0)
	var f := farbe.srgb_to_linear()
	bild.set_instance_shader_parameter("toenung", Vector4(f.r, f.g, f.b, 1.0 if an else 0.0))


# ------------------------------------------------------------------ Tasten aufbauen
func bauen() -> void:
	alles_los()
	tasten.clear()
	var reihen := Tastenlayout.reihen(Tastenlayout.aktuell())
	for r in reihen.size():
		var x := -FELD.x / 2
		var z := -FELD.y / 2 + r * U + (LUFT if r else 0.0)
		for t: Dictionary in reihen[r]:
			if not t.has("luecke"):
				tasten.append({"t": t, "r": Rect2(x, z, float(t.breite) * U, U * int(t.get("hoch", 1)))})
			x += float(t.breite) * U
	var zahl := [0, 0]
	for k in tasten:
		var gross := 1 if k.t.has("hoch") else 0
		k.mm = _kappen[gross].multimesh
		k.i = zahl[gross]
		zahl[gross] += 1
	for g in 2:
		_kappen[g].multimesh.instance_count = zahl[g]
		_kappen[g].visible = zahl[g] > 0
	_druck.resize(tasten.size())
	_soll.resize(tasten.size())
	_druck.fill(0)
	_soll.fill(0)
	for n in tasten.size():
		var m: Vector2 = tasten[n].r.get_center()
		(tasten[n].mm as MultiMesh).set_instance_transform(tasten[n].i, Transform3D(Basis(), Vector3(m.x, 0, m.y)))
		_malen(n)
	_beschriften()


func _malen(n: int) -> void:
	var k := tasten[n]
	var t: Dictionary = k.t
	var m: Vector2 = (k.r as Rect2).get_center() / FELD + Vector2(0.5, 0.5)
	(k.mm as MultiMesh).set_instance_custom_data(k.i, Color(1.0 if t.has("hoch") else float(t.breite), m.x, m.y, _druck[n]))
	var f := HELL if not t.name else DUNKEL
	if t.keycode in [KEY_ESCAPE, KEY_ENTER]:
		f = AKZENT
	f.a = 0.0
	if t.halten:
		f.a = (0.5 * int(_sonder.get(_code(t), {}).get("haftet", 0))) if t.keycode != KEY_CAPSLOCK else float(_fest)
	(k.mm as MultiMesh).set_instance_color(k.i, f)


## Taste an einer Stelle der Ebene (Meter ab Mitte), -1 = daneben
func taste_bei(p: Vector2) -> int:
	for n in tasten.size():
		var r: Rect2 = tasten[n].r
		if r.has_point(p):
			var t: Dictionary = tasten[n].t
			if t.has("hoch") and p.y > r.position.y + U and p.x < r.end.x - float(t.fuss) * U:
				continue
			return n
	return -1


func nummer(code: Key, nr := 0) -> int:
	for n in tasten.size():
		if tasten[n].t.keycode == code:
			if nr == 0:
				return n
			nr -= 1
	return -1


## Mitte einer Kappe oben, in der Welt
func ort_von(n: int) -> Vector3:
	var m: Vector2 = tasten[n].r.get_center()
	return _ebene.global_transform * Vector3(m.x, OBEN, m.y)


# ------------------------------------------------------------------ Schriftbild
func _beschriften() -> void:
	var id := Tastenlayout.aktuell()
	if _bilder.has(id):
		_stoff.set_shader_parameter("schrift", _bilder[id])
		return
	if not is_inside_tree() or DisplayServer.get_name() == "headless" or _malt:
		return
	_malt = true
	var v := SubViewport.new()
	v.size = Vector2i(16 * PX, roundi(FELD.y / U * PX))
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Control.new()
	c.size = v.size
	c.draw.connect(_zeichnen.bind(c))
	v.add_child(c)
	Lebendig._ich.add_child(v)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var b := v.get_texture().get_image()
	v.queue_free()
	_malt = false
	if b == null:
		return
	b.convert(Image.FORMAT_L8)
	b.generate_mipmaps()
	_bilder[id] = ImageTexture.create_from_image(b)
	for d in Ding.alle:
		if d is Tischtastatur:
			(d as Tischtastatur)._beschriften()


func _zeichnen(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color.BLACK)
	var f := UI.schrift(560)
	for k in tasten:
		var t: Dictionary = k.t
		var r := Rect2(((k.r as Rect2).position + FELD / 2) / U * PX, (k.r as Rect2).size / U * PX).grow(-21)
		if t.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			var d := Vector2.UP.rotated({KEY_UP: 0.0, KEY_RIGHT: PI / 2, KEY_DOWN: PI, KEY_LEFT: -PI / 2}[t.keycode])
			var m := r.get_center()
			c.draw_colored_polygon(PackedVector2Array([m + d * 17, m - d * 9 + d.orthogonal() * 17, m - d * 9 - d.orthogonal() * 17]), Color.WHITE)
		elif t.name:
			var g := 26
			var b := f.get_string_size(t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, g).x
			if b > r.size.x:
				g = int(g * r.size.x / b)
			c.draw_string(f, Vector2(r.position.x, r.position.y + 28), t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, g, Color.WHITE)
		elif t.keycode != KEY_SPACE:
			if (t.normal as String).to_upper() == t.umschalt:
				c.draw_string(f, r.position + Vector2(0, 40), t.umschalt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color.WHITE)
			else:
				c.draw_string(f, r.position + Vector2(0, 31), t.umschalt, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE)
				c.draw_string(f, r.position + Vector2(0, r.size.y - 3), t.normal, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE)
			if t.altgr:
				var b := f.get_string_size(t.altgr, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
				c.draw_string(f, Vector2(r.end.x - b, r.end.y - 3), t.altgr, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 1, 1, 0.62))


# ------------------------------------------------------------------ Ziel
## Bildschirme an einem Tisch: alles in der Nähe, das Tasten annimmt
static func schirme_bei(ort: Vector3) -> Array[Schirm]:
	var l: Array[Schirm] = []
	var s: Spieler = Lebendig._ich.haupt.spieler
	for x in s.schirme:
		if is_instance_valid(x) and x.nimmt_tasten and x.mass.x > 0.4 and x.is_visible_in_tree() and x.global_position.distance_to(ort) < 2.3:
			l.append(x)
	return l


## Bildschirm, der die Eingaben bekommt: der zuletzt benutzte am Tisch, sonst der nächste
static func ziel_bei(ort: Vector3) -> Schirm:
	var l := schirme_bei(ort)
	var a := Lebendig._ich.haupt.spieler.aktiv as Schirm
	if is_instance_valid(a) and a in l:
		return a
	var best: Schirm = null
	for x in l:
		if best == null or x.global_position.distance_to(ort) < best.global_position.distance_to(ort):
			best = x
	return best


# ------------------------------------------------------------------ Drücken
func _code(t: Dictionary) -> int:
	return -1 if t.get("altgr_taste", false) else int(t.keycode)


func an(code: int) -> bool:
	var s: Dictionary = _sonder.get(code, {})
	return not s.is_empty() and (int(s.unten) > 0 or int(s.haftet) > 0)


func druecken(n: int, h: Hand = null) -> void:
	if n < 0 or _unten.has(n):
		return
	var t: Dictionary = tasten[n].t
	_soll[n] = 1.0
	_regt = true
	_unten[n] = {"wieder": Time.get_ticks_msec() + warten, "z": "", "halter": [], "ziel": null, "folge": false}
	getippt += 1
	set_process(true)
	Klang.spiele("taste", ort_von(n), 0.42, randf_range(0.94, 1.06) * (0.82 if float(t.breite) > 1.6 else 1.0))
	if h:
		h.puls(0.30, 0.012)
	if t.keycode == KEY_NONE:                   # Fn schaltet die Beleuchtung
		Einst.setze("tastatur_licht", not Einst.hole("tastatur_licht"))
	elif t.keycode == KEY_CAPSLOCK:
		_fest = not _fest
		_malen(n)
	elif t.halten:
		var c := _code(t)
		if not _sonder.has(c):
			_sonder[c] = {"unten": 0, "haftet": 0, "benutzt": false}
		_sonder[c].unten += 1
		_sonder[c].benutzt = false
	else:
		_senden(n)


func los(n: int) -> void:
	if n < 0 or not _unten.has(n):
		return
	var u: Dictionary = _unten[n]
	_unten.erase(n)
	_soll[n] = 0.0
	_regt = true
	set_process(true)
	var t: Dictionary = tasten[n].t
	if t.halten and t.keycode != KEY_CAPSLOCK:
		var s: Dictionary = _sonder[_code(t)]
		s.unten = maxi(int(s.unten) - 1, 0)
		s.haftet = 0 if s.benutzt else (int(s.haftet) + 1) % 3          # allein angetippt: haftet einmal, dann dauerhaft
		_sonder_malen()
	elif u.folge and is_instance_valid(u.ziel):
		_ereignis(u.ziel, t, false, u.z, u.lage, false)
		(u.halter as Array).reverse()
		for c: Key in u.halter:
			_roh(u.ziel, c, false)


func alles_los() -> void:
	for n: int in _unten.keys():
		los(n)
	_sonder.clear()
	_finger.clear()
	_gezeigt.clear()


func _senden(n: int) -> void:
	var t: Dictionary = tasten[n].t
	var u: Dictionary = _unten[n]
	var z := "" if t.name else Tastenlayout.zeichen(t, an(KEY_SHIFT), an(-1), _fest)
	if z and z in (t.tot as String) and not _tot:
		_tot = z
		_sonder_benutzt()
		return
	if _tot and z:
		z = Tastenlayout.verbinden(_tot, z)
		_tot = ""
	var s := ziel_bei(global_position)
	if s == null:
		_sonder_benutzt()
		return
	Lebendig._ich.haupt.spieler.aktiv = s
	if SchwebeTastatur.jetzt and SchwebeTastatur.jetzt.von_selbst:
		SchwebeTastatur.jetzt.zu()
	var lage := [an(KEY_SHIFT), an(KEY_CTRL), an(KEY_ALT), an(KEY_META)]
	for h: Array in [[lage[1], KEY_CTRL], [lage[2], KEY_ALT], [lage[3], KEY_META], [lage[0] and (not z or lage[1] or lage[2]), KEY_SHIFT]]:
		if h[0]:
			u.halter.append(h[1])
			_roh(s, h[1], true)
	for i in maxi(z.length() - 1, 0):           # Akzent, der sich nicht verbinden ließ
		_ereignis(s, t, true, z[i], lage, false)
		_ereignis(s, t, false, z[i], lage, false)
	u.z = z.right(1)
	u.lage = lage
	u.ziel = s
	u.folge = true
	_ereignis(s, t, true, u.z, lage, false)
	_sonder_benutzt()


func _ereignis(s: Schirm, t: Dictionary, runter: bool, z: String, lage: Array, wieder: bool) -> void:
	s.taste(Tastenlayout.ereignis(t, runter, z, lage[0], lage[1], lage[2], lage[3], wieder))


func _roh(s: Schirm, k: Key, runter: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = runter
	s.taste(e)


func _sonder_benutzt() -> void:
	for c: int in _sonder:
		_sonder[c].benutzt = true
		if _sonder[c].haftet == 1:
			_sonder[c].haftet = 0
	_sonder_malen()


func _sonder_malen() -> void:
	for n in tasten.size():
		if tasten[n].t.halten:
			_malen(n)


# ------------------------------------------------------------------ Finger
## Ist der Punkt über oder an den Tasten, höchstens so hoch?
func ueber(p: Vector3, hoch: float) -> bool:
	var q := _ebene.global_transform.affine_inverse() * p
	return absf(q.x) < FELD.x / 2 + 0.02 and absf(q.z) < FELD.y / 2 + 0.03 and q.y > -0.05 and q.y < hoch


## Mit der Greiftaste an den Tasten: zeigt gerade, nimmt nicht die Tastatur mit
func greifbar(h: Hand) -> bool:
	return h.maus or not (h.tippt or h.quelle.has("modell") and ueber((h.quelle.modell as HandModell).spitze(true), 0.07))


func woanders() -> bool:
	return super() or haende.is_empty() and (global_position.distance_to(heim.origin) > 0.01 or global_basis.y.y < 0.99)


func losgelassen(h: Hand) -> void:
	super(h)
	collision_mask &= ~Kollision.FAUST


func _tippen() -> bool:
	var nahe := false
	for h in Lebendig._ich.greifer.haende:
		if h.maus or not h.quelle.has("modell"):
			continue
		var m: HandModell = h.quelle.modell
		var frei := h.da and h.haelt == null and h.griff == null and not h.belegt
		if not frei or m.global_position.distance_squared_to(global_position) > 0.12:
			if _auflage.has(h):
				_finger_los(h)
			continue
		nahe = true
		var heben := 0.0
		var um := _ebene.global_transform.affine_inverse()
		for f in (4 if m.echte_finger else 1):
			var k := "%d%d" % [int(h.links), f]
			var p := um * m.kuppe(f)
			var tief := KUPPE + OBEN - p.y                 # so weit steckt die Kuppe in der Kappe
			var alt: int = _finger.get(k, -2)
			if alt == -2:
				if tief > 0.0010 and tief < 0.016:
					var n := taste_bei(Vector2(p.x, p.z))
					_finger[k] = n
					druecken(n, h)
			elif tief < 0.0002 or tief > 0.05:
				_finger.erase(k)
				los(alt)
			if tief > 0.0026 and tief < 0.05 and taste_bei(Vector2(p.x, p.z)) >= 0:
				heben = maxf(heben, tief - 0.0026)
		m.auflage = _ebene.global_basis.y * heben              # Hand liegt auf, statt in der Tastatur zu verschwinden
		_auflage[h] = true
	return nahe


func _finger_los(h: Hand) -> void:
	_auflage.erase(h)
	(h.quelle.modell as HandModell).auflage = Vector3.ZERO
	for k: String in _finger.keys():
		if k.begins_with(str(int(h.links))):
			var n: int = _finger[k]
			_finger.erase(k)
			los(n)


func _process(dt: float) -> void:
	var arbeit := _tippen() if is_instance_valid(Lebendig._ich) and Lebendig._ich.greifer else false
	var jetzt := Time.get_ticks_msec()
	for n: int in _unten:
		var u: Dictionary = _unten[n]
		if u.folge and jetzt >= int(u.wieder) and is_instance_valid(u.ziel):
			u.wieder = jetzt + TAKT
			_ereignis(u.ziel, tasten[n].t, true, u.z, u.lage, true)
	if _regt:
		_regt = false
		for n in tasten.size():
			if _druck[n] != _soll[n]:
				_druck[n] = move_toward(_druck[n], _soll[n], dt * (34.0 if _soll[n] > 0 else 16.0))
				_malen(n)
				_regt = true
	if not arbeit and not _regt and _unten.is_empty() and Lebendig._ich.greifer.maus and Lebendig._ich.greifer.haende.size() == 1:
		set_process(false)                       # am Bildschirm gibt es keine Finger zu verfolgen


func _exit_tree() -> void:
	alles_los()
