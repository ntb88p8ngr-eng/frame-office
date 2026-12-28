extends WidgetBasis
## Die zuletzt geänderte Notiz. Antippen öffnet sie.

var _i: VBoxContainer
var _datei := ""


func bauen() -> void:
	flaeche(Color(0.98, 0.84, 0.45, 0.94), 24)
	_i = UI.spalte(6)
	add_child(_i)
	_zeigen()


func oeffnet() -> Array:
	return ["notizen", _datei] if _datei else ["notizen"]


func takt(s: int) -> void:
	if s % 5 == 0:
		_zeigen()


func _zeigen() -> void:
	var o := Einst.ordner("Notizen")
	var neu := 0
	_datei = ""
	for f in DirAccess.get_files_at(o):
		if f.ends_with(".txt") and FileAccess.get_modified_time(o.path_join(f)) >= neu:
			_datei = o.path_join(f)
			neu = FileAccess.get_modified_time(_datei)
	if not anders([_datei, neu]):
		return
	UI.leeren(_i)
	var dunkel := Color(0.22, 0.15, 0.03)
	if _datei.is_empty():
		_i.add_child(zeile_kurz("Notizen", 28, 700, dunkel))
		_i.add_child(zeile_kurz("Noch keine", 25, 480, Color(dunkel, 0.75)))
		return
	var t := FileAccess.get_file_as_string(_datei).left(1200)
	var titel := t.get_slice("\n", 0).strip_edges()
	_i.add_child(zeile_kurz(titel if titel else "Ohne Titel", 27 if klein() else 30, 700, dunkel))
	var l := UI.text(t.substr(t.find("\n") + 1).strip_edges(), 23 if klein() else 25, 480, Color(dunkel, 0.85))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size_flags_vertical = SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_i.add_child(l)
