class_name Wischer
extends RefCounted
## Blättern wie mit dem Finger: Die Seite folgt der Bewegung, nimmt beim Loslassen den Schwung mit und federt auf der nächsten Seite ein.
## Am Ende gibt sie nach wie Gummi. Zugreifen mitten in der Bewegung hält sie an.

enum {RUHT, FOLGT, FEDERT}

const FEDER := 16.0                ## Härte der Feder, gerade so gedämpft, dass nichts nachschwingt
const SCHWUNG := 380.0             ## px/s: ab hier zählt die Richtung, nicht die Strecke
const SPUR := 0.10                 ## s: so weit zurück reicht die Messung des Schwungs

var breite := 1000.0               ## Abstand zweier Seiten
var seiten := 1
var seite := 0                     ## Seite, auf der es ruht oder auf die es zuläuft
var ort := 0.0                     ## gezeigte Stelle in Pixeln
var zustand := RUHT
var tempo := 0.0                   ## px/s
var _von := 0.0                    ## Zeiger beim Zugreifen
var _griff := 0.0                  ## Stelle beim Zugreifen, ohne Gummi gerechnet
var _start := 0                    ## Seite beim Zugreifen
var _ziel := 0.0
var _spur: Array[Vector2] = []     ## Zeit und Zeiger der letzten Bewegungen


func einrichten(breite_: float, seiten_: int, seite_: int) -> void:
	breite = maxf(breite_, 1.0)
	seiten = maxi(seiten_, 1)
	seite = clampi(seite_, 0, seiten - 1)
	ort = seite * breite
	zustand = RUHT
	tempo = 0.0


func ende() -> float:
	return (seiten - 1) * breite


func in_bewegung() -> bool:
	return zustand != RUHT


## Zwischenstand in Seiten, z. B. 0.4 auf dem Weg von der ersten zur zweiten
func stelle() -> float:
	return ort / breite


func greifen(zeiger: float, zeit: float) -> void:
	_start = clampi(roundi(ort / breite), 0, seiten - 1)
	zustand = FOLGT
	_von = zeiger
	_griff = _ohne_gummi(ort)
	_ziel = ort
	_spur = [Vector2(zeit, zeiger)]


func ziehen(zeiger: float, zeit: float) -> void:
	if zustand != FOLGT:
		return
	_ziel = _mit_gummi(_griff - (zeiger - _von))
	_spur.append(Vector2(zeit, zeiger))
	while _spur.size() > 2 and zeit - _spur[0].x > SPUR:
		_spur.pop_front()


func loslassen(zeit: float) -> void:
	if zustand != FOLGT:
		return
	tempo = 0.0
	var a := _spur[0]
	var b := _spur[-1]
	var takt := (b.x - a.x) / maxi(_spur.size() - 1, 1)
	if b.x - a.x > 0.004 and zeit - b.x < maxf(0.07, takt * 2.0):             # vor dem Loslassen stillgehalten: kein Schwung
		tempo = -(b.y - a.y) / (b.x - a.x)
	var s := roundi(ort / breite)
	if absf(tempo) > SCHWUNG:
		s = ceili(ort / breite) if tempo > 0.0 else floori(ort / breite)
	federn(clampi(s, _start - 1, _start + 1))


## Läuft von selbst auf eine Seite zu, mit dem Schwung, der gerade da ist
func federn(s: int) -> void:
	seite = clampi(s, 0, seiten - 1)
	zustand = FEDERT
	var rest := seite * breite - ort
	if tempo * rest > 0.0:
		tempo = signf(rest) * minf(absf(tempo), FEDER * absf(rest))        # nicht über die Seite hinausschießen
	else:
		tempo = clampf(tempo, -900.0, 900.0)


## Ein Bild weiter. Rückgabe: ob sich etwas bewegt hat.
func schritt(dt: float) -> bool:
	if zustand == RUHT:
		return false
	if zustand == FOLGT:
		ort = lerpf(ort, _ziel, 1.0 - exp(-dt * 55.0))          # nimmt nur das Zittern der Hand heraus
		return true
	var ziel := seite * breite
	var x := ort - ziel
	var e := exp(-FEDER * dt)
	var t := (tempo + FEDER * x) * dt
	tempo = (tempo - FEDER * t) * e
	ort = ziel + (x + t) * e
	if absf(ort - ziel) < 0.4 and absf(tempo) < 12.0:
		ort = ziel
		tempo = 0.0
		zustand = RUHT
	return true


func _mit_gummi(x: float) -> float:
	if x < 0.0:
		return -_dehnen(-x)
	return ende() + _dehnen(x - ende()) if x > ende() else x


func _dehnen(x: float) -> float:
	return (1.0 - 1.0 / (x * 0.55 / breite + 1.0)) * breite


func _ohne_gummi(o: float) -> float:
	var zurueck := func(d: float) -> float: return breite / 0.55 * (1.0 / (1.0 - minf(d / breite, 0.95)) - 1.0)
	if o < 0.0:
		return -zurueck.call(-o)
	return ende() + zurueck.call(o - ende()) if o > ende() else o
