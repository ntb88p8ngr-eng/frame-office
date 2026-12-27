class_name FlipperRegeln
extends RefCounted
## Spielregeln von „Aufzug 42“: acht Etagen mit Aufgaben, Aufzug nach oben, Mehrkugel, Jackpot, Bonus, Bestenliste.

signal ton(name_: String, kraft: float)
signal meldung(text: String, dauer: float)
signal ende(punkte: int, platz: int)

enum { AUS, BEREIT, SPIEL, ENDE }
const ETAGEN := [
	{"stock": 1, "name": "Empfang", "was": "drehkreuz", "n": 8, "text": "Dreh das Drehkreuz"},
	{"stock": 7, "name": "Poststelle", "was": "zug", "n": 3, "text": "Triff Z, U und G"},
	{"stock": 13, "name": "Kantine", "was": "bumper", "n": 14, "text": "Koch Kaffee an den Bumpern"},
	{"stock": 19, "name": "Serverraum", "was": "rampe", "n": 2, "text": "Fahr die Rampe hoch"},
	{"stock": 25, "name": "Fitness", "was": "umlauf", "n": 3, "text": "Lauf drei Runden"},
	{"stock": 31, "name": "Archiv", "was": "gasse", "n": 3, "text": "Roll durch A, U und F"},
	{"stock": 37, "name": "Dachgarten", "was": "seite", "n": 2, "text": "Triff die 4 und die 2"},
	{"stock": 42, "name": "Chefetage", "was": "alles", "n": 1, "text": "Ab in den Aufzug"},
]
const KUGELN := 3
const RETTUNG := 13.0

var feld: FlipperFeld
var zustand := AUS
var punkte := 0
var kugel := 0
var etage := 0
var fortschritt := 0
var fertig := false                ## Aufgabe erledigt, Aufzug wartet
var runde := 1
var faktor := 1
var bonus := 0
var gassen: Array[bool] = [false, false, false]
var seiten: Array[bool] = [false, false]
var rampen := 0
var mehrkugel := false
var mehr_bereit := false
var jackpot := 0
var nochmal := false
var rettung := 0.0
var aussenrettung := false
var warnungen := 0
var tilt := false
var zeile := ""
var zeile_bis := 0.0
var zeit := 0.0
var platz := -1
var kabine := 0.0                  ## Etage für die Anzeige, weich
var _pendel := 0.0
var _aufzug := -1.0
var _nachschub := 0
var _nachschub_t := 0.0
var _zug_neu := 0.0
var _ziele := {}
var _ende_t := 0.0
var _abgeschossen := false


func _init(feld_: FlipperFeld) -> void:
	feld = feld_
	feld.ereignis.connect(_ereignis)


func einschalten() -> void:
	zustand = BEREIT
	zeile = ""
	zeit = 0


func ausschalten() -> void:
	zustand = AUS
	feld.kugeln.clear()
	mehrkugel = false
	feld.hebel = [false, false]


func start() -> void:
	if zustand == AUS or zustand == SPIEL and kugel == 1 and punkte == 0:
		return
	feld.kugeln.clear()
	zustand = SPIEL
	punkte = 0
	kugel = 0
	etage = 0
	runde = 1
	fortschritt = 0
	fertig = false
	rampen = 0
	mehr_bereit = false
	platz = -1
	_ziele.clear()
	ton.emit("fl_start", 0.8)
	_naechste_kugel()


func _naechste_kugel() -> void:
	kugel += 1
	faktor = 1
	bonus = 0
	warnungen = 0
	tilt = false
	mehrkugel = false
	aussenrettung = false
	gassen = [false, false, false]
	seiten = [false, false]
	for i in 3:
		feld.fallziel(i, true)
	_nachschub = 0
	_abgeschossen = false
	feld.neue_kugel()
	sagen("Kugel %d" % kugel, 1.6)


func sagen(t: String, dauer := 2.2) -> void:
	zeile = t
	zeile_bis = zeit + dauer
	meldung.emit(t, dauer)


func plus(n: int) -> void:
	if zustand == SPIEL and not tilt:
		punkte += n


func aufgabe() -> Dictionary:
	return ETAGEN[etage]


func stock() -> int:
	return ETAGEN[etage].stock


