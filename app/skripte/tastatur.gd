class_name Tastatur
extends PanelContainer
## Bildschirmtastatur (QWERTZ) des Chef-OS. Schickt echte Tastenereignisse an das Eingabefeld.

signal schliessen

const HOEHE := 416
const EBENEN := {
	"abc": ["qwertzuiopü", "asdfghjklöä", "⇧yxcvbnmß⌫"],
	"ABC": ["QWERTZUIOPÜ", "ASDFGHJKLÖÄ", "⇧YXCVBNMẞ⌫"],
	"123": ["1234567890ß", "@#€&*()'\"+=", "…-/:;!?%_⌫"],
}

var _ebene := "abc"
var _reihen: VBoxContainer
var _halten := 0.0
var _mikro: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box(Color(0.075, 0.082, 0.105, 0.98), 34, 18))
	_reihen = UI.spalte(12)
	add_child(_reihen)
	_bauen()
	Sprache.zustand.connect(func(_z: String) -> void:
		if is_instance_valid(_mikro):
			var an := Sprache.nimmt_auf() and Sprache.besitzer == self
			_mikro.add_theme_stylebox_override("normal", UI.box(Color(UI.AKZENT, 0.9) if an else Color(1, 1, 1, 0.06), 16, 18)))


func _bauen() -> void:
	UI.leeren(_reihen)
	for r: String in EBENEN[_ebene]:
		var z := UI.zeile(12)
		z.alignment = BoxContainer.ALIGNMENT_CENTER
		z.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for c in r:
			match c:
				"⇧":
					z.add_child(_sonder("shift", func() -> void: _wechseln("ABC" if _ebene == "abc" else "abc"), 150, _ebene == "ABC"))
				"⌫":
					var b := _sonder("rueck", Callable(), 150, false)
					b.button_down.connect(func() -> void:
						_taste(KEY_BACKSPACE)
						_halten = 0.4)
					b.button_up.connect(func() -> void: _halten = 0.0)
					z.add_child(b)
				_:
					z.add_child(_zeichen(c))
		_reihen.add_child(z)
	var u := UI.zeile(12)
	u.size_flags_vertical = Control.SIZE_EXPAND_FILL
	u.add_child(_text("123" if _ebene != "123" else "ABC", func() -> void: _wechseln("123" if _ebene != "123" else "abc"), 190))
	u.add_child(_zeichen(",", 110))
	var leer := _text("Leerzeichen", func() -> void: _eingeben(" "), 300)
	leer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u.add_child(leer)
	u.add_child(_zeichen(".", 110))
	_mikro = _sonder("mikro", _sprechen, 110, Sprache.nimmt_auf() and Sprache.besitzer == self)
	u.add_child(_mikro)
	u.add_child(_sonder("einfuegen", _einfuegen, 110, false))
	u.add_child(_sonder("tastatur_zu", func() -> void: schliessen.emit(), 130, false))
	u.add_child(_text("Fertig", func() -> void: _taste(KEY_ENTER), 220, true))
	_reihen.add_child(u)


## Diktieren: noch einmal tippen oder eine Pause machen beendet
func _sprechen() -> void:
	var k := get_viewport().gui_get_focus_owner()
	if not Sprache.hoert() or Zwischenablage.geheim(k):
		SchwebeTastatur.jetzt.erklaeren("" if not Sprache.hoert() else "Keys nicht diktieren: einfügen oder vom Handy senden.")
		return
	Sprache.diktieren(self, func(t: String) -> void:
		if t and is_instance_valid(k):
			Zwischenablage.diktat(k, t))


func _einfuegen() -> void:
	var k := get_viewport().gui_get_focus_owner()
	var t := await Zwischenablage.holen()
	if t.is_empty():
		SchwebeTastatur.jetzt.erklaeren("Es ist noch nichts kopiert.")
	elif is_instance_valid(k):
		Zwischenablage.ins_feld(k, t)


func _process(dt: float) -> void:
	if _halten > 0:
		_halten -= dt
		if _halten <= 0:
			_taste(KEY_BACKSPACE)
			_halten = 0.06


func _wechseln(e: String) -> void:
	_ebene = e
	_bauen.call_deferred()


func _zeichen(c: String, breite := 0) -> Button:
	var b := _text(c, func() -> void:
		_eingeben(c)
		if _ebene == "ABC":
			_wechseln("abc"), breite)
	if breite == 0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 38)
	return b


func _text(t: String, tun: Callable, breite := 0, haupt := false) -> Button:
	var b := UI.knopf(t, tun, haupt, 30)
	b.custom_minimum_size = Vector2(breite, 0)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not haupt:
		b.add_theme_font_override("font", UI.schrift(450))
	for z in ["normal", "hover", "pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(z).duplicate() if haupt else UI.box({"normal": Color(1, 1, 1, 0.12), "hover": Color(1, 1, 1, 0.2), "pressed": Color(1, 1, 1, 0.36)}[z], 16)
		s.set_corner_radius_all(16)
		s.set_content_margin_all(4)
		b.add_theme_stylebox_override(z, s)
	return b


func _sonder(symbol: String, tun: Callable, breite: int, an: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = load("res://icons/z_%s.svg" % symbol)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(breite, 0)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for z: Array in [["normal", 0.3 if an else 0.06], ["hover", 0.35 if an else 0.14], ["pressed", 0.4]]:
		b.add_theme_stylebox_override(z[0], UI.box(Color(1, 1, 1, z[1]), 16, 18))
	if tun.is_valid():
		b.pressed.connect(tun)
	return b


func _eingeben(c: String) -> void:
	for an in [true, false]:
		var e := InputEventKey.new()
		e.unicode = c.unicode_at(0) if an else 0
		e.pressed = an
		e.set_meta("schirm", true)
		get_viewport().push_input(e, true)


func _taste(k: Key) -> void:
	for an in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = an
		e.set_meta("schirm", true)
		get_viewport().push_input(e, true)
