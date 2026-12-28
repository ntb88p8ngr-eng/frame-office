class_name Verlauf
extends RefCounted
## Zahlen über die Zeit: je Tag Kosten, Tokens, Aufträge, Fragen, Commits und Dateien, dazu wer wann da war und gearbeitet hat.
## Rechnet daraus Reihen für Diagramme. Enthält nie Inhalte, nur Zahlen, Namen und kurze Titel.

const HALTBAR := 400              ## Tage
const MAX_ARBEIT := 900
const PALETTE := [Color("3987e5"), Color("d95926"), Color("199e70"), Color("c98500"), Color("9085e9"), Color("d55181")]
const REST := Color(0.55, 0.57, 0.62)
const ZEITRAEUME := {"14t": ["14 Tage", 14, "t"], "30t": ["30 Tage", 30, "t"], "12w": ["12 Wochen", 12, "w"], "12m": ["12 Monate", 12, "m"]}
const TAGE := ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]

var seit := 0
var stand := 0
var tage := {}                    ## "2026-12-28" -> siehe tag()
var leute := {}                   ## Kennung -> {"name", "rolle", "farbe", "von", "bis"}; bis 0 = noch da
var arbeit: Array = []            ## [Name, von, bis, Titel, Projekt]; bis 0 = läuft
var projekte := {}                ## Kennung -> Name
var jetzt := 0                    ## feste Uhrzeit für Beispiele und Tests, sonst 0
var beispielhaft := false


static func leer() -> Dictionary:
	return {"usd": 0.0, "tokens": 0, "agent": {}, "projekt": {}, "auftraege": [0, 0, 0, 0], "fragen": 0, "antwort": [0, 0], "commits": {}, "bilder": 0, "dateien": 0}


func zeit() -> int:
	return jetzt if jetzt > 0 else int(Time.get_unix_time_from_system())


static func _versatz() -> int:
	return int(Time.get_time_zone_from_system().bias) * 60


static func datum(u: int) -> String:
	return Time.get_date_string_from_unix_time(u + _versatz())


func tag(u := 0) -> Dictionary:
	var d := datum(u if u > 0 else zeit())
	if not tage.has(d):
		tage[d] = leer()
	return tage[d]


func als_daten() -> Dictionary:
	return {"fassung": 1, "seit": seit, "stand": zeit(), "tage": tage, "leute": leute, "arbeit": arbeit, "projekte": projekte}


func laden(d: Dictionary) -> void:
	seit = int(d.get("seit", 0))
	stand = int(d.get("stand", 0))
	leute = d.get("leute", {})
	projekte = d.get("projekte", {})
	for k: String in d.get("tage", {}):
		var t := leer()
		t.merge(d.tage[k], true)
		tage[k] = t
	for a: Variant in d.get("arbeit", []):
		if a is Array and a.size() >= 4:
			arbeit.append([str(a[0]), int(a[1]), int(a[2]) if int(a[2]) > 0 else maxi(stand, int(a[1])), str(a[3]), str(a[4]) if a.size() > 4 else ""])
	aufraeumen()


func aufraeumen() -> void:
	var l := tage.keys()
	l.sort()
	for t: String in l.slice(0, maxi(0, l.size() - HALTBAR)):
		tage.erase(t)
	if arbeit.size() > MAX_ARBEIT:
		arbeit = arbeit.slice(-MAX_ARBEIT)


func hat_daten() -> bool:
	return not leute.is_empty() or tage.values().any(func(t: Dictionary) -> bool: return t.tokens > 0 or t.auftraege[0] > 0 or not t.commits.is_empty())


# ------------------------------------------------------------------ Zeitabschnitte
## Liste von {"titel", "lang", "tage"}, ältester zuerst
func abschnitte(z: String) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	var a: Array = ZEITRAEUME[z]
	var mittag := zeit() + _versatz()
	mittag = mittag - mittag % 86400 + 43200          # Ortszeit mittags, damit Zeitumstellungen nicht stören
	match a[2]:
		"t":
			for i in range(a[1] - 1, -1, -1):
				var d := Time.get_datetime_dict_from_unix_time(mittag - i * 86400)
				l.append({"titel": "%s %d." % [TAGE[d.weekday], d.day] if a[1] <= 14 else "%d.%d." % [d.day, d.month], "lang": "%s, %d. %s" % [TAGE[d.weekday], d.day, ChefOS.MONATE[d.month - 1]], "tage": [Time.get_date_string_from_unix_time(mittag - i * 86400)]})
		"w":
			var montag := mittag - ((int(Time.get_datetime_dict_from_unix_time(mittag).weekday) + 6) % 7) * 86400
			for i in range(a[1] - 1, -1, -1):
				var u := montag - i * 7 * 86400
				var d := Time.get_datetime_dict_from_unix_time(u)
				l.append({"titel": "%d.%d." % [d.day, d.month], "lang": "Woche ab %d. %s" % [d.day, ChefOS.MONATE[d.month - 1]], "tage": range(7).map(func(k: int) -> String: return Time.get_date_string_from_unix_time(u + k * 86400))})
		"m":
			var h := Time.get_datetime_dict_from_unix_time(mittag)
			for i in range(a[1] - 1, -1, -1):
				var n: int = int(h.year) * 12 + int(h.month) - 1 - i
				@warning_ignore("integer_division")
				var j := n / 12
				var m := n % 12 + 1
				l.append({"titel": String(ChefOS.MONATE[m - 1]).left(3), "lang": "%s %d" % [ChefOS.MONATE[m - 1], j], "monat": "%04d-%02d" % [j, m],
					"tage": range(1, 32).map(func(t: int) -> String: return "%04d-%02d-%02d" % [j, m, t])})
	return l


