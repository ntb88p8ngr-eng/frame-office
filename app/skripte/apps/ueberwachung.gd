extends AppBasis
## Zentrale für alle KI-Leute: Übersicht, Ziel, Einstellen, Projekte, Kosten und Grenzen.

const REITER := [["uebersicht", "Übersicht"], ["ziel", "Ziel und Plan"], ["einstellen", "Einstellen"], ["projekte", "Projekte"], ["grenzen", "Kosten und Grenzen"]]

var _knoepfe := {}
var _inhalt: VBoxContainer
var _reiter := ""
var _karten := {}
var _raster: GridContainer
var _kopfzeile: Label
var _leer: Control
var _zielfeld: VBoxContainer
var _zielstand := ""
var _geld: VBoxContainer
var _geldstand := ""
var _faellig: Timer


func bauen() -> void:
	rate = 4.0
	var leiste := UI.zeile(10)
	for r: Array in REITER:
		var b := UI.knopf(r[1], func() -> void: _wechseln(r[0]), false, 27)
		_knoepfe[r[0]] = b
		leiste.add_child(b)
	var v := rahmen("Überwachung", [] if os.hochkant else [leiste])
	if os.hochkant:                            # fünf Reiter passen nicht neben den Titel
		v.add_child(leiste)
	_inhalt = UI.spalte(20)
	_inhalt.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_inhalt)
	_faellig = Timer.new()
	_faellig.one_shot = true
	_faellig.wait_time = 0.3
	_faellig.timeout.connect(_auffrischen)
	add_child(_faellig)
	var bald := func(_a: Variant = null) -> void:
		if is_visible_in_tree() and _faellig.is_stopped():
			_faellig.start()
	for s in [Team.eingestellt, Team.entlassen, Team.geaendert, Team.frage_gestellt, Team.frage_beantwortet]:
		s.connect(bald)
	Team.ziel_geaendert.connect(bald)
	Team.projekt_geaendert.connect(bald)
	Ki.schluessel_geaendert.connect(func(_a: String) -> void:
		if _reiter in ["einstellen", "projekte"] and not _tippt():
			_wechseln(_reiter))
	_wechseln("uebersicht")


## ziel: Kennung einer Person oder eines Reiters
func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and _knoepfe.has(ziel):
		_wechseln(ziel)
	elif ziel is String and Team.finden(ziel):
		_wechseln("uebersicht")
		_mehr(Team.finden(ziel))
	_auffrischen()


func _tippt() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and is_ancestor_of(f)


func _wechseln(r: String) -> void:
	_reiter = r
	for k: String in _knoepfe:
		_knoepfe[k].add_theme_stylebox_override("normal", _knopfbox(k == r))
		_knoepfe[k].add_theme_color_override("font_color", Color(0.09, 0.04, 0) if k == r else UI.TEXT)
	UI.leeren(_inhalt)
	_karten.clear()
	match r:
		"uebersicht": _uebersicht()
		"ziel": _ziel()
		"einstellen": _einstellen()
		"projekte": _projekte()
		"grenzen": _grenzen()
	_auffrischen()


func _knopfbox(an: bool) -> StyleBoxFlat:
	var s := UI.box(Color(UI.AKZENT, 0.88) if an else UI.KARTE_HELL, 20, 14)
	s.content_margin_left = 24
	s.content_margin_right = 24
	return s


func _auffrischen() -> void:
	var n := Team.fragende().size()
	_knoepfe.uebersicht.text = "Übersicht" if n == 0 else "Übersicht  ·  1 Frage" if n == 1 else "Übersicht  ·  %d Fragen" % n
	match _reiter:
		"uebersicht": _karten_abgleichen()
		"ziel": _ziel_malen()
		"grenzen": _geld_malen()


