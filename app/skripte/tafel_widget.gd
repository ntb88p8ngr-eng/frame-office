class_name TafelWidget
extends PanelContainer
## Ein Feld auf den Wandschirmen. Baut sich nur neu, wenn sich seine Daten wirklich geändert haben.

## b und h in Rasterfeldern (12 x 6): übliche und kleinste Größe
const ARTEN := {
	"bilder": {"name": "Bilder der Agents", "b": 6, "h": 4, "min": Vector2i(3, 2)},
	"aufgaben": {"name": "Aufgaben", "b": 5, "h": 3, "min": Vector2i(3, 2)},
	"fragen": {"name": "Offene Fragen", "b": 5, "h": 3, "min": Vector2i(4, 3)},
	"ziel": {"name": "Ziel und Fortschritt", "b": 6, "h": 3, "min": Vector2i(3, 2)},
	"team": {"name": "Team", "b": 5, "h": 3, "min": Vector2i(3, 2)},
	"kosten": {"name": "Kosten heute", "b": 3, "h": 2, "min": Vector2i(2, 2)},
	"verlauf": {"name": "Verlauf", "b": 5, "h": 2, "min": Vector2i(3, 2)},
	"uhr": {"name": "Uhr und Datum", "b": 3, "h": 2, "min": Vector2i(2, 1)},
	"wetter": {"name": "Wetter", "b": 3, "h": 2, "min": Vector2i(2, 2)},
	"bildrate": {"name": "Bildrate", "b": 3, "h": 1, "min": Vector2i(2, 1)},
}
const WETTER_ALT := 1200.0

static var _wetter := {}
static var _wetter_zeit := -99999.0
static var _wetter_laeuft := false

var art := ""
var raum := ""
var _stand := ""
var _inhalt: VBoxContainer
var _nr := 0                       ## Bild in der Diaschau
var _bild: BildFeld
var _unter: Label
var _takt: Timer


func _init(art_: String, raum_: String) -> void:
	art = art_
	raum = raum_
	add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.065), 30, 10 if art_ == "bilder" else 24))
	clip_contents = true


func _ready() -> void:
	_inhalt = UI.spalte(12)
	add_child(_inhalt)
	match art:
		"bilder":
			_diaschau()
		"uhr", "wetter", "bildrate":
			_uhr(1.0 if art == "uhr" else 60.0 if art == "wetter" else 3.0, auffrischen)
	auffrischen()


func _uhr(s: float, tun: Callable) -> void:
	_takt = Timer.new()
	_takt.wait_time = s
	_takt.autostart = true
	_takt.timeout.connect(tun)
	add_child(_takt)


func _leute() -> Array[Mitarbeiter]:
	return Team.im_raum(raum) if raum in ["team_west", "team_ost"] else Team.alle()


## true, wenn sich etwas geändert hat und neu gebaut werden muss
func _anders(daten: Variant) -> bool:
	var s := JSON.stringify([daten, size.round()])
	if s == _stand:
		return false
	_stand = s
	UI.leeren(_inhalt)
	TeamUI.neu_zeichnen(self)
	return true


func _titel(t: String, rechts := "") -> void:
	var z := UI.zeile(12)
	z.add_child(UI.dehnen(TeamUI.ueberschrift(t, 25)))
	if rechts:
		z.add_child(TeamUI.ueberschrift(rechts, 25))
	_inhalt.add_child(z)


func _leer(t: String) -> void:
	var l := TeamUI.absatz(t, 27, 440, UI.LEISE)
	l.size_flags_vertical = SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inhalt.add_child(l)


func _passt(hoehe: float) -> int:
	return maxi(1, floori((size.y - 48.0 - 46.0) / hoehe))


func auffrischen() -> void:
	if not is_inside_tree() or size.x < 10:
		return
	match art:
		"bilder": _bilder()
		"aufgaben": _aufgaben()
		"fragen": _fragen()
		"ziel": _ziel()
		"team": _team()
		"kosten": _kosten()
		"verlauf": _verlauf()
		"uhr": _zeit()
		"wetter": _wetter_zeigen()
		"bildrate": _rate()


