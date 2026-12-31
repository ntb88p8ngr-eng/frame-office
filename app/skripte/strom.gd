extends Node
## Akku, Stromsparmodus und Flugmodus. Autoload "Strom".
## Stromsparen kürzt zuerst die Sicht: Ferne verschwindet im Nebel, alles dahinter wird nicht mehr gezeichnet. Erst bei wenig Akku sinkt
## auch die Bildqualität.

signal geaendert

const NEBEL := Color(0.055, 0.050, 0.066)
## Stufe -> Sichtweite in Metern (0 = unbegrenzt), mindestens diese Qualitätsstufe der Leistungsregelung, Bilder/s der Monitore
const STUFEN := [
	{"sicht": 0.0, "qualitaet": 0, "schirm": 60.0},
	{"sicht": 24.0, "qualitaet": 0, "schirm": 45.0},
	{"sicht": 15.0, "qualitaet": 0, "schirm": 30.0},
	{"sicht": 11.0, "qualitaet": 3, "schirm": 30.0},
	{"sicht": 9.0, "qualitaet": 4, "schirm": 20.0},
]

var prozent := -1                  ## -1: kein Akku
var laedt := false
var stufe := 0
var flug := false
var meldung := ""
var _naechste := 0.0
var _flug_naechste := 10.0
var _akku := ""                    ## Ordner des gefundenen Akkus
var _nebel := 0.0                  ## die Sichtweite, die gerade gezeigt wird
var _gezeigt := -1.0
static var ordner := "/sys/class/power_supply"      ## im Selbsttest ein anderer


func _ready() -> void:
	messen()
	Einst.geaendert.connect(func(n: String) -> void:
		if n in ["strom_sparen", "strom_ab"]:
			_bestimmen())
	_flug_lesen()


func messen() -> void:
	var p := -1
	var l := false
	if _akku.get_base_dir() != ordner or not FileAccess.file_exists(_akku.path_join("capacity")):
		_akku = _akku_suchen()
	if _akku:
		var c := _lies(_akku, "capacity")
		if c.is_valid_int():
			p = clampi(int(c), 0, 100)
			l = _lies(_akku, "status") in ["Charging", "Full"]
	var neu := p != prozent or l != laedt
	prozent = p
	laedt = l
	_bestimmen()
	if neu:
		geaendert.emit()


static func _akku_suchen() -> String:
	var d := DirAccess.open(ordner)
	if d:
		for n in d.get_directories():
			var o := ordner.path_join(n)
			if _lies(o, "type") == "Battery" and _lies(o, "scope") != "Device" and FileAccess.file_exists(o.path_join("capacity")):     # Device: der Akku eines Controllers
				return o
	return ""


## Nur die erste Zeile: sysfs meldet immer 4096 Bytes, get_file_as_string hängt deshalb Speichermüll an den Wert
static func _lies(o: String, n: String) -> String:
	if not FileAccess.file_exists(o.path_join(n)):
		return ""
	var f := FileAccess.open(o.path_join(n), FileAccess.READ)
	return f.get_line().strip_edges() if f else ""


## Reine Entscheidung, damit sie sich prüfen lässt
static func stufe_fuer(wahl: String, ab: int, p: int, l: bool) -> int:
	var an := wahl == "an" or wahl == "auto" and p >= 0 and p <= ab and not l
	if not an:
		return 0
	if p < 0 or l:
		return 1
	return 1 if p > 35 else 2 if p > 15 else 3 if p > 7 else 4


func _bestimmen() -> void:
	var s := stufe_fuer(Einst.hole("strom_sparen"), int(Einst.hole("strom_ab")), prozent, laedt)
	if s != stufe:
		stufe = s
		geaendert.emit()


func sparen() -> bool:
	return stufe > 0


func sparen_umschalten() -> void:
	Einst.setze("strom_sparen", "aus" if stufe > 0 else "an")


## Mindestens diese Stufe der Leistungsregelung (größer = einfacher)
func qualitaet() -> int:
	return STUFEN[stufe].qualitaet


func text() -> String:
	return ["Aus", "Sichtweite 24 m, volle Bildqualität", "Sichtweite 15 m, volle Bildqualität", "Sichtweite 11 m, einfacheres Bild", "Sichtweite 9 m, einfachstes Bild"][stufe]


# ------------------------------------------------------------------ Flugmodus
## Schaltet das WLAN der Brille. Bluetooth bleibt an: Daran können die Controller hängen.
func flug_setzen(an: bool) -> void:
	var e := await Shell.warte(["timeout", "10", "nmcli", "radio", "wifi", "off" if an else "on"], true)
	await _flug_lesen()
	meldung = "" if flug == an else "Das WLAN ließ sich nicht schalten: %s" % (String(e.text).strip_edges().left(120) if String(e.text).strip_edges() else "nmcli fehlt")
	geaendert.emit()


func _flug_lesen() -> void:
	var e := await Shell.warte(["timeout", "6", "nmcli", "radio", "wifi"])
	var aus: bool = int(e.code) == 0 and String(e.text).strip_edges() == "disabled"
	if aus != flug:
		flug = aus
		geaendert.emit()


# ------------------------------------------------------------------ Nebel
func _process(dt: float) -> void:
	_naechste -= dt
	if _naechste <= 0.0:
		_naechste = 2.0
		messen()
	_flug_naechste -= dt
	if _flug_naechste <= 0.0:
		_flug_naechste = 10.0
		_flug_lesen()
	# Der Nebel zieht langsam auf und gibt langsam frei
	var ziel: float = STUFEN[stufe].sicht
	var h: Node = get_tree().current_scene
	var sp: Variant = h.get("spieler") if h else null
	if not sp is Spieler or (sp as Spieler).kamera == null:
		return
	var k: Camera3D = (sp as Spieler).kamera
	if not Grundriss.innen(Vector2(k.global_position.x, k.global_position.z)) or h.get("durchsicht") and h.durchsicht.an:
		ziel = 0.0                         # Wald und Durchsicht haben ihre eigene Ferne
	if ziel > 0.0:
		_nebel = ziel if _nebel <= 0.0 and _gezeigt < 0.0 else move_toward(_nebel if _nebel > 0.0 else 90.0, ziel, dt * 30.0)
	elif _nebel > 0.0:
		_nebel += dt * 40.0
		if _nebel > 100.0:
			_nebel = 0.0
	if _nebel != _gezeigt:
		_gezeigt = _nebel
		RenderingServer.global_shader_parameter_set("nebel", Vector4(NEBEL.r, NEBEL.g, NEBEL.b, _nebel))
		k.far = _nebel + 0.5 if _nebel > 0.0 else 200.0
