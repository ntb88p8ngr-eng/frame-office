class_name PosterWand
extends Node3D
## Alle aufgehängten Poster. Neue hängt man mit dem Zeigestrahl auf: an jede Wand in jedem Raum, auch an Decken und Möbel.
## Gespeichert wird im Einst-Schlüssel "poster". Anklicken öffnet ein kleines Bedienfeld.

const RAHMEN := [["ohne", "Ohne Rahmen", Color.BLACK, 0.0, 0.004], ["schwarz", "Schwarz", Color(0.030, 0.030, 0.032), 0.018, 0.022], ["weiss", "Weiß", Color(0.82, 0.80, 0.76), 0.022, 0.022], ["holz", "Eiche", Color(0.42, 0.26, 0.13), 0.028, 0.026],
	["nuss", "Nussbaum", Color(0.14, 0.070, 0.040), 0.030, 0.028], ["gold", "Gold", Color(0.78, 0.55, 0.22), 0.040, 0.034], ["alu", "Aluminium", Color(0.55, 0.56, 0.58), 0.010, 0.018], ["leinwand", "Leinwand", Color(0.80, 0.77, 0.70), 0.0, 0.035]]

signal geaendert                     ## Liste hat sich geändert


class Stueck:
	extends Node3D
	var d := {}
	var raum := ""
	var hoehe := 1.0
	var stoff := ShaderMaterial.new()
	var taster: Taster
	var _netze: Array[MeshInstance3D] = []

	func _init() -> void:
		stoff.shader = load("res://shader/poster.gdshader")

	func zeige(e: Dictionary, textur: Texture2D) -> void:
		d = e
		stoff.set_shader_parameter("bild", textur)
		stoff.set_shader_parameter("leuchtet", 1.0 if d.leuchtet else 0.0)
		formen(PosterBlatt.verhaeltnis(d, textur) if d.format != "original" else float(textur.get_width()) / textur.get_height())

	var _v := 1.0

	func formen(v := 0.0) -> void:
		if v > 0.0:
			_v = v
		hoehe = d.breite / _v
		for m in _netze:
			m.queue_free()
		_netze.clear()
		var art: Array = RAHMEN[1]
		for r: Array in RAHMEN:
			if r[0] == d.rahmen:
				art = r
		var b: float = d.breite
		var k := clampf(minf(b, hoehe) / 0.7, 0.45, 1.8)
		var leiste: float = art[3] * k
		var tief: float = art[4]
		var q := QuadMesh.new()
		q.size = Vector2(b, hoehe)
		var bild := MeshInstance3D.new()
		bild.mesh = q
		bild.material_override = stoff
		bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bild.position.z = tief + 0.0005 if leiste == 0.0 else tief * 0.55
		add_child(bild)
		_netze.append(bild)
		var teile := [[Vector3(b, hoehe, tief), Vector3(0, 0, tief / 2)]] if leiste == 0.0 else [
			[Vector3(b + leiste * 2, leiste, tief), Vector3(0, hoehe / 2 + leiste / 2, tief / 2)], [Vector3(b + leiste * 2, leiste, tief), Vector3(0, -hoehe / 2 - leiste / 2, tief / 2)],
			[Vector3(leiste, hoehe, tief), Vector3(-b / 2 - leiste / 2, 0, tief / 2)], [Vector3(leiste, hoehe, tief), Vector3(b / 2 + leiste / 2, 0, tief / 2)]]
		for t: Array in teile:
			var x := BoxMesh.new()
			x.size = t[0]
			var m := MeshInstance3D.new()
			m.mesh = Meditation._gefaerbt(x, art[2], 0.0, 0.35 if art[0] in ["gold", "alu"] else 0.7, 1.0 if art[0] in ["gold", "alu"] else 0.0)
			m.position = t[1]
			add_child(m)
			_netze.append(m)
			if raum:
				Lager.beleuchten(m, raum)
		if taster:
			taster.mass = Vector3(b, hoehe, tief + 0.02)

	func in_raum(r: String) -> void:
		raum = r
		for i in range(1, _netze.size()):
			Lager.beleuchten(_netze[i], r)

	func licht(l: Array) -> void:
		for i in 3:
			stoff.set_shader_parameter(["licht_a", "licht_b", "licht_c"][i], l[i])


static var jetzt: PosterWand

var stuecke: Array[Stueck] = []
var tafel: Schirm
var _haupt: Node3D
var _setzt: Stueck                  ## hängt gerade am Zeigestrahl
var _neu := false
var _los := false                   ## Abzug war seit Beginn einmal losgelassen
var _alt := {}
var _gewaehlt: Stueck
var _bis := 0.0
var _uhr := 0.0
var _sperrt := false


