class_name Belegschaft
extends Node3D
## Die sichtbaren Kolleginnen und Kollegen: kommen mit dem Aufzug, gehen an ihren Platz, arbeiten,
## melden sich, holen Kaffee, kommen mit offenen Fragen ins Chefbüro.

signal angesprochen(m: Mitarbeiter, figur: Figur)
signal ziele_geaendert

const BESUCH: Array[Vector3] = [Vector3(-0.95, 0, -2.05), Vector3(0.35, 0, -2.0), Vector3(1.1, 0, -0.9), Vector3(-0.3, 0, 1.75)]
const PAUSENORTE := {"42": [Vector2(11.95, -11.45), Vector2(8.2, -11.5), Vector2(6.3, -14.6), Vector2(11.8, -14.6), Vector2(7.1, 0.4), Vector2(12.9, 18.6), Vector2(3.3, 9.9)],
	"44": [Vector2(6.35, 116.3), Vector2(7.6, 122.9), Vector2(0.6, 105.3), Vector2(-0.2, 109.6), Vector2(1.2, 112.6), Vector2(10.6, 106.0)]}
const HALTUNG := {"bereit": "warten", "denkt": "denken", "arbeitet": "tippen", "wartet": "warten", "frage": "frage", "pause": "schlafen", "fehler": "denken", "kommt": "stehen"}

class Person:
	var m: Mitarbeiter
	var figur: Figur
	var ziel: FigurZiel
	var schild: Label3D
	var unter: Label3D
	var sitzplatz: Transform3D
	var wo := "platz"               ## platz, unterwegs, pause, besuch, buehne, treff, geht
	var plan := 0                   ## zählt hoch, damit alte Wege nichts mehr auslösen
	var pausiert := 0.0
	var raum := ""
	var sass := false               ## stand gerade von einem Stuhl auf

var leute := {}                     ## Mitarbeiter-id -> Person
var _welt: Welt
var _spieler: Spieler
var _aufzug := 0
var _tuer_bis: Array[int] = [0, 0, 0, 0, 0, 0]
var _tuer_offen: Array[bool] = [false, false, false, false, false, false]
var _film := false                  ## arbeitet das Team gerade im Animationsstudio?
var _besucher: Array = []
var _im_treff := false


func _init(w: Welt = null, s: Spieler = null) -> void:
	_welt = w
	_spieler = s


func _ready() -> void:
	Team.eingestellt.connect(func(m: Mitarbeiter) -> void: _kommen(m))
	Team.entlassen.connect(_gehen)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "figur_team":
			for id: Variant in leute:
				(leute[id] as Person).figur.setze_modell(Einst.hole("figur_team")))
	Team.geaendert.connect(_auffrischen)
	Team.frage_beantwortet.connect(_zurueck_vom_besuch)
	Team.frage_verschoben.connect(_zurueck_vom_besuch)
	Sprache.ort = func(wer: Object) -> Variant: return figur((wer as Mitarbeiter).id) if wer is Mitarbeiter else null
	Sprache.spricht.connect(func(wer: Object, an: bool) -> void:
		if wer is Mitarbeiter and leute.has((wer as Mitarbeiter).id):
			var p: Person = leute[(wer as Mitarbeiter).id]
			if an and not p.figur.geht():
				p.figur.haltung = "reden"
			elif not an:
				_auffrischen(p.m)
				if p.wo == "besuch":
					p.figur.haltung = "warten")
	Team.kommt_ins_buero.connect(besuchen)
	_film = Team.im_studio()
	Team.projekt_geaendert.connect(_umzug)
	_welt.licht_geaendert.connect(func(_r: String) -> void:
		for p: Person in leute.values():
			p.raum = "")
	# Wer schon angestellt ist, trifft nacheinander ein
	var i := 0
	for m in Team.alle():
		get_tree().create_timer(1.5 + i * 2.2).timeout.connect(func() -> void:
			if m in Team.alle():
				_kommen(m))
		i += 1


