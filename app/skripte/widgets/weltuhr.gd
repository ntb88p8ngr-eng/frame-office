extends WidgetBasis
## Uhrzeit in anderen Städten. Die Sommerzeit kennt das System, gefragt wird einmal je Stunde.

const ORTE := {"America/New_York": "New York", "America/Los_Angeles": "Los Angeles", "America/Sao_Paulo": "São Paulo", "Europe/London": "London", "Europe/Berlin": "Berlin", "Europe/Istanbul": "Istanbul",
	"Asia/Dubai": "Dubai", "Asia/Kolkata": "Delhi", "Asia/Shanghai": "Shanghai", "Asia/Tokyo": "Tokio", "Asia/Seoul": "Seoul", "Australia/Sydney": "Sydney"}

static var _versatz := {}              ## Ort -> Minuten zu UTC
static var _stunde := -1

var _bild := Control.new()
var _minute := -1


func bauen() -> void:
	flaeche(Color(0.05, 0.055, 0.075, 0.78), 0)
	_bild.mouse_filter = MOUSE_FILTER_IGNORE
	_bild.draw.connect(_malen)
	add_child(_bild)


func oeffnet() -> Array:
	return ["uhr"]


func takt(s: int) -> void:
	if int(s / 3600.0) != _stunde:
		_stunde = int(s / 3600.0)
		_versatz_holen()
	@warning_ignore("integer_division")
	var m := s / 60 + _versatz.size() * 100000000
	if m != _minute:
		_minute = m
		_bild.queue_redraw()


static func _versatz_holen() -> void:
	var a := await Shell.warte(["sh", "-c", "for z in %s; do echo \"$z $(TZ=$z date +%%z)\"; done" % " ".join(ORTE.keys())])
	for z in String(a.text).split("\n", false):
		var w := z.split(" ")
		if w.size() == 2 and w[1].length() == 5:
			_versatz[w[0]] = (int(w[1].substr(1, 2)) * 60 + int(w[1].substr(3, 2))) * (-1 if w[1][0] == "-" else 1)


func _malen() -> void:
	var s := _bild.size
	var orte: Array = (Einst.hole("weltuhr") as Array).filter(func(o: Variant) -> bool: return ORTE.has(o)).slice(0, 6 if gross() else 3)
	var spalten := 3
	var hier: int = Time.get_time_zone_from_system().bias
	var b := s.x / spalten
	for i in orte.size():
		var v: int = _versatz.get(orte[i], 0)
		var u := int(Time.get_unix_time_from_system())
		var t := Time.get_datetime_dict_from_unix_time(u + v * 60)
		@warning_ignore("integer_division")
		var m := Vector2(b * (i % spalten) + b / 2, 84 + (i / spalten) * 218)
		var tag: bool = t.hour >= 7 and t.hour < 20
		_bild.draw_circle(m, 54, Color(0.95, 0.95, 0.97) if tag else Color(0.16, 0.17, 0.22), true, -1, true)
		var f := Color(0.08, 0.09, 0.12) if tag else UI.TEXT
		for k in 12:
			var r := Vector2.from_angle(k * TAU / 12)
			_bild.draw_circle(m + r * 46, 1.8, Color(f, 0.6), true, -1, true)
		for z: Array in [[(t.hour % 12 + t.minute / 60.0) / 12.0, 27.0, 5.0], [t.minute / 60.0, 40.0, 3.6]]:
			_bild.draw_line(m, m + Vector2.from_angle(z[0] * TAU - PI / 2) * z[1], f, z[2], true)
		_bild.draw_circle(m, 4, UI.AKZENT, true, -1, true)
		_bild.draw_string(UI.schrift(620), m + Vector2(-b / 2, 86), ORTE[orte[i]], HORIZONTAL_ALIGNMENT_CENTER, b, 24, UI.TEXT)
		var d := (v - hier) / 60.0
		_bild.draw_string(UI.schrift(480), m + Vector2(-b / 2, 114), "%02d:%02d  %s%s h" % [t.hour, t.minute, "+" if d > 0 else "−" if d < 0 else "±", Boerse.zahl(absf(d), 0 if d == roundf(d) else 1)], HORIZONTAL_ALIGNMENT_CENTER, b, 21, UI.LEISE)
