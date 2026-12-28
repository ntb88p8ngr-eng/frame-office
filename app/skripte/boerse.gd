extends Node
## Kurse für die Finanzen-App: Aktien und ETFs über die inoffizielle Yahoo-Chart-Schnittstelle, Krypto über CoinGecko,
## Umrechnung über Frankfurter (Referenzkurse der EZB). Letzte Kurse bleiben gespeichert. Autoload "Boerse".

signal geaendert                       ## neue Kurse, andere Liste oder ein Fehler

const DATEI := "user://kurse.json"
const ALT := 300.0                     ## Sekunden, bis Kurse neu geholt werden
const SPANNEN := {                     ## Spanne -> Yahoo-Zeitraum, Yahoo-Schritt, Tage bei CoinGecko, haltbar in Sekunden
	"1T": ["1d", "5m", 1, 300.0], "1W": ["5d", "30m", 7, 1800.0], "1M": ["1mo", "1d", 30, 7200.0], "1J": ["1y", "1d", 365, 21600.0], "5J": ["5y", "1wk", 0, 86400.0]}
const ARTEN := {"aktie": "Aktie", "etf": "ETF", "krypto": "Krypto"}
## Yahoo verlangt eine Kennung, sonst lehnt es ab
const KENNUNG := "User-Agent: Mozilla/5.0 (compatible; frame-office)"

static var yahoo := "https://query1.finance.yahoo.com"
static var gecko := "https://api.coingecko.com"
static var ezb := "https://api.frankfurter.dev"

var kurse := {}                        ## Schlüssel -> {"preis", "vortag", "waehrung", "zeit", "verlauf"}
var fehler := ""
var geholt := 0.0                      ## Unixzeit der letzten erfolgreichen Abfrage
var laedt := false
var _kurs := {"EUR": 1.0}              ## Einheiten je Euro
var _kurs_zeit := 0.0
var _verlaeufe := {}                   ## "Schlüssel|Spanne" -> {"zeit", "t", "k", "vortag"}
var _versucht := 0.0
var _erste := true


func _ready() -> void:
	var d: Variant = Netz.lesen(FileAccess.get_file_as_string(DATEI)) if FileAccess.file_exists(DATEI) else null
	if d is Dictionary:
		kurse = d.get("kurse", {})
		_kurs = d.get("umrechnung", _kurs)
		_kurs_zeit = d.get("umrechnung_zeit", 0.0)
		geholt = d.get("geholt", 0.0)
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "finanzen":
			geaendert.emit())


# ------------------------------------------------------------------ Beobachtungsliste
func liste() -> Array:
	return (Einst.hole("finanzen") as Array).filter(func(w: Variant) -> bool: return w is Dictionary and w.get("art") in ARTEN and w.get("id"))


static func schluessel(w: Dictionary) -> String:
	return "%s:%s" % ["krypto" if w.art == "krypto" else "wert", w.id]


func hinzufuegen(w: Dictionary) -> void:
	var l := liste().duplicate(true)
	if not l.any(func(x: Dictionary) -> bool: return schluessel(x) == schluessel(w)):
		l.append(w)
		Einst.setze("finanzen", l)
		auffrischen(true)


func entfernen(w: Dictionary) -> void:
	Einst.setze("finanzen", liste().filter(func(x: Dictionary) -> bool: return schluessel(x) != schluessel(w)))


## Bestand: Stück und Kaufpreis je Stück in Euro
func bestand(w: Dictionary, stueck: float, kauf: float) -> void:
	var l := liste().duplicate(true)
	for x: Dictionary in l:
		if schluessel(x) == schluessel(w):
			x["stueck"] = maxf(stueck, 0.0)
			x["kauf"] = maxf(kauf, 0.0)
	Einst.setze("finanzen", l)


# ------------------------------------------------------------------ Auswerten
## Betrag in Euro, NAN solange der Umrechnungskurs fehlt
func in_euro(betrag: float, w: String) -> float:
	if w in ["GBp", "GBX"]:                 # Londoner Kurse stehen in Pence
		return in_euro(betrag / 100.0, "GBP")
	if w == "ILA":
		return in_euro(betrag / 100.0, "ILS")
	if w == "ZAc":
		return in_euro(betrag / 100.0, "ZAR")
	return betrag / float(_kurs[w]) if float(_kurs.get(w, 0)) > 0 else NAN