# ------------------------------------------------------------------ Bilder
func _diaschau() -> void:
	_bild = BildFeld.new(1280)
	_bild.set_anchors_preset(PRESET_FULL_RECT)
	_bild.size_flags_vertical = SIZE_EXPAND_FILL
	_inhalt.add_child(_bild)
	_inhalt.add_theme_constant_override("separation", 0)
	var fuss := PanelContainer.new()
	fuss.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.0), 0, 10))
	_unter = TeamUI.einzeiler("", 25, 540)
	fuss.add_child(_unter)
	_inhalt.add_child(fuss)
	mouse_filter = MOUSE_FILTER_STOP
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_nr += 1 if e.position.x > size.x / 2 else -1
			_takt.start()
			_bilder())
	_uhr(7.0, func() -> void:
		_nr += 1
		_bilder())


## Vom neuesten Bild jeder Person reihum rückwärts, höchstens zwölf
func bildliste() -> Array:
	var l := []
	for i in range(1, 7):
		for m in _leute():
			if m.bilder.size() >= i and l.size() < 12:
				l.append([m, m.bilder[-i]])
	if l.is_empty() and raum not in ["team_west", "team_ost"]:
		for p in Projekt.bilder(Team.projekt).slice(-8) if Team.projekt else []:
			l.append([null, p])
	return l


func springe_zu(pfad: String) -> void:
	var l := bildliste()
	for i in l.size():
		if l[i][1] == pfad:
			_nr = i
			_takt.start()
	_bilder()


func _bilder() -> void:
	var l := bildliste()
	if l.is_empty():
		_bild.zeige("")
		_unter.text = "Noch keine Bilder. Sobald jemand eins macht, hängt es hier."
		return
	_nr = posmod(_nr, l.size())
	var m: Mitarbeiter = l[_nr][0]
	_bild.zeige(l[_nr][1])
	_unter.text = "%s   %s   (%d von %d)" % ["%s, %s" % [m.name, m.rolle] if m else Team.projekt.get("name", ""), TeamUI.uhrzeit(FileAccess.get_modified_time(l[_nr][1])), _nr + 1, l.size()]


# ------------------------------------------------------------------ Listen
func _aufgaben() -> void:
	var l := _leute().filter(func(m: Mitarbeiter) -> bool: return m.aufgabe != "" and not m.ist_leiter())
	l.sort_custom(func(a: Mitarbeiter, b: Mitarbeiter) -> bool: return a.beschaeftigt() and not b.beschaeftigt())
	if not _anders(l.map(func(m: Mitarbeiter) -> Array: return [m.id, m.zustand, m.aufgabe, m.taetigkeit, m.fortschritt])):
		return
	_titel("Aufgaben")
	if l.is_empty():
		_leer("Hier ist gerade nichts zu tun.")
	for m: Mitarbeiter in l.slice(0, _passt(94)):
		var z := UI.zeile(16)
		z.add_child(TeamUI.gesicht(m.farbe, m.name, 58))
		var v := UI.spalte(3)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		z.add_child(v)
		var o := UI.zeile(12)
		o.add_child(TeamUI.einzeiler(m.aufgabe, 27, 600))
		o.add_child(TeamUI.zustand(m, 21))
		v.add_child(o)
		v.add_child(TeamUI.einzeiler(m.taetigkeit, 24, 440, UI.LEISE))
		if m.fortschritt >= 0:
			v.add_child(TeamUI.balken(m.fortschritt, TeamUI.ZUSTANDSFARBEN.get(m.zustand, UI.AKZENT), 10))
		_inhalt.add_child(z)


