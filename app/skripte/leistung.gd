class_name Leistung
extends Node
## Hält die Bildrate: misst verpasste Bilder und Grafikzeit und wählt danach die Qualitätsstufe.
## Beginnt vorsichtig, wird schöner, solange Luft ist, und geht sofort zurück, wenn Bilder fehlen.

signal gemessen

const STUFEN := [
	# Auflösung, Spiegelung (2 alles, 1 ohne Pflanzen, 0 nur Näherung), Stream-Bilder/s, wie klein bewegte Programmbilder werden, Bilder/s der Monitore.
	# Im sicheren Modus bleibt die Kantenglättung ganz aus.
	{"aufl": 1.25, "spiegel": 2, "stream": 60, "grob": 0, "schirm": 60.0, "name": "Schön"},
	{"aufl": 1.12, "spiegel": 1, "stream": 60, "grob": 0, "schirm": 60.0, "name": "Hoch"},
	{"aufl": 1.0, "spiegel": 1, "stream": 60, "grob": 0, "schirm": 60.0, "name": "Ausgewogen"},
	{"aufl": 0.92, "spiegel": 0, "stream": 60, "grob": 1, "schirm": 45.0, "name": "Schnell"},
	{"aufl": 0.82, "spiegel": 0, "stream": 45, "grob": 2, "schirm": 30.0, "name": "Sparsam"},
]
const START := 2
const FENSTER := 2.0          # Sekunden je Messung

var stufe := START
var bilder := 0.0
var grafik_ms := 0.0
var takt := 1.0 / 72.0
var _welt: Welt
var _xr: XRInterface
var _anlauf := false
var _letzte := 0
var _n := 0
var _verpasst := 0
var _gpu := 0.0
var _seit := 0.0
var _warm := 4.0
var _gut := 0
var _sperre := 0.0            # bis dahin keine höhere Stufe
var _rueckfaelle := 0
var _sichtbar := true
var _sparstufe := 0
var _traege := 0              ## so oft hintereinander kam ein Video zu langsam


func _init(welt: Welt, vr: bool) -> void:
	_welt = welt
	if vr:
		_xr = XRServer.find_interface("OpenXR")
		_anlauf = true


func _ready() -> void:
	if not _anlauf and not Waechter.sicher:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if _xr:
		_xr.connect("session_focussed", func() -> void: _aktiv(true))
		_xr.connect("session_visible", func() -> void: _aktiv(false))
	stufe = clampi(Einst.hole("stufe"), 0, STUFEN.size() - 1)
	neu_einstellen()
	Strom.geaendert.connect(func() -> void:
		if _sparstufe != Strom.stufe:
			_sparstufe = Strom.stufe
			stufe = maxi(stufe, Strom.qualitaet())
			_anwenden())


func _aktiv(an: bool) -> void:
	_sichtbar = an
	_warm = 2.0


## Erst nach sichtbaren VR-Bildern die gespeicherte Qualität einstellen.
func xr_bereit() -> void:
	if not _anlauf or Waechter.sicher:
		return
	_anlauf = false
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	stufe = clampi(Einst.hole("stufe"), 0, STUFEN.size() - 1)
	neu_einstellen()


## Nach Änderungen in den Einstellungen
func neu_einstellen() -> void:
	var w: int = Einst.hole("leistung")
	if w > 0:
		stufe = [0, 0, 2, 3][w]
	_anwenden()


