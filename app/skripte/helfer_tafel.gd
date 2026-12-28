class_name HelferTafel
extends MitTastatur
## Sprechblase des Helfers, 820x620: Gespräch, Mikrofon, Rückfragen vor Befehlen und wohin er soll.

signal schliessen
signal wohin(was: String)
signal gesprochen(t: String)

var kopf: HelferKopf
var _titel: Label
var _chat: ChatAnsicht
var _frage: VBoxContainer
var _mikro: Button
var _mikrotext: Label
var _folgen: Button
var _neu := []


func _init(k: HelferKopf = null) -> void:
	kopf = k


func aufbauen() -> void:
	var v := UI.spalte(12)
	rand(26, 22).add_child(v)
	var o := UI.zeile(10)
	v.add_child(o)
	_titel = UI.text("ChefAI", 34, 720)
	o.add_child(UI.dehnen(_titel))
	_folgen = UI.knopf("", func() -> void: wohin.emit("setzen" if Einst.hole("helfer") == "folgt" else "folgen"), false, 23)
	o.add_child(_folgen)
	o.add_child(UI.knopf("Neu", func() -> void:
		kopf.vergessen()
		_chat.leeren()
		_begruessen(), false, 23))
	o.add_child(UI.symbol("zu", func() -> void: schliessen.emit(), 60))
	_frage = UI.spalte(12)
	v.add_child(_frage)
	_chat = ChatAnsicht.new("Schreib deinem Helfer", 25)
	_chat.abgeschickt.connect(func(t: String) -> void: sagen(t))
	_chat.gestoppt.connect(kopf.abbrechen)
	v.add_child(_chat)
	_chat._mikro.visible = false
	var u := UI.zeile(14)
	v.add_child(u)
	_mikro = UI.symbol("mikro", func() -> void: gesprochen.emit("?"), 80, UI.AKZENT)
	u.add_child(_mikro)
	_mikrotext = TeamUI.absatz("", 23, 500, UI.LEISE, 2)
	_mikrotext.size_flags_vertical = SIZE_SHRINK_CENTER
	u.add_child(_mikrotext)
	kopf.stueck.connect(func(t: String) -> void:
		_chat.stueck(t)
		bewegt())
	kopf.schritt.connect(func(t: String) -> void:
		_chat.abschliessen()
		_chat.blase("schritt", t)
		bewegt())
	kopf.antwort.connect(func(_t: String) -> void: _ende(""))
	kopf.fehler.connect(_ende)
	kopf.frage.connect(func(_t: String, _i: String) -> void: _frage_zeigen())
	kopf.stand.connect(func(_z: String) -> void: _frage_zeigen())
	Sprache.zustand.connect(func(_z: String) -> void: _sprachzustand())
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "helfer":
			_sprachzustand())
	_begruessen()
	_sprachzustand()
	_frage_zeigen()


func _begruessen() -> void:
	_chat.blase("schritt", "Frag mich etwas oder gib mir einen Auftrag: Apps, Linux, Licht oder deine Agents." if HelferKopf.anbieter() else "Mir fehlt noch ein API-Key: Einstellungen, KI-Zugänge.")


func sagen(t: String) -> void:
	_chat.blase("ich", t)
	_chat.laeuft(true, "Denkt nach …")
	kopf.senden(t)
	bewegt()


func _ende(meldung: String) -> void:
	_chat.abschliessen()
	_chat.laeuft(false)
	if meldung:
		_chat.blase("fehler", meldung)
	bewegt()


func _frage_zeigen() -> void:
	UI.leeren(_frage)
	_frage.visible = not kopf.offen.is_empty()
	if kopf.offen:
		var k := UI.karte(18, Color(0.26, 0.16, 0.08), 24)
		_frage.add_child(k)
		var v := UI.spalte(10)
		k.add_child(v)
		v.add_child(TeamUI.absatz("Darf ich? " + String(kopf.offen.titel), 26, 660, Color.WHITE, 2))
		v.add_child(TeamUI.absatz(String(kopf.offen.inhalt), 22, 450, Color(1, 0.82, 0.62), 6))
		var z := UI.zeile(12)
		v.add_child(z)
		z.add_child(UI.knopf("Erlauben", func() -> void: kopf.entscheiden(true), true, 26))
		z.add_child(UI.knopf("Ablehnen", func() -> void: kopf.entscheiden(false), false, 26))
	bewegt()


func _sprachzustand() -> void:
	_folgen.text = "Setz dich" if Einst.hole("helfer") == "folgt" else "Folg mir"
	_mikro.visible = Sprache.hoert()
	_chat._mikro.visible = false
	var meins: bool = Sprache.besitzer == kopf
	TeamUI.mikro_an(_mikro, meins and Sprache.nimmt_auf())
	_mikrotext.text = "Zum Sprechen erst den Spracherkenner laden: Mikrofon auf der Tastatur antippen." if not Sprache.hoert() else "Ich höre zu …" if meins and Sprache.nimmt_auf() else "Verstehe …" if meins and Sprache.text_zustand() else "Klick mich an und sprich"
	bewegt()
