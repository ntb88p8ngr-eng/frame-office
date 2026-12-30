class_name Projekt
extends RefCounted
## Projekte (Spiele und Animationsfilme) unter ~/FrameOffice/Projekte/<id>: projekt.json, dateien/, bilder/. Auf Wunsch mit GitHub-Repo.
## Alles, was Agents liefern, ist nur Material: Es wird gespeichert und gezeigt, von hier aus nie ausgeführt. Nur der Testraum startet eine Kopie davon, abgeschottet.

const BILDARTEN := ["png", "jpg", "jpeg", "webp"]
const MAX_DATEI := 25000000
const MAX_FILM := 160000000
const MAX_TEXT := 1000000
const MAX_LESEN := 60000

static var github := "https://api.github.com"


## art_: "spiel", "film", "modell" oder "office"
static func neu(name_: String, ziel := "", art_ := "spiel") -> Dictionary:
	var basis := _kennung(name_)
	var id := basis
	var i := 2
	while DirAccess.dir_exists_absolute(wurzel().path_join(id)):
		id = "%s-%d" % [basis, i]
		i += 1
	var p := {"id": id, "name": name_.strip_edges().left(60), "ziel": ziel, "beginn": int(Time.get_unix_time_from_system()), "ende": 0,
		"stand": "laufend", "repo": "", "zusammenfassung": "", "art": art_, "leute": [], "plan": [], "kosten": 0.0, "tokens": 0}
	sichern(p)
	return p


static func art(p: Dictionary) -> String:
	var a := String(p.get("art", "spiel"))
	if not p.has("art") and String(p.get("repo", "")).to_lower().ends_with("/frame-office"):
		return "office"
	return a if a in ["film", "modell", "office"] else "spiel"


## So groß darf eine Lieferung sein
static func grenze(name_: String) -> int:
	return MAX_FILM if Film.ist_film(name_) or Modell.ist_modell(name_) else MAX_DATEI


static func _kennung(name_: String) -> String:
	var t := name_.to_lower()
	for w: Array in [["ä", "ae"], ["ö", "oe"], ["ü", "ue"], ["ß", "ss"]]:
		t = t.replace(w[0], w[1])
	t = RegEx.create_from_string("[^a-z0-9]+").sub(t, "-", true).left(40).lstrip("-").rstrip("-")
	return t if t else "projekt"


static func wurzel() -> String:
	return Einst.ordner("Projekte")


static func ordner(p: Dictionary, unter := "") -> String:
	var o := wurzel().path_join(_kennung(String(p.get("id", "projekt")))).path_join(unter)
	DirAccess.make_dir_recursive_absolute(o)
	return o


static func sichern(p: Dictionary) -> void:
	var f := FileAccess.open(ordner(p).path_join("projekt.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(p, "\t"))


## Alle Projekte, neuestes zuerst
static func alle() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for n in DirAccess.get_directories_at(wurzel()):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(wurzel().path_join(n).path_join("projekt.json"))) if FileAccess.file_exists(wurzel().path_join(n).path_join("projekt.json")) else null
		if d is Dictionary:
			d["id"] = n
			l.append(d)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("beginn", 0)) > float(b.get("beginn", 0)))
	return l


static func finden(id: String) -> Dictionary:
	for p in alle():
		if p.id == id:
			return p
	return {}


# ------------------------------------------------------------------ Pfade
## Macht aus einer Angabe eines Agents einen Pfad im Ordner. "" = führt hinaus oder ist ungültig.
static func sicher(basis: String, rel: String) -> String:
	rel = rel.strip_edges().replace("\\", "/")
	if rel.is_empty() or rel.length() > 240 or rel[0] in ["/", "~"] or ":" in rel:
		return ""
	var p := basis
	var n := 0
	for t in rel.split("/", false):
		if t == ".":
			continue
		if t.begins_with("..") or t.length() > 120:
			return ""
		for c in t:
			if c.unicode_at(0) < 32 or c.unicode_at(0) == 127:
				return ""
		var d := DirAccess.open(p)
		p = p.path_join(t)
		n += 1
		if d and d.is_link(p):          # Verknüpfungen könnten hinausführen
			return ""
	return p if n > 0 and n <= 10 else ""


static func dateien(p: Dictionary, grenze := 400) -> Array[Dictionary]:
	var basis := ordner(p, "dateien")
	var l: Array[Dictionary] = []
	var offen := [""]
	while offen and l.size() < grenze:
		var o: String = offen.pop_front()
		var d := DirAccess.open(basis.path_join(o))
		if d == null:
			continue
		for f in d.get_files():
			var v := basis.path_join(o).path_join(f)
			if not d.is_link(v) and l.size() < grenze:
				l.append({"rel": o.path_join(f), "pfad": v, "gross": _groesse(v), "zeit": FileAccess.get_modified_time(v)})
		for u in d.get_directories():
			if not d.is_link(basis.path_join(o).path_join(u)):
				offen.append(o.path_join(u))
	return l