func _anwenden() -> void:
	if Waechter.sicher or _anlauf:
		stufe = STUFEN.size() - 1
	var s: Dictionary = STUFEN[stufe]
	var v := get_viewport()
	if Waechter.sicher:
		v.msaa_3d = Viewport.MSAA_DISABLED
	else:
		v.msaa_3d = Viewport.MSAA_2X if _anlauf else Viewport.MSAA_4X
	v.mesh_lod_threshold = [1.0, 1.0, 1.0, 2.5, 5.0][stufe]      # feine Formen in der Ferne eher vereinfachen
	_welt.spiegelung(s.spiegel if Einst.hole("boden_spiegel") else 0)
	Fenster.hoechstens(s.stream, s.grob)
	Schirm.grenze = minf(s.schirm, Strom.STUFEN[Strom.stufe].schirm)
	var regeln := _xr != null and not _anlauf and not Waechter.sicher
	v.vrs_mode = Viewport.VRS_XR if regeln and Einst.hole("randschaerfe") else Viewport.VRS_DISABLED
	if regeln:
		# Das OpenXR-Renderziel ist nach der Initialisierung fest. Nur die interne
		# 3D-Auflösung des Viewports anpassen.
		v.scaling_3d_scale = s.aufl
		var raten: Array = _xr.call("get_available_display_refresh_rates")
		if raten:
			raten.sort()
			var ziel: float = raten[-1] if not raten.has(90.0) else 90.0
			if stufe >= STUFEN.size() - 1 or Strom.sparen():
				for r: float in raten:
					if r >= 72.0:
						ziel = r
						break
			if not is_equal_approx(_xr.call("get_display_refresh_rate"), ziel):
				_xr.call("set_display_refresh_rate", ziel)
	_warm = 1.5
	_zurueck()


func _zurueck() -> void:
	_n = 0
	_verpasst = 0
	_gpu = 0
	_seit = 0


func _process(_dt: float) -> void:
	if Waechter.sicher or _anlauf:
		return
	var jetzt := Time.get_ticks_usec()
	var d := (jetzt - _letzte) / 1e6
	_letzte = jetzt
	if d > 0.5 or not _sichtbar:
		return
	if _warm > 0:
		_warm -= d
		return
	_n += 1
	_seit += d
	if d > takt * 1.5:
		_verpasst += 1
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if _seit >= FENSTER:
		_auswerten()
		_zurueck()


func _auswerten() -> void:
	bilder = _n / _seit
	grafik_ms = _gpu / _n
	var hz := 0.0
	if _xr:
		hz = _xr.call("get_display_refresh_rate")
	else:
		hz = minf(DisplayServer.screen_get_refresh_rate(), 60.0)
	takt = 1.0 / (hz if hz > 30.0 else 72.0)
	gemessen.emit()
	if int(Einst.hole("leistung")) > 0:
		return
	# Ein Browser teilt sich die Grafik mit dem Büro. Läuft ein Video, bleibt ihm deshalb Luft, und kommt es trotzdem zu langsam,
	# wird zuerst das Büro einfacher.
	var last := grafik_ms / 1000.0 / takt
	var v := Fenster.video()
	_traege = _traege + 1 if v and v.bilder_pro_s < 23.0 else 0
	if v:
		last *= 1.35
	var n := entscheiden(stufe, float(_verpasst) / _n, 1.0 if _traege >= 3 else last, Time.get_ticks_msec() / 1000.0)
	if _traege >= 3:
		_traege = 0
	if Strom.sparen():                      # beim Sparen nicht schöner werden, und bei wenig Akku nicht über seine Grenze
		n = maxi(n, maxi(stufe, Strom.qualitaet()))
	if n != stufe:
		stufe = n
		Einst.setze("stufe", n)
		_anwenden()


## Reine Entscheidung, damit sie sich prüfen lässt.
## fehlt: Anteil verpasster Bilder, last: Grafikzeit im Verhältnis zur Zeit je Bild (0 = unbekannt)
func entscheiden(jetzige: int, fehlt: float, last: float, zeit: float) -> int:
	if fehlt > 0.05 or last > 0.92:
		_gut = 0
		_rueckfaelle += 1
		_sperre = zeit + 30.0 * pow(2, mini(_rueckfaelle, 5))
		return mini(jetzige + 1, STUFEN.size() - 1)
	if fehlt > 0.01:
		_gut = 0
		return jetzige
	_gut += 1
	var genug := 3 if last > 0.0 else 8
	if _gut >= genug and zeit > _sperre and last < 0.55 and jetzige > 0:
		_gut = 0
		return jetzige - 1
	return jetzige


func text() -> String:
	return "%d Bilder/s  ·  Grafik %s ms  ·  Stufe „%s“" % [roundi(bilder), ("%.1f" % grafik_ms).replace(".", ","), STUFEN[stufe].name]