func preis_euro(w: Dictionary) -> float:
	var k: Dictionary = kurse.get(schluessel(w), {})
	return in_euro(k.preis, k.waehrung) if k else NAN


## Änderung seit dem letzten Schluss (Krypto: seit 24 Stunden) in Prozent
func tag(w: Dictionary) -> float:
	var k: Dictionary = kurse.get(schluessel(w), {})
	return (float(k.preis) / float(k.vortag) - 1.0) * 100.0 if k and float(k.get("vortag", 0)) > 0 else NAN


## {"wert", "heute", "heute_prozent", "gewinn", "gewinn_prozent", "posten", "unvollstaendig"} in Euro
func summe() -> Dictionary:
	var wert := 0.0
	var vortag := 0.0
	var kauf := 0.0
	var mit_kauf := 0.0
	var n := 0
	var fehlt := false
	for w: Dictionary in liste():
		var st := float(w.get("stueck", 0))
		if st <= 0:
			continue
		n += 1
		var p := preis_euro(w)
		if is_nan(p):
			fehlt = true
			continue
		wert += st * p
		var t := tag(w)
		vortag += st * p / (1.0 + (0.0 if is_nan(t) else t) / 100.0)
		if float(w.get("kauf", 0)) > 0:
			kauf += st * float(w.kauf)
			mit_kauf += st * p
	return {"wert": wert, "heute": wert - vortag, "heute_prozent": (wert / vortag - 1.0) * 100.0 if vortag > 0 else 0.0,
		"gewinn": mit_kauf - kauf, "gewinn_prozent": (mit_kauf / kauf - 1.0) * 100.0 if kauf > 0 else NAN, "posten": n, "unvollstaendig": fehlt}


# ------------------------------------------------------------------ Laden
## Holt Kurse, wenn sie alt sind. Mehrfaches Rufen schadet nicht.
func auffrischen(zwang := false) -> void:
	var jetzt := Time.get_unix_time_from_system()
	if laedt or (not zwang and jetzt - geholt < ALT and not _erste) or (not zwang and jetzt - _versucht < 60.0):
		return
	_erste = false
	_versucht = jetzt
	laedt = true
	geaendert.emit()
	var l := liste()
	var gut := 0
	var schlecht: Array[String] = []
	var krypto := l.filter(func(w: Dictionary) -> bool: return w.art == "krypto")
	if krypto:
		var g := await _krypto(krypto)
		gut += g
		if g == 0:
			schlecht.append("CoinGecko")
	for w: Dictionary in l:
		if w.art != "krypto":
			if await _wert(w):
				gut += 1
			elif "Yahoo" not in schlecht:
				schlecht.append("Yahoo")
	if jetzt - _kurs_zeit > 43200.0 or _kurs.size() < 2:
		var d: Variant = await Netz.json(ezb + "/v1/latest?base=EUR")
		if d is Dictionary and d.get("rates") is Dictionary:
			_kurs = d.rates
			_kurs["EUR"] = 1.0
			_kurs_zeit = jetzt
		else:
			schlecht.append("die Umrechnung")
	laedt = false
	fehler = "" if schlecht.is_empty() else "%s antwortet gerade nicht. Du siehst die letzten bekannten Kurse." % " und ".join(schlecht)
	if gut:
		geholt = jetzt
	_sichern()
	geaendert.emit()


func _krypto(l: Array) -> int:
	var ids := ",".join(l.map(func(w: Dictionary) -> String: return String(w.id).uri_encode()))
	var d: Variant = await Netz.json(gecko + "/api/v3/coins/markets?vs_currency=eur&sparkline=true&ids=" + ids)
	if not d is Array:
		return 0
	var n := 0
	for c: Variant in d:
		if c is Dictionary and c.get("current_price") != null:
			var p := float(c.current_price)
			var v: Array = c.sparkline_in_7d.price if c.get("sparkline_in_7d") is Dictionary and c.sparkline_in_7d.get("price") is Array else []
			var proz := float(c.price_change_percentage_24h) if c.get("price_change_percentage_24h") != null else 0.0
			kurse["krypto:" + str(c.id)] = {"preis": p, "vortag": p / (1.0 + proz / 100.0), "waehrung": "EUR", "zeit": Time.get_unix_time_from_system(), "verlauf": v.slice(-25) + [p]}
			n += 1
	return n