func _init(h: Node3D) -> void:
	_haupt = h


func _ready() -> void:
	name = "Poster"
	jetzt = self
	tafel = Schirm.new(Vector2i(760, 190), Vector2(0.46, 0.115))
	tafel.top_level = true
	tafel.visible = false
	tafel.nimmt_tasten = false
	tafel.kamera = func() -> Camera3D: return _haupt.spieler.kamera
	add_child(tafel)
	for e: Variant in Einst.hole("poster"):
		if e is Dictionary:
			_aufhaengen(PosterBlatt.normal(e))
	_haupt.welt.sicht_geaendert.connect(func(_s: Dictionary) -> void: _sicht())


func _aufhaengen(e: Dictionary) -> Stueck:
	var s := Stueck.new()
	s.d = e
	stuecke.append(s)
	add_child(s)
	s.transform = e.lage
	s.visible = false
	s.taster = Taster.neu(s, Vector3(0, 0, 0.012), Vector3(e.breite, e.breite, 0.03), func(_h: Hand, _w: Vector3) -> void: waehlen(s), 0.0, 4.0)
	_malen(s, e)
	return s


func _malen(s: Stueck, e: Dictionary) -> void:
	var t := await PosterBlatt.malen(e, self)
	if not is_instance_valid(s):
		return
	if t == null:                                   # Bilddatei fehlt: die Vorlage springt ein
		var f := e.duplicate()
		f.pfad = ""
		t = await PosterBlatt.malen(f, self)
	if is_instance_valid(s) and t:
		s.zeige(e, t)
		s.in_raum(e.raum if e.raum else "chef")
		s.set_meta("fertig", true)
		_sicht()


func _sicht() -> void:
	for s in stuecke:
		s.visible = s.has_meta("fertig") and (s == _setzt or _haupt.welt.sichtbar.has(s.d.raum))


func speichern() -> void:
	var l := []
	for s in stuecke:
		if s != _setzt or not _neu:
			l.append(s.d.duplicate())
	Einst.setze("poster", l)
	geaendert.emit()


# ------------------------------------------------------------------ Aufhängen
## Neues Poster an den Zeigestrahl nehmen
func neu(e: Dictionary) -> void:
	abbrechen()
	var n := PosterBlatt.normal(e)
	n.lage = _vor_kopf()
	_setzt = _aufhaengen(n)
	_neu = true
	_los = false
	_haupt._os_im_blick().hinweis("Poster aufhängen", "Zeig auf eine Wand und drück den Abzug. Stick: größer oder kleiner. B oder Y bricht ab.")


func umhaengen(s: Stueck) -> void:
	abbrechen()
	_setzt = s
	_neu = false
	_los = false
	_alt = s.d.duplicate()
	tafel_zu()


func aendern(s: Stueck, e: Dictionary) -> void:
	var n := PosterBlatt.normal(e)
	n.lage = s.d.lage
	n.raum = s.d.raum
	s.d = n
	_malen(s, n)
	speichern()


func abnehmen(s: Stueck) -> void:
	if s == _setzt:
		_setzt = null
	stuecke.erase(s)
	s.queue_free()
	tafel_zu()
	speichern()


func abbrechen() -> void:
	if _setzt == null:
		return
	var s := _setzt
	_setzt = null
	if _neu:
		stuecke.erase(s)
		s.queue_free()
	else:
		s.d = _alt
		s.transform = _alt.lage
		s.formen()
		s.in_raum(_alt.raum)


func setzt() -> bool:
	return _setzt != null


func _exit_tree() -> void:
	if jetzt == self:
		jetzt = null


func _vor_kopf() -> Transform3D:
	var k: Transform3D = _haupt.spieler.kamera.global_transform
	return Transform3D(Basis(Vector3.UP, k.basis.get_euler().y), k.origin - k.basis.z * 1.4)


## Lage auf einer Fläche: Rückseite an die Wand, Oberkante waagrecht
func lage_auf(punkt: Vector3, normale: Vector3) -> Transform3D:
	var oben := Vector3.UP
	if absf(normale.y) > 0.75:                      # Decke oder Tisch: Oberkante weg vom Betrachter
		var v: Vector3 = -_haupt.spieler.kamera.global_basis.z
		oben = Vector3(v.x, 0, v.z).normalized() * (1.0 if normale.y > 0 else -1.0)
	var x := oben.cross(normale).normalized()
	return Transform3D(Basis(x, normale.cross(x).normalized(), normale.normalized()), punkt + normale * 0.003)