func _team() -> void:
	var l := _leute()
	if not _anders(l.map(func(m: Mitarbeiter) -> Array: return [m.id, m.zustand, m.taetigkeit, m.programm])):
		return
	_titel(Mitarbeiter.RAEUME.get(raum, "Team") if raum != "leiter" else "Team", "%d von %d Plätzen" % [Team.leute.size(), Team.PLAETZE] if raum not in ["team_west", "team_ost"] else "")
	if l.is_empty():
		_leer("Noch niemand eingestellt.")
	var platz := _passt(82)
	for m in l.slice(0, platz):
		var z := UI.zeile(16)
		z.add_child(TeamUI.gesicht(m.farbe, m.name, 54))
		var v := UI.spalte(0)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		var o := UI.zeile(10)
		o.add_child(UI.text(m.name, 27, 660))
		o.add_child(TeamUI.programm(m, 18))
		v.add_child(o)
		v.add_child(TeamUI.einzeiler(m.taetigkeit if m.taetigkeit else m.rolle, 23, 440, UI.LEISE))
		z.add_child(v)
		z.add_child(TeamUI.zustand(m, 21))
		_inhalt.add_child(z)
	if l.size() > platz:
		_inhalt.add_child(TeamUI.einzeiler("und %d weitere" % (l.size() - platz), 22, 500, UI.LEISE))


func _fragen() -> void:
	var l := Team.fragende()
	if raum in ["team_west", "team_ost"]:
		l = l.filter(func(m: Mitarbeiter) -> bool: return m.raum() == raum)
	if not _anders(l.map(func(m: Mitarbeiter) -> Array: return [m.id, m.frage.text, m.frage.seit])):
		return
	add_theme_stylebox_override("panel", UI.box(Color(1.0, 0.76, 0.25, 0.13) if l else Color(1, 1, 1, 0.065), 30, 24))
	_titel("Offene Fragen", "" if l.size() < 2 else "%d warten" % l.size())
	if l.is_empty():
		_leer("Niemand braucht dich gerade.")
		return
	var m: Mitarbeiter = l[0]
	var z := UI.zeile(14)
	z.add_child(TeamUI.gesicht(m.farbe, m.name, 44))
	z.add_child(TeamUI.einzeiler("%s, %s" % [m.name, m.rolle], 25, 600))
	z.add_child(UI.text("seit " + TeamUI.uhrzeit(int(m.frage.seit)), 23, 460, UI.LEISE))
	_inhalt.add_child(z)
	var v := VBoxContainer.new()
	v.add_child(FrageFeld.new(m, 26 if size.x > 650 else 23))
	_inhalt.add_child(UI.rolle(v))


func _verlauf() -> void:
	var l := []
	for m in _leute():
		for e: Dictionary in m.protokoll.slice(-12):
			if e.art not in ["ausgabe"]:
				l.append([int(e.zeit), m.name, e.art, String(e.text).replace("\n", " ").replace("**", "").replace("`", "").left(160), m.farbe])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	l = l.slice(0, _passt(47))
	if not _anders(l.map(func(e: Array) -> Array: return e.slice(0, 4))):
		return
	_titel("Verlauf")
	if l.is_empty():
		_leer("Noch nichts passiert.")
	for e: Array in l:
		var z := UI.zeile(14)
		z.add_child(UI.text(TeamUI.uhrzeit(e[0]), 23, 460, UI.LEISE))
		z.add_child(UI.text(e[1], 24, 660, (e[4] as Color).lerp(Color.WHITE, 0.25)))
		z.add_child(TeamUI.einzeiler(e[3], 24, 440, Color.html(TeamUI.ARTFARBEN.get(e[2], "#ffffff"))))
		_inhalt.add_child(z)


