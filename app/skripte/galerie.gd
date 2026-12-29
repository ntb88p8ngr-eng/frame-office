extends Node
## Modellgalerie auf Etage 44: welche 3D-Modelle es gibt, welches gerade auf der Bühne steht, und die Rückmeldung ans Büro. Autoload "Galerie".

signal geaendert                         ## Liste, Auswahl oder Darstellung
signal neues_modell(e: Dictionary)
signal bild_da(pfad: String)

const EIGENE := "Modelle"

var gewaehlt := {}                       ## {"pfad", "rel", "titel", "projekt", "projektname", "wer", "stand", "zeit", "gross"}
var modell := {}                         ## das geladene Modell zur Auswahl, siehe Modell.laden
var von_selbst := false                  ## hat sich die Bühne das Modell selbst ausgesucht? Dann darf ein neueres es ablösen
var laedt := false
var meldung := ""
var art := "echt"
var drehen := true
var gross := 1.0                         ## Faktor zur passenden Größe
var echte_groesse := false
var haupt: Node3D
var _bilder := {}
var _angaben := {}
var _wuensche: Array[Dictionary] = []
var _holt := false
var _nr := 0


func _ready() -> void:
	art = Einst.hole("modell_art")
	Team.modell_vorgelegt.connect(func(id: String, rel: String) -> void:
		for e in modelle():
			if e.projekt == id and e.rel == rel:
				neues_modell.emit(e)
		geaendert.emit())
	Team.datei_neu.connect(func(_m: Mitarbeiter, n: String) -> void:
		if Modell.ist_modell(n):
			geaendert.emit())
	Team.projekt_geaendert.connect(geaendert.emit)


## Alle Modelle: die des laufenden Projekts zuerst, dann nach Zeit, eigene Dateien aus ~/FrameOffice/Modelle am Schluss
func modelle() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for p in Projekt.alle():
		var da: Dictionary = p.get("modelle", {}) if p.get("modelle") is Dictionary else {}
		for d in Projekt.dateien(p):
			if Modell.ist_modell(d.rel):
				var i: Dictionary = da.get(d.rel, {})
				l.append({"pfad": d.pfad, "rel": d.rel, "titel": String(i.get("titel", _titel(d.rel))), "projekt": String(p.id), "projektname": String(p.get("name", "")), "wer": String(d.rel).get_slice("/", 0) if "/" in d.rel else "",
					"stand": String(i.get("stand", "datei")), "zeit": int(d.zeit), "gross": int(d.gross)})
	var o := Einst.ordner(EIGENE)
	for f in DirAccess.get_files_at(o):
		if Modell.ist_modell(f):
			l.append({"pfad": o.path_join(f), "rel": f, "titel": _titel(f), "projekt": "", "projektname": "Eigene Modelle", "wer": "", "stand": "eigen", "zeit": FileAccess.get_modified_time(o.path_join(f)), "gross": Projekt._groesse(o.path_join(f))})
	var jetzt := String(Team.projekt.get("id", ""))
	var rang := func(e: Dictionary) -> int: return (0 if e.projekt == jetzt and jetzt else 1 if e.projekt else 2) * 3 + int({"fertig": 0, "zwischen": 1}.get(e.stand, 2))
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.zeit > b.zeit if rang.call(a) == rang.call(b) else rang.call(a) < rang.call(b))
	var h := hausmodell()
	if h:
		l.append(h)
	return l


static func _titel(rel: String) -> String:
	return rel.get_file().get_basename().trim_prefix("modell-").replace("-", " ").replace("_", " ").capitalize()


## Damit die Bühne auch ohne Projekt etwas zeigt
func hausmodell() -> Dictionary:
	var von := "res://assets/hausmodell.bin"          # als .glb würde Godot die Datei umwandeln
	if not FileAccess.file_exists(von):
		return {}
	var v := OS.get_user_data_dir().path_join("knetfigur.glb")
	var g := Projekt._groesse(von)
	if Projekt._groesse(v) != g:
		var f := FileAccess.open(v, FileAccess.WRITE)
		if f == null:
			return {}
		f.store_buffer(FileAccess.get_file_as_bytes(von))
		f.close()
	return {"pfad": v, "rel": "knetfigur.glb", "titel": "Knetfigur", "projekt": "", "projektname": "Aus dem Haus", "wer": "", "stand": "haus", "zeit": 0, "gross": g}


## Eintrag zu einer Datei, auch wenn sie in keinem Projekt liegt (App Dateien)
func eintrag(pfad: String) -> Dictionary:
	for e in modelle():
		if e.pfad == pfad:
			return e
	return {"pfad": pfad, "rel": pfad.get_file(), "titel": _titel(pfad), "projekt": "", "projektname": "Eigene Modelle", "wer": "", "stand": "eigen", "zeit": 0, "gross": Projekt._groesse(pfad)} if Modell.ist_modell(pfad) and FileAccess.file_exists(pfad) else {}