func _wert(w: Dictionary) -> bool:
	var d := await _yahoo_chart(w.id, "1d", "5m")
	if d.is_empty():
		return false
	kurse[schluessel(w)] = {"preis": d.preis, "vortag": d.vortag, "waehrung": d.waehrung, "zeit": d.zeit, "verlauf": Array(d.k)}
	return true


## {"preis", "vortag", "waehrung", "zeit", "t", "k"}; leer bei Fehler
func _yahoo_chart(symbol: String, zeitraum: String, takt: String) -> Dictionary:
	var a := await Netz.rufen("%s/v8/finance/chart/%s?range=%s&interval=%s" % [yahoo, symbol.uri_encode(), zeitraum, takt], [KENNUNG])
	return yahoo_lesen(Netz.lesen(a.text)) if a.code == 200 else {}


static func yahoo_lesen(d: Variant) -> Dictionary:
	if not d is Dictionary or not d.get("chart") is Dictionary or not d.chart.get("result") is Array or d.chart.result.is_empty():
		return {}
	var r: Dictionary = d.chart.result[0]
	var m: Dictionary = r.get("meta", {})
	if m.get("regularMarketPrice") == null:
		return {}
	var t := PackedFloat64Array()
	var k := PackedFloat64Array()
	var q: Variant = r.get("indicators", {}).get("quote")
	var c: Variant = q[0].get("close") if q is Array and q and q[0] is Dictionary else null
	if r.get("timestamp") is Array and c is Array:
		for i in mini(r.timestamp.size(), c.size()):
			if c[i] != null:                    # Lücken, wenn nicht gehandelt wurde
				t.append(float(r.timestamp[i]))
				k.append(float(c[i]))
	var vortag: Variant = m.get("previousClose", m.get("chartPreviousClose"))
	return {"preis": float(m.regularMarketPrice), "vortag": float(vortag) if vortag != null else 0.0, "waehrung": str(m.get("currency", "EUR")), "zeit": float(m.get("regularMarketTime", 0)),
		"name": str(m.get("longName", m.get("shortName", ""))), "t": t, "k": k}


## Verlauf für das große Diagramm: {"t", "k", "vortag", "waehrung"}; leer bei Fehler
func verlauf(w: Dictionary, spanne: String) -> Dictionary:
	var s := "%s|%s" % [schluessel(w), spanne]
	var jetzt := Time.get_unix_time_from_system()
	if _verlaeufe.has(s) and jetzt - _verlaeufe[s].geholt < SPANNEN[spanne][3]:
		return _verlaeufe[s]
	var e := {}
	if w.art == "krypto" and spanne != "5J":
		var d: Variant = await Netz.json(gecko + "/api/v3/coins/%s/market_chart?vs_currency=eur&days=%d" % [String(w.id).uri_encode(), SPANNEN[spanne][2]])
		if d is Dictionary and d.get("prices") is Array:
			var t := PackedFloat64Array()
			var k := PackedFloat64Array()
			for p: Variant in d.prices:
				if p is Array and p.size() == 2 and p[1] != null:
					t.append(float(p[0]) / 1000.0)
					k.append(float(p[1]))
			e = {"t": t, "k": k, "vortag": NAN, "waehrung": "EUR"}
	else:
		# CoinGecko gibt ohne Zugang nur ein Jahr her, für fünf Jahre hilft Yahoo mit dem Paar zum Euro
		var symbol := "%s-EUR" % String(w.get("kurz", "")).to_upper() if w.art == "krypto" else String(w.id)
		var d := await _yahoo_chart(symbol, SPANNEN[spanne][0], SPANNEN[spanne][1])
		if d:
			e = {"t": d.t, "k": d.k, "vortag": d.vortag if spanne == "1T" else NAN, "waehrung": d.waehrung}
	if e.is_empty() or e.k.size() < 2:
		return _verlaeufe.get(s, {})
	e["geholt"] = jetzt
	_verlaeufe[s] = e
	return e


