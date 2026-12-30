class_name Baukasten
extends Node3D
## Sandbox für eigene Props: verwaltet alle Bauteile, die Auswahl, Vorlagen und das Rückgängigmachen. Alles bleibt auf der Brille.

signal geaendert                          ## Auswahl oder Vorlagen

const FARBEN := ["f2f2f2", "9aa0a8", "2b2e35", "e5484d", "ff8533", "ffc53d", "46a758", "12a594", "3e8bff", "8e4ec6", "e93d82", "8b5e3c"]
const HOECHSTENS := 300
const RASTER := 0.05
const WINKEL := PI / 12
const TIEFE := 30

static var jetzt: Baukasten
static var _modelle := {}                 ## Pfad -> geladenes Modell

var haupt: Node3D
var raster := true
var farbe := "ff8533"
var stoff := "matt"
var gewaehlt: Bauteil
var vorlagen: Array = []
var meldung := ""
var _vorher: Array = []
var _takt := 0.0
var _schmutzig := false
var _bereit := false


func _init(h: Node3D = null) -> void:
	haupt = h
	jetzt = self


static func datei() -> String:
	return OS.get_user_data_dir().path_join("baukasten.json")


static func modell(pfad: String) -> Dictionary:
	return _modelle.get(pfad, {})


## Holt Modelle vor dem Bauen in den Speicher. Rückgabe: Fehlertext oder ""
static func modell_holen(pfad: String) -> String:
	if _modelle.has(pfad):
		return ""
	var a := Modell.pruefen(pfad)
	if a.has("fehler"):
		return a.fehler
	if int(a.dreiecke) > Modell.SCHWER:
		return "Das Modell hat zu viele Dreiecke für den Raum."
	var m := await Modell.laden(pfad)
	if m.has("fehler"):
		return m.fehler
	_modelle[pfad] = m
	return ""


# ------------------------------------------------------------------ Laden und Sichern
func laden() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(datei())) if FileAccess.file_exists(datei()) else null
	if d is Dictionary:
		vorlagen = d.get("vorlagen", []) if d.get("vorlagen") is Array else []
		await _aufstellen(d.get("teile", []) if d.get("teile") is Array else [])
	_bereit = true
	geaendert.emit()


func teile() -> Array[Bauteil]:
	var l: Array[Bauteil] = []
	for k in get_children():
		if k is Bauteil and not k.is_queued_for_deletion():
			l.append(k)
	return l


func stand() -> Array:
	return _fehlende + teile().map(func(b: Bauteil) -> Dictionary: return b.als_daten())


var _fehlende: Array = []                 ## Teile, deren Modell gerade nicht zu finden ist: aufheben statt vergessen


func _aufstellen(l: Array) -> void:
	_fehlende = []
	for d: Variant in l.slice(0, HOECHSTENS):
		if not d is Dictionary or not d.get("teile") is Array:
			continue
		var fehlt := false
		for t: Dictionary in d.teile:
			if t.get("f") == "modell" and await modell_holen(str(t.get("m", ""))):
				fehlt = true
		if fehlt:
			_fehlende.append(d)
			continue
		_stellen(d.duplicate(true))


func _stellen(d: Dictionary) -> Bauteil:
	var a: Variant = d.get("lage")
	var t := Transform3D()
	if a is Array and a.size() == 12:
		t = Transform3D(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]), Vector3(a[9], a[10], a[11]))
	if absf(t.basis.determinant()) < 0.01 or not t.is_finite():
		t.basis = Basis()
	d.erase("lage")
	var r := Lager.raum_von(t.origin)
	var b := Bauteil.new(d, r if r else "chef")
	add_child(b)
	b.hinstellen(t.orthonormalized())
	b.festhalten(d.get("fest", true))
	return b


func sichern() -> void:
	_schmutzig = true


func _process(dt: float) -> void:
	_takt += dt
	if _takt < 0.5:
		return
	_takt = 0.0
	for b in teile():                       # was in einem ausgeblendeten Raum steht, kostet nichts und fällt nicht
		var da: bool = not b.haende.is_empty() or haupt == null or haupt.welt.zeigt(b.raum)
		if b.visible != da:
			b.visible = da
			b.process_mode = PROCESS_MODE_INHERIT if da else PROCESS_MODE_DISABLED
	if _schmutzig and _bereit and teile().all(func(b: Bauteil) -> bool: return b.haende.is_empty()):
		_schmutzig = false
		Ablage.schreiben(datei(), {"teile": stand(), "vorlagen": vorlagen})


func _exit_tree() -> void:
	if _schmutzig and _bereit:
		Ablage.abschliessen()
		Ablage.jetzt(datei(), {"teile": stand(), "vorlagen": vorlagen})
	if jetzt == self:
		jetzt = null


# ------------------------------------------------------------------ Rückgängig
func merken() -> void:
	_vorher.append(stand())
	if _vorher.size() > TIEFE:
		_vorher.pop_front()


func kann_zurueck() -> bool:
	return not _vorher.is_empty()


