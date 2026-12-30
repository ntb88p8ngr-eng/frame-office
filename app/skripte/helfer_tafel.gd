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
var _stimme: Button
var _folgen: Button
var _liste: Control                          ## früherer Gespräche, liegt über dem Chat
var _unten: Control
var _verlauf: Button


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
	_verlauf = UI.knopf("Verlauf", func() -> void: verlauf(_liste == null), false, 23)
	o.add_child(_verlauf)
	o.add_child(UI.knopf("Neu", func() -> void:
		kopf.vergessen()
		verlauf(false), false, 23))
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
	_unten = u
	_mikro = UI.symbol("mikro", func() -> void: gesprochen.emit("?"), 80, UI.AKZENT)
	u.add_child(_mikro)
	_mikrotext = TeamUI.absatz("", 23, 500, UI.LEISE, 2)
	_mikrotext.size_flags_vertical = SIZE_SHRINK_CENTER
	u.add_child(UI.dehnen(_mikrotext))
	_stimme = UI.knopf("", func() -> void:
		var n := "direkt_ton" if Einst.hole("helfer_direkt") else "helfer_stimme"
		Einst.setze(n, not Einst.hole(n)), false, 21)
	u.add_child(_stimme)
	Ki.schluessel_geaendert.connect(func(_a: String) -> void:
		_sprachzustand()
		if not kopf.laeuft() and not kopf.zeilen:
			_aufschlagen())
	kopf.direkt.phase.connect(func(t: String) -> void:
		_chat.laeuft(true, t)
		_sprachzustand())
	kopf.direkt.aufnahme.connect(func(z: Dictionary) -> void:
		var blase := _chat.blase("ich", z.text)
		var w: WeakRef = weakref(blase)
		var aktualisieren := func(neu: Dictionary) -> void:
			if is_same(z, neu) and w.get_ref():
				w.get_ref().text = ChatAnsicht._bb(neu.text)
				bewegt()
		kopf.direkt.mitschrift.connect(aktualisieren)
		blase.tree_exiting.connect(func() -> void:
			if is_instance_valid(kopf) and is_instance_valid(kopf.direkt):
				kopf.direkt.mitschrift.disconnect(aktualisieren))
		bewegt())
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
	Sprache.spricht.connect(func(wer: Object, _an: bool) -> void:
		if wer == kopf:
			_sprachzustand())
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "helfer_direkt" and not kopf.laeuft() and not kopf.zeilen:
			_aufschlagen()
		if n in ["helfer", "helfer_stimme", "helfer_direkt", "direkt_ton", "direkt_weiter"]:
			_sprachzustand())
	kopf.gewechselt.connect(_aufschlagen)
	Abo.geaendert.connect(func() -> void:
		if kopf.zeilen.is_empty():
			_aufschlagen())
	_aufschlagen()
	_sprachzustand()
	_frage_zeigen()


## Zeigt das offene Gespräch
func _aufschlagen() -> void:
	_chat.leeren()
	_chat.laeuft(false)
	if kopf.zeilen.is_empty():
		_begruessen()
	for z: Dictionary in kopf.zeilen.slice(-60):
		_chat.blase(z.art, z.text)
	_chat.abschliessen()
	bewegt()


## Liste der früheren Gespräche auf oder zu
func verlauf(auf: bool) -> void:
	if auf and kopf.g == kopf.direkt:
		kopf.abbrechen()
	if _liste:
		_liste.queue_free()
		_liste = null
	_verlauf.text = "Zurück" if auf else "Verlauf"
	_chat.visible = not auf
	_unten.visible = not auf
	if auf:
		_liste = kopf.archiv.ansicht(func(id: String) -> void:
			kopf.oeffnen(id)
			verlauf(false), func() -> String: return kopf.kennung, 23)
		_chat.add_sibling(_liste)
	bewegt()


func _begruessen() -> void:
	_chat.blase("schritt", "Frag mich etwas oder gib mir einen Auftrag für Apps, Linux, Licht oder deine Agents." if HelferKopf.bereit() else "Bitte richte deinen OpenAI-Key unter Einstellungen → KI-Zugänge ein." if Einst.hole("helfer_direkt") else "Mir fehlt noch dein Claude-Abo oder ein API-Key unter Einstellungen → KI-Zugänge.")


func sagen(t: String) -> void:
	if _liste:
		verlauf(false)
	_chat.blase("ich", t)
	_chat.laeuft(true, "Denkt nach …")
	kopf.senden(t)
	bewegt()


func _ende(meldung: String) -> void:
	_chat.abschliessen()
	_chat.laeuft(false)
	if meldung:
		_chat.blase("fehler", meldung)
	_sprachzustand()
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
	var live: bool = Einst.hole("helfer_direkt")
	_titel.text = "ChefAI · OpenAI" if live else "ChefAI"
	_titel.clip_text = true
	_stimme.tooltip_text = "KI-Stimme von OpenAI. Stummschalten beendet die aktuelle Antwort." if live else "Vorlesen sendet Antworttexte an OpenAI und kann Kosten verursachen."
	_stimme.text = ("OpenAI liest vor" if Sprache.bereit() else "OpenAI-Key fehlt") if Einst.hole("helfer_stimme") else "Nur Text"
	_mikro.visible = Sprache.hoert()
	_chat._mikro.visible = false
	var meins: bool = Sprache.besitzer == kopf
	TeamUI.mikro_an(_mikro, meins and Sprache.nimmt_auf())
	if live:
		_stimme.text = "KI-Stimme an" if Einst.hole("direkt_ton") else "Nur Text"
		_mikro.visible = Sprache.bereit()
		if not Sprache.bereit():
			_mikrotext.text = "OpenAI-Key fehlt · Einstellungen → KI-Zugänge"
		elif meins and Sprache.nimmt_auf():
			_mikrotext.text = "Mikrofon an · " + Sprache.kurz()
			_chat.zustand("Ich höre zu …" if Sprache.offen() else "Mikrofon wird geöffnet …")
		elif kopf.direkt.ton.spielt():
			_mikrotext.text = "Antippen zum Unterbrechen"
			_chat.zustand("ChefAI spricht …")
		else:
			_mikrotext.text = "OpenAI · Folgerunden aktiv" if Einst.hole("direkt_weiter") and Einst.hole("direkt_ton") else "Direkt mit OpenAI sprechen"
		bewegt()
		return
	_mikrotext.text = "Zum Sprechen erst den Spracherkenner laden: Mikrofon auf der Tastatur antippen." if not Sprache.hoert() else Sprache.kurz() if meins and Sprache.kurz() else "Klick mich an und sprich"
	bewegt()
