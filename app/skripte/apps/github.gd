extends AppBasis
## GitHub: anmelden, Repos für die Agents freigeben, sehen, wer was committet hat, Pull Requests anlegen. Die Arbeit macht der Autoload "Github".

const ZIELE := [["commits", "Commits"], ["repos", "Repos"], ["prs", "Pull Requests"], ["konto", "Konto"]]
## QR-Code für https://github.com/login/device, Zeile für Zeile als Bitmuster
const QR := [0x1fd43f7f, 0x105b6841, 0x174de55d, 0x1751185d, 0x1747825d, 0x10424f41, 0x1fd5557f, 0x10ca00, 0x16edd84b, 0x73f3f71, 0x4c265a6, 0x52ae7d1, 0xcea1a0c, 0x179c8a47, 0x1d604747, 0x1a9aa7f2, 0x249071a, 0x411802e, 0x17470174, 0x4a83c74, 0x879bdfc, 0x15e11f, 0x1fdb975a, 0x1059011a, 0x174c69f5, 0x1757f2ba, 0x17588125, 0x1046c1aa, 0x1fd5c7c2]
const MAX_ZEILEN := 260

var _seite := "commits"
var _knoepfe := {}
var _inhalt: VBoxContainer
var _wer := ""                         ## Filter: Name eines Agents, "" für alle
var _wahl := ""                        ## gewählter Commit
var _code := {}
var _filter := ""
var _lauf := 0
var _abdruck := ""
var _uhr: Timer
var _mono: SystemFont


func bauen() -> void:
	rate = 0.5
	_mono = SystemFont.new()
	_mono.font_names = ["Hack", "Noto Sans Mono", "DejaVu Sans Mono", "Liberation Mono", "monospace"]
	var l := []
	for z: Array in ZIELE:
		var b := UI.knopf(z[1], func() -> void: _zeige(z[0]), false, 27)
		b.custom_minimum_size = Vector2(170, 70)
		_knoepfe[z[0]] = b
		l.append(b)
	l.append(UI.symbol("neu", func() -> void:
		Github.laden(true)
		if _seite == "repos":
			Github.repos_laden(), 70))
	var v := rahmen("GitHub", l)
	_inhalt = UI.spalte(18)
	_inhalt.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_inhalt)
	Github.geaendert.connect(func() -> void:
		if is_visible_in_tree():
			_zeige(_seite, false))
	Team.projekt_geaendert.connect(func() -> void:
		if is_visible_in_tree():
			_zeige(_seite, false))
	Github.geraetecode.connect(func(s: Dictionary) -> void:
		_code = s if s.art == "code" else {}
		if s.art == "fertig":
			os.hinweis("GitHub", "Angemeldet als %s." % Github.nutzer.get("login", ""))
			_seite = "repos"
		elif s.art == "fehler":
			os.hinweis("GitHub", s.text, "", Callable(), 10.0)
		_abdruck = ""
		if is_visible_in_tree():
			_zeige(_seite))
	_uhr = Timer.new()
	_uhr.wait_time = 60.0
	_uhr.timeout.connect(func() -> void:
		if WidgetBasis.gesehen(self):
			Github.laden())
	add_child(_uhr)


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and _knoepfe.has(ziel):
		_seite = ziel
	_abdruck = ""
	_zeige(_seite if Github.verbunden() else "konto")
	_uhr.start()
	Github.laden()


func verborgen() -> void:
	_uhr.stop()


func _zeige(n: String, neu := true) -> void:
	if not Github.verbunden():
		n = "konto"
	_seite = n
	# Bei neuen Daten nur umbauen, wenn sich hier etwas geändert hat
	var a := var_to_str([n, Github.nutzer, _code, _wer, _wahl, Github.fehler, Github.laedt, Einst.hole("github_repos"), Github.commits.map(func(c: Dictionary) -> String: return c.sha), Github.prs, Github.repos.size(), Team.projekt.get("repo", "")])
	if not neu and a == _abdruck:
		return
	_abdruck = a
	_lauf += 1
	for x: String in _knoepfe:
		var b: StyleBoxFlat = UI.thema().get_stylebox("normal", "Button").duplicate()
		b.bg_color = Color(UI.AKZENT, 0.4) if x == n else UI.KARTE_HELL
		_knoepfe[x].add_theme_stylebox_override("normal", b)
		_knoepfe[x].visible = Github.verbunden() or x == "konto"
	UI.leeren(_inhalt)
	match n:
		"commits": _commits()
		"repos": _repos()
		"prs": _prs()
		"konto": _konto()
	os._bewegt(200)


