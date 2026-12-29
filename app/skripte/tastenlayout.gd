class_name Tastenlayout
extends RefCounted
## Tastaturbelegungen für die echte Tastatur auf dem Tisch und die schwebende. Einst-Schlüssel: "tastatur_layout".
##
## reihen(id)    sechs Reihen, von oben nach unten, je 16 Einheiten breit (75-%-Tastatur mit F-Reihe und Randspalte)
## kompakt(id)   fünf Reihen ohne F-Reihe und Randspalte, je 15 Einheiten, Enter einreihig: für die schwebende Tastatur
## Jede Taste ist ein Dictionary:
##   normal, umschalt, altgr  Zeichen der drei Ebenen, "" wenn leer
##   keycode, physisch        logischer Code (für InputEventKey.keycode) und Code der Stelle auf einer US-Tastatur
##   breite                   in Tasteneinheiten (1 = 19,05 mm)
##   name                     Beschriftung von Sondertasten, sonst ""
##   halten                   true bei Umschalt, Strg, Alt, AltGr, Feststell und Super: bleiben nach dem Antippen haften
##   tot                      Zeichen dieser Taste, die auf das nächste warten (´ + e = é)
##   hoch, fuss               nur beim großen Enter: 2 Reihen hoch, unten nur fuss breit; darunter steht in der nächsten Reihe eine Lücke {"luecke": true, "breite"}

const NAMEN := {"de": "Deutsch", "us": "US", "uk": "UK", "fr": "Français", "ch": "Schweiz"}
## Zeichen je Taste: normal, umschalt, altgr. Ein einzelner Buchstabe bekommt seinen Großbuchstaben von selbst.
const ZEICHEN := {
	"de": ["^° 1! 2\"² 3§³ 4$ 5% 6& 7/{ 8([ 9)] 0=} ß?\\ ´`", "qQ@ w eE€ r t z u i o p ü +*~", "a s d f g h j k l ö ä #'", "<>| y x c v b n mMµ ,; .: -_"],
	"us": ["`~ 1! 2@ 3# 4$ 5% 6^ 7& 8* 9( 0) -_ =+", "q w e r t y u i o p [{ ]} \\|", "a s d f g h j k l ;: '\"", "z x c v b n m ,< .> /?"],
	"uk": ["`¬¦ 1! 2\" 3£ 4$€ 5% 6^ 7& 8* 9( 0) -_ =+", "q w eEé r t y uUú iIí oOó p [{ ]}", "aAá s d f g h j k l ;: '@ #~", "\\| z x c v b n m ,< .> /?"],
	"fr": ["² &1 é2~ \"3# '4{ (5[ -6| è7` _8\\ ç9^ à0@ )°] =+}", "a z eE€ r t y u i o p ^¨ $£¤", "q s d f g h j k l m ù% *µ", "<> w x c v b n ,? ;. :/ !§"],
	"ch": ["§° 1+¦ 2\"@ 3*# 4ç° 5%§ 6&¬ 7/| 8(¢ 9) 0= '?´ ^`~", "q w eE€ r t z u i o p üè[ ¨!]", "a s d f g h j k l öé äà{ $£}", "<>\\ y x c v b n m ,; .: -_"],
}
const TOTE := {"de": "^´`", "us": "", "uk": "", "fr": "^¨", "ch": "´^`~¨"}
const VERBINDEN := {
	"^": "aâeêiîoôuûAÂEÊIÎOÔUÛcĉgĝsŝ", "´": "aáeéiíoóuúyýcćnńsśzźAÁEÉIÍOÓUÚYÝCĆNŃSŚZŹ", "`": "aàeèiìoòuùAÀEÈIÌOÒUÙ",
	"~": "aãnñoõAÃNÑOÕ", "¨": "aäeëiïoöuüyÿAÄEËIÏOÖUÜ",
}
const STELLEN: Array = [
	[KEY_QUOTELEFT, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL],
	[KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH],
	[KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_BACKSLASH],
	[KEY_SECTION, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD, KEY_SLASH],
]
const WORTE := {
	"de": ["Esc", "Druck", "Entf", "Pos1", "Bild↑", "Bild↓", "Ende", "Tab", "Feststell", "Umschalt", "Strg", "Super", "Alt", "Alt Gr", "Menü", "Enter", "Rück"],
	"us": ["Esc", "PrtSc", "Del", "Home", "PgUp", "PgDn", "End", "Tab", "Caps", "Shift", "Ctrl", "Super", "Alt", "Alt", "Menu", "Enter", "Back"],
	"fr": ["Échap", "Impr", "Suppr", "Début", "Pg↑", "Pg↓", "Fin", "Tab", "Verr", "Maj", "Ctrl", "Super", "Alt", "Alt Gr", "Menu", "Entrée", "Retour"],
}
static var _fertig := {}


