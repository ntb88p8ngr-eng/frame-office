class_name Wetterdienst
extends RefCounted
## Wetterdaten von Open-Meteo (frei nutzbar, ohne Schlüssel).

static var suche := "https://geocoding-api.open-meteo.com"
static var vorhersage := "https://api.open-meteo.com"


static func _holen(knoten: Node, url: String) -> Variant:
	var h := HTTPRequest.new()
	h.timeout = 12
	knoten.add_child(h)
	if h.request(url, ["User-Agent: frame-office"]) != OK:
		h.queue_free()
		return null
	var a: Array = await h.request_completed
	h.queue_free()
	if a[0] != HTTPRequest.RESULT_SUCCESS or a[1] != 200:
		return null
	return JSON.parse_string((a[3] as PackedByteArray).get_string_from_utf8())


static func suchen(knoten: Node, name_: String) -> Array:
	var d: Variant = await _holen(knoten, suche + "/v1/search?count=6&language=de&format=json&name=" + name_.uri_encode())
	return d.get("results", []) if d is Dictionary else []


static func laden(knoten: Node, o: Dictionary) -> Dictionary:
	var d: Variant = await _holen(knoten, vorhersage + "/v1/forecast?latitude=%.4f&longitude=%.4f" % [o.lat, o.lon]
		+ "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
		+ "&hourly=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"
		+ "&timezone=auto&forecast_days=7")
	return d if d is Dictionary and d.has("current") and d.has("daily") else {}


static func wort(c: int) -> String:
	if c == 0: return "Klar"
	if c <= 2: return "Leicht bewölkt"
	if c == 3: return "Bedeckt"
	if c <= 48: return "Nebel"
	if c <= 57: return "Nieselregen"
	if c <= 67: return "Regen"
	if c <= 77: return "Schnee"
	if c <= 82: return "Regenschauer"
	if c <= 86: return "Schneeschauer"
	return "Gewitter"