func _absatz(t: String, g := 25, f := UI.LEISE) -> Label:
	var l := TeamUI.absatz(t, g, 440, f)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _im_browser(u: String, n: String) -> void:
	os.programm({"id": "web:github-konto", "neues_fenster": true, "name": n, "befehl": "", "symbol": "kachel:welt:3f78c9", "terminal": false, "web": u}, false)


# ------------------------------------------------------------------ Konto
func _konto() -> void:
	if Github.verbunden():
		if Github.nutzer.is_empty() and Github.fehler.is_empty():
			Github.pruefen()
		var k := UI.karte(32, UI.KARTE, 32)
		var z := UI.zeile(24)
		k.add_child(z)
		var v := UI.spalte(6)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(UI.text("Angemeldet" + (" als " + String(Github.nutzer.login) if Github.nutzer else ""), 38, 700))
		v.add_child(_absatz(Github.fehler if Github.fehler else "Deine Leute dürfen nur in Repos schreiben, die du unter Repos einschaltest.", 26, UI.ROT.lightened(0.3) if Github.fehler else UI.LEISE))
		z.add_child(v)
		var b := UI.knopf("Abmelden", Github.abmelden, false, 27)
		b.custom_minimum_size.y = 72
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
		_inhalt.add_child(k)
		_inhalt.add_child(_absatz("Der Token liegt nur auf dieser Brille, in einer Datei, die nur du lesen darfst. Er steht nie in einem Auftrag. Arbeitet Claude in der Cloud an einem freigegebenen Repo, bekommt Anthropic ihn, damit die Maschine das Repo holen und Commits hochladen kann. Zum Widerrufen: github.com, Einstellungen, Applications oder Developer settings."))
		return
	if _code:
		_codeseite()
		return
	var h := UI.zeile(24)
	_inhalt.add_child(h)
	# Fein begrenzter Token
	var a := _spalte(h, "Mit Token", "Am einfachsten und am sichersten: Der Token gilt nur für die Repos, die du auf GitHub auswählst.")
	a.add_child(_schritt("1", "Öffne die vorbereitete Seite. Wähl unter „Repository access“ deine Repos und tippe unten auf „Generate token“.", "Öffnen", func() -> void: _im_browser(Github.tokenseite(), "GitHub-Token")))
	a.add_child(_schritt("2", "Kopiere den Token und füg ihn hier ein.", "", Callable()))
	var t := LineEdit.new()
	t.secret = true
	t.placeholder_text = "github_pat_…"
	t.custom_minimum_size.y = 72
	a.add_child(t)
	var nehmen := func(_x := "") -> void:
		var s := t.text
		t.text = ""
		get_viewport().gui_release_focus()
		var f := await Github.mit_token(s)
		if f:
			Github.abmelden()
			os.hinweis("GitHub", f)
		else:
			_zeige("repos")
	t.text_submitted.connect(nehmen)
	var z := UI.zeile(14)
	z.add_child(UI.dehnen(UI.knopf("Einfügen", func() -> void: t.text = (await Zwischenablage.holen()).strip_edges().left(300), false, 27)))
	z.add_child(UI.dehnen(UI.knopf("Anmelden", nehmen, true, 27)))
	a.add_child(z)
	# Anmeldung mit Code
	var c := _spalte(h, "Mit Code", "Anmelden wie am Fernseher. Dafür legst du einmal eine eigene OAuth-App an. Sie darf dann auf alle deine Repos zugreifen.")
	c.add_child(_schritt("1", "Leg auf GitHub eine App an. Name und Adressen sind egal, „Enable Device Flow“ muss an sein.", "Öffnen", func() -> void: _im_browser("https://github.com/settings/applications/new", "GitHub-App")))
	c.add_child(_schritt("2", "Kopiere ihre Client ID und füg sie hier ein.", "", Callable()))
	var i := LineEdit.new()
	i.placeholder_text = "Client ID"
	i.text = Github.client_id()
	i.custom_minimum_size.y = 72
	c.add_child(i)
	var los := func(_x := "") -> void:
		if not Github.id_gueltig(i.text):
			os.hinweis("GitHub", "Das ist keine Client ID. Sie steht oben auf der Seite deiner App und beginnt mit Ov oder Iv.")
			return
		get_viewport().gui_release_focus()
		Ki.setze_geheimnisse("github", {"client_id": i.text.strip_edges()})
		Github.anmelden()
	i.text_submitted.connect(los)
	c.add_child(_schritt("3", "Tippe auf „Code holen“ und gib den Code auf GitHub ein.", "", Callable()))
	var y := UI.zeile(14)
	y.add_child(UI.dehnen(UI.knopf("Einfügen", func() -> void: i.text = (await Zwischenablage.holen()).strip_edges().left(60), false, 27)))
	y.add_child(UI.dehnen(UI.knopf("Code holen", los, true, 27)))
	c.add_child(y)