func farbe(name_: String) -> Color:
	for l: Dictionary in leute.values():
		if l.name == name_:
			return Color.html(l.farbe)
	return REST


func projektfarbe(id: String) -> Color:
	var i := projekte.keys().find(id)
	return PALETTE[i % PALETTE.size()] if i >= 0 else REST


# ------------------------------------------------------------------ Reihen
## Werte je Abschnitt, gruppiert. was: "usd" oder "tokens"; gruppe: "gesamt", "agent", "projekt"
func verbrauch(was: String, z: String, gruppe: String) -> Array[Dictionary]:
	var ab := abschnitte(z)
	var nr := 0 if was == "usd" else 1
	if gruppe == "gesamt":
		return [_reihe("Gesamt", Color.WHITE, ab.map(func(a: Dictionary) -> float: return _summe(a.tage, func(t: Dictionary) -> float: return float(t[was]))))]
	var werte := {}
	for i in ab.size():
		for d: String in ab[i].tage:
			if not tage.has(d):
				continue
			var rest := float(tage[d][was])
			for n: String in tage[d][gruppe]:
				var w := float(tage[d][gruppe][n][nr])
				rest -= w
				_drauf(werte, n, i, ab.size(), w)
			if rest > 0.005 if was == "usd" else rest > 0.5:
				_drauf(werte, "", i, ab.size(), rest)          # von vor der Aufzeichnung je Person
	return _ordnen(werte, gruppe)


func commits(z: String) -> Array[Dictionary]:
	var ab := abschnitte(z)
	var werte := {}
	for i in ab.size():
		for d: String in ab[i].tage:
			for n: String in tage.get(d, {}).get("commits", {}):
				_drauf(werte, n, i, ab.size(), float(tage[d].commits[n]))
	return _ordnen(werte, "agent")


static func _drauf(werte: Dictionary, n: String, i: int, anzahl: int, w: float) -> void:
	if not werte.has(n):
		var l := []
		l.resize(anzahl)
		l.fill(0.0)
		werte[n] = l
	werte[n][i] += w


## Größte zuerst, ab der siebten zusammengefasst. Die Farbe hängt am Namen, nicht am Rang.
func _ordnen(werte: Dictionary, gruppe: String) -> Array[Dictionary]:
	var s := func(n: String) -> float: return (werte[n] as Array).reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var namen := werte.keys().filter(func(n: String) -> bool: return s.call(n) > 0.0)
	namen.sort_custom(func(a: String, b: String) -> bool: return s.call(a) > s.call(b))
	var l: Array[Dictionary] = []
	var rest := []
	for n: String in namen:
		if n == "" or l.size() >= 6:
			for i in werte[n].size():
				if rest.size() <= i:
					rest.append(0.0)
				rest[i] += werte[n][i]
			continue
		l.append(_reihe(n if gruppe == "agent" else String(projekte.get(n, n)), farbe(n) if gruppe == "agent" else projektfarbe(n), werte[n]))
	if rest:
		l.append(_reihe("Andere" if l else "Nicht zugeordnet", REST, rest))
	return l


static func _reihe(n: String, f: Color, w: Array) -> Dictionary:
	return {"name": n, "farbe": f, "werte": PackedFloat64Array(w)}


func _summe(d: Array, was: Callable) -> float:
	var s := 0.0
	for x: String in d:
		if tage.has(x):
			s += was.call(tage[x])
	return s


func zaehlen(z: String, felder: Array) -> Array[Dictionary]:
	var ab := abschnitte(z)
	var l: Array[Dictionary] = []
	for f: Array in felder:           # Name, Farbe, Auswahl aus dem Tag
		l.append(_reihe(f[0], f[1], ab.map(func(a: Dictionary) -> float: return _summe(a.tage, f[2]))))
	return l


## Mittlere Antwortzeit in Minuten je Abschnitt; NAN ohne beantwortete Frage
func antwortzeit(z: String) -> PackedFloat64Array:
	var w := PackedFloat64Array()
	for a in abschnitte(z):
		var n := _summe(a.tage, func(t: Dictionary) -> float: return float(t.antwort[1]))
		w.append(_summe(a.tage, func(t: Dictionary) -> float: return float(t.antwort[0])) / n / 60.0 if n > 0 else NAN)
	return w


