class_name Gespraeche
extends RefCounted
## Gespeicherte Gespräche in einem Ordner. Ein kleines Verzeichnis hält Titel und Zeit bereit, damit die Liste nicht jede Datei lesen muss.
## Alles bleibt auf der Brille.

signal geaendert

const VERZEICHNIS := "verzeichnis.json"

var ordner := ""
var laufend := {}                           ## Kennungen, in denen gerade geantwortet wird
var _v := {}                                ## Kennung -> {"titel", "zeit", "zahl", "weg"}
static var _alle := {}


## Je Ordner gibt es eines, damit App und Tafel dieselbe Liste zeigen
static func von(o: String) -> Gespraeche:
	if not _alle.has(o):
		var g := Gespraeche.new()
		g._oeffnen(o)
		_alle[o] = g
	return _alle[o]


func _oeffnen(o: String) -> void:
	ordner = o
	DirAccess.make_dir_recursive_absolute(o)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(o.path_join(VERZEICHNIS))) if FileAccess.file_exists(o.path_join(VERZEICHNIS)) else null
	_v = d if d is Dictionary else {}
	var da := {}
	for n in DirAccess.get_files_at(o):
		if not n.ends_with(".json") or n == VERZEICHNIS:
			continue
		var id := n.trim_suffix(".json")
		da[id] = true
		if not _v.has(id):                    # aus einer älteren Version
			var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(o.path_join(n)))
			if g is Dictionary:
				_v[id] = {"titel": String(g.get("titel", "Chat")), "zeit": int(FileAccess.get_modified_time(o.path_join(n))), "zahl": (g.get("verlauf", []) as Array).size(), "weg": String(g.get("weg", "api"))}
	for id: String in _v.keys():
		if not da.has(id):
			_v.erase(id)


static func kennung() -> String:
	return "%d" % int(Time.get_unix_time_from_system() * 1000)


## d: {"zeilen": [{"art", "text"}], "verlauf", "weg", "sitzung"}
func sichern(id: String, d: Dictionary) -> void:
	var alt: Dictionary = _v.get(id, {})
	var titel: String = alt.titel if alt.get("eigen", false) else _titel(d.zeilen)
	d = d.duplicate()
	d["titel"] = titel
	_v[id] = {"titel": titel, "zeit": int(Time.get_unix_time_from_system()), "zahl": (d.zeilen as Array).filter(func(z: Dictionary) -> bool: return z.art in ["ich", "ki"]).size(), "weg": d.get("weg", "api"), "eigen": alt.get("eigen", false)}
	Ablage.schreiben(ordner.path_join(id + ".json"), d)
	_merken()


static func _titel(zeilen: Array) -> String:
	for z: Dictionary in zeilen:
		if z.art == "ich":
			var t := String(z.text).strip_edges().replace("\n", " ")
			return t if t.length() < 56 else t.left(54).rsplit(" ", true, 1)[0] + " …"
	return "Neues Gespräch"


func laden(id: String) -> Dictionary:
	Ablage.abschliessen()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ordner.path_join(id + ".json"))) if FileAccess.file_exists(ordner.path_join(id + ".json")) else null
	if not d is Dictionary:
		return {}
	if not d.has("zeilen"):                   # früher stand nur der Verlauf darin
		d["zeilen"] = zeilen_aus(d.get("verlauf", []))
	return d


static func zeilen_aus(verlauf: Array) -> Array:
	var l := []
	for m: Dictionary in verlauf:
		if m.get("content") is String:
			l.append({"art": "ich" if m.role == "user" else "ki", "text": m.content})
		elif m.get("content") is Array:
			for b: Dictionary in m.content:
				if b.get("type") == "text":
					l.append({"art": "ki" if m.role == "assistant" else "ich", "text": b.text})
	return l


func kennt(id: String) -> bool:
	return _v.has(id)


func umbenennen(id: String, t: String) -> void:
	if _v.has(id) and t.strip_edges():
		_v[id].titel = t.strip_edges().left(80)
		_v[id].eigen = true
		_merken()