func _spalte(h: HBoxContainer, titel: String, unter: String) -> VBoxContainer:
	var k := UI.karte(30, UI.KARTE, 32)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	k.size_flags_vertical = SIZE_SHRINK_BEGIN
	h.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	v.add_child(UI.text(titel, 36, 700))
	v.add_child(_absatz(unter))
	return v


func _schritt(nr: String, t: String, knopf: String, tun: Callable) -> Control:
	var z := UI.zeile(18)
	z.custom_minimum_size.y = 72
	var n := UI.text(nr, 32, 760, UI.AKZENT)
	n.custom_minimum_size.x = 28
	z.add_child(n)
	z.add_child(_absatz(t, 26, UI.TEXT))
	if knopf:
		var b := UI.knopf(knopf, tun, false, 26)
		b.custom_minimum_size = Vector2(150, 68)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
	return z


func _codeseite() -> void:
	var k := UI.karte(44, UI.KARTE, 40)
	_inhalt.add_child(k)
	var z := UI.zeile(56)
	k.add_child(z)
	var v := UI.spalte(18)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(v)
	v.add_child(UI.text("Dein Code", 36, 640, UI.LEISE))
	v.add_child(UI.text(_code.code, 130, 760))
	v.add_child(_absatz("Gib ihn auf github.com/login/device ein, hier im Browser oder am Handy. Diese Seite merkt von selbst, wenn du fertig bist. Der Code gilt eine Viertelstunde.", 29, UI.TEXT))
	var y := UI.zeile(16)
	y.add_child(UI.knopf("Im Browser öffnen", func() -> void: _im_browser("https://github.com/login/device", "GitHub-Anmeldung"), true, 29))
	y.add_child(UI.knopf("Code kopieren", func() -> void: Zwischenablage.setzen(_code.code), false, 29))
	y.add_child(UI.knopf("Abbrechen", func() -> void:
		Github.anmeldung_abbrechen()
		_code = {}
		_zeige("konto"), false, 29))
	for b: Button in y.get_children():
		b.custom_minimum_size.y = 80
	v.add_child(y)
	var q := Control.new()
	q.custom_minimum_size = Vector2(400, 400)
	q.size_flags_vertical = SIZE_SHRINK_CENTER
	q.mouse_filter = MOUSE_FILTER_IGNORE
	q.draw.connect(func() -> void:
		q.draw_style_box(UI.box(Color.WHITE, 24), Rect2(0, 0, 400, 400))
		var d := 11.6
		for r in QR.size():
			for s in QR.size():
				if QR[r] >> (QR.size() - 1 - s) & 1:
					q.draw_rect(Rect2(32 + s * d, 32 + r * d, d + 0.4, d + 0.4), Color(0.05, 0.06, 0.08)))
	z.add_child(q)