# ------------------------------------------------------------------ Übersicht
func _uebersicht() -> void:
	var z := UI.zeile(14)
	_kopfzeile = TeamUI.einzeiler("", 28, 520, UI.LEISE)
	z.add_child(_kopfzeile)
	z.add_child(UI.knopf("Neues Ziel" if Team.ziel_stand in ["", "fertig"] else "Ziel ändern", func() -> void: ZielEingabe.oeffnen(self, 1200, 31, _auffrischen), true, 26))
	z.add_child(UI.knopf("Alle anhalten", func() -> void:
		for m in Team.alle():
			Team.pause(m.id), false, 26))
	z.add_child(UI.knopf("Alle weiter", func() -> void:
		for m in Team.alle():
			Team.weiter(m.id), false, 26))
	_inhalt.add_child(z)
	_leer = leerhinweis("Noch niemand im Büro", "Setz ein Ziel, dann stellt der Büroleiter Leute ein. Oder stell selbst jemanden ein.")
	_inhalt.add_child(_leer)
	_raster = GridContainer.new()
	_raster.columns = 2 if os.hochkant else 3
	_raster.add_theme_constant_override("h_separation", 22)
	_raster.add_theme_constant_override("v_separation", 22)
	var r := UI.rolle(_raster)
	r.set_meta("raster", true)
	_inhalt.add_child(r)


func _karten_abgleichen() -> void:
	var l := Team.alle()
	l.sort_custom(func(a: Mitarbeiter, b: Mitarbeiter) -> bool: return (0 if a.ist_leiter() else a.platz + 1) < (0 if b.ist_leiter() else b.platz + 1))
	_leer.visible = l.is_empty()
	_raster.get_parent().visible = not l.is_empty()
	var arbeiten := l.filter(func(m: Mitarbeiter) -> bool: return m.zustand in ["denkt", "arbeitet"]).size()
	var fragen := Team.fragende().size()
	var h: Dictionary = Team.verbrauch.get(Team.heute(), {"usd": 0.0, "tokens": 0})
	_kopfzeile.text = "%s%s  ·  heute %s, %s Tokens" % ["%d arbeiten" % arbeiten if arbeiten != 1 else "1 arbeitet", "  ·  %d Fragen" % fragen if fragen > 1 else "  ·  1 Frage" if fragen else "", TeamUI.geld(h.usd), TeamUI.zahl(int(h.tokens))]
	for id: String in _karten.keys():
		if Team.finden(id) == null:
			_karten[id].queue_free()
			_karten.erase(id)
	for m in l:
		if not _karten.has(m.id):
			_karten[m.id] = Karte.new(m, self)
			_raster.add_child(_karten[m.id])
		_karten[m.id].auffrischen()
	for i in l.size():
		_raster.move_child(_karten[l[i].id], i)