static func _groesse(v: String) -> int:
	var f := FileAccess.open(v, FileAccess.READ)
	return f.get_length() if f else 0


static func bilder(p: Dictionary) -> Array[String]:
	var o := ordner(p, "bilder")
	var l: Array[String] = []
	for f in DirAccess.get_files_at(o):
		if f.get_extension().to_lower() in BILDARTEN:
			l.append(o.path_join(f))
	l.sort()
	return l


static func lesen(p: Dictionary, rel: String) -> String:
	var v := sicher(ordner(p, "dateien"), rel)
	if v.is_empty():
		return "Fehler: Dieser Pfad ist nicht erlaubt. Gib einen Pfad innerhalb des Projekts an."
	if not FileAccess.file_exists(v):
		return "Fehler: %s gibt es nicht." % rel
	return als_text(FileAccess.get_file_as_bytes(v))


static func als_text(b: PackedByteArray) -> String:
	if b.slice(0, 4000).has(0):
		return "(Binärdatei, %d Bytes)" % b.size()
	var t := b.get_string_from_utf8()
	return t if t.length() <= MAX_LESEN else t.left(MAX_LESEN) + "\n… (gekürzt, %d Zeichen)" % t.length()


static func schreiben(p: Dictionary, rel: String, inhalt: PackedByteArray) -> String:
	var v := sicher(ordner(p, "dateien"), rel)
	if v.is_empty():
		return "Fehler: Dieser Pfad ist nicht erlaubt. Gib einen Pfad innerhalb des Projekts an."
	if inhalt.size() > grenze(rel):
		return "Fehler: Die Datei ist zu groß."
	DirAccess.make_dir_recursive_absolute(v.get_base_dir())
	var f := FileAccess.open(v, FileAccess.WRITE)
	if f == null:
		return "Fehler: %s ließ sich nicht schreiben." % rel
	f.store_buffer(inhalt)
	f.close()
	# nichts aus dem Projekt soll je ausführbar sein
	FileAccess.set_unix_permissions(v, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	return "Geschrieben: %s (%d Bytes)" % [rel, inhalt.size()]


# ------------------------------------------------------------------ Bilder
static func bildart(b: PackedByteArray) -> String:
	if b.size() > 24 and b[0] == 0x89 and b[1] == 0x50:
		return "png"
	if b.size() > 24 and b[0] == 0xff and b[1] == 0xd8:
		return "jpg"
	if b.size() > 24 and b.slice(0, 4).get_string_from_ascii() == "RIFF" and b.slice(8, 12).get_string_from_ascii() == "WEBP":
		return "webp"
	return ""


## Legt ein Bild ab. Rückgabe: Pfad oder "", wenn es keins ist.
static func bild_sichern(p: Dictionary, b: PackedByteArray, name_: String) -> String:
	var art := bildart(b)
	if art.is_empty() or b.size() > MAX_DATEI:
		return ""
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	var kurz := h.finish().hex_encode().left(8)
	var o := ordner(p, "bilder")
	for f in DirAccess.get_files_at(o):
		if f.get_basename().ends_with(kurz):
			return o.path_join(f)
	var v := o.path_join("%d-%s-%s.%s" % [int(Time.get_unix_time_from_system()), _kennung(name_.get_basename()).left(30), kurz, art])
	var d := FileAccess.open(v, FileAccess.WRITE)
	if d == null:
		return ""
	d.store_buffer(b)
	return v


## SVG-Zeichnungen in ein Bild umrechnen, damit man sie auf den Schirmen sieht
static func svg_bild(p: Dictionary, svg: String, name_: String) -> String:
	if svg.length() > 400000 or not "<svg" in svg:
		return ""
	var b := Image.new()
	if b.load_svg_from_string(svg, 1.0) != OK or b.is_empty():
		return ""
	var k := 900.0 / maxf(b.get_width(), b.get_height())
	if k > 1.0 and b.load_svg_from_string(svg, k) != OK:
		return ""
	return bild_sichern(p, b.save_png_to_buffer(), name_)


# ------------------------------------------------------------------ GitHub
## Nimmt "name/repo" oder die Adresse der Seite. "" = ungültig.
static func repo_name(t: String) -> String:
	t = t.strip_edges().trim_prefix("https://").trim_prefix("http://").trim_prefix("github.com/").trim_suffix("/").trim_suffix(".git")
	return t if RegEx.create_from_string("^[A-Za-z0-9_-][A-Za-z0-9_.-]*/[A-Za-z0-9_-][A-Za-z0-9_.-]*$").search(t) else ""


## Agents arbeiten nur in Repos, die in der App GitHub freigegeben sind
static func mit_github(p: Dictionary) -> bool:
	return Ki.github_token() != "" and Github.erlaubt(String(p.get("repo", "")))


## Agents arbeiten in einem eigenen Zweig, außer der Nutzer erlaubt für dieses Repo den Hauptzweig
static func zweig(p: Dictionary) -> String:
	if Github.haupt_erlaubt(String(p.get("repo", ""))):
		return Github.hauptzweig(String(p.repo))
	return "frame-office/" + _kennung(String(p.get("id", "projekt")))


static func _gh(art: int, pfad: String, inhalt: Variant = null) -> Dictionary:
	await Github.frisch()
	var e: Dictionary = await KiAnfrage.new().anfragen(art, github + pfad, PackedStringArray(["Authorization: Bearer " + Ki.github_token(),
		"Accept: application/vnd.github+json", "X-GitHub-Api-Version: 2022-11-28", "User-Agent: frame-office", "Content-Type: application/json"]),
		JSON.stringify(inhalt) if inhalt != null else "")
	e["d"] = JSON.parse_string(e.text) if e.text else null
	return e


static func gh_fehler(e: Dictionary) -> String:
	match int(e.code):
		0: return "Fehler: Keine Verbindung zu GitHub."
		401: return "Fehler: GitHub nimmt den Token nicht an."
		403: return "Fehler: Der GitHub-Token darf das nicht, oder das Limit ist erreicht."
		404: return "Fehler: Auf GitHub nicht gefunden."
		409, 422: return "Fehler: GitHub meldet einen Konflikt. Lies die Datei neu und versuch es nochmal."
	return "Fehler: GitHub antwortet mit %d." % e.code


## Arbeitszweig anlegen, falls er fehlt. Rückgabe: Fehler oder "".
static func gh_vorbereiten(p: Dictionary) -> String:
	var r := "/repos/" + String(p.repo)
	var e := await _gh(HTTPClient.METHOD_GET, "%s/git/ref/heads/%s" % [r, zweig(p)])
	if e.code == 200:
		return ""
	if e.code != 404:
		return gh_fehler(e)
	e = await _gh(HTTPClient.METHOD_GET, r)
	if e.code != 200 or not e.d is Dictionary:
		return gh_fehler(e)
	var haupt := String(e.d.get("default_branch", "main"))
	e = await _gh(HTTPClient.METHOD_GET, "%s/git/ref/heads/%s" % [r, haupt])
	if e.code != 200:
		return gh_fehler(e)
	e = await _gh(HTTPClient.METHOD_POST, r + "/git/refs", {"ref": "refs/heads/" + zweig(p), "sha": e.d.object.sha})
	return "" if e.code == 201 else gh_fehler(e)


static func _gh_pfad(p: Dictionary, rel: String) -> String:
	if sicher(ordner(p, "dateien"), rel).is_empty():
		return ""
	return "/repos/%s/contents/%s" % [p.repo, "/".join(Array(rel.replace("\\", "/").split("/", false)).map(func(t: String) -> String: return t.uri_encode()))]


static func gh_liste(p: Dictionary) -> String:
	var e := await _gh(HTTPClient.METHOD_GET, "/repos/%s/git/trees/%s?recursive=1" % [p.repo, zweig(p).uri_encode()])
	if e.code != 200 or not e.d is Dictionary:
		return gh_fehler(e)
	var l := PackedStringArray()
	for t: Dictionary in (e.d.get("tree", []) as Array).slice(0, 500):
		if t.get("type") == "blob":
			l.append("%s (%d Bytes)" % [t.path, int(t.get("size", 0))])
	return "\n".join(l) if l else "Das Repo ist noch leer."


static func gh_lesen(p: Dictionary, rel: String) -> String:
	var u := _gh_pfad(p, rel)
	if u.is_empty():
		return "Fehler: Dieser Pfad ist nicht erlaubt."
	var e := await _gh(HTTPClient.METHOD_GET, u + "?ref=" + zweig(p).uri_encode())
	if e.code != 200 or not e.d is Dictionary:
		return gh_fehler(e)
	return als_text(Marshalls.base64_to_raw(String(e.d.get("content", "")).replace("\n", "")))


static func gh_schreiben(p: Dictionary, rel: String, inhalt: PackedByteArray, wer: String, rolle := "") -> String:
	if not Github.erlaubt(String(p.get("repo", ""))):
		return "Fehler: Dieses Repo ist nicht freigegeben. Der Chef kann es in der App GitHub erlauben."
	var u := _gh_pfad(p, rel)
	if u.is_empty():
		return "Fehler: Dieser Pfad ist nicht erlaubt."
	var f := await gh_vorbereiten(p)
	if f:
		return f
	var e := await _gh(HTTPClient.METHOD_GET, u + "?ref=" + zweig(p).uri_encode())
	var a := Github.autor(wer)
	var d := {"message": "%s %s%s" % ["Ändert" if e.code == 200 else "Neu:", rel, Github.anhang(wer, rolle)], "author": a, "committer": a, "content": Marshalls.raw_to_base64(inhalt), "branch": zweig(p)}
	if e.code == 200 and e.d is Dictionary:
		d["sha"] = e.d.sha
	elif e.code != 404:
		return gh_fehler(e)
	e = await _gh(HTTPClient.METHOD_PUT, u, d)
	return "Geschrieben und auf GitHub gesichert: %s" % rel if e.code in [200, 201] else gh_fehler(e)
