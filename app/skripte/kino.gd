extends Node
## Das Kino auf Etage 44: welche Filme es gibt, welcher gerade läuft, und die Rückmeldung ans Büro. Autoload "Kino".
## Es läuft immer nur ein Film. Leinwand und App zeigen denselben, wer hinausgeht, hält ihn an.

signal geaendert                         ## Auswahl oder Liste
signal neuer_film(e: Dictionary)

const EIGENE := "Filme"
const VORFILM := "res://assets/vorfilm.webm"

var film: Film
var gewaehlt := {}                       ## {"pfad", "rel", "titel", "projekt", "projektname", "wer", "stand", "zeit", "gross"}
var haupt: Node3D
var flaechen: Array[FilmFlaeche] = []    ## alle Flächen, die den Film zeigen können
var _bilder := {}                        ## Pfad@Zeit -> ImageTexture oder false
var _angaben := {}
var _wuensche: Array[Dictionary] = []
var _holt := false
var _ohne_zuschauer := 0.0
var _seit := 0.0


func _ready() -> void:
	film = Film.new()
	film.lautstaerke = Einst.hole("kino_ton")
	add_child(film)
	Team.film_vorgelegt.connect(func(id: String, rel: String) -> void:
		for e in filme():
			if e.projekt == id and e.rel == rel:
				neuer_film.emit(e)
		geaendert.emit())
	Team.datei_neu.connect(func(_m: Mitarbeiter, n: String) -> void:
		if Film.ist_film(n):
			geaendert.emit())
	Team.projekt_geaendert.connect(geaendert.emit)
	film.geaendert.connect(_wach)


func _exit_tree() -> void:
	film.schliessen()


# ------------------------------------------------------------------ Was es gibt
## Alle Filme: fertige zuerst, dann Zwischenstände, dann einzelne Szenen, dann eigene Dateien aus ~/FrameOffice/Filme
func filme() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for p in Projekt.alle():
		var da: Dictionary = p.get("filme", {}) if p.get("filme") is Dictionary else {}
		for d in Projekt.dateien(p):
			if not Film.ist_film(d.rel):
				continue
			var i: Dictionary = da.get(d.rel, {})
			var n := String(d.rel).get_file().get_basename()
			l.append({"pfad": d.pfad, "rel": d.rel, "titel": String(i.get("titel", n.replace("-", " ").replace("_", " ").capitalize())), "projekt": String(p.id), "projektname": String(p.get("name", "")),
				"wer": String(d.rel).get_slice("/", 0) if "/" in d.rel else "", "stand": String(i.get("stand", "szene")), "zeit": int(i.get("zeit", d.zeit)), "gross": int(d.gross)})
	var o := Einst.ordner(EIGENE)
	for f in DirAccess.get_files_at(o):
		if Film.ist_film(f):
			l.append({"pfad": o.path_join(f), "rel": f, "titel": f.get_basename(), "projekt": "", "projektname": "Eigene Filme", "wer": "", "stand": "eigen", "zeit": FileAccess.get_modified_time(o.path_join(f)), "gross": Projekt._groesse(o.path_join(f))})
	var rang := {"fertig": 0, "zwischen": 1, "szene": 2, "eigen": 3}
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.zeit > b.zeit if a.stand == b.stand else rang.get(a.stand, 2) < rang.get(b.stand, 2))
	var v := vorfilm()
	if v:
		l.append(v)
	return l


## Ein kleiner eigener Film, damit die Leinwand auch ohne Projekt etwas zeigen kann
func vorfilm() -> Dictionary:
	if not FileAccess.file_exists(VORFILM):
		return {}
	var v := OS.get_user_data_dir().path_join("vorfilm.webm")
	var g := Projekt._groesse(VORFILM)
	if Projekt._groesse(v) != g:
		var f := FileAccess.open(v, FileAccess.WRITE)
		if f == null:
			return {}
		f.store_buffer(FileAccess.get_file_as_bytes(VORFILM))
		f.close()
	return {"pfad": v, "rel": "vorfilm.webm", "titel": "Film ab!", "projekt": "", "projektname": "Vorfilm des Hauses", "wer": "", "stand": "haus", "zeit": 0, "gross": g}


## Eintrag zu einer Datei, auch wenn sie in keinem Projekt liegt (App Dateien)
func eintrag(pfad: String) -> Dictionary:
	for e in filme():
		if e.pfad == pfad:
			return e
	return {"pfad": pfad, "rel": pfad.get_file(), "titel": pfad.get_file().get_basename(), "projekt": "", "projektname": "Eigene Filme", "wer": "", "stand": "eigen", "zeit": 0, "gross": Projekt._groesse(pfad)} if Film.ist_film(pfad) and FileAccess.file_exists(pfad) else {}


static func standname(e: Dictionary) -> String:
	return {"fertig": "Fertige Fassung", "zwischen": "Zwischenstand", "szene": "Einzelne Datei", "eigen": "Eigener Film", "haus": "Vorfilm"}.get(e.get("stand", ""), "Film")


## Standbild und Länge kommen nach und nach; bis dahin null. Wenn eins da ist, meldet sich geaendert_bild.
signal bild_da(pfad: String)