## Treffer als {"art", "id", "kurz", "name", "ort"}. Leer bei keinem Treffer, null ohne Verbindung.
func suchen(t: String) -> Variant:
	var erg := []
	var a := await Netz.rufen("%s/v1/finance/search?quotesCount=12&newsCount=0&q=%s" % [yahoo, t.uri_encode()], [KENNUNG])
	var d: Variant = Netz.lesen(a.text)
	if d is Dictionary and d.get("quotes") is Array:
		for q: Variant in d.quotes:
			if q is Dictionary and q.get("quoteType") in ["EQUITY", "ETF", "MUTUALFUND"]:
				erg.append({"art": "aktie" if q.quoteType == "EQUITY" else "etf", "id": str(q.symbol), "kurz": str(q.symbol), "name": str(q.get("longname", q.get("shortname", q.symbol))), "ort": str(q.get("exchDisp", ""))})
	# In Euro gehandelte Werte zuerst, das passt zur Anzeige
	var euro := [".DE", ".F", ".AS", ".PA", ".MI", ".MC", ".VI", ".BR", ".HE"]
	var vorn := erg.filter(func(x: Dictionary) -> bool: return euro.any(func(e: String) -> bool: return x.id.ends_with(e)))
	erg = vorn + erg.filter(func(x: Dictionary) -> bool: return x not in vorn)
	var c: Variant = await Netz.json(gecko + "/api/v3/search?query=" + t.uri_encode())
	if c is Dictionary and c.get("coins") is Array:
		var n := 0
		for m: Variant in c.coins:
			if m is Dictionary and n < 5 and (n < 2 or m.get("market_cap_rank") != null):
				n += 1
				erg.append({"art": "krypto", "id": str(m.id), "kurz": str(m.get("symbol", "")).to_upper(), "name": str(m.get("name", m.id)), "ort": "CoinGecko"})
	elif not d is Dictionary:
		return null
	return erg


func _sichern() -> void:
	var da := {}
	for w: Dictionary in liste():
		var s := schluessel(w)
		if kurse.has(s):
			da[s] = kurse[s]
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"kurse": da, "umrechnung": _kurs, "umrechnung_zeit": _kurs_zeit, "geholt": geholt}))


# ------------------------------------------------------------------ Schreibweise
static func zahl(w: float, stellen := 2) -> String:
	if is_nan(w):
		return "–"
	var t := ("%." + str(stellen) + "f") % absf(w)
	var ganz := t.get_slice(".", 0)
	var g := ""
	while ganz.length() > 3:
		g = "." + ganz.right(3) + g
		ganz = ganz.left(-3)
	return ("−" if w < 0 and t.to_float() != 0.0 else "") + ganz + g + ("," + t.get_slice(".", 1) if stellen > 0 else "")


## Kleine Preise mit mehr Stellen
static func preis(w: float, waehrung := "EUR") -> String:
	var z := {"EUR": "€", "USD": "$", "GBP": "£", "GBp": "p", "JPY": "¥"}.get(waehrung, waehrung) as String
	var a := absf(w)
	return "%s %s" % [zahl(w, 2 if a >= 1.0 or a == 0.0 else 4 if a >= 0.01 else 8), z]


## Pfeil und Vorzeichen, damit Gewinn und Verlust ohne Farbe lesbar sind
static func prozent(w: float) -> String:
	if is_nan(w):
		return "–"
	if absf(w) < 0.005:
		return "0,00 %"
	return "%s %s%s %%" % ["↑" if w > 0 else "↓", "+" if w > 0 else "", zahl(w, 2)]


static func farbe(w: float) -> Color:
	return UI.LEISE if is_nan(w) or absf(w) < 0.005 else UI.GRUEN if w > 0 else UI.ROT


static func mit_vorzeichen(w: float) -> String:
	return ("+" if w > 0.004 else "") + preis(w)