func rueckgaengig() -> void:
	if _vorher.is_empty() or teile().any(func(b: Bauteil) -> bool: return not b.haende.is_empty()):
		return
	var l: Array = _vorher.pop_back()
	_weg_alle()
	await _aufstellen(l)
	sichern()
	geaendert.emit()


func _weg_alle() -> void:
	gewaehlt = null
	for b in teile():
		_entfernen(b)


func _entfernen(b: Bauteil) -> void:
	for h: Hand in b.haende.duplicate():
		if h.haelt == b:
			h.haelt = null
	b.haende.clear()
	b.griffe.clear()
	remove_child(b)
	b.queue_free()


# ------------------------------------------------------------------ Bauen
func waehlen(b: Bauteil) -> void:
	if gewaehlt == b:
		return
	gewaehlt = b
	geaendert.emit()


func hat_wahl() -> bool:
	return is_instance_valid(gewaehlt) and not gewaehlt.is_queued_for_deletion() and gewaehlt.get_parent() == self


## Rastet Winkel und die untere Ecke ein, damit Teile bündig aneinander und auf dem Boden stehen
func einrasten(t: Transform3D, k: AABB) -> Transform3D:
	if not raster:
		return t
	var e := t.basis.get_euler()
	t.basis = Basis.from_euler(Vector3(snappedf(e.x, WINKEL), snappedf(e.y, WINKEL), snappedf(e.z, WINKEL)))
	var ecke := (t * k).position
	t.origin += ecke.snapped(Vector3.ONE * RASTER) - ecke
	return t


## Neben dem Handmenü, in Reichweite
func _platz() -> Transform3D:
	if haupt == null:
		return Transform3D(Basis(), Vector3(0, 1, 0))
	var k: Transform3D = haupt.spieler.kamera.global_transform
	var vor := Vector3(-k.basis.z.x, 0, -k.basis.z.z).normalized()
	var seit := Vector3(k.basis.x.x, 0, k.basis.x.z).normalized()
	var o := k.origin + vor * 0.75 + seit * 0.42
	o.y = maxf(k.origin.y - 0.35, 0.3)
	return Transform3D(Basis(Vector3.UP, atan2(-vor.x, -vor.z)), o)


func dazu(d: Dictionary, wo: Transform3D) -> Bauteil:
	if teile().size() >= HOECHSTENS:
		meldung = "Mehr als %d Teile gehen nicht. Verbinde oder lösche welche." % HOECHSTENS
		geaendert.emit()
		return null
	merken()
	meldung = ""
	var b := _stellen(d.duplicate(true))
	b.global_transform = einrasten(wo, b.mass_kasten)
	b.heim = b.global_transform
	b._einordnen()
	Klang.spiele("plopp", b.global_position, 0.35)
	gewaehlt = b
	sichern()
	geaendert.emit()
	return b


func baustein(form: String) -> Bauteil:
	var g := [0.2, 0.05, 0.2] if form == "ring" else [0.2, 0.2, 0.2]
	return dazu({"teile": [{"f": form, "g": g, "c": farbe, "s": stoff, "p": [0, 0, 0], "q": [0, 0, 0, 1]}], "fest": true}, _platz())


func modell_stellen(e: Dictionary) -> void:
	meldung = "Lade %s …" % e.titel
	geaendert.emit()
	var f := await modell_holen(e.pfad)
	if f:
		meldung = f
		geaendert.emit()
		return
	var lang: float = (modell(e.pfad).kasten as AABB).get_longest_axis_size()
	var k := 1.0 if lang >= 0.05 and lang <= 2.0 else 0.5 / lang      # sonst passt es nicht in die Hand oder in den Raum
	dazu({"teile": [{"f": "modell", "m": e.pfad, "k": k, "p": [0, 0, 0], "q": [0, 0, 0, 1]}], "fest": true, "name": e.titel}, _platz())


## Kopie an derselben Stelle, das Original bleibt in der Hand
func stempeln(b: Bauteil) -> void:
	if teile().size() >= HOECHSTENS:
		return
	merken()
	_stellen(b.als_daten())
	Klang.spiele("plopp", b.global_position, 0.3)
	sichern()


func kopieren() -> void:
	if hat_wahl():
		var t := gewaehlt.global_transform
		t.origin.y += maxf((t * gewaehlt.mass_kasten).size.y, RASTER)
		dazu(gewaehlt.als_daten(), t)


func loeschen() -> void:
	if hat_wahl():
		merken()
		_entfernen(gewaehlt)
		gewaehlt = null
		sichern()
		geaendert.emit()


func alles_weg() -> void:
	merken()
	_fehlende = []
	_weg_alle()
	sichern()
	geaendert.emit()


## Farbe und Stoff gelten für das gewählte Teil und für alles Neue
func anmalen(f: String, s: String) -> void:
	farbe = f
	stoff = s
	if hat_wahl() and gewaehlt.daten.teile.any(func(t: Dictionary) -> bool: return t.f != "modell"):
		merken()
		for t: Dictionary in gewaehlt.daten.teile:
			if t.f != "modell":
				t["c"] = f
				t["s"] = s
		gewaehlt.bauen()
		sichern()
	geaendert.emit()