## Eine Aufgabe kommt voran
func _schritt(was: String, schluessel := "") -> void:
	if fertig or zustand != SPIEL or aufgabe().was != was:
		return
	if schluessel:
		if _ziele.has(schluessel):
			return
		_ziele[schluessel] = true
	fortschritt += 1
	if fortschritt >= int(aufgabe().n):
		fertig = true
		ton.emit("fl_ding", 0.9)
		sagen("Aufzug kommt! Schieß ins Loch", 3.0)
	elif aufgabe().was in ["rampe", "umlauf", "zug", "gasse", "seite"]:
		sagen("%s: noch %d" % [aufgabe().name, int(aufgabe().n) - fortschritt], 1.6)


func _ereignis(art: String, id: String, k: FlipperFeld.Kugel, kraft: float) -> void:
	match art:
		"aus":
			_kugel_weg()
			return
		"flipper":
			ton.emit("fl_gummi", clampf(kraft * 0.25, 0.05, 0.6))
			return
		"wand":
			ton.emit("fl_wand", clampf(kraft * 0.22, 0.03, 0.6))
			return
		"gummi":
			ton.emit("fl_gummi", clampf(kraft * 0.25, 0.04, 0.6))
			return
		"klick":
			ton.emit("fl_klick", clampf(kraft * 0.5, 0.1, 0.8))
			return
		"fall":
			ton.emit("fl_klick", 0.35)
			return
		"zurueck":
			feld.abschuss(0.85)
			return
		"suche":
			ton.emit("fl_schleuder", 0.5)
			return
	if zustand != SPIEL or tilt:
		if art == "aufzug":
			feld.aufzug_fahren()
		return
	match art:
		"bumper":
			plus(100 + 20 * etage)
			ton.emit("fl_bumper", 0.9)
			_schritt("bumper")
		"schleuder":
			plus(30)
			ton.emit("fl_schleuder", 0.85)
		"ziel":
			ton.emit("fl_ziel", 0.8)
			if id.begins_with("zug"):
				plus(750)
				bonus += 300
				_schritt("zug", id)
				if not range(3).any(func(i: int) -> bool: return feld.fallziel_steht(i)):
					plus(7500)
					sagen("ZUG komplett   7.500", 1.8)
					ton.emit("fl_gasse", 0.7)
					_zug_neu = 1.1
			else:
				plus(500)
				var i := 0 if id == "z4" else 1
				seiten[i] = true
				_schritt("seite", id)
				if seiten[0] and seiten[1]:
					seiten = [false, false]
					plus(4200)
					aussenrettung = true
					sagen("42!   Rettung außen ist an", 2.2)
					ton.emit("fl_jackpot", 0.6)
		"sensor":
			_sensor(id, k, kraft)
		"rampe":
			rampen += 1
			plus(3000 * mini(rampen, 5))
			bonus += 500
			ton.emit("fl_etage" if rampen % 3 == 0 else "fl_gasse", 0.7)
			if mehrkugel:
				jackpot += 5000
				sagen("Jackpot wächst   %s" % zahl(jackpot), 1.6)
			elif rampen % 4 == 0:
				mehr_bereit = true
				sagen("Mehrkugel wartet im Aufzug", 2.4)
			else:
				sagen("Rampe   %s" % zahl(3000 * mini(rampen, 5)), 1.4)
			_schritt("rampe")
		"aufzug":
			_im_aufzug()


func _sensor(id: String, k: FlipperFeld.Kugel, kraft: float) -> void:
	match id:
		"abschuss":
			if k.v.y > 0 and not _abgeschossen:
				_abgeschossen = true
				rettung = RETTUNG
		"drehkreuz":
			var n := clampi(int(kraft * 3.0), 1, 9)
			plus(150 * n)
			ton.emit("fl_kreuz", 0.8)
			for i in n:
				_schritt("drehkreuz")
			if k.v.y > 0.25:
				_schritt("umlauf")
		"umlauf_r":
			if k.v.y > 0.25:
				plus(1000)
				ton.emit("fl_gasse", 0.5)
				_schritt("umlauf")
		"innen_l", "innen_r":
			plus(200)
			ton.emit("fl_punkt", 0.4)
		"aussen_l", "aussen_r":
			plus(500)
			if aussenrettung or rettung > 0:
				if aussenrettung and rettung <= 0:
					aussenrettung = false
				k.v = Vector2(0.05 if id == "aussen_l" else -0.05, 2.3)
				ton.emit("fl_schleuder", 1.0)
				sagen("Gerettet!", 1.4)
			else:
				ton.emit("fl_verloren", 0.4)
		_:
			if id.begins_with("gasse"):
				var i := int(id.right(1))
				plus(400)
				_schritt("gasse", id)
				if not gassen[i]:
					gassen[i] = true
					ton.emit("fl_gasse", 0.6)
				if gassen.all(func(b: bool) -> bool: return b):
					gassen = [false, false, false]
					faktor = mini(faktor + 1, 4)
					plus(2000)
					sagen("AUF komplett   Bonus x%d" % faktor, 1.8)
					ton.emit("fl_ding", 0.6)