class Karte extends PanelContainer:
	var m: Mitarbeiter
	var app: AppBasis
	var _oben: HBoxContainer
	var _auf: Label
	var _tut: Label
	var _balken: Control
	var _bild: BildFeld
	var _bildrahmen: PanelContainer
	var _frageplatz: VBoxContainer
	var _werte: Label
	var _unten: HBoxContainer
	var _alt := ""
	var _fragenr := "-"

	func _init(m_: Mitarbeiter, app_: AppBasis) -> void:
		m = m_
		app = app_
		add_theme_stylebox_override("panel", UI.box(UI.KARTE, 30, 24))
		custom_minimum_size = Vector2(540, 0)
		size_flags_horizontal = SIZE_EXPAND_FILL
		size_flags_vertical = SIZE_FILL
		mouse_filter = MOUSE_FILTER_PASS
		var v := UI.spalte(12)
		add_child(v)
		_oben = UI.zeile(12)
		v.add_child(_oben)
		_auf = TeamUI.absatz("", 26, 580, UI.TEXT, 2)
		v.add_child(_auf)
		_tut = TeamUI.absatz("", 23, 450, UI.LEISE, 2)
		v.add_child(_tut)
		_balken = Control.new()
		v.add_child(_balken)
		_bildrahmen = UI.karte(6, Color(0, 0, 0, 0.35), 18)
		_bildrahmen.custom_minimum_size.y = 190
		_bild = BildFeld.new(640)
		_bildrahmen.add_child(_bild)
		v.add_child(_bildrahmen)
		_frageplatz = UI.spalte(0)
		v.add_child(_frageplatz)
		var luft := Control.new()
		luft.size_flags_vertical = SIZE_EXPAND_FILL
		luft.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(luft)
		_werte = TeamUI.einzeiler("", 22, 500, UI.LEISE)
		v.add_child(_werte)
		_unten = UI.zeile(10)
		v.add_child(_unten)

	func auffrischen() -> void:
		var s := "%s|%s" % [m.zustand, m.fortschritt]
		if s != _alt:
			_alt = s
			UI.leeren(_oben)
			_oben.add_child(UI.dehnen(TeamUI.kopf(m, 30)))
			_oben.add_child(TeamUI.zustand(m, 21))
			UI.leeren(_unten)
			_unten.add_child(UI.knopf("Auftrag", func() -> void: app._auftrag(m), m.zustand == "bereit", 21))
			if m.zustand in ["pause", "fehler"]:
				_unten.add_child(UI.knopf("Weiter", func() -> void: Team.weiter(m.id), true, 21))
			elif m.beschaeftigt():
				_unten.add_child(UI.knopf("Pause", func() -> void: Team.pause(m.id), false, 21))
			_unten.add_child(UI.knopf("Reden", func() -> void: app._reden(m), false, 21))
			_unten.add_child(UI.knopf("Mehr", func() -> void: app._mehr(m), false, 21))
			UI.leeren(_balken)
			_balken.visible = m.fortschritt >= 0
			if m.fortschritt >= 0:
				var b := TeamUI.balken(m.fortschritt, TeamUI.ZUSTANDSFARBEN.get(m.zustand, UI.AKZENT), 10)
				b.set_anchors_preset(PRESET_TOP_WIDE)
				b.custom_minimum_size.y = 10
				_balken.custom_minimum_size.y = 10
				_balken.add_child(b)
		_auf.text = m.aufgabe if m.aufgabe else "Noch kein Ziel" if m.ist_leiter() else "Keine Aufgabe"
		_tut.text = m.taetigkeit + ("\nDanach: " + m.warteschlange[0] if m.warteschlange else "")
		_bildrahmen.visible = not m.bilder.is_empty() and m.frage.is_empty()
		_bild.zeige(m.bilder[-1] if m.bilder else "")
		_werte.text = TeamUI.verbrauch(m) + ("  ·  %s dran" % TeamUI.dauer(m.dauer()) if m.beschaeftigt() else "")
		var nr := "%s%s" % [m.frage.get("seit", ""), m.frage.get("text", "")]
		if nr != _fragenr:
			_fragenr = nr
			UI.leeren(_frageplatz)
			add_theme_stylebox_override("panel", UI.box(Color(1.0, 0.76, 0.25, 0.12) if m.frage else UI.KARTE, 30, 24))
			if m.frage:
				_frageplatz.add_child(FrageFeld.new(m, 25))


func _auftrag(m: Mitarbeiter) -> void:
	var v := TeamUI.fenster(self, 1100)
	v.add_child(UI.text("Auftrag für " + m.name, 38, 700))
	if m.beschaeftigt() or m.zustand == "pause":
		v.add_child(TeamUI.absatz("%s arbeitet noch. Dein Auftrag kommt danach dran und stört nicht." % m.name, 26, 440, UI.LEISE))
	v.add_child(TextEingabe.new("Was soll %s tun?" % m.name, 30, func(t: String) -> void:
		Team.auftrag(m.id, t)
		v.get_meta("fenster").queue_free()))


func _reden(m: Mitarbeiter) -> void:
	var g := ColorRect.new()
	g.color = Color(0, 0, 0, 0.62)
	g.set_anchors_preset(PRESET_FULL_RECT)
	add_child(g)
	var h := Control.new()
	h.anchor_left = 0.5
	h.anchor_right = 0.5
	h.anchor_bottom = 1.0
	h.offset_left = -500
	h.offset_right = 500
	h.offset_top = 70
	h.offset_bottom = -60
	g.add_child(h)
	var t := GespraechsTafel.new(m)
	t.eigene_tastatur = false
	t.schliessen.connect(g.queue_free)
	h.add_child(t)


