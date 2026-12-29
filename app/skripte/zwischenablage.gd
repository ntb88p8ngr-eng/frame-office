class_name Zwischenablage
extends RefCounted
## Einfügen über Programmgrenzen hinweg. Jedes Linux-Programm läuft in einer eigenen Umgebung mit eigener Zwischenablage;
## hier zählt, was zuletzt kopiert wurde, egal wo. Gelesen wird nur, wenn der Nutzer auf Einfügen tippt.

static var _eigen_seit := -1          ## wann Frame Office selbst zuletzt etwas kopiert hat (Millisekunden)


## Der zuletzt kopierte Text. Leer, wenn es keinen gibt.
static func holen() -> String:
	var eigen := DisplayServer.clipboard_get()
	await Gemeinsam.desktop_holen()
	if not Fenster.verfuegbar():
		return eigen
	var r := await Shell.warte(["timeout", "8", Fenster.helfer(), "ablage"])
	var i := String(r.text).find("\n")
	if r.code != 0 or i < 0:
		return eigen
	var alter := int(String(r.text).left(i))
	if eigen and _eigen_seit >= 0 and Time.get_ticks_msec() - _eigen_seit < alter:
		return eigen
	return String(r.text).substr(i + 1)


static func setzen(t: String) -> void:
	DisplayServer.clipboard_set(t)
	Gemeinsam.setzen(t)
	gemerkt()


## In einem Textfeld von Frame Office wurde kopiert
static func gemerkt() -> void:
	_eigen_seit = Time.get_ticks_msec()
	Gemeinsam.setzen(DisplayServer.clipboard_get())


## Schreibt Text dorthin, wo man gerade tippt: ins Textfeld oder ins Linux-Programm. Falsch, wenn nichts ausgewählt ist.
static func einfuegen(s: Schirm, t: String) -> bool:
	if not is_instance_valid(s) or t.is_empty():
		return false
	if s is SchwebeSchirm and (s as SchwebeSchirm).inhalt == null:
		(s as SchwebeSchirm).quelle.tippen(t)
		return true
	s.wecken()
	return ins_feld(s.ansicht.gui_get_focus_owner(), t)


## Das Feld, in das man in diesem Bildschirm gerade tippt, oder null
static func feld(s: Schirm) -> Control:
	if not is_instance_valid(s) or s is SchwebeSchirm and (s as SchwebeSchirm).inhalt == null:
		return null
	return s.ansicht.gui_get_focus_owner()


static func ins_feld(k: Control, t: String) -> bool:
	if k is Betrachter:
		(k as Betrachter).os.fenster.tippen(t)
		return true
	if k is TextEdit and k.editable:
		(k as TextEdit).insert_text_at_caret(t.replace("\r", ""))
		return true
	if k is LineEdit and k.editable:
		var l := k as LineEdit
		if l.has_selection():
			var von := l.get_selection_from_column()
			l.delete_text(von, l.get_selection_to_column())
			l.deselect()
			l.caret_column = von
		l.insert_text_at_caret(t.trim_suffix("\n").replace("\r", "").replace("\n", " "))
		l.text_changed.emit(l.text)
		return true
	return false


## Ist das Feld für Geheimes? Dann wird nicht hineindiktiert.
static func geheim(k: Control) -> bool:
	return k is LineEdit and (k as LineEdit).secret


## Diktiertes schließt mit einem Leerzeichen an, wenn davor schon Text steht
static func diktat(k: Control, t: String) -> bool:
	var davor := ""
	if k is LineEdit:
		davor = (k as LineEdit).text.left((k as LineEdit).caret_column).right(1)
	elif k is TextEdit:
		davor = (k as TextEdit).get_line((k as TextEdit).get_caret_line()).left((k as TextEdit).get_caret_column()).right(1)
	return ins_feld(k, (" " if davor.strip_edges() else "") + t.strip_edges() + (" " if k is Betrachter else ""))