# ------------------------------------------------------------------ Repos
func _repos() -> void:
	if Github.repos.is_empty():
		_inhalt.add_child(_absatz(Github.fehler if Github.fehler else "Lade deine Repos …", 28))
		if Github.fehler.is_empty():
			Github.repos_laden()
		return
	var z := UI.zeile(16)
	var f := LineEdit.new()
	f.placeholder_text = "Repo suchen"
	f.text = _filter
	f.custom_minimum_size = Vector2(520, 72)
	f.text_submitted.connect(func(t: String) -> void:
		_filter = t.strip_edges()
		_zeige("repos"))
	z.add_child(f)
	z.add_child(_absatz("%d von %d freigegeben. Deine Leute schreiben in einen eigenen Zweig frame-office/<projekt>." % [Github.freigegebene().size(), Github.repos.size()]))
	var alle := UI.knopf("Alle erlauben", func() -> void: pass, false, 26)
	alle.custom_minimum_size.y = 72
	alle.pressed.connect(func() -> void:
		if alle.text == "Alle erlauben":
			alle.text = "Wirklich alle %d?" % Github.repos.filter(func(r: Dictionary) -> bool: return r.darf).size()
			os.hinweis("Alle Repos freigeben?", "Jeder Agent kann dann in jedes deiner Repos schreiben, auch in private. Tippe nochmal zum Bestätigen.")
			var tw := alle.create_tween()
			tw.tween_interval(6.0)
			tw.tween_callback(alle.set_text.bind("Alle erlauben"))
		else:
			for r in Github.repos:
				if r.darf and not Github.erlaubt(r.name):
					Github.freigeben(r.name, "schreiben", true)
			Github.laden(true))
	z.add_child(alle)
	_inhalt.add_child(z)
	var v := UI.spalte(12)
	_inhalt.add_child(UI.rolle(v))
	var l := Github.repos.filter(func(r: Dictionary) -> bool: return _filter.is_empty() or _filter.to_lower() in r.name.to_lower())
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Github.erlaubt(a.name) and not Github.erlaubt(b.name) if Github.erlaubt(a.name) != Github.erlaubt(b.name) else a.zeit > b.zeit)
	for r: Dictionary in l.slice(0, 80):
		v.add_child(_repozeile(r))
	if l.is_empty():
		v.add_child(_absatz("Kein Repo gefunden. Beim Token siehst du nur die Repos, die du auf GitHub ausgewählt hast.", 27))