func _mehr(m: Mitarbeiter) -> void:
	var v := TeamUI.fenster(self, 1640)
	var fenster: Control = v.get_meta("fenster")
	var o := UI.zeile(14)
	o.add_child(UI.dehnen(TeamUI.kopf(m, 38)))
	o.add_child(TeamUI.zustand(m, 25))
	v.add_child(o)
	var h := UI.zeile(26)
	h.custom_minimum_size.y = 620
	v.add_child(h)
	var k := UI.karte(22, Color(0, 0, 0, 0.35), 24)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	k.size_flags_stretch_ratio = 1.4
	h.add_child(k)
	var l := TeamUI.laufschrift(23)
	k.add_child(l)
	var r := UI.spalte(14)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(r)
	if m.bilder:
		var b := BildFeld.new(900)
		b.custom_minimum_size.y = 290
		b.zeige(m.bilder[-1])
		r.add_child(b)
	r.add_child(TeamUI.ueberschrift("Laufender Prompt", 23))
	var p := TeamUI.absatz(m.prompt if m.prompt else "Noch keiner", 23, 440, Color(1, 1, 1, 0.82))
	r.add_child(UI.rolle(p))
	r.add_child(TeamUI.absatz("%s  ·  %s\n%s" % [m.programm, Ki.modellname(m.anbieter, m.modell), TeamUI.verbrauch(m)] + ("\n" + m.hinweis if m.hinweis else ""), 23, 500, UI.LEISE))
	var schreiben := func(x: Mitarbeiter) -> void:
		if x == m and is_instance_valid(l):
			l.text = TeamUI.protokoll(m, 80, [], 900)
	Team.geaendert.connect(schreiben)
	fenster.tree_exited.connect(func() -> void: Team.geaendert.disconnect(schreiben))
	schreiben.call(m)
	var u := UI.zeile(14)
	u.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(u)
	if m.beschaeftigt() or m.zustand == "pause":
		u.add_child(UI.knopf("Aufgabe abbrechen", func() -> void:
			Team.stopp(m.id)
			fenster.queue_free(), false, 27))
	var sicher := [false]
	var e := UI.knopf("Entlassen", Callable(self, "_nichts"), false, 27)
	e.pressed.connect(func() -> void:
		if sicher[0]:
			Team.entlassen_(m.id)
			fenster.queue_free()
		sicher[0] = true
		e.text = "Wirklich entlassen?")
	u.add_child(e)
	u.add_child(UI.knopf("Schließen", fenster.queue_free, true, 27))


func _nichts() -> void:
	pass


# ------------------------------------------------------------------ Ziel und Plan
func _ziel() -> void:
	_zielstand = ""
	_zielfeld = UI.spalte(22)
	_inhalt.add_child(UI.rolle(_zielfeld))


func _ziel_malen() -> void:
	var s := JSON.stringify([Team.ziel, Team.ziel_stand, Team.plan, Team.ziel_kosten, Team.budget_ziel(), Team.leute.size()])
	if s == _zielstand:
		return
	_zielstand = s
	UI.leeren(_zielfeld)
	var k := UI.karte(32, UI.KARTE, 34)
	_zielfeld.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	v.add_child(TeamUI.absatz(Team.ziel if Team.ziel else "Noch kein Ziel", 38, 680, UI.TEXT if Team.ziel else UI.LEISE))
	if Team.ziel:
		var z := UI.zeile(18)
		z.add_child(TeamUI.balken(Team.ziel_fortschritt(), UI.GRUEN if Team.ziel_stand == "fertig" else UI.AKZENT, 20))
		z.add_child(UI.text("%d %%" % roundi(Team.ziel_fortschritt() * 100), 28, 640))
		v.add_child(z)
		v.add_child(TeamUI.einzeiler("%s  ·  %s von %s verbraucht" % [{"laeuft": "Läuft", "pause": "Angehalten", "fertig": "Erreicht"}.get(Team.ziel_stand, "Offen"), TeamUI.geld(Team.ziel_kosten), TeamUI.geld(Team.budget_ziel())], 25, 480, UI.LEISE))
	var u := UI.zeile(14)
	v.add_child(u)
	u.add_child(UI.knopf("Ziel ändern" if Team.ziel_stand in ["laeuft", "pause"] else "Neues Ziel", func() -> void: ZielEingabe.oeffnen(self, 1200, 31, _auffrischen), true, 27))
	if Team.ziel_stand == "laeuft":
		u.add_child(UI.knopf("Alle anhalten", func() -> void: Team.ziel_pause(true), false, 27))
	elif Team.ziel_stand == "pause":
		u.add_child(UI.knopf("Weitermachen", func() -> void: Team.ziel_pause(false), false, 27))
	if Team.ziel_stand in ["laeuft", "pause"]:
		u.add_child(UI.knopf("Abschließen", func() -> void: Team.ziel_abschliessen("Vom Chef beendet."), false, 27))
	if Team.plan:
		_zielfeld.add_child(TeamUI.ueberschrift("Plan des Büroleiters", 27))
	for p: Dictionary in Team.plan:
		_zielfeld.add_child(TeamUI.planzeile(p, 30))