static func standname(e: Dictionary) -> String:
	return {"fertig": "Fertig", "zwischen": "Zwischenstand", "eigen": "Eigenes Modell", "haus": "Beispiel"}.get(e.get("stand", ""), "Neue Datei")


func _nummer(e: Dictionary) -> String:
	return "%s@%d@%d" % [e.pfad, e.gross, e.zeit]


# ------------------------------------------------------------------ Vorschaubilder
func bild(e: Dictionary) -> Texture2D:
	var k := _nummer(e)
	if _bilder.has(k):
		return _bilder[k] if _bilder[k] is Texture2D else null
	_bilder[k] = false
	_wuensche.append(e)
	_bilder_holen()
	return null


func angaben(e: Dictionary) -> Dictionary:
	var k := _nummer(e)
	if not _angaben.has(k):
		_angaben[k] = Modell.pruefen(e.pfad)
	return _angaben[k]


func _bilder_holen() -> void:
	if _holt:
		return
	_holt = true
	while _wuensche:
		var e: Dictionary = _wuensche.pop_front()
		var a := angaben(e)
		if a.has("fehler") or int(a.dreiecke) > Modell.SCHWER * 2:
			bild_da.emit(e.pfad)
			continue
		var m := modell if gewaehlt and gewaehlt.pfad == e.pfad and modell else await Modell.laden(e.pfad)
		if not m.has("fehler"):
			_angaben[_nummer(e)]["kasten"] = m.kasten
			var t := await fotografieren(m)
			if t:
				_bilder[_nummer(e)] = t
		bild_da.emit(e.pfad)
	_holt = false


## Ein Foto des Modells in einer eigenen kleinen Welt
func fotografieren(m: Dictionary, breite := 480) -> Texture2D:
	var v := SubViewport.new()
	v.size = Vector2i(breite, breite * 3 / 4)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var p := Projektion.new()
	p.drehen = false
	v.add_child(p)
	p.zeigen(m, Vector2(1.0, 1.0), false)
	p.gedreht(-0.55)
	var h: float = (m.kasten as AABB).size.y * p.faktor
	var k := Camera3D.new()
	v.add_child(k)
	k.fov = 32
	k.near = 0.01
	k.look_at_from_position(Vector3(0, h * 0.5 + 0.55, 2.05), Vector3(0, h * 0.5, 0))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var b := v.get_texture().get_image()
	v.queue_free()
	if b == null or b.is_empty():
		return null
	b.generate_mipmaps()
	return ImageTexture.create_from_image(b)


# ------------------------------------------------------------------ Bühne
func zeigen(e: Dictionary, selbst := false) -> void:
	_nr += 1
	von_selbst = selbst
	var nr := _nr
	gewaehlt = e
	laedt = true
	meldung = ""
	gross = 1.0
	echte_groesse = false
	geaendert.emit()
	var m := await Modell.laden(e.pfad)
	if nr != _nr:
		return
	laedt = false
	if m.has("fehler"):
		modell = {}
		meldung = m.fehler
	else:
		modell = m
		(angaben(e) as Dictionary)["kasten"] = m.kasten
		if int(m.dreiecke) > Modell.SCHWER:
			meldung = "Dieses Modell hat %s Dreiecke. Auf der Brille kann es ruckeln." % Modell.zahl(m.dreiecke)
	geaendert.emit()


func vor_ort(e: Dictionary) -> void:
	zeigen(e)
	if haupt:
		haupt.spieler.reisen("galerie")


func weiter(um: int) -> void:
	var l := modelle()
	if l.is_empty():
		return
	var i := 0
	for k in l.size():
		if l[k].pfad == gewaehlt.get("pfad", ""):
			i = k + um
	zeigen(l[posmod(i, l.size())])


func setze(name_: String, wert: Variant) -> void:
	set(name_, wert)
	if name_ == "art":
		Einst.setze("modell_art", wert)
	elif name_ == "gross":
		echte_groesse = false
	geaendert.emit()


func leeren() -> void:
	_nr += 1
	gewaehlt = {}
	modell = {}
	laedt = false
	meldung = ""
	geaendert.emit()


# ------------------------------------------------------------------ Rückmeldung ans Büro
func zurueckmelden(text: String) -> String:
	if gewaehlt.is_empty() or String(gewaehlt.projekt).is_empty():
		return "Dieses Modell gehört zu keinem Projekt."
	if text.strip_edges().is_empty():
		return "Schreib kurz, was anders werden soll."
	var t := "Rückmeldung aus der Modellgalerie zum Modell „%s“ (Datei %s):\n%s" % [gewaehlt.titel, gewaehlt.rel, text.strip_edges()]
	var p := String(gewaehlt.projekt)
	if Team.ziel_stand == "laeuft" and Team.leiter:
		if p != Team.projekt.get("id", ""):
			return "Das Büro arbeitet gerade an einem anderen Projekt."
		Team.auftrag(Team.leiter.id, t)
		return ""
	Team.projekt_waehlen(p)
	return "" if Team.ziel_setzen("Überarbeite die 3D-Modelle.\n" + t) else "Die Büroleitung fehlt noch. Stell sie in der App Überwachung ein."
