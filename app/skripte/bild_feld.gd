class_name BildFeld
extends TextureRect
## Zeigt ein Bild von der Platte. Gelesen und verkleinert wird im Hintergrund, damit die Brille nicht ruckelt.

const MERKEN := 28

static var _kiste := {}            ## "Pfad@Breite" -> Texture2D, zuletzt benutzte hinten
static var _wartend := {}
static var _aufgaben := {}

var pfad := ""
var breite := 960


func _init(breite_ := 960, fuellen := false) -> void:
	breite = breite_
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if fuellen else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func zeige(p: String) -> void:
	if p == pfad:
		return
	pfad = p
	if p.is_empty():
		texture = null
		return
	hole(p, breite, func(t: Texture2D) -> void:
		if is_instance_valid(self) and pfad == p:
			texture = t
			TeamUI.neu_zeichnen(self))


static func hole(p: String, b: int, dann: Callable) -> void:
	var s := "%s@%d" % [p, b]
	if _kiste.has(s):
		var t: Texture2D = _kiste[s]
		_kiste.erase(s)
		_kiste[s] = t
		dann.call(t)
		return
	if _wartend.has(s):
		_wartend[s].append(dann)
		return
	_wartend[s] = [dann]
	_aufgaben[s] = WorkerThreadPool.add_task(func() -> void: _fertig.call_deferred(s, _lesen(p, b)))


## Prüft vor dem Entpacken, wie groß das Bild wird. Dateien von Agents sind fremde Dateien.
static func _lesen(p: String, b: int) -> Image:
	var roh := FileAccess.get_file_as_bytes(p)
	var i := Image.new()
	var f := ERR_INVALID_DATA
	match Projekt.bildart(roh):
		"png":
			var w := roh[16] << 24 | roh[17] << 16 | roh[18] << 8 | roh[19]
			var h := roh[20] << 24 | roh[21] << 16 | roh[22] << 8 | roh[23]
			if w > 0 and h > 0 and w <= 8192 and h <= 8192:
				f = i.load_png_from_buffer(roh)
		"jpg":
			f = i.load_jpg_from_buffer(roh)
		"webp":
			f = i.load_webp_from_buffer(roh)
	if f != OK or i.is_empty():
		return null
	var k := float(b) / maxf(i.get_width(), i.get_height())
	if k < 1.0:
		i.resize(maxi(1, roundi(i.get_width() * k)), maxi(1, roundi(i.get_height() * k)), Image.INTERPOLATE_BILINEAR if k > 0.5 else Image.INTERPOLATE_TRILINEAR)
	elif k > 3.0:                 # Pixelkunst scharf vergrößern
		var g := floori(minf(k, 24.0))
		i.resize(i.get_width() * g, i.get_height() * g, Image.INTERPOLATE_NEAREST)
	if i.get_format() not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8]:
		i.convert(Image.FORMAT_RGBA8)
	i.generate_mipmaps()
	return i


static func _fertig(s: String, i: Image) -> void:
	WorkerThreadPool.wait_for_task_completion(_aufgaben[s])
	_aufgaben.erase(s)
	var t: Texture2D = ImageTexture.create_from_image(i) if i else null
	if t:
		_kiste[s] = t
		if _kiste.size() > MERKEN:
			_kiste.erase(_kiste.keys()[0])
	for d: Callable in _wartend.get(s, []):
		if d.is_valid():
			d.call(t)
	_wartend.erase(s)