## Wechselt die leuchtenden Gassen beim Flippern
func gassen_schieben(nach_rechts: bool) -> void:
	var g := gassen.duplicate()
	for i in 3:
		gassen[(i + (1 if nach_rechts else 2)) % 3] = g[i]


func _im_aufzug() -> void:
	_aufzug = 0.9
	if mehrkugel:
		plus(jackpot)
		sagen("JACKPOT   %s" % zahl(jackpot), 2.6)
		ton.emit("fl_jackpot", 1.0)
		jackpot = maxi(jackpot, 20000) + 5000
		return
	if fertig or aufgabe().was == "alles":
		var wert := 10000 * (etage + 1) * runde
		plus(wert)
		bonus += 2000
		var war := etage
		etage = (etage + 1) % ETAGEN.size()
		if etage == 0:
			runde += 1
			plus(420000)
			nochmal = true
			_mehrkugel(3, "CHEFETAGE   420.000")
		else:
			sagen("%d. Stock: %s" % [stock(), aufgabe().name], 2.8)
			ton.emit("fl_etage", 0.9)
			if ETAGEN[war].stock == 19:
				_mehrkugel(2, "Zwei Kabinen fahren!")
		fortschritt = 0
		fertig = false
		_ziele.clear()
		return
	if mehr_bereit:
		_mehrkugel(2, "MEHRKUGEL")
		return
	plus(2500)
	sagen("Etage %d   2.500" % stock(), 1.4)
	ton.emit("fl_punkt", 0.6)


func _mehrkugel(n: int, text: String) -> void:
	mehr_bereit = false
	mehrkugel = true
	jackpot = 25000
	_nachschub += n - feld.kugeln.size()
	_nachschub_t = 1.2
	rettung = 16.0
	sagen(text, 2.8)
	ton.emit("fl_mehrkugel", 1.0)


func _kugel_weg() -> void:
	if zustand != SPIEL:
		return
	if feld.kugeln.size() + _nachschub > 0:
		if rettung > 0 and mehrkugel:
			_nachschub += 1
			_nachschub_t = maxf(_nachschub_t, 0.6)
		elif feld.kugeln.size() + _nachschub == 1:
			mehrkugel = false
		return
	if rettung > 0 and not tilt:
		sagen("Kugel gerettet", 1.6)
		ton.emit("fl_ding", 0.6)
		_nachschub = 1
		_nachschub_t = 0.7
		return
	ton.emit("fl_verloren", 0.8)
	mehrkugel = false
	if not tilt:
		punkte += bonus * faktor
		if bonus:
			sagen("Bonus   %s x %d" % [zahl(bonus), faktor], 2.0)
	_ende_t = 2.3


func stossen(d: Vector2) -> void:
	if zustand != SPIEL or tilt:
		return
	feld.stossen(d)
	_pendel += d.length() * 2.2
	if _pendel > 1.0:
		_pendel = 0.35
		warnungen += 1
		if warnungen >= 3:
			tilt = true
			feld.hebel = [false, false]
			ton.emit("fl_tilt", 1.0)
			sagen("TILT", 3.0)
		else:
			ton.emit("fl_tilt", 0.35)
			sagen("Vorsicht!   %d von 2" % warnungen, 1.4)


func lauf(dt: float) -> void:
	zeit += dt
	kabine = move_toward(kabine, float(etage) if zustand == SPIEL else 0.0, dt * 0.8)
	if zustand != SPIEL:
		return
	_pendel = maxf(_pendel - dt * 0.45, 0)
	if _abgeschossen:
		rettung = maxf(rettung - dt, 0)
	if _zug_neu > 0:
		_zug_neu -= dt
		if _zug_neu <= 0:
			for i in 3:
				feld.fallziel(i, true)
			ton.emit("fl_schleuder", 0.6)
	if _aufzug > 0:
		_aufzug -= dt
		if _aufzug <= 0:
			feld.aufzug_fahren()
			ton.emit("fl_aufzug", 0.7)
	if _nachschub > 0 and _ende_t <= 0:
		_nachschub_t -= dt
		if _nachschub_t <= 0 and feld.wartet():
			_nachschub_t = 0.7
			feld.abschuss(randf_range(0.75, 1.0))
		elif _nachschub_t <= 0:
			_nachschub -= 1
			_nachschub_t = 1.0
			feld.neue_kugel()
			feld.abschuss(randf_range(0.72, 1.0))
			ton.emit("fl_abschuss", 0.7)
	if _ende_t > 0:
		_ende_t -= dt
		if _ende_t <= 0:
			if nochmal:
				nochmal = false
				kugel -= 1
				sagen("Nochmal!", 1.6)
				_naechste_kugel()
			elif kugel >= KUGELN:
				_schluss()
			else:
				_naechste_kugel()