func ziele() -> Array[Schirm]:
	var l: Array[Schirm] = []
	for p: Person in leute.values():
		l.append(p.ziel)
	return l


func figur(id: Variant) -> Figur:
	return leute[id].figur if leute.has(id) else null


## Sitzplatz: etwas vor dem Stuhl, damit die Hände die Tastatur erreichen
func _platz(nr: int) -> Transform3D:
	if nr < 8 and _film:
		return _welt.lage("atelier_platz%d" % nr).translated_local(Vector3(0, 0, 0.22))
	var t := _welt.lage("platz_leiter") if nr >= 8 else _welt.lage("platz%d" % (nr % 4), "team_ost" if nr >= 4 else "")
	return t.translated_local(Vector3(0, 0, 0.22 if nr < 8 else 0.18))


func _kommen(m: Mitarbeiter) -> void:
	if leute.has(m.id):
		return
	var p := Person.new()
	p.m = m
	var z: String = "z_krawatte" if m.platz >= 8 else ["z_kopfhoerer", "z_muetze", "z_brille", "z_barett", ""][hash(m.name) % 5]
	p.figur = Figur.new(m.farbe, z, Einst.hole("figur_team"), hash(m.id) & 0xffff)
	add_child(p.figur)
	p.ziel = FigurZiel.new(p.figur)
	p.figur.add_child(p.ziel)
	p.ziel.gewaehlt.connect(func() -> void: angesprochen.emit(m, p.figur))
	p.schild = _schild(p.figur, 74, 0.00125, 0.0)
	p.unter = _schild(p.figur, 40, 0.00125, -0.085)
	p.sitzplatz = _platz(m.platz)
	leute[m.id] = p
	var i := _kabine(Grundriss.etage_bei(p.sitzplatz.origin.z))
	var a := _kabinenort(i)
	p.figur.transform = a
	p.figur.set_process(false)
	ziele_geaendert.emit()
	_auffrischen(m)
	_beleuchten(p)
	_tuer(i, 3.2)
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(p.figur):
		p.figur.set_process(true)
		if p.wo == "geht":
			return                          # gleich wieder entlassen
		_an_den_platz(p, PackedVector2Array([Vector2(a.origin.x, a.origin.z), Vector2(8.7, a.origin.z)]))


func _schild(f: Figur, groesse: int, pixel: float, tiefer: float) -> Label3D:
	var l := Label3D.new()
	l.font = UI.schrift(720 if groesse > 50 else 520)
	l.font_size = groesse
	l.pixel_size = pixel
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.75)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.shaded = false
	l.set_meta("tiefer", tiefer)
	f.add_child(l)
	return l


## Aufzugkabine auf dieser Etage: 0 und 1 auf 42, 2 und 3 auf 43, 4 und 5 auf 44. Immer abwechselnd.
func _kabine(etage: String) -> int:
	_aufzug = 1 - _aufzug
	return (int(etage) - 42) * 2 + _aufzug


func _kabinenort(i: int) -> Transform3D:
	@warning_ignore("integer_division")
	return _welt.lage(["aufzug%d", "aufzug43_%d", "aufzug44_%d"][i / 2] % (i % 2))


func _tuer(i: int, dauer: float) -> void:
	_tuer_bis[i] = maxi(_tuer_bis[i], Time.get_ticks_msec() + int(dauer * 1000))
	if not _tuer_offen[i]:
		_tuer_offen[i] = true
		_welt.aufzug(i, true)