func _repozeile(r: Dictionary) -> Control:
	var an := Github.erlaubt(r.name)
	var k := UI.karte(20, Color(UI.GRUEN, 0.10) if an else UI.KARTE, 26)
	var z := UI.zeile(24)
	k.add_child(z)
	var v := UI.spalte(0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(WidgetBasis.zeile_kurz(r.name, 30, 650))
	var unter := "%s · zuletzt %s" % ["privat" if r.privat else "öffentlich", TeamUI.datum(r.zeit) if r.zeit else "unbekannt"]
	if an and Github.schutz.has(r.name):
		unter += " · %s auf GitHub %s" % [r.haupt, "geschützt" if Github.schutz[r.name] else "nicht geschützt"]
	if Team.projekt.get("repo", "").to_lower() == String(r.name).to_lower():
		unter += " · aktuelles Projekt"
	v.add_child(WidgetBasis.zeile_kurz(unter, 23, 450, UI.LEISE))
	z.add_child(v)
	if not r.darf:
		z.add_child(UI.text("nur lesen", 25, 520, UI.LEISE))
		return k
	if an:
		if Team.projekt.get("repo", "").to_lower() != String(r.name).to_lower():
			var b := UI.knopf("Fürs Projekt nehmen", func() -> void:
				Team.projekt_repo(r.name)
				_zeige("repos"), false, 24)
			b.custom_minimum_size.y = 64
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			z.add_child(b)
		z.add_child(UI.text("auch in %s" % r.haupt, 25, 520, UI.LEISE))
		z.add_child(UI.schalter(Github.haupt_erlaubt(r.name), func(w: bool) -> void:
			Github.freigeben(r.name, "haupt", w)
			if w:
				os.hinweis("Direkt in %s" % r.haupt, "Deine Leute ändern %s jetzt ohne Pull Request." % r.name)))
	z.add_child(UI.text("Schreiben", 27, 600))
	z.add_child(UI.schalter(an, func(w: bool) -> void:
		Github.freigeben(r.name, "schreiben", w)
		if w:
			Github.laden(true)))
	return k


# ------------------------------------------------------------------ Commits
func _commits() -> void:
	if Github.freigegebene().is_empty():
		_inhalt.add_child(leerhinweis("Noch kein Repo freigegeben", "Schalte unter Repos ein, wo deine Leute schreiben dürfen."))
		return
	# Wer hat wie viel gemacht?
	var zahl := {}
	for c in Github.commits:
		if c.agent:
			zahl[c.agent] = int(zahl.get(c.agent, 0)) + 1
	var namen := zahl.keys()
	namen.sort_custom(func(a: String, b: String) -> bool: return zahl[a] > zahl[b])
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 12)
	f.add_theme_constant_override("v_separation", 12)
	for n: String in [""] + namen.slice(0, 9) + ["-"]:
		var b := UI.knopf("Alle" if n == "" else "Andere" if n == "-" else "      %s  %d" % [n, zahl[n]], func() -> void:
			_wer = n
			_wahl = ""
			_zeige("commits"), n == _wer, 25)
		b.custom_minimum_size.y = 64
		if zahl.has(n):
			var farbe := Chronik.farbe(n)
			b.draw.connect(func() -> void:
				b.draw_circle(Vector2(34, b.size.y / 2), 13, farbe, true, -1, true)
				b.draw_arc(Vector2(34, b.size.y / 2), 13, 0, TAU, 32, Color(1, 1, 1, 0.5), 2, true))
		f.add_child(b)
	_inhalt.add_child(f)
	var l := Github.commits.filter(func(c: Dictionary) -> bool: return _wer == "" or (_wer == "-" and c.agent == "") or c.agent == _wer)
	if l.is_empty():
		_inhalt.add_child(leerhinweis("Lade Commits …" if Github.laedt else "Keine Commits", Github.fehler if Github.fehler else "Hier erscheint alles, was in den freigegebenen Repos passiert."))
		return
	var h := UI.zeile(24)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	_inhalt.add_child(h)
	var v := UI.spalte(10)
	var links := UI.rolle(v)
	links.size_flags_stretch_ratio = 0.85
	h.add_child(links)
	if _wahl == "" or not l.any(func(c: Dictionary) -> bool: return c.sha == _wahl):
		_wahl = l[0].sha
	for c: Dictionary in l.slice(0, 60):
		v.add_child(_commitzeile(c))
	var k := UI.karte(26, UI.KARTE, 30)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(k)
	var r := UI.spalte(14)
	k.add_child(r)
	for c: Dictionary in l:
		if c.sha == _wahl:
			_detail(r, c)