func _ziel() -> void:
	if not _anders([Team.ziel, Team.ziel_stand, Team.plan, Team.projekt.get("name", "")]):
		return
	_titel("Ziel", {"laeuft": "läuft", "pause": "angehalten", "fertig": "erreicht"}.get(Team.ziel_stand, ""))
	if Team.ziel.is_empty():
		_leer("Noch kein Ziel. Gib dem Büroleiter eins, zum Beispiel an der Zieltafel.")
		return
	_inhalt.add_child(TeamUI.absatz(Team.ziel, 30, 640, UI.TEXT, 2))
	var z := UI.zeile(16)
	z.add_child(TeamUI.balken(Team.ziel_fortschritt(), UI.GRUEN if Team.ziel_stand == "fertig" else UI.AKZENT, 18))
	z.add_child(UI.text("%d %%" % roundi(Team.ziel_fortschritt() * 100), 26, 640))
	_inhalt.add_child(z)
	var offen := Team.plan.filter(func(s: Dictionary) -> bool: return s.stand != "fertig")
	for s: Dictionary in offen.slice(0, maxi(0, floori((size.y - 48 - 46 - 130) / 50))):
		_inhalt.add_child(TeamUI.planzeile(s, 25, 1))


func _kosten() -> void:
	var tage := []
	var jetzt := int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().bias) * 60
	for i in range(6, -1, -1):
		var s := Time.get_date_string_from_unix_time(jetzt - i * 86400)
		tage.append([s, float(Team.verbrauch.get(s, {}).get("usd", 0.0))])
	var h: Dictionary = Team.verbrauch.get(Team.heute(), {"usd": 0.0, "tokens": 0})
	if not _anders([tage, h, Team.ziel_kosten, Team.budget_ziel(), Team.ziel_stand]):
		return
	_titel("Heute")
	_inhalt.add_child(UI.text(TeamUI.geld(h.usd), 54 if size.x > 400 else 44, 640))
	_inhalt.add_child(TeamUI.einzeiler(TeamUI.zahl(int(h.tokens)) + " Tokens", 24, 480, UI.LEISE))
	if Team.ziel_stand in ["laeuft", "pause"] and size.y > 250:
		var a := Team.ziel_kosten / maxf(Team.budget_ziel(), 0.01)
		_inhalt.add_child(TeamUI.balken(a, UI.ROT if a > 0.9 else UI.AKZENT, 12))
		_inhalt.add_child(TeamUI.einzeiler("Ziel: %s von %s" % [TeamUI.geld(Team.ziel_kosten), TeamUI.geld(Team.budget_ziel())], 22, 480, UI.LEISE))
	if size.y > 440:
		_wochenbalken(tage)


func _wochenbalken(tage: Array) -> void:
	var c := Control.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var hoch := 0.01
		for t: Array in tage:
			hoch = maxf(hoch, t[1])
		var b := c.size.x / tage.size()
		for i in tage.size():
			var y: float = maxf(4.0, (c.size.y - 40.0) * float(tage[i][1]) / hoch)
			c.draw_style_box(UI.box(UI.AKZENT if i == tage.size() - 1 else Color(1, 1, 1, 0.28), 6), Rect2(i * b + b * 0.2, c.size.y - 34 - y, b * 0.6, y))
			c.draw_string(UI.schrift(500), Vector2(i * b, c.size.y - 6), String(tage[i][0]).get_slice("-", 2) + ".", HORIZONTAL_ALIGNMENT_CENTER, b, 20, UI.LEISE))
	_inhalt.add_child(c)