## Löscht das Gespräch, auch die Mitschrift, die Claude Code davon angelegt hat
func loeschen(id: String) -> void:
	var s := String(laden(id).get("sitzung", ""))
	if RegEx.create_from_string("^[0-9a-f]{8}-[0-9a-f-]{27}$").search(s):
		var o := OS.get_environment("HOME").path_join(".claude/projects")
		for d in DirAccess.get_directories_at(o):
			if d.ends_with("-abo") and FileAccess.file_exists(o.path_join(d).path_join(s + ".jsonl")):
				DirAccess.remove_absolute(o.path_join(d).path_join(s + ".jsonl"))
	DirAccess.remove_absolute(ordner.path_join(id + ".json"))
	_v.erase(id)
	_merken()


func _merken() -> void:
	Ablage.schreiben(ordner.path_join(VERZEICHNIS), _v)
	geaendert.emit()


## Neueste zuerst: [{"id", "titel", "zeit", "zahl", "weg"}]
func liste() -> Array:
	var l := []
	for id: String in _v:
		var e: Dictionary = _v[id].duplicate()
		e["id"] = id
		l.append(e)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.zeit > b.zeit)
	return l


## Sucht in Titeln und Texten. Liefert die Liste mit dem Fundstück in "stelle".
func suchen(t: String) -> Array:
	t = t.strip_edges().to_lower()
	if t.is_empty():
		return liste()
	Ablage.abschliessen()
	return await Shell.im_hintergrund(_suche.bind(t, liste()))


func _suche(t: String, l: Array) -> Array:
	var woerter := t.split(" ", false)
	var gefunden := []
	for e: Dictionary in l:
		var titel := String(e.titel).to_lower()
		var stelle := ""
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ordner.path_join(e.id + ".json")))
		var alles := titel
		if d is Dictionary:
			for z: Dictionary in d.get("zeilen", zeilen_aus(d.get("verlauf", []))):
				var k := String(z.text).to_lower()
				alles += "\n" + k
				if stelle.is_empty() and z.art in ["ich", "ki"]:
					var i := k.find(woerter[0])
					if i >= 0:
						stelle = ("… " if i > 30 else "") + String(z.text).substr(maxi(0, i - 30), 110).replace("\n", " ")
		if Array(woerter).all(func(w: String) -> bool: return w in alles):
			e["stelle"] = stelle
			gefunden.append(e)
	return gefunden


## Wann, so wie man es sagt
static func wann(zeit: int) -> String:
	var versatz := int(Time.get_time_zone_from_system().bias) * 60
	var tag := floori((zeit + versatz) / 86400.0)
	var heute := floori((Time.get_unix_time_from_system() + versatz) / 86400.0)
	var d := Time.get_datetime_dict_from_unix_time(zeit + versatz)
	var uhr := "%d:%02d" % [d.hour, d.minute]
	if tag == heute:
		return "Heute " + uhr
	if tag == heute - 1:
		return "Gestern " + uhr
	return "%d. %s, %s" % [d.day, ChefOS.MONATE[int(d.month) - 1], uhr]


# ------------------------------------------------------------------ Liste zum Antippen
## Suche und Liste für die Tafel und die App. gewaehlt: (Kennung) -> void
func ansicht(gewaehlt: Callable, jetzt: Callable, schrift := 24) -> Control:
	var v := UI.spalte(12)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var feld := LineEdit.new()
	feld.placeholder_text = "In allen Gesprächen suchen"
	feld.add_theme_font_size_override("font_size", schrift)
	v.add_child(feld)
	var l := UI.spalte(8)
	v.add_child(UI.rolle(l))
	var lauf := [0]
	var malen := func() -> void:
		lauf[0] += 1
		var nr: int = lauf[0]
		var treffer: Array = await suchen(feld.text)
		if not is_instance_valid(l) or nr != lauf[0]:
			return
		UI.leeren(l)
		if treffer.is_empty():
			l.add_child(UI.text("Nichts gefunden." if feld.text else "Noch keine Gespräche.", schrift, 450, UI.LEISE))
		for e: Dictionary in treffer.slice(0, 80):
			l.add_child(_eintrag(e, gewaehlt, e.id == jetzt.call(), schrift))
	feld.text_changed.connect(func(_t: String) -> void: malen.call())
	var neu := func() -> void:
		if not l.find_children("*", "LineEdit", true, false).any(func(k: Node) -> bool: return k.has_meta("umbenennen")):      # wer gerade tippt, wird nicht gestört
			malen.call()
	geaendert.connect(neu)
	v.tree_exiting.connect(func() -> void: geaendert.disconnect(neu))
	malen.call()
	return v


