extends Node
## Offene Fenster der Brille und die Bildrate aller Spiegelungen. Autoload "Fenster".

var blick := Callable()             ## (Fensterspiegel) -> bool: schaut man gerade in seine Richtung?
var winkel := Callable()            ## (Fensterspiegel) -> float: Grad zwischen Blick und Bildfläche
var _vorn: Fensterspiegel           ## das Fenster, das man gerade ansieht: bekommt immer die volle Rate
var _grenze := 60
var _grob := 0
var _naechste := 0.0
var _aktive: Array[Fensterspiegel] = []


func _ready() -> void:
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "bildrate":
			_verteilen())


func helfer() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("fenster")
	if FileAccess.file_exists(p):
		return p
	return ProjectSettings.globalize_path("res://").path_join("../helfer/build/fenster").simplify_path()


func verfuegbar() -> bool:
	return FileAccess.file_exists(helfer())


## Fragt die offenen Fenster ab, ohne die Darstellung anzuhalten.
func liste(auch_kleine := false, display := "", stand := {}) -> Array[Dictionary]:
	var befehl := PackedStringArray(["timeout", "3", helfer(), "alles" if auch_kleine else "liste"])
	if display:
		befehl.append(display)
	var roh := await Shell.warte(befehl)
	stand["ok"] = roh.code == 0
	return auswerten(roh.text)


static func auswerten(text: String) -> Array[Dictionary]:
	var erg: Array[Dictionary] = []
	for z in text.split("\n", false):
		var t := z.split("\t")
		if t.size() < 6 or t[4] == "Frame Office" or t[5] == "Frame Office":
			continue
		erg.append({"display": t[0], "id": t[1], "breite": int(t[2]), "hoehe": int(t[3]), "klasse": t[4], "titel": t[5] if t[5] else t[4],
			"xpid": int(t[6]) if t.size() > 6 else 0, "sid": int(t[7]) if t.size() > 7 else 0,
			"eltern": t[8] if t.size() > 8 and t[8] != "0x0" else "", "dialog": t.size() > 9 and t[9] == "1", "menue": t.size() > 10 and t[10] == "1"})
	return erg


static func schluessel(f: Dictionary) -> String:
	return f.display + "/" + f.id if f else ""


## Ein Dialog wird vom Spiegel des Hauptfensters mitverfolgt, auch wenn er wieder zugeht.
## Nur der Dialog selbst ist da (z. B. beim ersten Browserstart): dann diesen nehmen.
static func hauptfenster(liste_: Array[Dictionary]) -> Dictionary:
	var bestes := {}
	for f in liste_:
		if f.get("menue", false):
			continue
		if bestes:
			if f.get("dialog", false) != bestes.get("dialog", false):
				if f.get("dialog", false):
					continue
			elif f.breite * f.hoehe <= bestes.breite * bestes.hoehe:
				continue
		bestes = f
	return bestes


func ist_stream(e: Dictionary) -> bool:
	var app: Dictionary = e.get("app", {})
	var klasse := String(e.get("klasse", "")).to_lower()
	# Ein Webseitentitel kann ebenfalls „Steam Link“ oder „Moonlight“ enthalten.
	if e.get("menue", false) or app.get("web") or klasse.begins_with("frameoffice-"):
		return false
	if app.get("name", "") in ["Steam Link", "Moonlight"]:
		return true
	var titel := String(e.get("titel", "")).to_lower()
	for name_: String in ["streaming_client", "steam link", "steamlink", "moonlight"]:
		if name_ in klasse or titel == name_:
			return true
	return false


## Aus der Leistungsregelung: Obergrenze und ob bewegte Bilder von vornherein kleiner übertragen werden
func hoechstens(n: int, grob := 0) -> void:
	_grenze = n
	_grob = grob
	_verteilen()


## Bilder je Sekunde für eine Spiegelung. Was man ansieht, bekommt die volle Rate und nie weniger als 30;
## Fenster im Rücken laufen langsam mit, geschlossene fast gar nicht.
func rate(s: Fensterspiegel = null) -> int:
	var wunsch := int(Einst.hole("bildrate"))
	var voll := mini(wunsch, maxi(_grenze, 30))
	if s == null or not blick.is_valid():
		return voll
	if not s.zu_sehen():
		return 2
	if not blick.call(s):
		return mini(5, voll)
	if s.get_meta("art", "") == "video":         # Videos behalten ihre volle Rate, egal was daneben läuft
		return maxi(voll, mini(wunsch, 60))
	if s == _vorn:
		return voll
	var gesehen := _aktive.filter(func(x: Fensterspiegel) -> bool: return x != s and x.zu_sehen() and blick.call(x)).size()
	return voll if gesehen == 0 else mini(voll, 30 if gesehen < 3 else 20)


## Das Video, das man gerade ansieht. Alles andere richtet sich danach.
func video() -> Fensterspiegel:
	for s in _aktive:
		if s.get_meta("art", "") == "video" and s.bilder_pro_s > 8.0 and s.zu_sehen() and (not blick.is_valid() or blick.call(s)):
			return s
	return null


## Alle Programme, die gerade gespiegelt werden
func offene() -> Array[Fensterspiegel]:
	return _aktive


func anmelden(s: Fensterspiegel) -> void:
	if s not in _aktive:
		_aktive.append(s)
	_verteilen()


func abmelden(s: Fensterspiegel) -> void:
	_aktive.erase(s)
	_verteilen()


func _verteilen() -> void:
	for s in _aktive:
		s.takt_setzen()
		s.grob_setzen(0 if s.get_meta("art", "") == "video" else _grob)


func _process(dt: float) -> void:
	_naechste -= dt
	if _naechste <= 0.0:                 # wohin man schaut, ändert sich ständig
		_naechste = 0.15
		_vorn = null
		var nah := 15.0
		for s in _aktive:
			var w: float = winkel.call(s) if winkel.is_valid() and s.zu_sehen() else INF
			if w < nah:
				nah = w
				_vorn = s
		for s in _aktive:
			s.takt_setzen()
		var v := video()
		Schirm.vorrang = _schirm_von(v) if v else Kino.schirm()


func _schirm_von(q: Fensterspiegel) -> Schirm:
	if q.get_parent() is Schirm:
		return q.get_parent()
	var h: Node = get_tree().current_scene
	for s: Schirm in (h.spieler.schirme if h and h.get("spieler") else []):
		if is_instance_valid(s) and q.gehoert_zu(s):
			return s
	return null