# ------------------------------------------------------------------ Einstellen
func _einstellen() -> void:
	var v := UI.spalte(0)
	_inhalt.add_child(UI.rolle(v))
	if Team.leute.size() >= Team.PLAETZE:
		v.add_child(TeamUI.absatz("Alle acht Plätze sind besetzt. Entlass erst jemanden in der Übersicht.", 30, 480, UI.LEISE))
		return
	var f := EinstellForm.new(29)
	v.add_child(f)
	f.fertig.connect(func(m: Mitarbeiter) -> void:
		os.hinweis("%s ist eingestellt" % m.name, "Der Arbeitsplatz: %s." % Mitarbeiter.platzname(m.platz))
		_wechseln("uebersicht"))


# ------------------------------------------------------------------ Projekte
func _projekte() -> void:
	var k := UI.karte(24, UI.KARTE, 30)
	_inhalt.add_child(k)
	var v := UI.spalte(12)
	k.add_child(v)
	var z := UI.zeile(14)
	v.add_child(z)
	z.add_child(TeamUI.einzeiler("Jetzt: " + String(Team.projekt.get("name", "kein Projekt")), 30, 660))
	z.add_child(UI.knopf("Neues Projekt", _neues_projekt, false, 26))
	var h := UI.zeile(14)
	v.add_child(h)
	var r := LineEdit.new()
	r.placeholder_text = "GitHub-Repo, z. B. name/spiel (freiwillig)"
	r.text = Team.projekt.get("repo", "")
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(r)
	var t := LineEdit.new()
	t.secret = true
	t.placeholder_text = "GitHub-Token hinterlegt" if Ki.github_token() else "GitHub-Token (fein begrenzt, nur dieses Repo)"
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(t)
	var m := TeamUI.absatz("Mit Repo arbeiten alle in einem eigenen Zweig, nie direkt im Hauptzweig. Der Token bleibt in der geschützten Schlüsseldatei. An die Cloud geht er nur, damit Claude das Repo laden kann.", 23, 440, UI.LEISE)
	var sichern := func(_x: String = "") -> void:
		if t.text.strip_edges():
			Ki.setze_github_token(t.text)
			t.text = ""
			t.placeholder_text = "GitHub-Token hinterlegt"
		m.text = ("Gesichert." if r.text.strip_edges().is_empty() or Github.erlaubt(Team.projekt.repo) else "Gesichert. Schreiben dürfen deine Leute erst, wenn du das Repo in der App GitHub freigibst.") if Team.projekt_repo(r.text) else "Das ist keine Repo-Adresse. Schreib sie so: name/repo"
	r.text_submitted.connect(sichern)
	t.text_submitted.connect(sichern)
	h.add_child(UI.knopf("Einfügen", func() -> void: t.text = (await Zwischenablage.holen()).strip_edges().left(300), false, 25))
	h.add_child(UI.symbol("handy", func() -> void: SchwebeTastatur.jetzt.empfangen(func(x: String) -> void: t.text = x.strip_edges().left(300)), 64))
	h.add_child(UI.knopf("Sichern", sichern, true, 25))
	if Ki.github_token():
		h.add_child(UI.symbol("loeschen", func() -> void: Ki.setze_github_token(""), 64))
	v.add_child(m)
	var l := ArchivListe.new(27, self)
	_inhalt.add_child(l)
	l.vorfuehren.connect(func(id: String) -> void: _vorfuehren(id, false))
	l.erklaeren.connect(func(id: String) -> void: _vorfuehren(id, true))


