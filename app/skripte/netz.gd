class_name Netz
extends RefCounted
## HTTP-Helfer für die Apps: JSON und Bilder, ohne die Darstellung anzuhalten. Nur https.

const KENNUNG := "User-Agent: frame-office"
const MERKEN := 160

static var lokal_erlaubt := false       ## nur für den Selbsttest: http://127.0.0.1
static var _bilder := {}                ## Adresse@Breite -> Texture2D, zuletzt benutzte hinten
static var _wartend := {}


static func erlaubt(url: String) -> bool:
	return url.begins_with("https://") or (lokal_erlaubt and url.begins_with("http://127.0.0.1:"))


## {"code", "text", "kopf", "roh"}; code 0 heißt keine Verbindung. Folgt Weiterleitungen, aber nur zu erlaubten Adressen.
static func rufen(url: String, kopf := PackedStringArray(), methode := HTTPClient.METHOD_GET, koerper := "", grenze := 12 << 20, nur_roh := false) -> Dictionary:
	var k := kopf.duplicate()
	if not Array(k).any(func(x: String) -> bool: return x.to_lower().begins_with("user-agent:")):
		k.append(KENNUNG)
	for i in 5:
		if not erlaubt(url):
			break
		var a := KiAnfrage.new()
		a.stille = 15.0
		a.grenze = grenze
		var e: Dictionary = await a.anfragen(methode, url, k, koerper)
		var weiter := str(e.kopf.get("location", ""))
		if e.code in [301, 302, 303, 307, 308] and weiter and methode == HTTPClient.METHOD_GET:
			var neu := weiter if "://" in weiter else url.left(url.find("/", 8)) + weiter
			if neu.get_slice("/", 2) != url.get_slice("/", 2):       # Zugangsdaten nie an einen anderen Server
				k = PackedStringArray(Array(k).filter(func(x: String) -> bool: return not x.to_lower().begins_with("authorization:")))
			url = neu
			continue
		return {"code": e.code, "text": "" if nur_roh else e.text if e.text else (e.roh as PackedByteArray).get_string_from_utf8(), "kopf": e.kopf, "roh": e.roh}
	return {"code": 0, "text": "", "kopf": {}, "roh": PackedByteArray()}


## Antwort als Dictionary oder Array, sonst null
static func json(url: String, kopf := PackedStringArray()) -> Variant:
	var a := await rufen(url, kopf)
	return lesen(a.text) if a.code == 200 else null


## JSON lesen, ohne bei kaputten Antworten Fehler ins Protokoll zu schreiben
static func lesen(t: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(t) == OK else null


## Holt ein Bild und ruft dann(Texture2D oder null). Entpackt wird im Hintergrund.
static func bild(url: String, breite: int, dann: Callable) -> void:
	var s := "%s@%d" % [url, breite]
	if _bilder.has(s):
		var t: Texture2D = _bilder[s]
		_bilder.erase(s)
		_bilder[s] = t
		dann.call(t)
		return
	if _wartend.has(s):
		_wartend[s].append(dann)
		return
	_wartend[s] = [dann]
	var roh := PackedByteArray()
	if url.begins_with("file://"):
		roh = FileAccess.get_file_as_bytes(url.trim_prefix("file://").uri_decode())
	else:
		roh = (await rufen(url, [], HTTPClient.METHOD_GET, "", 6 << 20, true)).roh
	var i: Image = await Shell.im_hintergrund(_entpacken.bind(roh, breite)) if roh.size() > 16 else null
	var tex: Texture2D = ImageTexture.create_from_image(i) if i else null
	if tex:
		_bilder[s] = tex
		if _bilder.size() > MERKEN:
			_bilder.erase(_bilder.keys()[0])
	for d: Callable in _wartend.get(s, []):
		if d.is_valid():
			d.call(tex)
	_wartend.erase(s)


static func _entpacken(roh: PackedByteArray, breite: int) -> Image:
	var i := Image.new()
	var f := ERR_INVALID_DATA
	match Projekt.bildart(roh):
		"png":
			if (roh[16] << 24 | roh[17] << 16 | roh[18] << 8 | roh[19]) <= 8192 and (roh[20] << 24 | roh[21] << 16 | roh[22] << 8 | roh[23]) <= 8192:
				f = i.load_png_from_buffer(roh)
		"jpg":
			f = i.load_jpg_from_buffer(roh)
		"webp":
			f = i.load_webp_from_buffer(roh)
	if f != OK or i.is_empty():
		return null
	var k := float(breite) / maxi(i.get_width(), i.get_height())
	if k < 1.0:
		i.resize(maxi(1, roundi(i.get_width() * k)), maxi(1, roundi(i.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	i.generate_mipmaps()
	return i


## Ein TextureRect, das sein Bild selbst holt
static func bildfeld(url: String, breite: int, ersatz: Texture2D = null) -> TextureRect:
	var t := UI.bildflaeche(ersatz)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if url:
		var wer: WeakRef = weakref(t)
		bild(url, breite, func(x: Texture2D) -> void:
			var ziel: TextureRect = wer.get_ref()
			if x and ziel:
				ziel.texture = x)
	return t
