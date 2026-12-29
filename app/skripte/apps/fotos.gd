extends AppBasis
## Bilder und Steam-Screenshots.

var _raster: GridContainer
var _gross: Control
var _bild: TextureRect
var _name: Label
var _liste := PackedStringArray()
var _nr := 0
var _lauf := 0


func bauen() -> void:
	var v := rahmen("Fotos", [handyknopf(_laden), UI.symbol("neu", _laden)])
	_raster = GridContainer.new()
	_raster.columns = 3 if os.hochkant else 6
	_raster.add_theme_constant_override("h_separation", 14)
	_raster.add_theme_constant_override("v_separation", 14)
	v.add_child(UI.rolle(_raster))
	_gross = Control.new()
	_gross.set_anchors_preset(PRESET_FULL_RECT)
	_gross.visible = false
	add_child(_gross)
	var g := ColorRect.new()
	g.color = Color(0.01, 0.01, 0.015)
	g.set_anchors_preset(PRESET_FULL_RECT)
	_gross.add_child(g)
	_bild = UI.bildflaeche()
	_bild.set_anchors_preset(PRESET_FULL_RECT)
	_bild.offset_top = 90
	_bild.offset_bottom = -60
	_gross.add_child(_bild)
	_name = UI.text("", 26, 520, UI.LEISE)
	_name.position = Vector2(150, 74)
	_gross.add_child(_name)
	for a: Array in [["zurueck", Vector2(56, 64), func() -> void: _gross.visible = false], ["zurueck", Vector2(40, -40), func() -> void: _zeigen(_nr - 1)], ["vor", Vector2(-120, -40), func() -> void: _zeigen(_nr + 1)]]:
		var b := UI.symbol(a[0], a[2], 72)
		_gross.add_child(b)
		b.anchor_left = 1.0 if a[1].x < 0 else 0.0
		b.anchor_top = 0.5 if a[1].y < 0 else 0.0
		b.anchor_right = b.anchor_left
		b.anchor_bottom = b.anchor_top
		b.offset_left = a[1].x
		b.offset_top = a[1].y
		b.offset_right = a[1].x + 72
		b.offset_bottom = a[1].y + 72


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String:
		_liste = [ziel]
		_zeigen(0)
	else:
		_gross.visible = false
		_laden()


func _laden() -> void:
	var heim := OS.get_environment("HOME")
	_liste.clear()
	for p in dateien([OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), heim.path_join("Bilder"), Einst.ordner("Bilder"), Einst.ordner("Zeichnungen")], ["png", "jpg", "jpeg", "webp"]):
		if p not in _liste:
			_liste.append(p)
	for p in dateien([heim.path_join(".local/share/Steam/userdata")], ["jpg", "png"], 6, 300):
		if "/760/" in p and "/thumbnails/" not in p:
			_liste.append(p)
	UI.leeren(_raster)
	_lauf += 1
	var lauf := _lauf
	if _liste.is_empty():
		_raster.columns = 1
		_raster.add_child(leerhinweis("Noch keine Bilder", "Tippe oben auf „Vom Handy“. Auch Screenshots aus Steam und deine Zeichnungen erscheinen hier."))
		return
	_raster.columns = 3 if os.hochkant else 6
	for i in mini(_liste.size(), 240):
		var b := TextureButton.new()
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		b.custom_minimum_size = Vector2(284, 190)
		b.focus_mode = FOCUS_NONE
		b.clip_contents = true
		b.pressed.connect(func() -> void: _zeigen(i))
		_raster.add_child(b)
		var erg := []
		var id := WorkerThreadPool.add_task(func() -> void:
			var m := _lesen(_liste[i])
			if m:
				var k := 300.0 / minf(m.get_width(), m.get_height() * 1.5)
				if k < 1:
					m.resize(int(m.get_width() * k), int(m.get_height() * k), Image.INTERPOLATE_BILINEAR)
				erg.append(m))
		while not WorkerThreadPool.is_task_completed(id):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(id)
		if lauf != _lauf or not is_instance_valid(b):
			return
		if erg:
			b.texture_normal = ImageTexture.create_from_image(erg[0])
		else:
			b.visible = false


static func _lesen(p: String) -> Image:
	var m := Image.new()
	return m if m.load(p) == OK else null


func _zeigen(i: int) -> void:
	_nr = wrapi(i, 0, _liste.size())
	var m := _lesen(_liste[_nr])
	if m == null:
		os.hinweis("Fotos", "Dieses Bild lässt sich nicht öffnen.")
		return
	if maxi(m.get_width(), m.get_height()) > 4096:
		var k := 4096.0 / maxi(m.get_width(), m.get_height())
		m.resize(int(m.get_width() * k), int(m.get_height() * k))
	m.generate_mipmaps()
	_bild.texture = ImageTexture.create_from_image(m)
	_bild.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_name.text = _liste[_nr].get_file()
	_gross.visible = true