# ------------------------------------------------------------------ Wege
func _losgehen(p: Person, nach: Vector2, vorweg := PackedVector2Array(), danach := Callable()) -> void:
	p.plan += 1
	var nr := p.plan
	p.sass = p.figur.sitzt
	p.figur.sitzt = false
	p.figur.blickziel = null
	p.figur.haltung = "stehen"
	var ab := Vector2(p.figur.position.x, p.figur.position.z)
	var hier := Grundriss.etage_bei(ab.y)
	if Grundriss.etage_bei(nach.y) != hier:
		_fahren(p, nr, hier, nach, vorweg, danach)
		return
	var z := Grundriss.zimmer(ab)
	if vorweg.is_empty() and z.begins_with("aufzug"):      # wurde in der Kabine umgeplant
		_tuer(int(z.trim_prefix("aufzug")), 3.4)
		vorweg = PackedVector2Array([ab, Vector2(8.7, ab.y)])
	var weg := vorweg.duplicate()
	if vorweg.is_empty() and p.sass:
		var hinter := p.figur.transform.translated_local(Vector3(0.55, 0, -0.35)).origin
		var frei := Grundriss.freie_stelle(Vector2(hinter.x, hinter.z), 0.9, 0.24)
		if frei != Vector2.INF:
			weg.append(frei)
	weg.append_array(Grundriss.weg(weg[-1] if weg.size() else ab, nach))
	p.figur.gehe(weg)
	await p.figur.angekommen
	if is_instance_valid(p.figur) and p.plan == nr and danach.is_valid():
		danach.call()


## Auf eine andere Etage: zum Aufzug gehen, einsteigen, Tür zu, oben oder unten aussteigen und dort weitergehen
func _fahren(p: Person, nr: int, hier: String, nach: Vector2, vorweg: PackedVector2Array, danach: Callable) -> void:
	var i := _kabine(hier)
	var a := _kabinenort(i)
	var los := func() -> bool: return is_instance_valid(p.figur) and p.plan == nr
	var ab := Vector2(p.figur.position.x, p.figur.position.z)
	if not Grundriss.zimmer(ab).begins_with("aufzug"):
		var davor := Vector2(8.7, a.origin.z)
		var weg := vorweg.duplicate()
		if vorweg.is_empty() and p.sass:
			var hinter := p.figur.transform.translated_local(Vector3(0.55, 0, -0.35)).origin
			var frei := Grundriss.freie_stelle(Vector2(hinter.x, hinter.z), 0.9, 0.24)
			if frei != Vector2.INF:
				weg.append(frei)
		weg.append_array(Grundriss.weg(weg[-1] if weg.size() else ab, davor))
		p.figur.gehe(weg)
		await p.figur.angekommen
		if not los.call():
			return
		_tuer(i, 4.2)
		await get_tree().create_timer(1.0).timeout
		if not los.call():
			return
		p.figur.gehe(PackedVector2Array([Vector2(a.origin.x, a.origin.z)]))
		await p.figur.angekommen
	else:
		i = int(Grundriss.zimmer(ab).trim_prefix("aufzug"))
	await get_tree().create_timer(3.4).timeout
	if not los.call():
		return
	var j := (int(Grundriss.etage_bei(nach.y)) - 42) * 2 + i % 2
	var b := _kabinenort(j)
	p.figur.transform = b
	_beleuchten(p)
	_tuer(j, 3.4)
	await get_tree().create_timer(1.0).timeout
	if los.call():
		_losgehen(p, nach, PackedVector2Array([Vector2(b.origin.x, b.origin.z), Vector2(8.7, b.origin.z)]), danach)


## Das Projekt hat gewechselt: Bei Filmen und 3D-Modellen zieht das Team ins Studio, bei Spielen zurück in die Teamräume. Einer nach dem anderen.
func _umzug() -> void:
	if Team.im_studio() == _film:
		return
	_film = Team.im_studio()
	var i := 0
	for p: Person in leute.values():
		if p.m.platz >= 8:
			continue
		p.sitzplatz = _platz(p.m.platz)
		if p.wo in ["geht", "besuch", "treff", "buehne"]:
			continue                                          # die kommen danach von selbst an den neuen Platz
		get_tree().create_timer(0.4 + i * 1.7).timeout.connect(func() -> void:
			if is_instance_valid(p.figur) and p.wo not in ["geht", "besuch", "treff", "buehne"]:
				_an_den_platz(p))
		i += 1


func _an_den_platz(p: Person, vorweg := PackedVector2Array()) -> void:
	p.wo = "unterwegs"
	_hinsetzen_bei(p, p.sitzplatz, "platz", vorweg)


