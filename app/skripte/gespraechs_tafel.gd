class_name GespraechsTafel
extends MitTastatur
## Tafel, die aufgeht, wenn man eine Person im Büro anklickt, 900x700. Man redet mit ihrem Assistenten, die Arbeit läuft weiter.

signal schliessen

var m: Mitarbeiter
var _h: Assistent
var _kopf: HBoxContainer
var _tut: Label
var _knoepfe: HBoxContainer
var _chat: ChatAnsicht
var _frageplatz: VBoxContainer
var _fragenr := "-"
var _stand := ""
var _mikro: Button
var _mikrotext: Label
var _gezeigt := 0
var _sicher := false


func _init(m_: Mitarbeiter = null) -> void:
	m = m_


func aufbauen() -> void:
	_h = Team.assistent(m.id)
	var v := UI.spalte(12)
	rand(24, 20).add_child(v)
	_kopf = UI.zeile(12)
	v.add_child(_kopf)
	_tut = TeamUI.absatz("", 23, 480, UI.LEISE, 2)
	v.add_child(_tut)
	_frageplatz = UI.spalte(0)
	v.add_child(_frageplatz)
	_chat = ChatAnsicht.new("Schreib %s etwas" % m.name, 24)
	_chat.abgeschickt.connect(func(t: String) -> void: _fragen(t, false))
	v.add_child(_chat)
	var u := UI.zeile(14)
	v.add_child(u)
	_mikro = UI.symbol("mikro", _sprechen, 84, UI.AKZENT)
	u.add_child(_mikro)
	_mikrotext = TeamUI.absatz("", 22, 500, UI.LEISE, 2)
	_mikrotext.size_flags_vertical = SIZE_SHRINK_CENTER
	u.add_child(_mikrotext)
	_knoepfe = UI.zeile(8)
	_knoepfe.size_flags_vertical = SIZE_SHRINK_CENTER
	u.add_child(_knoepfe)
	_h.text_stueck.connect(_chat.stueck)
	_h.fertig.connect(func(_t: String) -> void: _antwort_da())
	_h.fehler.connect(func(_t: String) -> void: _antwort_da())
	_h.weitergegeben.connect(func(_t: String) -> void:
		_chat.abschliessen()
		_nachtragen())
	Team.geaendert.connect(func(x: Mitarbeiter) -> void:
		if x == m:
			_auffrischen())
	Team.entlassen.connect(func(x: Mitarbeiter) -> void:
		if x == m:
			schliessen.emit())
	Sprache.zustand.connect(_sprachzustand)
	_nachtragen()
	if _h.anzeige.is_empty():
		_chat.blase("schritt", "Du sprichst mit dem Assistenten von %s. Die Arbeit läuft dabei weiter." % m.name)
	_chat.laeuft(_h.laeuft)
	_auffrischen()
	_sprachzustand("")
	_chat._mikro.visible = false          # hier gibt es den großen Knopf
	if Einst.hole("sprechen_sofort") and Sprache.hoert() and m.frage.is_empty():
		Sprache.zuhoeren(self, _gehoert)


func _exit_tree() -> void:
	Sprache.abbrechen(self)


func _nachtragen() -> void:
	for e: Dictionary in _h.anzeige.slice(_gezeigt):
		if not (e.art == "ki" and e.has("live")):
			_chat.blase(e.art, e.text)
	_gezeigt = _h.anzeige.size()


func _antwort_da() -> void:
	# Die Antwort steht schon als laufender Text da
	var letzte: Dictionary = _h.anzeige[-1] if _h.anzeige else {}
	if letzte.get("art") == "ki" and _chat._live != null:
		_gezeigt = _h.anzeige.size()
	_chat.abschliessen()
	_nachtragen()
	_chat.laeuft(_h.laeuft)
	bewegt()


func _fragen(t: String, laut: bool) -> void:
	_chat.blase("ich", t)
	_gezeigt = _h.anzeige.size() + 1
	_chat.laeuft(true, "%s antwortet …" % m.name)
	Team.ansprechen(m.id, t, laut)
	bewegt()