func _eintrag(e: Dictionary, gewaehlt: Callable, an: bool, schrift: int) -> Control:
	var z := UI.zeile(8)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.text = "%s\n%s" % [e.titel, "Antwortet gerade …" if laufend.has(e.id) else e.stelle if e.get("stelle", "") else wann(int(e.zeit))]
	b.add_theme_font_size_override("font_size", schrift)
	b.custom_minimum_size.y = schrift * 3.2
	b.add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.35) if an else UI.KARTE_HELL, 20, 18))
	b.add_theme_stylebox_override("hover", UI.box(Color(UI.AKZENT, 0.45) if an else UI.KARTE_HELL.lightened(0.08), 20, 18))
	b.add_theme_stylebox_override("pressed", UI.box(Color(UI.AKZENT, 0.55), 20, 18))
	b.pressed.connect(func() -> void: gewaehlt.call(e.id))
	z.add_child(b)
	var u := UI.knopf("", func() -> void: _umbenennen_feld(z, e, schrift), false, schrift)
	u.icon = load("res://icons/z_stift.svg")
	u.add_theme_constant_override("icon_max_width", int(schrift * 1.5))
	u.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in ["normal", "hover", "pressed"]:
		u.add_theme_stylebox_override(s, UI.box(Color(1, 1, 1, {"normal": 0.0, "hover": 0.1, "pressed": 0.2}[s]), 20, 10))
	u.custom_minimum_size = Vector2(schrift * 2.4, 0)
	z.add_child(u)
	var w := UI.knopf("", Callable(), false, schrift)
	w.icon = load("res://icons/z_loeschen.svg")
	w.add_theme_constant_override("icon_max_width", int(schrift * 1.5))
	w.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in ["normal", "hover", "pressed"]:
		w.add_theme_stylebox_override(s, UI.box(Color(1, 1, 1, {"normal": 0.0, "hover": 0.1, "pressed": 0.2}[s]), 20, 10))
	w.custom_minimum_size = Vector2(schrift * 2.8, 0)
	w.pressed.connect(func() -> void:
		if w.text.is_empty():                  # erst beim zweiten Tippen
			w.icon = null
			w.text = "Löschen?"
			w.add_theme_color_override("font_color", UI.ROT)
			await w.get_tree().create_timer(4.0).timeout
			if is_instance_valid(w):
				w.text = ""
				w.icon = load("res://icons/z_loeschen.svg")
		else:
			loeschen(e.id))
	z.add_child(w)
	return z


## Macht aus der Zeile ein Feld für den neuen Titel. Eingabe oder Haken übernimmt, das Kreuz lässt alles, wie es war.
func _umbenennen_feld(z: Control, e: Dictionary, schrift: int) -> void:
	UI.leeren(z)
	var f := LineEdit.new()
	f.text = e.titel
	f.max_length = 80
	f.set_meta("umbenennen", true)
	f.select_all_on_focus = true
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.custom_minimum_size.y = schrift * 3.2
	f.add_theme_font_size_override("font_size", schrift)
	z.add_child(f)
	var fertig := func(_t := "") -> void:
		f.remove_meta("umbenennen")
		if f.text.strip_edges():
			umbenennen(e.id, f.text)
		else:
			geaendert.emit()
	f.text_submitted.connect(fertig)
	z.add_child(UI.symbol("haken", fertig, int(schrift * 2.6)))
	z.add_child(UI.symbol("zu", func() -> void:
		f.remove_meta("umbenennen")
		geaendert.emit(), int(schrift * 2.6)))
	f.grab_focus()