static func aktuell() -> String:
	var id: String = Einst.hole("tastatur_layout")
	return id if ZEICHEN.has(id) else "de"


## Gibt es links neben Y/Z eine Zusatztaste und ein großes Enter?
static func iso(id: String) -> bool:
	return id != "us"


static func _wort(id: String, nr: int) -> String:
	return (WORTE.get({"uk": "us", "ch": "de"}.get(id, id)) as Array)[nr]


static func _sonder(name_: String, code: Key, breite: float, halten := false) -> Dictionary:
	return {"normal": "", "umschalt": "", "altgr": "", "keycode": code, "physisch": code, "breite": breite, "name": name_, "halten": halten, "tot": ""}


static func _zeichenreihe(id: String, nr: int) -> Array:
	var l := []
	var worte: PackedStringArray = (ZEICHEN[id][nr] as String).split(" ")
	var tote: String = TOTE[id]
	for i in worte.size():
		var w := worte[i]
		var gross := w.substr(1, 1) if w.length() > 1 else (w.to_upper() if w.to_upper() != w else "")
		var stelle: Key = STELLEN[nr][i + (1 if nr == 3 and not iso(id) else 0)]
		var tot := ""
		for z in [w.left(1), gross, w.substr(2, 1)]:
			if z and z in tote and not (id == "fr" and nr == 0):
				tot += z
		l.append({"normal": w.left(1), "umschalt": gross, "altgr": w.substr(2, 1), "keycode": w.left(1).to_upper().unicode_at(0) as Key, "physisch": stelle, "breite": 1.0, "name": "", "halten": false, "tot": tot})
	return l


static func reihen(id: String) -> Array:
	if _fertig.has(id):
		return _fertig[id]
	var w := func(nr: int) -> String: return _wort(id, nr)
	var f := [_sonder(w.call(0), KEY_ESCAPE, 1.0)]
	for i in 12:
		f.append(_sonder("F%d" % (i + 1), (KEY_F1 + i) as Key, 1.0))
	f.append_array([_sonder(w.call(1), KEY_PRINT, 1.0), _sonder(w.call(2), KEY_DELETE, 1.0), _sonder(w.call(3), KEY_HOME, 1.0)])
	var r1 := _zeichenreihe(id, 0) + [_sonder(w.call(16), KEY_BACKSPACE, 2.0), _sonder(w.call(4), KEY_PAGEUP, 1.0)]
	var r2 := [_sonder(w.call(7), KEY_TAB, 1.5)] + _zeichenreihe(id, 1)
	var r3 := [_sonder(w.call(8), KEY_CAPSLOCK, 1.75, true)] + _zeichenreihe(id, 2)
	var enter := _sonder(w.call(15), KEY_ENTER, 1.5)
	if iso(id):
		enter.hoch = 2
		enter.fuss = 1.25
		r2.append(enter)
		r3.append({"luecke": true, "breite": 1.25})
	else:
		(r2[-1] as Dictionary).breite = 1.5
		enter.breite = 2.25
		r3.append(enter)
	r2.append(_sonder(w.call(5), KEY_PAGEDOWN, 1.0))
	r3.append(_sonder(w.call(6), KEY_END, 1.0))
	var r4 := [_sonder(w.call(9), KEY_SHIFT, 1.25 if iso(id) else 2.25, true)] + _zeichenreihe(id, 3) + [_sonder(w.call(9), KEY_SHIFT, 1.75, true), _sonder("↑", KEY_UP, 1.0), _sonder("Fn", KEY_NONE, 1.0)]
	var r5 := [_sonder(w.call(10), KEY_CTRL, 1.25, true), _sonder(w.call(11), KEY_META, 1.25, true), _sonder(w.call(12), KEY_ALT, 1.25, true), _leer(6.25), _altgr(id),
		_sonder(w.call(14), KEY_MENU, 1.0), _sonder(w.call(10), KEY_CTRL, 1.0, true), _sonder("←", KEY_LEFT, 1.0), _sonder("↓", KEY_DOWN, 1.0), _sonder("→", KEY_RIGHT, 1.0)]
	_fertig[id] = [f, r1, r2, r3, r4, r5]
	return _fertig[id]


static func _leer(breite: float) -> Dictionary:
	var t := _sonder("", KEY_SPACE, breite)
	t.normal = " "
	t.umschalt = " "
	return t