func _hinsetzen_bei(p: Person, s: Transform3D, wo: String, vorweg := PackedVector2Array()) -> void:
	var neben := s.translated_local(Vector3(0.60, 0, -0.30)).origin
	var frei := Grundriss.freie_stelle(Vector2(neben.x, neben.z), 0.9, 0.24)
	if frei == Vector2.INF:
		frei = Vector2(neben.x, neben.z)
	_losgehen(p, frei, vorweg, func() -> void:
		var nr := p.plan
		var tw := p.figur.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		tw.tween_property(p.figur, "position", s.origin, 0.8)
		tw.tween_property(p.figur, "rotation:y", p.figur.rotation.y + wrapf(s.basis.get_euler().y - p.figur.rotation.y, -PI, PI), 0.7)
		get_tree().create_timer(0.25).timeout.connect(func() -> void:
			if is_instance_valid(p.figur) and p.plan == nr:
				p.figur.sitzt = true
				p.wo = wo
				_auffrischen(p.m)))


func _gehen(m: Mitarbeiter) -> void:
	if not leute.has(m.id):
		return
	var p: Person = leute[m.id]
	p.wo = "geht"
	_besucher.erase(m.id)
	var i := _kabine(Grundriss.etage_bei(p.figur.position.z))
	var a := _kabinenort(i)
	_losgehen(p, Vector2(8.7, a.origin.z), PackedVector2Array(), func() -> void:
		_tuer(i, 5.0)
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(p.figur):
			return
		p.figur.gehe(PackedVector2Array([Vector2(a.origin.x, a.origin.z)]))
		await p.figur.angekommen
		await get_tree().create_timer(2.6).timeout
		leute.erase(m.id)
		ziele_geaendert.emit()
		if is_instance_valid(p.figur):
			p.figur.queue_free())


## Lange unbeantwortete Frage: persönlich vorbeikommen
func besuchen(m: Mitarbeiter) -> void:
	if not leute.has(m.id) or m.id in _besucher:
		return
	var p: Person = leute[m.id]
	_besucher.append(m.id)
	p.wo = "unterwegs"
	var o := BESUCH[(_besucher.size() - 1) % BESUCH.size()]
	_losgehen(p, Vector2(o.x, o.z), PackedVector2Array(), func() -> void:
		p.wo = "besuch"
		p.figur.haltung = "winken"
		if m.frage and Einst.hole("stimme_agents"):
			Sprache.vorlesen("Chef, hast du kurz Zeit? " + String(m.frage.text), m.stimme, m)
		await get_tree().create_timer(2.5).timeout
		if is_instance_valid(p.figur) and p.wo == "besuch":
			p.figur.haltung = "reden"
			angesprochen.emit(m, p.figur)
			await get_tree().create_timer(6.0).timeout
			if is_instance_valid(p.figur) and p.wo == "besuch":
				p.figur.haltung = "warten")


func _zurueck_vom_besuch(m: Mitarbeiter) -> void:
	if m.id in _besucher:
		_besucher.erase(m.id)
		if leute.has(m.id):
			_an_den_platz(leute[m.id])


## Alle an den Besprechungstisch oder zurück an die Arbeit
func besprechung(an: bool) -> void:
	_im_treff = an
	var i := 0
	for p: Person in leute.values():
		if p.wo in ["geht", "besuch"]:
			continue
		if an:
			p.wo = "unterwegs"
			_hinsetzen_bei(p, _welt.lage("treff%d" % [3, 7, 2, 6, 1, 5, 0, 4][i % 8]).translated_local(Vector3(0, 0, 0.12)), "treff")
			i += 1
		else:
			_an_den_platz(p)


## Jemand trägt im Archiv vor
func auf_die_buehne(m: Mitarbeiter) -> void:
	if not leute.has(m.id):
		return
	var p: Person = leute[m.id]
	var t := _welt.lage("buehne")
	p.wo = "unterwegs"
	_losgehen(p, Vector2(t.origin.x - 0.2, t.origin.z - 1.0), PackedVector2Array(), func() -> void:
		var tw := p.figur.create_tween().set_parallel()
		tw.tween_property(p.figur, "position", t.origin, 0.9)
		tw.tween_property(p.figur, "rotation:y", p.figur.rotation.y + wrapf(t.basis.get_euler().y - p.figur.rotation.y, -PI, PI), 0.9)
		p.wo = "buehne"
		p.figur.haltung = "reden")