func _schluss() -> void:
	zustand = ENDE
	platz = eintragen(punkte)
	ton.emit("fl_ende" if platz < 0 else "fl_etage", 0.9)
	sagen("Spiel aus" if platz < 0 else "Platz %d der Bestenliste!" % (platz + 1), 6.0)
	ende.emit(punkte, platz)


## Bestenliste in Einst: [[Punkte, Datum], …]. Ergebnis: Platz ab 0 oder -1
static func eintragen(p: int) -> int:
	if p <= 0:
		return -1
	var l: Array = Array(Einst.hole("flipper_liste")).duplicate(true)
	var d := Time.get_date_dict_from_system()
	var neu := [p, "%02d.%02d.%d" % [d.day, d.month, d.year]]
	var i := 0
	while i < l.size() and int(l[i][0]) >= p:
		i += 1
	if i >= 8:
		return -1
	l.insert(i, neu)
	Einst.setze("flipper_liste", l.slice(0, 8))
	return i


static func zahl(n: int) -> String:
	var s := str(n)
	var aus := ""
	while s.length() > 3:
		aus = "." + s.right(3) + aus
		s = s.left(-3)
	return s + aus


## Helligkeit je Lampe 0..1
func lampe(name_: String, t: float) -> float:
	var blink := 1.0 if fmod(t * 2.6, 1.0) < 0.55 else 0.12
	var schnell := 1.0 if fmod(t * 6.0, 1.0) < 0.5 else 0.1
	if zustand != SPIEL:
		var i := hash(name_) % 16
		var lauf_ := fmod(t * 0.5, 1.0) * 16.0
		return clampf(1.0 - absf(fposmod(i - lauf_ + 8.0, 16.0) - 8.0) / 2.2, 0.06, 1.0)
	if tilt:
		return 0.0
	match name_:
		"pfeil_aufzug":
			return schnell if fertig or aufgabe().was == "alles" or mehrkugel or mehr_bereit else 0.25
		"pfeil_rampe":
			return blink if aufgabe().was == "rampe" and not fertig else (0.8 if mehrkugel else 0.35)
		"pfeil_l":
			return blink if aufgabe().was in ["drehkreuz", "umlauf"] and not fertig else 0.35
		"pfeil_r":
			return blink if aufgabe().was == "umlauf" and not fertig else 0.35
		"z4", "z2":
			var i := 0 if name_ == "z4" else 1
			return 1.0 if seiten[i] else (blink if aufgabe().was == "seite" and not fertig else 0.2)
		"aussen_l", "aussen_r":
			return 1.0 if aussenrettung else (blink if rettung > 0 else 0.08)
		"innen_l", "innen_r":
			return 0.5
		"nochmal":
			return 1.0 if nochmal else (blink if rettung > 3 else schnell if rettung > 0 else 0.05)
		"jackpot":
			return schnell if mehrkugel else 0.1
		"mehrkugel":
			return blink if mehr_bereit else (1.0 if mehrkugel else 0.1)
		"bonus2", "bonus3", "bonus4":
			return 1.0 if faktor >= int(name_.right(1)) else 0.08
	if name_.begins_with("gasse"):
		return 1.0 if gassen[int(name_.right(1))] else (blink * 0.7 if aufgabe().was == "gasse" and not fertig else 0.12)
	if name_.begins_with("etage"):
		var i := int(name_.right(1))
		return 1.0 if i < etage else blink if i == etage else 0.06
	if name_.begins_with("zug"):
		return (0.15 if not feld.fallziel_steht(int(name_.right(1))) else blink if aufgabe().was == "zug" and not fertig else 0.55)
	if name_.begins_with("bumper"):
		return blink if aufgabe().was == "bumper" and not fertig else 0.45
	return 0.3