func masse_setzen(achse: int, w: float) -> void:
	if hat_wahl() and gewaehlt.einzeln():
		gewaehlt.daten.teile[0].g[achse] = w
		gewaehlt.bauen()
		sichern()


## Alles, was das gewählte Teil direkt oder über andere berührt, wird ein Prop. Rückgabe: Anzahl der Teile
func verbinden() -> int:
	if not hat_wahl():
		return 0
	var alle := teile()
	var gruppe: Array[Bauteil] = [gewaehlt]
	var i := 0
	while i < gruppe.size():
		for b in alle:
			if b not in gruppe and beruehrt(gruppe[i], b):
				gruppe.append(b)
		i += 1
	if gruppe.size() < 2:
		meldung = "Es berührt kein anderes Teil."
		geaendert.emit()
		return 1
	merken()
	var kasten := AABB()
	for n in gruppe.size():
		var a := gruppe[n].global_transform * gruppe[n].mass_kasten
		kasten = a if n == 0 else kasten.merge(a)
	var mitte := Transform3D(Basis(), kasten.get_center())
	var l := []
	for b in gruppe:
		for t: Dictionary in b.daten.teile:
			var n := t.duplicate(true)
			Bauteil.lage_setzen(n, mitte.affine_inverse() * b.global_transform * Bauteil.teil_lage(t))
			l.append(n)
	var fest: bool = gewaehlt.daten.get("fest", true)
	for b in gruppe:
		_entfernen(b)
	gewaehlt = _stellen({"teile": l, "fest": fest, "lage": [1, 0, 0, 0, 1, 0, 0, 0, 1, mitte.origin.x, mitte.origin.y, mitte.origin.z]})
	meldung = "%d Teile verbunden." % gruppe.size()
	Klang.spiele("plopp", mitte.origin, 0.5)
	sichern()
	geaendert.emit()
	return gruppe.size()


static func beruehrt(a: Bauteil, b: Bauteil) -> bool:
	for x in a.get_children():
		if x is CollisionShape3D:
			for y in b.get_children():
				if y is CollisionShape3D and _formen_beruehren(a.global_transform * x.transform, x.shape, b.global_transform * y.transform, y.shape):
					return true
	return false


## Bündig aneinander zählt auch: beide Hüllen im Bezug der jeweils anderen vergleichen, mit 4 mm Luft
static func _formen_beruehren(ta: Transform3D, a: Shape3D, tb: Transform3D, b: Shape3D) -> bool:
	var ka := _huelle(a)
	var kb := _huelle(b)
	return ka.grow(0.004).intersects(ta.affine_inverse() * tb * kb) and kb.grow(0.004).intersects(tb.affine_inverse() * ta * ka)


static func _huelle(s: Shape3D) -> AABB:
	if s is BoxShape3D:
		return AABB(-s.size / 2, s.size)
	var k := AABB()
	if s is ConvexPolygonShape3D and s.points:
		k = AABB(s.points[0], Vector3.ZERO)
		for p: Vector3 in s.points:
			k = k.expand(p)
	return k


func trennen() -> void:
	if not hat_wahl() or gewaehlt.daten.teile.size() < 2:
		return
	merken()
	var b := gewaehlt
	var lage := b.global_transform
	var l: Array = b.daten.teile.duplicate(true)
	_entfernen(b)
	gewaehlt = null
	for t: Dictionary in l:
		var w := lage * Bauteil.teil_lage(t)
		Bauteil.lage_setzen(t, Transform3D())
		var n := _stellen({"teile": [t], "fest": true})
		n.hinstellen(w)
	meldung = ""
	sichern()
	geaendert.emit()


func schwerkraft(an: bool) -> void:
	if hat_wahl():
		merken()
		gewaehlt.festhalten(not an)
		sichern()
		geaendert.emit()


# ------------------------------------------------------------------ Vorlagen
func vorlage_sichern() -> void:
	if hat_wahl():
		var d := gewaehlt.als_daten()
		d.erase("lage")
		var nr := vorlagen.size() + 1
		while vorlagen.any(func(v: Dictionary) -> bool: return v.get("name") == "Prop %d" % nr):
			nr += 1
		d["name"] = str(d.name) if d.get("name") else "Prop %d" % nr
		vorlagen.append(d)
		meldung = "Als „%s“ gespeichert." % d.name
		sichern()
		geaendert.emit()


func vorlage_stellen(i: int) -> void:
	if i < 0 or i >= vorlagen.size():
		return
	var d: Dictionary = vorlagen[i]
	for t: Dictionary in d.teile:
		if t.f == "modell":
			var f := await modell_holen(t.m)
			if f:
				meldung = f
				geaendert.emit()
				return
	dazu(d, _platz())


func vorlage_weg(i: int) -> void:
	if i >= 0 and i < vorlagen.size():
		vorlagen.remove_at(i)
		sichern()
		geaendert.emit()
