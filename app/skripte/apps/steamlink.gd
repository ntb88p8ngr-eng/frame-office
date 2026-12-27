extends AppBasis
## Holt den Stream des vorinstallierten Steam auf den Monitor.

var _seite: Control
var _bild: Betrachter
var _status: Label
var _erklaerung: Label
var _start: Button
var _suche: Timer
var _warten := false


func bauen() -> void:
	_seite = Control.new()
	_seite.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_seite)
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(PRESET_FULL_RECT)
	_seite.add_child(mitte)
	var v := UI.spalte(22)
	v.custom_minimum_size.x = 980
	mitte.add_child(v)
	var i := UI.bildflaeche(load("res://icons/steamlink.svg"))
	i.custom_minimum_size = Vector2(170, 170)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.add_child(i)
	_status = UI.text("", 50, 720)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	_erklaerung = UI.text("", 29, 420, UI.LEISE)
	_erklaerung.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_erklaerung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_erklaerung)
	var z := UI.zeile(20)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	_start = UI.knopf("Steam öffnen", _steam, true, 32)
	z.add_child(_start)
	z.add_child(UI.knopf("Anderes Fenster wählen", func() -> void: os.oeffnen("fenster"), false, 32))
	v.add_child(z)
	_bild = Betrachter.new(os)
	_bild.visible = false
	add_child(_bild)
	_suche = Timer.new()
	_suche.wait_time = 1.5
	_suche.timeout.connect(_suchen)
	add_child(_suche)
	os.fenster.getrennt.connect(func(grund: String) -> void:
		if _bild.visible:
			_bild.visible = false
			_seite.visible = true
			_warten = true
			if os.offen == self:
				os.leiste_zeigen(true)
				_text("Nicht verbunden", grund + "\nTippe auf „Verbinden“, um den Stream wieder zu holen.")
				_start.text = "Verbinden")


func _text(a: String, b: String) -> void:
	_status.text = a
	_erklaerung.text = b


func gezeigt(_ziel: Variant = null) -> void:
	if os.fenster.laeuft():
		_zeigen()
		return
	if not Fenster.verfuegbar():
		_text("Fensterhelfer fehlt", "Installiere Frame Office neu, dann ist er wieder da.")
		return
	_bild.visible = false
	_seite.visible = true
	_warten = false
	_start.text = "Steam öffnen"
	_text("Suche deinen Stream …", "Läuft der PC-Stream schon in einem anderen Tab, erscheint er hier von selbst.")
	_suche.start()
	_suchen()


func verborgen() -> void:
	_suche.stop()


func _suchen() -> void:
	if _warten or os.fenster.laeuft():
		return
	for e in await Fenster.liste():
		if Fenster.ist_stream(e) and os.offen == self and not os.fenster.laeuft():
			os.fenster.verbinden(e)
			if os.fenster.laeuft():
				_zeigen()
			return
	if os.offen == self and not _warten and not os.fenster.laeuft():
		_text("Kein Stream gefunden", "Öffne Steam, wähle deinen PC und starte den Stream.\nSobald er läuft, holt ihn der Chef-PC automatisch auf diesen Bildschirm.")


func _zeigen() -> void:
	_suche.stop()
	_seite.visible = false
	_bild.zeigen()


func _steam() -> void:
	if _warten:
		gezeigt()
		return
	var pid := OS.create_process("steam", ["steam://open/games"])
	if pid <= 0:
		_text("Steam nicht gefunden", "Auf diesem Gerät ist kein Steam installiert. Auf der Steam Frame ist es schon dabei.")
	else:
		_text("Steam geht auf …", "Wähle deinen PC und starte den Stream. Danach komm hierher zurück.")