func _commitzeile(c: Dictionary) -> Control:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.y = 98
	for s: Array in [["normal", 0.0], ["hover", 0.05], ["pressed", 0.1]]:
		b.add_theme_stylebox_override(s[0], UI.box(Color(UI.AKZENT, 0.24 + s[1]) if c.sha == _wahl else Color(1, 1, 1, 0.07 + s[1]), 22))
	b.pressed.connect(func() -> void:
		_wahl = c.sha
		_zeige("commits"))
	var farbe := Chronik.farbe(c.agent) if c.agent else Verlauf.REST
	b.draw.connect(func() -> void: b.draw_style_box(UI.box(farbe, 6), Rect2(14, 16, 12, b.size.y - 32)))
	var z := UI.zeile(16)
	z.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z.offset_left = 44
	z.offset_right = -20
	z.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(z)
	var v := UI.spalte(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(WidgetBasis.zeile_kurz(c.titel, 26, 600))
	v.add_child(WidgetBasis.zeile_kurz("%s · %s · %s" % [c.wer, c.repo.get_slice("/", 1), c.zweig], 22, 460, UI.LEISE))
	z.add_child(v)
	z.add_child(UI.text(_vor(c.zeit), 22, 500, UI.LEISE))
	return b


static func _vor(z: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - z
	if s < 60:
		return "gerade"
	if s < 3600:
		return "%d Min." % int(s / 60.0)
	if s < 86400:
		return "%d Std." % int(s / 3600.0)
	return "%d Tg." % int(s / 86400.0) if s < 86400 * 30 else TeamUI.datum(z)


func _detail(v: VBoxContainer, c: Dictionary) -> void:
	v.add_child(TeamUI.absatz(c.titel, 31, 700, UI.TEXT, 3))
	var z := UI.zeile(14)
	z.add_child(TeamUI.marke(c.wer, Chronik.farbe(c.agent) if c.agent else Verlauf.REST, 25))
	z.add_child(WidgetBasis.zeile_kurz((c.rolle + " · " if c.rolle else "" if c.agent else "kein Agent · ") + TeamUI.datum(c.zeit) + ", " + TeamUI.uhrzeit(c.zeit), 23, 460, UI.LEISE))
	v.add_child(z)
	v.add_child(WidgetBasis.zeile_kurz("%s · %s · %s" % [c.repo, c.zweig, c.sha.left(7)], 23, 460, UI.LEISE))
	if c.text:
		v.add_child(TeamUI.absatz(c.text, 25, 440, UI.TEXT, 5))
	v.add_child(UI.trenner())
	var w := UI.text("Lade Änderungen …", 25, 460, UI.LEISE)
	v.add_child(w)
	var lauf := _lauf
	var l := await Github.dateien(c)
	if lauf != _lauf:
		return
	w.queue_free()
	if l.is_empty():
		v.add_child(_absatz(Github.fehler if Github.fehler else "Dieser Commit ändert keine Dateien.", 25))
		return
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = true
	r.size_flags_vertical = SIZE_EXPAND_FILL
	r.add_theme_font_override("mono_font", _mono)
	r.add_theme_font_override("bold_font", UI.schrift(660))
	r.add_theme_font_size_override("mono_font_size", 21)
	r.add_theme_font_size_override("bold_font_size", 25)
	r.add_theme_font_size_override("normal_font_size", 22)
	r.add_theme_constant_override("line_separation", 3)
	r.text = _diff_text(l)
	v.add_child(r)


## Diff mit + und − am Zeilenanfang, die Farbe hilft nur mit
static func _diff_text(l: Array[Dictionary]) -> String:
	var t := ""
	var n := 0
	for f in l:
		var stand: String = {"added": "neu", "removed": "gelöscht", "renamed": "umbenannt"}.get(f.stand, "")
		t += "[b]%s[/b]  [color=#5fd38a]+%d[/color] [color=#ff8f86]−%d[/color]%s\n" % [_fest(f.name), f.plus, f.minus, "  " + stand if stand else ""]
		if f.diff == "":
			t += "[color=#9aa0ad]Keine Textansicht, zum Beispiel ein Bild.[/color]\n\n"
			continue
		t += "[code]"
		for z: String in f.diff.split("\n"):
			n += 1
			if n > MAX_ZEILEN:
				return t + "[/code]\n[color=#9aa0ad]Gekürzt. Den Rest siehst du auf GitHub.[/color]"
			var q := _fest(z.replace("\t", "    ").left(220))
			if z.begins_with("+"):
				t += "[bgcolor=#1d4a30]%s[/bgcolor]\n" % q
			elif z.begins_with("-"):
				t += "[bgcolor=#55262a]%s[/bgcolor]\n" % ("−" + q.substr(1))
			elif z.begins_with("@@"):
				t += "[color=#7fa8e8]%s[/color]\n" % q
			else:
				t += "[color=#c3c7d1]%s[/color]\n" % q
		t += "[/code]\n"
	return t


## Fremder Text darf keine Auszeichnung auslösen
static func _fest(t: String) -> String:
	return t.replace("[", "[lb]")


# ------------------------------------------------------------------ Pull Requests
func _prs() -> void:
	var v := UI.spalte(16)
	_inhalt.add_child(UI.rolle(v))
	var repo: String = Team.projekt.get("repo", "")
	if repo and Github.erlaubt(repo) and not Github.haupt_erlaubt(repo):
		var k := UI.karte(26, Color(UI.AKZENT, 0.13), 30)
		v.add_child(k)
		var i := UI.spalte(12)
		k.add_child(i)
		i.add_child(UI.text("Projekt „%s“" % Team.projekt.get("name", ""), 32, 700))
		var s := _absatz("Sehe nach, was im Zweig %s liegt …" % Projekt.zweig(Team.projekt))
		i.add_child(s)
		_projektzweig(i, s, repo, Projekt.zweig(Team.projekt))
	elif repo and not Github.erlaubt(repo):
		v.add_child(_absatz("Das Repo %s deines Projekts ist nicht freigegeben. Schalte es unter Repos ein." % repo, 27))
	else:
		v.add_child(_absatz("Dein Projekt hat noch kein Repo. Unter Repos legst du eins fest.", 27) if repo.is_empty() else _absatz("In %s schreiben deine Leute direkt in den Hauptzweig, dort braucht es keinen Pull Request." % repo, 27))
	v.add_child(UI.text("Offen", 32, 700))
	if Github.prs.is_empty():
		v.add_child(_absatz("Keine offenen Pull Requests in den freigegebenen Repos.", 27))
	for p in Github.prs:
		var k := UI.karte(20, UI.KARTE, 26)
		var z := UI.zeile(20)
		k.add_child(z)
		var t := UI.spalte(0)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(WidgetBasis.zeile_kurz(p.titel, 29, 640))
		t.add_child(WidgetBasis.zeile_kurz("%s #%d · %s nach %s · %s" % [p.repo, p.nr, p.von, p.nach, TeamUI.datum(p.zeit)], 23, 450, UI.LEISE))
		z.add_child(t)
		var b := UI.knopf("Auf GitHub", func() -> void: _im_browser("https://github.com/%s/pull/%d" % [p.repo, p.nr], "GitHub"), false, 25)
		b.custom_minimum_size.y = 66
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
		v.add_child(k)


func _projektzweig(i: VBoxContainer, s: Label, repo: String, zweig: String) -> void:
	var lauf := _lauf
	var schon := Github.prs.filter(func(p: Dictionary) -> bool: return p.repo.to_lower() == repo.to_lower() and p.von == zweig)
	if schon:
		s.text = "Für %s ist schon ein Pull Request offen (#%d)." % [zweig, schon[0].nr]
		return
	var n := await Github.voraus(repo, zweig)
	if lauf != _lauf:
		return
	if n <= 0:
		s.text = "In %s gibt es noch nichts, was in %s fehlt." % [zweig, Github.hauptzweig(repo)] if n == 0 or Github.fehler.is_empty() or "nicht gefunden" in Github.fehler else Github.fehler
		return
	s.text = "%s ist %s um %d Commit%s voraus." % [zweig, Github.hauptzweig(repo), n, "" if n == 1 else "s"]
	var z := UI.zeile(14)
	var t := LineEdit.new()
	t.text = String(Team.projekt.get("name", "Frame Office"))
	t.placeholder_text = "Titel"
	t.custom_minimum_size.y = 72
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(t)
	var b := UI.knopf("Pull Request anlegen", func() -> void: pass, true, 27)
	b.custom_minimum_size.y = 72
	b.pressed.connect(func() -> void:
		if t.text.strip_edges().is_empty():
			return
		b.disabled = true
		b.text = "Lege an …"
		var f := await Github.pull_request(repo, zweig, t.text, _beschreibung(repo, zweig))
		os.hinweis("Pull Request", f if f else "Angelegt in %s." % repo)
		_zeige("prs"))
	z.add_child(b)
	i.add_child(z)


## Wer hat was beigetragen? Steht im Text des Pull Requests.
static func _beschreibung(repo: String, zweig: String) -> String:
	var je := {}
	for c in Github.commits:
		if c.repo == repo and c.zweig == zweig:
			je.get_or_add(c.wer, []).append("  - " + c.titel)
	var t := String(Team.projekt.get("ziel", "")).left(600)
	for n: String in je:
		t += "\n\n- %s\n%s" % [n, "\n".join((je[n] as Array).slice(0, 12))]
	return t.strip_edges() + "\n\nAngelegt aus Frame Office."
