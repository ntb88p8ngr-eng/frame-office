extends AppBasis
## YouTube in der Fernsehfassung über das freie Programm VacuumTube (Flathub, ARM64). Gesteuert wird mit der Fernbedienung.

const ID := "rocks.shy.VacuumTube"

var _text: Label
var _knoepfe: HBoxContainer
var _da := false
var _laeuft := false


func bauen() -> void:
	var v := rahmen("YouTube TV")
	var k := UI.karte(36)
	v.add_child(k)
	var i := UI.spalte(24)
	k.add_child(i)
	_text = UI.text("", 30, 440)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	i.add_child(_text)
	_knoepfe = UI.zeile(18)
	i.add_child(_knoepfe)
	var h := UI.text("Steuerung: Stick wählt aus, A öffnet, B geht zurück, X hält an. Beide Greiftasten kurz halten gibt dir die Controller zurück.", 26, 430, UI.LEISE)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	i.add_child(h)


func gezeigt(_ziel: Variant = null) -> void:
	if _laeuft:
		return
	_text.text = "Einen Moment …"
	UI.leeren(_knoepfe)
	_da = (await Shell.warte(["flatpak", "info", ID])).code == 0
	_malen()


func _malen() -> void:
	UI.leeren(_knoepfe)
	if _da:
		_text.text = "Die Fernsehfassung von YouTube, groß und mit der Fernbedienung bedienbar."
		_knoepfe.add_child(UI.knopf("Hier starten", func() -> void: _los(false), true, 32))
		_knoepfe.add_child(UI.knopf("Schwebend starten", func() -> void: _los(true), false, 32))
	else:
		_text.text = "Dafür wird VacuumTube gebraucht, ein freies Programm eines unabhängigen Entwicklers. Es zeigt die Fernsehfassung von YouTube und kommt von Flathub."
		_knoepfe.add_child(UI.knopf("Installieren", _holen, true, 32))


func _holen() -> void:
	_laeuft = true
	UI.leeren(_knoepfe)
	_text.text = "Wird geladen, das dauert ein paar Minuten …"
	var e := await Shell.warte(["sh", "-c", "unset LD_PRELOAD LD_LIBRARY_PATH; flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo && flatpak install --user -y --noninteractive flathub " + ID], true)
	_laeuft = false
	_da = e.code == 0
	_malen()
	if not _da:
		_text.text = "Das hat nicht geklappt: " + String(e.text).strip_edges().right(400)


func _los(schwebend: bool) -> void:
	os.programm({"id": "youtube", "name": "YouTube TV", "befehl": "flatpak run %s --width 1920 --height 1080" % ID, "symbol": "", "terminal": false, "steuerung": "fern"}, schwebend)