## Je Monat: neu eingestellt und höchstens gleichzeitig da
func belegschaft(z := "12m") -> Array[Dictionary]:
	var neu := []
	var hoch := []
	for a in abschnitte(z):
		var von := int(Time.get_unix_time_from_datetime_string(String(a.monat) + "-01T00:00:00")) - _versatz()
		var j := int(String(a.monat).left(4))
		var m := int(String(a.monat).right(2))
		var bis := int(Time.get_unix_time_from_datetime_string("%04d-%02d-01T00:00:00" % [j + (1 if m == 12 else 0), m % 12 + 1])) - _versatz()
		var schritte := []
		var n := 0
		for l: Dictionary in leute.values():
			var ende := int(l.bis) if int(l.bis) > 0 else zeit() + 1
			if int(l.von) >= von and int(l.von) < bis:
				n += 1
			if int(l.von) < bis and ende > von:
				schritte.append([maxi(l.von, von), 1])
				schritte.append([mini(ende, bis), -1])
		schritte.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] if x[0] != y[0] else x[1] < y[1])
		var da := 0
		var hoechst := 0
		for s: Array in schritte:
			da += s[1]
			hoechst = maxi(hoechst, da)
		neu.append(float(n))
		hoch.append(float(hoechst))
	return [_reihe("Neu eingestellt", PALETTE[0], neu), _reihe("Höchstens gleichzeitig", PALETTE[1], hoch)]


## Zeilen für die Zeitleiste: je Person die Arbeitszeiten zwischen von und bis
func zeilen(von: int, bis: int) -> Array[Dictionary]:
	var l := {}
	for a: Array in arbeit:
		var ende: int = a[2] if a[2] > 0 else bis
		if ende <= von or a[1] >= bis:
			continue
		if not l.has(a[0]):
			l[a[0]] = {"name": a[0], "farbe": farbe(a[0]), "stuecke": [], "laeuft": false, "dauer": 0}
		l[a[0]].stuecke.append([maxi(a[1], von), mini(ende, bis), a[3]])
		l[a[0]].dauer += mini(ende, bis) - maxi(a[1], von)
		l[a[0]].laeuft = l[a[0]].laeuft or a[2] == 0
	var erg: Array[Dictionary] = []
	erg.assign(l.values())
	erg.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.laeuft and not y.laeuft if x.laeuft != y.laeuft else x.dauer > y.dauer)
	return erg


# ------------------------------------------------------------------ Beispiel
## Erfundene Zahlen, nur auf Knopfdruck und immer als Beispiel beschriftet
static func beispiel() -> Verlauf:
	var v := Verlauf.new()
	v.beispielhaft = true
	var z := RandomNumberGenerator.new()
	z.seed = 42
	var jetzt_ := int(Time.get_unix_time_from_system())
	v.seit = jetzt_ - 300 * 86400
	v.projekte = {"insel": "Inselflucht", "turm": "Turm der Uhren", "kart": "Nachtkart"}
	var namen := [["Mira", "ff8a4c"], ["Jonas", "4fb3ff"], ["Lea", "5fd38a"], ["Emil", "ffcf4d"], ["Nora", "c58bff"]]
	for i in namen.size():
		v.leute["b%d" % i] = {"name": namen[i][0], "rolle": "", "farbe": namen[i][1], "von": jetzt_ - (280 - i * 50) * 86400, "bis": 0 if i != 2 else jetzt_ - 40 * 86400}
	for i in 300:
		var u := jetzt_ - i * 86400
		var t := v.tag(u)
		var voll := 0.4 + 0.6 * sin((300 - i) / 300.0 * PI * 0.8)
		if int(Time.get_datetime_dict_from_unix_time(u).weekday) in [0, 6]:
			voll *= 0.25
		for k: String in v.leute:
			var l: Dictionary = v.leute[k]
			if u < l.von or (l.bis > 0 and u > l.bis) or z.randf() > 0.8:
				continue
			var usd := z.randf_range(0.2, 2.6) * voll
			var tok := int(usd * 90000)
			t.usd += usd
			t.tokens += tok
			t.agent[l.name] = [usd, tok]
			var p: String = ["kart", "turm", "insel"][clampi(i / 100, 0, 2)]
			var alt: Array = t.projekt.get(p, [0.0, 0])
			t.projekt[p] = [alt[0] + usd, alt[1] + tok]
			t.auftraege[0] += 1
			t.auftraege[1 if z.randf() < 0.86 else 2] += 1
			t.commits[l.name] = z.randi_range(1, 5)
			t.bilder += z.randi_range(0, 3)
			t.dateien += z.randi_range(0, 4)
		t.fragen = z.randi_range(0, 3) if t.tokens else 0
		t.antwort = [t.fragen * z.randi_range(60, 700), t.fragen]
	for i in 4:
		var u := jetzt_ - z.randi_range(1, 20) * 300
		for k in 4:
			var d := z.randi_range(6, 28) * 60
			v.arbeit.append([namen[[0, 1, 3, 4][i]][0], u - d, 0 if k == 0 and i < 2 else u, ["Baut die Sprungmechanik", "Zeichnet Kacheln", "Prüft Level 3", "Schreibt Dialoge"][(i + k) % 4], "kart"])
			u -= d + z.randi_range(4, 40) * 60
	return v