func _einrasten(t: Transform3D) -> Transform3D:
	for s in stuecke:
		if s == _setzt or not s.visible or s.transform.basis.z.dot(t.basis.z) < 0.99:
			continue
		var q := s.transform.affine_inverse() * t.origin
		if absf(q.z) < 0.05 and absf(q.y) < 0.05 and absf(q.x) < 3.0:      # gleiche Höhe wie der Nachbar
			t.origin -= s.transform.basis.y * q.y
			return t
	return t


func _setzen(dt: float) -> void:
	var z: Dictionary = _haupt.spieler.zeiger()
	if z.is_empty():
		return
	if z.abbruch:
		abbrechen()
		return
	if absf(z.stick) > 0.3:
		_setzt.d.breite = clampf(_setzt.d.breite * (1.0 + z.stick * dt * 0.9), 0.1, 5.0)
		_setzt.formen()
	var t := Kollision.strahl(get_world_3d(), z.von, z.von + z.richtung * 14.0)
	var frei: bool = z.schirm == null or t.is_empty() or z.abstand > z.von.distance_to(t.position)
	if t and not Grundriss.zimmer(Vector2(t.position.x, t.position.z) + Vector2(t.normal.x, t.normal.z) * 0.15).is_empty():
		var l := _einrasten(lage_auf(t.position, t.normal))
		_setzt.transform = l
		_setzt.visible = _setzt.has_meta("fertig")
		var raum := Welt.raum_bei(t.position + t.normal * 0.15)
		if raum != _setzt.raum:
			_setzt.in_raum(raum)
			_uhr = 0.0
		if not z.druck:
			_los = true
		elif _los and frei and _setzt.has_meta("fertig"):
			_setzt.d.lage = l
			_setzt.d.raum = raum
			var s := _setzt
			_setzt = null
			Klang.spiele("holz_klopf", l.origin, 0.7)
			speichern()
			waehlen(s)
	elif not z.druck:
		_los = true


# ------------------------------------------------------------------ Bedienfeld
func waehlen(s: Stueck) -> void:
	if _setzt:
		return
	_gewaehlt = s
	_bis = 8.0
	UI.leeren(tafel.ansicht)
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.065, 0.085), 0, 14))
	tafel.ansicht.add_child(p)
	var v := UI.spalte(10)
	p.add_child(v)
	var a := UI.zeile(10)
	v.add_child(a)
	for k: Array in [["Ändern", func() -> void:
			tafel_zu()
			_haupt.poster_app(stuecke.find(s))], ["Umhängen", func() -> void: umhaengen(s)], ["Abnehmen", func() -> void: abnehmen(s)]]:
		var b := UI.knopf(k[0], k[1], k[0] == "Ändern", 27)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_child(b)
	var c := UI.zeile(14)
	v.add_child(c)
	c.add_child(UI.text("Größe", 26, 520))
	var r := UI.regler(0.1, 3.0, s.d.breite, func(w: float) -> void:
		_bis = 8.0
		if is_instance_valid(s):
			s.d.breite = w
			s.formen())
	r.drag_ended.connect(func(_x: bool) -> void: speichern())
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(r)
	c.add_child(UI.symbol("zu", tafel_zu, 62))
	var k2: Vector3 = _haupt.spieler.kamera.global_position
	var unten := s.global_position - Vector3(0, s.hoehe / 2 * absf(s.global_basis.y.y) + 0.12, 0)
	unten.y = clampf(unten.y, 0.7, 2.0)
	tafel.global_position = unten + s.global_basis.z * 0.10 + (k2 - unten).normalized() * 0.06
	tafel.look_at(tafel.global_position * 2.0 - k2, Vector3.UP)
	tafel.visible = true
	tafel.zeichnen()
	_haupt._schirme_sammeln()


func tafel_zu() -> void:
	_gewaehlt = null
	if tafel.visible:
		tafel.visible = false
		_haupt._schirme_sammeln()


func _process(dt: float) -> void:
	if _setzt:
		_haupt.spieler.stick_belegt = [true, true] as Array[bool]
		_sperrt = true
		_setzen(dt)
	elif _sperrt:
		_sperrt = false
		_haupt.spieler.stick_belegt = [false, false] as Array[bool]
	if tafel.visible:
		_bis -= dt
		if _bis < 0.0 or not is_instance_valid(_gewaehlt) or not _gewaehlt.visible:
			tafel_zu()
	_uhr -= dt
	if _uhr <= 0.0:
		_uhr = 0.4
		for s in stuecke:
			if s.visible:
				s.licht(_haupt.welt.raumlicht(s.raum if s.raum else "chef"))
