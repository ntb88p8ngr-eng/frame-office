extends Node
## Schreibt mit, was im Büro passiert: Kosten, Tokens, Leute, Aufträge, Fragen, Commits, Dateien. Autoload "Chronik".
## Nur Zahlen, Namen und kurze Titel, in user://chronik.json. Grundlage der App Insight.

signal geaendert                   ## höchstens alle zwei Sekunden

const DATEI := "user://chronik.json"

var v := Verlauf.new()
var _offen := {}                   ## Kennung -> laufender Eintrag aus v.arbeit
var _zustand := {}
var _fragen := {}                  ## Kennung -> Beginn der offenen Frage
var _melden: Timer
var _schmutzig := false
var _commits := []                 ## schon gezählte Commits


func _ready() -> void:
	var d: Variant = Netz.lesen(FileAccess.get_file_as_string(DATEI)) if FileAccess.file_exists(DATEI) else null
	if d is Dictionary:
		v.laden(d)
		_commits = d.get("commits", [])
	else:
		v.seit = v.zeit()
		for t: String in Team.verbrauch:          # was das Team schon vorher gezählt hat
			v.tage[t] = Verlauf.leer()
			v.tage[t].usd = float(Team.verbrauch[t].get("usd", 0.0))
			v.tage[t].tokens = int(Team.verbrauch[t].get("tokens", 0))
	for m in Team.alle():
		_da(m)
		_verfolgen(m)
	_melden = Timer.new()
	_melden.one_shot = true
	_melden.wait_time = 2.0
	_melden.timeout.connect(func() -> void: geaendert.emit())
	add_child(_melden)
	var t := Timer.new()
	t.wait_time = 30.0
	t.autostart = true
	t.timeout.connect(func() -> void:
		if _schmutzig:
			sichern(false))
	add_child(t)
	Team.eingestellt.connect(_da)
	Team.entlassen.connect(func(m: Mitarbeiter) -> void:
		if v.leute.has(m.id):
			v.leute[m.id].bis = v.zeit()
		_feierabend(m)
		_neu())
	Team.geaendert.connect(_verfolgen)
	Team.verbucht.connect(_verbuchen)
	Team.auftrag_begonnen.connect(func(_m: Mitarbeiter) -> void: _zaehle(0))
	Team.aufgabe_fertig.connect(func(_m: Mitarbeiter) -> void: _zaehle(1))
	Team.frage_gestellt.connect(func(m: Mitarbeiter) -> void:
		if m.frage and int(_fragen.get(m.id, 0)) != int(m.frage.seit):   # nach Ablauf der Geduld kommt dieselbe Frage nochmal
			_fragen[m.id] = int(m.frage.seit)
			v.tag().fragen += 1
			_neu())
	Team.frage_beantwortet.connect(func(m: Mitarbeiter) -> void:
		if int(_fragen.get(m.id, 0)) > 0:
			var t_: Dictionary = v.tag()
			t_.antwort = [t_.antwort[0] + maxi(0, v.zeit() - int(_fragen[m.id])), t_.antwort[1] + 1]
			_fragen.erase(m.id)
			_neu())
	Team.bild_neu.connect(func(_m: Mitarbeiter, _p: String) -> void:
		v.tag().bilder += 1
		_neu())
	Team.datei_neu.connect(func(_m: Mitarbeiter, _n: String) -> void:
		v.tag().dateien += 1
		_neu())


func _neu() -> void:
	_schmutzig = true
	if _melden and _melden.is_stopped():
		_melden.start()


func _da(m: Mitarbeiter) -> void:
	if not v.leute.has(m.id):
		v.leute[m.id] = {"name": m.name, "rolle": m.rolle, "farbe": m.farbe.to_html(false), "von": v.zeit(), "bis": 0}
		_neu()


func _zaehle(i: int) -> void:
	v.tag().auftraege[i] += 1
	_neu()


func _verbuchen(m: Mitarbeiter, tokens: int, usd: float) -> void:
	var t := v.tag()
	t.usd = maxf(0.0, t.usd + usd)
	t.tokens = maxi(0, t.tokens + tokens)
	var p := Team.projekt_von(m)
	if p:
		v.projekte[p.id] = p.name
	for g: Array in [["agent", m.name], ["projekt", p.get("id", "")]]:
		if g[1]:
			var a: Array = t[g[0]].get(g[1], [0.0, 0])
			t[g[0]][g[1]] = [maxf(0.0, a[0] + usd), maxi(0, int(a[1]) + tokens)]
	_neu()


## Arbeitszeiten und gescheiterte Aufträge aus dem Zustand ablesen
func _verfolgen(m: Mitarbeiter) -> void:
	var war: String = _zustand.get(m.id, "")
	_zustand[m.id] = m.zustand
	if m.zustand == "fehler" and war != "fehler" and war != "" and not m.ist_leiter():
		_zaehle(2)
	elif m.zustand == "bereit" and war not in ["bereit", ""] and (m.taetigkeit.begins_with("Aufgabe abgebrochen") or m.taetigkeit.begins_with("Aufgabe beendet")):
		_zaehle(3)
	if m.zustand in ["denkt", "arbeitet"] and Team.finden(m.id):
		if _offen.has(m.id):
			return
		var titel := m.aufgabe.replace("\n", " ").left(60)
		# Kurze Pausen gehören zur selben Arbeit
		for i in range(v.arbeit.size() - 1, maxi(-1, v.arbeit.size() - 12), -1):
			var a: Array = v.arbeit[i]
			if a[0] == m.name and a[3] == titel and v.zeit() - int(a[2]) < 120:
				a[2] = 0
				_offen[m.id] = a
				_neu()
				return
		var n := [m.name, v.zeit(), 0, titel, Team.projekt_von(m).get("id", "")]
		v.arbeit.append(n)
		_offen[m.id] = n
		_neu()
	else:
		_feierabend(m)


func _feierabend(m: Mitarbeiter) -> void:
	if _offen.has(m.id):
		_offen[m.id][2] = maxi(v.zeit(), int(_offen[m.id][1]) + 1)
		_offen.erase(m.id)
		_neu()


## Commits kommen aus der GitHub-Übersicht: {"sha", "agent", "zeit"}. Jeder zählt einmal, am Tag des Commits.
func commits(l: Array) -> void:
	var neu := false
	for c: Dictionary in l:
		if c.get("agent", "") == "" or c.sha in _commits:
			continue
		_commits.append(c.sha)
		var t := v.tag(int(c.zeit))
		t.commits[c.agent] = int(t.commits.get(c.agent, 0)) + 1
		neu = true
	if neu:
		_commits = _commits.slice(-1500)
		_neu()


func farbe(name_: String) -> Color:
	var m := Team.nach_name(name_)
	return m.farbe if m else v.farbe(name_)


func sichern(sofort := true) -> void:
	_schmutzig = false
	v.aufraeumen()
	var d := v.als_daten()
	d["commits"] = _commits
	if sofort:
		Ablage.abschliessen()
		Ablage.jetzt(DATEI, d)
	else:
		Ablage.schreiben(DATEI, d)


func _exit_tree() -> void:
	sichern()