func _neues_projekt() -> void:
	var v := TeamUI.fenster(self, 900)
	v.add_child(UI.text("Neues Projekt", 38, 700))
	var e := LineEdit.new()
	e.placeholder_text = "Name"
	e.max_length = 40
	v.add_child(e)
	var los := func(_t: String = "") -> void:
		if e.text.strip_edges():
			Team.projekt_neu(e.text)
			v.get_meta("fenster").queue_free()
			_wechseln("projekte")
	e.text_submitted.connect(los)
	v.add_child(TeamUI.absatz("Das jetzige Projekt bleibt im Archiv. Neue Aufträge gehören ab dann zum neuen.", 25, 440, UI.LEISE))
	v.add_child(UI.knopf("Anlegen", los, true, 30))


func _vorfuehren(id: String, mit_erklaerung: bool) -> void:
	var g := Control.new()
	g.set_anchors_preset(PRESET_FULL_RECT)
	add_child(g)
	os.leiste_zeigen(false)
	var v := Vorfuehrung.new()
	v.eigene_tastatur = false
	v.ready.connect(func() -> void:
		v.zeige(id)
		if mit_erklaerung:
			v.erklaeren(), CONNECT_ONE_SHOT)
	v.ende.connect(func() -> void:
		if v.projekt.is_empty():
			g.queue_free()
			os.leiste_zeigen(true))
	g.add_child(v)


# ------------------------------------------------------------------ Kosten und Grenzen
func _grenzen() -> void:
	var l := UI.spalte(20)
	_inhalt.add_child(UI.rolle(l))
	_geldstand = ""
	_geld = UI.spalte(14)
	var k := UI.karte(28, UI.KARTE, 32)
	k.add_child(_geld)
	l.add_child(k)
	_gruppe(l, "Grenzen", [
		["Höchstens je Auftrag", _regler("budget_auftrag", 0.5, 25, 0.5, TeamUI.geld)],
		["Höchstens je Ziel", _regler("budget_ziel", 2, 150, 1, TeamUI.geld)],
		["Bremse ohne Preisangabe, je Auftrag", _regler("tokens_auftrag", 100000, 3000000, 100000, func(w: float) -> String: return TeamUI.zahl(int(w)) + " Tokens")],
		["Leute, die der Büroleiter ohne Rückfrage einstellt", _regler("leiter_ohne_frage", 1, 8, 1, func(w: float) -> String: return "%d" % int(w))],
	])
	l.add_child(TeamUI.absatz("Kosten zeigt die App nur, wenn der Anbieter sie meldet. Das ist bei Claude mit eigener Cloud-Maschine so. Beim Büroleiter, bei Gesprächen und bei anderen Programmen siehst du Tokens, ihre Kosten stehen beim Anbieter und zählen hier nicht zum Budget.", 24, 440, UI.LEISE))
	var da := Ki.verfuegbare()
	var leiter: Array = [["Programm", TeamUI.wahl(da.map(func(a: String) -> String: return Ki.ANBIETER[a].programm), da, Einst.hole("leiter_anbieter") if Einst.hole("leiter_anbieter") in da else da[0], func(a: String) -> void:
		Einst.setze("leiter_anbieter", a)
		Einst.setze("leiter_modell", ""))]] if da else []
	leiter.append(["Sieht spätestens nach dem Rechten alle", _regler("leiter_takt", 5, 60, 5, func(w: float) -> String: return "%d Min." % int(w))])
	_gruppe(l, "Büroleiter (gilt ab der nächsten Einstellung)" if da else "Büroleiter", leiter)
	_gruppe(l, "Fragen und Stimmen", [
		["Bei offenen Fragen ins Büro kommen nach", _regler("frage_geduld", 30, 900, 30, func(w: float) -> String: return TeamUI.dauer(int(w)))],
		["Leute sprechen laut", UI.schalter(Einst.hole("stimme_agents"), func(w: bool) -> void: Einst.setze("stimme_agents", w))],
		["Mikrofon geht beim Ansprechen gleich an", UI.schalter(Einst.hole("sprechen_sofort"), func(w: bool) -> void: Einst.setze("sprechen_sofort", w))],
	])
	l.add_child(TeamUI.absatz("Mikrofon und Stimmen sind bereit." if Sprache.hoert() and Sprache.bereit() else "Das Mikrofon ist bereit. Laut sprechen die Leute mit einem OpenAI-Key, ohne ihn antworten sie als Text." if Sprache.hoert() else "Zum Sprechen lädst du den Spracherkenner (Einstellungen, Tastatur und Sprache) oder hinterlegst einen OpenAI-Key.", 24, 440, UI.GRUEN if Sprache.hoert() and Sprache.bereit() else UI.LEISE))
	l.add_child(UI.text("KI-Zugänge (API-Keys)", 27, 640, UI.LEISE))
	l.add_child(Zugaenge.new())