func _sprechen() -> void:
	Sprache.verstummen(m)
	Sprache.umschalten(self, _gehoert)
	if Sprache.nimmt_auf():
		Sprache._selbst = true


func _gehoert(t: String) -> void:
	if t.strip_edges() and is_inside_tree():
		_fragen(t.strip_edges(), true)


func _sprachzustand(_z: String) -> void:
	_mikro.visible = Sprache.hoert()
	var meins: bool = Sprache.besitzer == self
	TeamUI.mikro_an(_mikro, meins and Sprache.nimmt_auf())
	_chat._mikro.visible = false
	_mikrotext.text = "Zum Sprechen erst den Spracherkenner laden: Mikrofon auf der Tastatur antippen." if not Sprache.hoert() else "Ich höre zu …" if meins and Sprache.nimmt_auf() else "Verstehe …" if meins and Sprache.text_zustand() else "Antippen und sprechen"
	bewegt()


func _auffrischen() -> void:
	var s := "%s|%s" % [m.zustand, _sicher]
	if s != _stand:
		_stand = s
		UI.leeren(_kopf)
		_kopf.add_child(UI.dehnen(TeamUI.kopf(m, 31)))
		_kopf.add_child(TeamUI.zustand(m, 23))
		_kopf.add_child(UI.symbol("rueck", func() -> void: schliessen.emit(), 56))
		(_kopf.get_child(-1) as Button).icon = load("res://icons/z_zu.svg")
		UI.leeren(_knoepfe)
		if _sicher:
			_knoepfe.add_child(UI.knopf("Wirklich entlassen", func() -> void: Team.entlassen_(m.id), true, 22))
			_knoepfe.add_child(UI.knopf("Nein", _entlassen.bind(false), false, 22))
		else:
			_knoepfe.add_child(UI.knopf("Auftrag geben", _auftrag, m.zustand == "bereit", 22))
			if m.zustand in ["pause", "fehler"]:
				_knoepfe.add_child(UI.knopf("Weiter", func() -> void: Team.weiter(m.id), true, 22))
			elif m.beschaeftigt():
				_knoepfe.add_child(UI.knopf("Pause", func() -> void: Team.pause(m.id), false, 22))
			_knoepfe.add_child(UI.knopf("Entlassen", _entlassen.bind(true), false, 22))
	var t := m.taetigkeit
	if m.beschaeftigt() and m.aufgabe:
		t += "  ·  %s dran" % TeamUI.dauer(m.dauer()) + ("  ·  %d %%" % roundi(m.fortschritt * 100) if m.fortschritt >= 0 else "")
	if m.warteschlange:
		t += "  ·  %d in der Warteschlange" % m.warteschlange.size()
	_tut.text = t
	var nr := "%s%s" % [m.frage.get("seit", ""), m.frage.get("text", "")]
	if nr != _fragenr:
		_fragenr = nr
		UI.leeren(_frageplatz)
		if m.frage:
			var k := UI.karte(18, Color(1.0, 0.76, 0.25, 0.15), 24)
			k.add_child(FrageFeld.new(m, 25))
			_frageplatz.add_child(k)
		bewegt()
	zeichnen.emit()


func _entlassen(frage: bool) -> void:
	_sicher = frage
	_auffrischen()


func _auftrag() -> void:
	var v := TeamUI.fenster(flaeche, 780)
	v.add_child(UI.text("Auftrag für " + m.name, 32, 700))
	v.add_child(TeamUI.absatz("Kommt dran, sobald der jetzige Schritt fertig ist." if m.beschaeftigt() or m.zustand == "pause" else "%s fängt sofort an." % m.name, 23, 440, UI.LEISE))
	v.add_child(TextEingabe.new("Was soll %s tun?" % m.name, 25, func(t: String) -> void:
		Team.auftrag(m.id, t)
		tastatur(false)
		v.get_meta("fenster").queue_free(), "Abschicken", "", 140))
	bewegt()