var _am_pult: Mitarbeiter


## Wer im Archiv vorträgt; null: niemand mehr
func redner(m: Mitarbeiter) -> void:
	if _am_pult and _am_pult != m:
		von_der_buehne(_am_pult)
	_am_pult = m
	if m:
		auf_die_buehne(m)


func von_der_buehne(m: Mitarbeiter) -> void:
	if leute.has(m.id) and leute[m.id].wo in ["buehne", "unterwegs"]:
		leute[m.id].figur.position.y = 0
		_an_den_platz(leute[m.id])


# ------------------------------------------------------------------ Laufender Betrieb
func _auffrischen(m: Mitarbeiter) -> void:
	if not leute.has(m.id):
		return
	var p: Person = leute[m.id]
	p.schild.text = m.programm
	p.schild.modulate = m.farbe.lerp(Color.WHITE, 0.45)
	p.unter.text = "%s · %s\n%s" % [m.name, m.rolle, String(m.taetigkeit).left(44)]
	if p.wo in ["platz", "treff"]:
		p.figur.haltung = HALTUNG.get(m.zustand, "warten") if p.wo == "platz" else "warten"
	elif p.wo == "pause" and m.zustand not in ["bereit", "pause"]:
		_an_den_platz(p)                     # Arbeit ruft


func _beleuchten(p: Person) -> void:
	var r := Welt.raum_bei(p.figur.position)
	if r != p.raum:
		p.raum = r
		p.figur.beleuchten(_welt.raumlicht(r))


func _process(dt: float) -> void:
	var jetzt := Time.get_ticks_msec()
	for i in 6:
		if _tuer_offen[i] and jetzt > _tuer_bis[i]:
			_tuer_offen[i] = false
			_welt.aufzug(i, false)
	var kamera := _spieler.kamera.global_position
	for p: Person in leute.values():
		_beleuchten(p)
		p.figur.visible = _welt.zeigt(p.raum)
		if not p.figur.visible:
			continue
		var d := kamera.distance_to(p.figur.global_position)
		var h := (1.42 if p.figur.sitzt else 1.84) + clampf(d * 0.012, 0.0, 0.12)
		var gr := clampf(d / 3.0, 0.75, 2.2)
		for l: Label3D in [p.schild, p.unter]:
			l.position.y = h + 0.12 * gr + float(l.get_meta("tiefer")) * gr
			l.scale = Vector3.ONE * gr
			l.visible = d < 16.0 and (l == p.schild or d < 7.0)
		# Wer angesehen wird oder jemanden vor sich hat, schaut hoch
		if not p.figur.geht() and p.wo != "platz":
			p.figur.blickziel = kamera if d < 5.0 else null
		elif p.wo == "platz":
			p.figur.blickziel = kamera if d < 2.2 and p.m.zustand in ["bereit", "frage", "wartet"] else null
	# Kleine Pausen: wer nichts zu tun hat, holt sich einen Kaffee
	for p: Person in leute.values():
		if p.wo == "platz" and p.m.zustand in ["bereit", "pause"] and not _im_treff:
			p.pausiert += dt
			if p.pausiert > 100.0:
				p.pausiert = randf() * 70.0
				p.wo = "unterwegs"
				_losgehen(p, (PAUSENORTE.get(Grundriss.etage_bei(p.figur.position.z), PAUSENORTE["42"]) as Array).pick_random(), PackedVector2Array(), func() -> void:
					p.wo = "pause"
					p.figur.haltung = "warten"
					await get_tree().create_timer(randf_range(15, 40)).timeout
					if is_instance_valid(p.figur) and p.wo == "pause":
						_an_den_platz(p))
