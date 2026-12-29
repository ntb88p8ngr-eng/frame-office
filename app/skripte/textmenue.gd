class_name TextMenue
extends Control
## Menü zum Rechtsklick auf ein Textfeld: einfügen, kopieren, diktieren. Ein Klick daneben schließt es.

var _feld: Control
var _karte: PanelContainer


static func oeffnen(ansicht: Viewport, feld: Control, wo: Vector2) -> void:
	for a in ansicht.find_children("*", "TextMenue", true, false):
		a.queue_free()
	ansicht.add_child(TextMenue.new(feld, wo))


## Der Text unter dem Zeiger, egal ob Beschriftung, Knopf oder Sprechblase
static func text_unter(ansicht: Viewport, wo: Vector2) -> String:
	var fund := ""
	var klein := INF
	for t in ["Label", "RichTextLabel", "Button"]:
		for k: Control in ansicht.find_children("*", t, true, false):
			var r := k.get_global_rect()
			if not k.is_visible_in_tree() or not r.has_point(wo) or r.get_area() >= klein or r.get_area() < 16.0:
				continue
			var s: String = (k as RichTextLabel).get_parsed_text() if k is RichTextLabel else String(k.get("text"))
			if s.strip_edges().length() > 1 and _zu_sehen(k, wo):
				fund = s.strip_edges()
				klein = r.get_area()
	return fund


## Liegt die Stelle nicht außerhalb eines Rollbereichs?
static func _zu_sehen(k: Control, wo: Vector2) -> bool:
	var e := k.get_parent()
	while e is Control:
		if (e as Control).clip_contents and not (e as Control).get_global_rect().has_point(wo):
			return false
		e = e.get_parent()
	return true


static func kopieren_oeffnen(ansicht: Viewport, t: String, wo: Vector2) -> void:
	for a in ansicht.find_children("*", "TextMenue", true, false):
		a.queue_free()
	var m := TextMenue.new(null, wo)
	m._nur_text = t
	ansicht.add_child(m)


var _nur_text := ""


func _init(feld: Control, wo: Vector2) -> void:
	_feld = feld
	z_index = 300
	theme = UI.thema()
	set_anchors_preset(PRESET_FULL_RECT)
	_karte = PanelContainer.new()
	_karte.add_theme_stylebox_override("panel", UI.box(Color(0.13, 0.135, 0.165, 0.99), 26, 12, Color(1, 1, 1, 0.10)))
	_karte.position = wo
	add_child(_karte)


func _ready() -> void:
	var v := UI.spalte(4)
	_karte.add_child(v)
	if _feld == null:
		_knoepfe(v, [["Kopieren", func() -> void: Zwischenablage.setzen(_nur_text)]])
		var p := UI.text(_nur_text.replace("\n", " ").left(60) + ("…" if _nur_text.length() > 60 else ""), 22, 430, UI.LEISE)
		v.add_child(p)
		_platz()
		return
	var geheim := Zwischenablage.geheim(_feld)
	var auswahl: bool = (_feld as LineEdit).has_selection() if _feld is LineEdit else (_feld as TextEdit).has_selection()
	var l := [["Einfügen", _einfuegen]]
	if auswahl and not geheim:
		l.append_array([["Kopieren", func() -> void: _kopieren(false)], ["Ausschneiden", func() -> void: _kopieren(true)]])
	l.append(["Alles auswählen", func() -> void: _feld.call("select_all")])
	if not geheim:
		l.append(["Diktieren", func() -> void: SchwebeTastatur.jetzt.diktat_in(_feld)])
	l.append(["Vom Handy holen", func() -> void: SchwebeTastatur.jetzt.empfangen(func(t: String) -> void:
		if is_instance_valid(_feld):
			Zwischenablage.ins_feld(_feld, t))])
	_knoepfe(v, l)
	_platz()


func _knoepfe(v: Control, l: Array) -> void:
	for a: Array in l:
		var b := UI.knopf(a[0], func() -> void:
			if _feld:
				_feld.grab_focus()
			(a[1] as Callable).call()
			queue_free(), false, 28)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(330, 68)
		b.add_theme_stylebox_override("normal", UI.box(Color(1, 1, 1, 0.0), 18, 18))
		v.add_child(b)


func _platz() -> void:
	_karte.reset_size()
	_karte.position = _karte.position.min(get_viewport_rect().size - _karte.get_combined_minimum_size() - Vector2(12, 12)).max(Vector2(12, 12))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		accept_event()
		queue_free()


func _einfuegen() -> void:
	var f := _feld
	var t := await Zwischenablage.holen()
	if t.is_empty():
		SchwebeTastatur.jetzt.erklaeren("Es ist noch nichts kopiert. Vom Handy geht es mit dem Symbol oben.")
	elif is_instance_valid(f):
		Zwischenablage.ins_feld(f, t)


func _kopieren(weg: bool) -> void:
	_feld.call("cut" if weg else "copy") if _feld is TextEdit else null
	if _feld is LineEdit:
		var f := _feld as LineEdit
		DisplayServer.clipboard_set(f.get_selected_text())
		if weg:
			f.delete_text(f.get_selection_from_column(), f.get_selection_to_column())
			f.text_changed.emit(f.text)
	Zwischenablage.gemerkt()
