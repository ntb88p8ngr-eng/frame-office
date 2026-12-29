class_name Ankunft
extends RefCounted
## Sortiert ein, was vom Handy kommt: Bilder zu den Fotos, 3D-Modelle in die Galerie, Filme ins Kino, Musik zur Musik, alles andere in den
## Ordner „Empfangen“. Entschieden wird nach dem Inhalt, nicht nur nach dem Namen. Gestartet oder ausführbar gemacht wird nichts.

const TON := ["mp3", "ogg", "wav"]
const NAMEN := {"bild": ["ein Bild", "%d Bilder"], "modell": ["ein 3D-Modell", "%d 3D-Modelle"], "film": ["ein Film", "%d Filme"], "musik": ["ein Musikstück", "%d Musikstücke"], "datei": ["eine Datei", "%d Dateien"]}
const APPS := {"bild": "fotos", "modell": "modelle", "film": "kino", "musik": "musik", "datei": "dateien"}
const ORTE := {"bild": "Fotos", "modell": "Modelle", "film": "Kino", "musik": "Musik", "datei": "Empfangen"}


static func eingang() -> String:
	return Einst.ordner("Empfangen")


## Verschiebt eine fertig geladene Datei an ihren Platz. {"pfad", "art", "name", "text"}, text ist leer oder ein Hinweis
static func ablegen(tmp: String, name_: String) -> Dictionary:
	var e: Dictionary = await Shell.im_hintergrund(_ablegen.bind(tmp, name_))
	if e.art == "film" and (await Film.angaben(e.pfad)).is_empty():
		e.pfad = _hin(e.pfad, "Empfangen", e.name)
		e.art = "datei"
		e.text = "Dieses Video kann das Kino nicht abspielen, meist ist es HEVC. Auf dem iPhone hilft Einstellungen, Kamera, Formate, „Maximale Kompatibilität“."
	if e.art == "film":
		Kino.geaendert.emit()
	elif e.art == "modell":
		Galerie.geaendert.emit()
	return e


static func _ablegen(tmp: String, name_: String) -> Dictionary:
	var n := sauber(name_)
	var x := n.get_extension().to_lower()
	var f := FileAccess.open(tmp, FileAccess.READ)
	var kopf := f.get_buffer(262144) if f else PackedByteArray()
	f = null
	var bild := Projekt.bildart(kopf)
	if bild:
		_aufrecht(tmp, bild, kopf)
		return {"pfad": _hin(tmp, "Bilder", n.get_basename() + "." + bild), "art": "bild", "name": n, "text": ""}
	if Modell.ist_modell(n) or x in Umwandeln.ENDUNGEN:
		var glb := tmp if Modell.ist_modell(n) else tmp + ".glb"
		var fehler := "" if glb == tmp else Umwandeln.nach_glb(tmp, x, glb)
		if fehler.is_empty():
			fehler = Modell.pruefen(glb).get("fehler", "")
		if fehler.is_empty():
			var p := _hin(glb, "Modelle", n.get_basename() + ".glb")
			if glb != tmp:
				_hin(tmp, "Empfangen", n)
			return {"pfad": p, "art": "modell", "name": n, "text": "" if glb == tmp else "In GLB umgewandelt. Das Original liegt im Ordner „Empfangen“."}
		if glb != tmp and FileAccess.file_exists(glb):
			DirAccess.remove_absolute(glb)
		return {"pfad": _hin(tmp, "Empfangen", n), "art": "datei", "name": n, "text": "" if fehler == Umwandeln.KEINS else "Als 3D-Modell zeigen geht nicht: " + fehler}
	if Film.ist_film(n):
		return {"pfad": _hin(tmp, "Filme", n), "art": "film", "name": n, "text": ""}
	if x in TON:
		return {"pfad": _hin(tmp, "Musik", n), "art": "musik", "name": n, "text": ""}
	return {"pfad": _hin(tmp, "Empfangen", n), "art": "datei", "name": n, "text": ""}


## Ein Dateiname ohne Pfad, Steuerzeichen und versteckenden Punkt am Anfang
static func sauber(name_: String) -> String:
	var n := name_.replace("\\", "/").get_file()
	n = RegEx.create_from_string("[^\\p{L}\\p{M}\\p{N} ._()+&,=@#'-]").sub(n, "_", true).strip_edges()
	while n.begins_with("."):
		n = n.substr(1)
	var x := n.get_extension().left(12)
	n = n.get_basename().left(100).rstrip(". ")
	return (n if n.lstrip("_ ") else "Datei") + ("." + x if x else "")