func _nummer(e: Dictionary) -> String:
	return "%s@%d" % [e.pfad, e.gross]


func bild(e: Dictionary) -> Texture2D:
	var k := _nummer(e)
	if _bilder.has(k):
		return _bilder[k] if _bilder[k] is Texture2D else null
	_bilder[k] = false
	_wuensche.append(e)
	_bilder_holen()
	return null


func laenge(e: Dictionary) -> float:
	return float((_angaben.get(_nummer(e), {}) as Dictionary).get("dauer", 0.0))


func _bilder_holen() -> void:
	if _holt:
		return
	_holt = true
	while _wuensche:
		var e: Dictionary = _wuensche.pop_front()
		var a := await Film.angaben(e.pfad)
		if a:
			_angaben[_nummer(e)] = a
			var b := await Film.standbild(e.pfad, a.dauer * 0.42, 720)
			if b:
				b.generate_mipmaps()
				_bilder[_nummer(e)] = ImageTexture.create_from_image(b)
		bild_da.emit(e.pfad)
	_holt = false


# ------------------------------------------------------------------ Vorführen
func zeigen(e: Dictionary, los := true) -> bool:
	gewaehlt = e
	Einst.setze("kino_letzter", e.pfad)
	geaendert.emit()
	_ohne_zuschauer = 0.0
	if not await film.oeffnen(e.pfad):
		return false
	if los and gewaehlt == e:
		film.spielen()
	return true


## Im Saal ansehen: auf den besten Platz setzen, dann geht das Licht aus und der Film beginnt
func im_saal(e: Dictionary) -> void:
	if haupt == null:
		zeigen(e)
		return
	if not await zeigen(e, false):
		return
	haupt.spieler.reisen("kino")
	await get_tree().create_timer(2.6).timeout
	if gewaehlt == e and film.zustand == "pause" and film.stelle() < 0.1:
		film.spielen()


func beenden() -> void:
	film.schliessen()
	gewaehlt = {}
	geaendert.emit()


func lautstaerke(w: float) -> void:
	film.lautstaerke = w
	Einst.setze("kino_ton", w)


## Hier läuft gerade der Film: Die anderen Monitore halten sich zurück
func schirm() -> Schirm:
	if film and film.laeuft():
		for f in flaechen:
			if is_instance_valid(f) and f.is_visible_in_tree() and f.schirm() and f.schirm().is_visible_in_tree():
				return f.schirm()
	return null


func _wach() -> void:
	for f in flaechen:
		if is_instance_valid(f) and f.schirm():
			f.schirm().wecken(300)


func _process(dt: float) -> void:
	_seit += dt
	if _seit < 0.2 or not film.offen():
		return
	var t := _seit
	_seit = 0.0
	# Der Ton gehört an den Ort: im Saal und vor der App voll, im Foyer gedämpft, sonst nichts
	var raum := Welt.raum_bei(haupt.spieler.kamera.global_position) if haupt else "kino"
	var soll := 0.0
	for f in flaechen:
		if not is_instance_valid(f) or not f.is_visible_in_tree() or f.schirm() == null:
			continue
		if not f.saal:
			soll = maxf(soll, 1.0 if f.schirm().is_visible_in_tree() else 0.0)
		else:
			soll = maxf(soll, {"kino": 1.0, "filmfoyer": 0.22, "atelier": 0.05}.get(raum, 0.0))
	film.raumanteil = move_toward(film.raumanteil, soll, t * 2.5)
	_ohne_zuschauer = 0.0 if soll > 0.1 else _ohne_zuschauer + t
	if film.laeuft() and _ohne_zuschauer > 1.5:
		film.pause()


# ------------------------------------------------------------------ Rückmeldung ans Büro
## Wie im Testraum: Läuft das Projekt, geht sie an die Büroleitung, sonst wird ein neues Ziel für dasselbe Projekt daraus. Rückgabe: Fehler oder "".
func zurueckmelden(text: String) -> String:
	if gewaehlt.is_empty() or String(gewaehlt.projekt).is_empty():
		return "Dieser Film gehört zu keinem Projekt."
	if text.strip_edges().is_empty():
		return "Schreib kurz, was anders werden soll."
	var t := "Rückmeldung aus dem Kino zum Film „%s“ (%s, Datei %s)%s:\n%s" % [gewaehlt.titel, standname(gewaehlt), gewaehlt.rel, " bei %s" % UI.zeit(film.stelle()) if film.offen() and film.zustand != "ende" and film.stelle() > 0.5 else "", text.strip_edges()]
	var p := String(gewaehlt.projekt)
	if Team.ziel_stand == "laeuft" and Team.leiter:
		if p != Team.projekt.get("id", ""):
			return "Das Büro arbeitet gerade an einem anderen Projekt."
		Team.auftrag(Team.leiter.id, t)
		return ""
	Team.projekt_waehlen(p)
	return "" if Team.ziel_setzen("Überarbeite den Film.\n" + t) else "Die Büroleitung fehlt noch. Stell sie in der App Überwachung ein."