## AltGr hat in Godot keinen eigenen Code: keycode KEY_ALT mit location rechts, im Dictionary am Schlüssel "altgr_taste" zu erkennen
static func _altgr(id: String) -> Dictionary:
	var t := _sonder(_wort(id, 13), KEY_ALT, 1.0, true)
	t["altgr_taste"] = id != "us"
	return t


static func kompakt(id: String) -> Array:
	if _fertig.has(id + "k"):
		return _fertig[id + "k"]
	var a := []
	for i in range(1, 6):
		var r := []
		for t: Dictionary in reihen(id)[i]:
			if not t.has("luecke") and not (i < 4 and t == reihen(id)[i][-1]) and t.name != "Fn":
				r.append(t.duplicate())
		a.append(r)
	if iso(id):                         # Enter in die Buchstabenreihe, dafür rückt die letzte Taste von Reihe 2 nicht um
		var enter: Dictionary = (a[1] as Array).pop_back()
		enter.erase("hoch")
		enter.erase("fuss")
		enter.breite = 1.25
		(a[2] as Array).append(enter)
		(a[1] as Array)[-1].breite = 2.5
	var unten: Array = a[4]
	(unten[3] as Dictionary).breite = 5.25
	_fertig[id + "k"] = a
	return a


## Zeichen einer Taste bei gedrückten Sondertasten. fest = Feststelltaste (wirkt nur auf Buchstaben)
static func zeichen(t: Dictionary, umschalt: bool, altgr := false, fest := false) -> String:
	if altgr and t.altgr:
		return t.altgr
	var buchstabe: bool = (t.normal as String).to_upper() == t.umschalt and t.normal != t.umschalt
	return t.umschalt if umschalt != (fest and buchstabe) and t.umschalt else t.normal


## Setzt ein wartendes Zeichen mit dem nächsten zusammen: ("´", "e") -> "é", ("´", "x") -> "´x", ("´", " ") -> "´"
static func verbinden(tot: String, folge: String) -> String:
	if folge == " ":
		return tot
	var p: String = VERBINDEN.get(tot, "")
	for i in range(0, p.length(), 2):
		if p[i] == folge:
			return p[i + 1]
	return tot + folge


## X-Tastencodes nach der Stelle auf der Tastatur, in der Ordnung von STELLEN
const CODES := [[49, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21], [24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 51], [38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 51], [94, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61]]
static var _wege := {}


## Welche Tasten ergeben dieses Zeichen auf einem Rechner mit dieser Belegung? [[Code, umschalt, altgr], …], leer wenn es keine gibt.
## Ein gestreamter PC bekommt nur Tastenstellen und übersetzt sie selbst.
static func weg(id: String, z: String) -> Array:
	if not _wege.has(id):
		var w := {" ": [[65, false, false]], "\n": [[36, false, false]], "\t": [[23, false, false]]}
		for nr in 4:
			var r := _zeichenreihe(id, nr)
			for i in r.size():
				var c: int = CODES[nr][i + (1 if nr == 3 and not iso(id) else 0)]
				for e: Array in [["normal", false, false], ["umschalt", true, false], ["altgr", false, true]]:
					var q: String = r[i][e[0]]
					if q and not w.has(q):
						w[q] = [[c, e[1], e[2]]] + ([[65, false, false]] if q in String(r[i].tot) else [])
		for tot: String in VERBINDEN:
			if not w.has(tot) or (w[tot] as Array).size() < 2:
				continue
			var p: String = VERBINDEN[tot]
			for i in range(0, p.length(), 2):
				if w.has(p[i]) and not w.has(p[i + 1]):
					w[p[i + 1]] = [w[tot][0], w[p[i]][0]]
		_wege[id] = w
	return (_wege[id] as Dictionary).get(z, [])


## Fertiges Tastenereignis für Schirm.taste(). z = Zeichen, das dabei entsteht ("" bei Sondertasten)
static func ereignis(t: Dictionary, an: bool, z := "", umschalt := false, strg := false, alt := false, meta := false, wiederholt := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = t.keycode
	e.physical_keycode = t.physisch
	e.key_label = t.keycode
	e.unicode = z.unicode_at(0) if z and an and not strg and not alt and not meta else 0
	e.pressed = an
	e.echo = wiederholt
	e.shift_pressed = umschalt
	e.ctrl_pressed = strg
	e.alt_pressed = alt
	e.meta_pressed = meta
	if t.get("altgr_taste", false):
		e.location = KEY_LOCATION_RIGHT
	return e