## Verschiebt, ohne je etwas zu überschreiben
static func _hin(von: String, ordner: String, n: String) -> String:
	var o := Einst.ordner(ordner)
	var p := o.path_join(n)
	var i := 2
	while FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p):
		p = o.path_join("%s %d%s" % [n.get_basename(), i, "." + n.get_extension() if n.get_extension() else ""])
		i += 1
	if DirAccess.rename_absolute(von, p) != OK and DirAccess.copy_absolute(von, p) == OK:      # anderes Laufwerk
		DirAccess.remove_absolute(von)
	return p


## Handys legen Fotos oft quer ab und schreiben die Drehung nur dazu. Hier wird das Bild wirklich gedreht.
static func _aufrecht(pfad: String, art: String, kopf: PackedByteArray) -> void:
	var l := lage(kopf) if art == "jpg" else 1
	if l < 2 or l > 8:
		return
	var b := Image.new()
	if b.load_jpg_from_buffer(FileAccess.get_file_as_bytes(pfad)) != OK:
		return
	match l:
		2: b.flip_x()
		3: b.rotate_180()
		4: b.flip_y()
		5:
			b.flip_x()
			b.rotate_90(COUNTERCLOCKWISE)
		6: b.rotate_90(CLOCKWISE)
		7:
			b.flip_x()
			b.rotate_90(CLOCKWISE)
		8: b.rotate_90(COUNTERCLOCKWISE)
	var neu := b.save_jpg_to_buffer(0.95)
	var f := FileAccess.open(pfad, FileAccess.WRITE) if neu else null
	if f:
		f.store_buffer(neu)


## Lage aus den EXIF-Angaben: 1 aufrecht, 2 bis 8 gedreht oder gespiegelt
static func lage(b: PackedByteArray) -> int:
	var i := 2
	while i + 12 < b.size() and b[i] == 0xff:
		var lang := b[i + 2] << 8 | b[i + 3]
		if b[i + 1] == 0xe1 and b.slice(i + 4, i + 8).get_string_from_ascii() == "Exif":
			var t := b.slice(i + 10, i + 2 + lang)
			if t.size() < 14:
				return 1
			var gross := t[0] == 0x4d                     # „MM“: große Stelle zuerst
			var zwei := func(o: int) -> int: return t[o] << 8 | t[o + 1] if gross else t[o + 1] << 8 | t[o]
			var ab: int = zwei.call(6) << 16 | zwei.call(4) if gross == false else zwei.call(4) << 16 | zwei.call(6)
			if ab < 8 or ab + 2 > t.size():
				return 1
			for k: int in zwei.call(ab):
				var o: int = ab + 2 + k * 12
				if o + 12 > t.size():
					return 1
				if zwei.call(o) == 0x112:
					return zwei.call(o + 8)
			return 1
		if b[i + 1] == 0xda or lang < 2:
			break
		i += 2 + lang
	return 1


# ------------------------------------------------------------------ Was man danach damit macht
## „2 Bilder und ein Film“
static func zusammen(l: Array) -> String:
	var zahl := {}
	for e: Dictionary in l:
		zahl[e.art] = int(zahl.get(e.art, 0)) + 1
	var t := PackedStringArray()
	for a: String in NAMEN:
		if zahl.has(a):
			t.append(NAMEN[a][0] if zahl[a] == 1 else NAMEN[a][1] % zahl[a])
	return _und(t)


## Öffnet das Empfangene in der passenden App. Bei mehreren zählt das Erste, in der App liegt daneben der Rest.
static func zeigen(os: ChefOS, l: Array) -> void:
	var e: Dictionary = l[0]
	for a: String in ["modell", "film", "bild", "musik"]:
		var x := l.filter(func(y: Dictionary) -> bool: return y.art == a)
		if x:
			e = x[0]
			break
	os.oeffnen(APPS[e.art], (e.pfad as String).get_base_dir() if e.art == "datei" else null if e.art == "bild" and l.size() > 1 else e.pfad)


static func melden(os: ChefOS, l: Array) -> void:
	var orte := PackedStringArray()
	var satz := ""
	for e: Dictionary in l:
		if ORTE[e.art] not in orte:
			orte.append(ORTE[e.art])
		if e.text and (l.size() == 1 or e.art == "datei") and satz.is_empty():         # was nicht ging, ist wichtiger als der Ort
			satz = e.text if l.size() == 1 else "%s: %s" % [e.name, e.text]
	if satz.is_empty():
		satz = "Liegt im Ordner „Empfangen“." if orte == PackedStringArray(["Empfangen"]) else "Liegt in %s." % _und(orte)
	os.hinweis("Vom Handy: " + ((l[0].name as String) if l.size() == 1 else zusammen(l)), satz, "Ansehen", func() -> void: zeigen(os, l), 9.0)


static func _und(t: PackedStringArray) -> String:
	return "".join(t) if t.size() < 2 else ", ".join(t.slice(0, -1)) + " und " + t[-1]