func _geld_malen() -> void:
	var s := JSON.stringify([Team.verbrauch, Team.ziel_kosten, Team.alle().map(func(m: Mitarbeiter) -> Array: return [m.name, TeamUI.verbrauch(m)])])
	if s == _geldstand:
		return
	_geldstand = s
	UI.leeren(_geld)
	var h: Dictionary = Team.verbrauch.get(Team.heute(), {"usd": 0.0, "tokens": 0})
	var alles := 0.0
	for t: String in Team.verbrauch:
		alles += float(Team.verbrauch[t].usd)
	var z := UI.zeile(60)
	_geld.add_child(z)
	for q: Array in [["Heute", TeamUI.geld(h.usd)], ["Tokens heute", TeamUI.zahl(int(h.tokens))], ["Dieses Ziel", "%s von %s" % [TeamUI.geld(Team.ziel_kosten), TeamUI.geld(Team.budget_ziel())]], ["Letzte 40 Tage", TeamUI.geld(alles)]]:
		var v := UI.spalte(2)
		v.add_child(UI.text(q[0], 24, 520, UI.LEISE))
		v.add_child(UI.text(q[1], 38, 660))
		z.add_child(v)
	if Team.alle():
		_geld.add_child(UI.trenner())
	for m in Team.alle():
		var p := UI.zeile(14)
		p.add_child(TeamUI.gesicht(m.farbe, m.name, 40))
		p.add_child(UI.text(m.name, 26, 620))
		p.add_child(TeamUI.einzeiler(m.rolle, 24, 440, UI.LEISE))
		p.add_child(UI.text(TeamUI.verbrauch(m), 25, 520))
		_geld.add_child(p)


func _regler(schluessel: String, von: float, bis: float, schritt: float, zeigen: Callable) -> HBoxContainer:
	var z := UI.zeile(20)
	z.custom_minimum_size.x = 760
	var t := UI.text(zeigen.call(float(Einst.hole(schluessel))), 26, 560, UI.LEISE)
	t.custom_minimum_size.x = 210
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	z.add_child(UI.regler(von, bis, float(Einst.hole(schluessel)), func(w: float) -> void:
		Einst.setze(schluessel, int(w) if Einst.STANDARD[schluessel] is int else w)
		t.text = zeigen.call(w), schritt))
	z.add_child(t)
	return z


func _gruppe(l: VBoxContainer, titel: String, zeilen: Array) -> void:
	l.add_child(UI.text(titel, 27, 640, UI.LEISE))
	var k := UI.karte(28, UI.KARTE, 32)
	l.add_child(k)
	var v := UI.spalte(14)
	k.add_child(v)
	for i in zeilen.size():
		var h := UI.zeile(26)
		h.custom_minimum_size.y = 64
		h.add_child(UI.dehnen(UI.text(zeilen[i][0], 28, 500)))
		var c: Control = zeilen[i][1]
		if c is HFlowContainer:
			c.custom_minimum_size.x = 900
			c.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(c)
		v.add_child(h)
		if i < zeilen.size() - 1:
			v.add_child(UI.trenner())