# ------------------------------------------------------------------ Uhr, Wetter, Bildrate
func _zeit() -> void:
	var t := Time.get_datetime_dict_from_system()
	if not _anders([t.minute, t.hour, t.day]):
		return
	_inhalt.alignment = BoxContainer.ALIGNMENT_CENTER
	var tag: String = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"][t.weekday]
	if size.y < 220:                # flaches Feld: Uhrzeit und Datum nebeneinander
		var z := UI.zeile(22)
		z.alignment = BoxContainer.ALIGNMENT_CENTER
		z.add_child(UI.text("%02d:%02d" % [t.hour, t.minute], 58, 340))
		if size.x > 420:
			z.add_child(UI.text("%s,\n%d. %s" % [tag, t.day, ChefOS.MONATE[int(t.month) - 1]], 24, 520, UI.LEISE))
		_inhalt.add_child(z)
		return
	var g := clampf(minf(size.y * 0.5, size.x * 0.30), 50, 190)
	var u := UI.text("%02d:%02d" % [t.hour, t.minute], int(g), 300)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inhalt.add_child(u)
	var d := TeamUI.einzeiler("%s, %d. %s" % [tag, t.day, ChefOS.MONATE[int(t.month) - 1]], int(clampf(g * 0.24, 22, 38)), 520, UI.LEISE)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inhalt.add_child(d)


func _wetter_zeigen() -> void:
	var o: Dictionary = Einst.hole("wetter_ort")
	if o and not _wetter_laeuft and (Time.get_ticks_msec() / 1000.0 - _wetter_zeit > WETTER_ALT or _wetter.get("ort", "") != o.get("name", "")):
		_wetter_laeuft = true
		var d := await Wetterdienst.laden(self, o)
		_wetter_laeuft = false
		_wetter_zeit = Time.get_ticks_msec() / 1000.0
		if d:
			_wetter = {"ort": o.name, "d": d}
		if not is_inside_tree():
			return
	if not _anders([_wetter.get("ort", ""), o.is_empty(), _wetter.get("d", {}).get("current", {})]):
		return
	_titel(String(o.get("name", "Wetter")))
	if o.is_empty():
		_leer("Wähl am Chef-PC in der Wetter-App einen Ort.")
		return
	if not _wetter.has("d"):
		_leer("Kein Wetter verfügbar.")
		return
	var j: Dictionary = _wetter.d.current
	var z := UI.zeile(10)
	z.add_child(UI.dehnen(UI.text("%d°" % roundi(j.temperature_2m), 84, 300)))
	var s := Wettersymbol.new(int(j.weather_code), int(j.is_day) == 1)
	s.custom_minimum_size = Vector2(100, 100)
	z.add_child(s)
	_inhalt.add_child(z)
	_inhalt.add_child(TeamUI.einzeiler("%s, %d° bis %d°" % [Wetterdienst.wort(int(j.weather_code)), roundi(_wetter.d.daily.temperature_2m_min[0]), roundi(_wetter.d.daily.temperature_2m_max[0])], 25, 500, UI.LEISE))
	if size.y > 440:
		_inhalt.add_child(UI.trenner())
		for i in range(1, mini(5, _wetter.d.daily.time.size())):
			var t := UI.zeile(12)
			t.add_child(UI.dehnen(UI.text(TafelWidget._wochentag(_wetter.d.daily.time[i]), 24, 520)))
			t.add_child(UI.text("%d° bis %d°" % [roundi(_wetter.d.daily.temperature_2m_min[i]), roundi(_wetter.d.daily.temperature_2m_max[i])], 24, 480, UI.LEISE))
			_inhalt.add_child(t)


static func _wochentag(d: String) -> String:
	return ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"][Time.get_datetime_dict_from_datetime_string(d, true).weekday]


func _rate() -> void:
	var h := get_tree().current_scene
	var l: Variant = h.get("leistung") if h else null
	var b := int(l.bilder) if l is Leistung else roundi(Engine.get_frames_per_second())
	if not _anders([b, l.stufe if l is Leistung else 0]):
		return
	_inhalt.alignment = BoxContainer.ALIGNMENT_CENTER
	_inhalt.add_child(TeamUI.einzeiler("%d Bilder/s" % b, 38, 640))
	if l is Leistung and size.y > 120:
		_inhalt.add_child(TeamUI.einzeiler("Stufe „%s“, Grafik %s ms" % [Leistung.STUFEN[l.stufe].name, ("%.1f" % l.grafik_ms).replace(".", ",")], 23, 480, UI.LEISE))
