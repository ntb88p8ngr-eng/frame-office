class_name MitTastatur
extends Control
## Grundlage für eigenständige Schirme im Raum: Hintergrund, Zeiger und die Bildschirmtastatur des Chef-OS.
## Der Inhalt kommt in "flaeche". Tippt man mit dem Zeiger in ein Textfeld, fährt die Tastatur aus und schiebt das Feld ins Blickfeld.

## Der Schirm sollte jetzt neu gezeichnet werden. Sonst reicht die geringe Rate aus bildrate().
signal zeichnen

var flaeche: Control
var eigene_tastatur := true        ## im Chef-OS aus, dort gibt es schon eine
var ruhe := 0.2                    ## Bilder je Sekunde, wenn nichts passiert; Änderungen melden sich über "zeichnen"
var _tastatur: Tastatur
var _an := false
var _zeiger := -99999
var _bewegt_bis := 0
var _pfeil: Control


func _ready() -> void:
	theme = UI.thema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	var h := ColorRect.new()
	h.color = UI.GRUND
	h.set_anchors_preset(PRESET_FULL_RECT)
	add_child(h)
	flaeche = Control.new()
	flaeche.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	flaeche.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(flaeche)
	_pfeil = Control.new()
	_pfeil.mouse_filter = MOUSE_FILTER_IGNORE
	_pfeil.z_index = 100
	_pfeil.visible = false
	_pfeil.draw.connect(func() -> void:
		_pfeil.draw_circle(Vector2.ZERO, 10, Color(0, 0, 0, 0.35), true, -1, true)
		_pfeil.draw_circle(Vector2.ZERO, 7, Color.WHITE, true, -1, true))
	add_child(_pfeil)
	if eigene_tastatur:
		get_viewport().gui_focus_changed.connect(_fokus)
	aufbauen()


## Hier baut der Schirm seinen Inhalt
func aufbauen() -> void:
	pass


## Für Schirm.rate: ruhige Schirme kosten so fast nichts
func bildrate() -> float:
	return 60.0 if Time.get_ticks_msec() < _bewegt_bis else ruhe


## Verbindet diesen Inhalt mit einem Schirm im Raum: Er zeichnet dann nur bei Änderungen und Eingaben
func an_schirm(s: Schirm) -> void:
	s.rate = bildrate
	zeichnen.connect(func() -> void:
		if s._im_blick():
			s.zeichnen())


func bewegt(ms := 500) -> void:
	_bewegt_bis = maxi(_bewegt_bis, Time.get_ticks_msec() + ms)
	zeichnen.emit()


func _input(e: InputEvent) -> void:
	if not eigene_tastatur:
		return
	if e is InputEventMouse:
		_zeiger = Time.get_ticks_msec()
		_pfeil.position = e.position
		if not _pfeil.visible:
			_pfeil.visible = true
			_zeiger_weg()
	elif e is InputEventKey and e.pressed and not e.has_meta("schirm") and _an and e.keycode != KEY_ESCAPE:
		tastatur(false)


func _zeiger_weg() -> void:
	while Time.get_ticks_msec() - _zeiger < 2500:
		await get_tree().create_timer(0.6).timeout
	_pfeil.visible = false


func _fokus(k: Control) -> void:
	if not is_ancestor_of(k):
		return
	var feld: bool = (k is LineEdit and k.editable) or (k is TextEdit and k.editable)
	tastatur(feld and Time.get_ticks_msec() - _zeiger < 1500)


func tastatur(an: bool) -> void:
	if not eigene_tastatur:
		return
	if an == _an:
		if an:
			_schieben()
		return
	_an = an
	if _tastatur == null:
		_tastatur = Tastatur.new()
		_tastatur.schliessen.connect(func() -> void:
			get_viewport().gui_release_focus()
			tastatur(false))
		add_child(_tastatur)
		move_child(_pfeil, -1)
	var k := (size.x - 24.0) / 1620.0
	_tastatur.size = Vector2(1620, Tastatur.HOEHE * (1.0 if size.x > 1500 else 1.25))
	_tastatur.custom_minimum_size = _tastatur.size
	_tastatur.scale = Vector2(minf(k, 1.0), minf(k, 1.0))
	_tastatur.position.x = (size.x - _tastatur.size.x * _tastatur.scale.x) / 2
	if an:
		_tastatur.position.y = size.y
		_tastatur.visible = true
	bewegt(600)
	var oben := size.y - _tastatur.size.y * _tastatur.scale.y - 12.0
	var tw := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(_tastatur, "position:y", oben if an else size.y, 0.25)
	if not an:
		tw.tween_callback(func() -> void: _tastatur.visible = _an)
	_schieben()


## Schiebt den Inhalt so weit hoch, dass das Textfeld über der Tastatur steht
func _schieben() -> void:
	var y := 0.0
	var f := get_viewport().gui_get_focus_owner()
	if _an and f:
		var unten := f.get_global_rect().end.y - flaeche.position.y
		y = minf(0.0, size.y - _tastatur.size.y * _tastatur.scale.y - 40.0 - unten)
	create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_property(flaeche, "position:y", y, 0.25)


func rand(innen: int, oben := -1) -> MarginContainer:
	var r := MarginContainer.new()
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	for s in ["left", "right", "top", "bottom"]:
		r.add_theme_constant_override("margin_" + s, oben if s == "top" and oben >= 0 else innen)
	flaeche.add_child(r)
	return r
