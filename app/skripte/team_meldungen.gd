class_name TeamMeldungen
extends Node
## Fragen der KI-Leute als bleibende Mitteilung auf jedem Monitor, dazu kurze Nachrichten des Büroleiters.

const HOECHSTENS := 2

var os: ChefOS
var _karten := {}
var _mehr: Button


func _init(os_: ChefOS) -> void:
	os = os_


func _ready() -> void:
	Team.frage_gestellt.connect(func(_m: Mitarbeiter) -> void: _ordnen())
	Team.frage_beantwortet.connect(func(m: Mitarbeiter) -> void: _weg(m))
	Team.frage_verschoben.connect(func(m: Mitarbeiter) -> void: _weg(m, true))
	Team.entlassen.connect(func(m: Mitarbeiter) -> void: _weg(m))
	Team.mitteilung.connect(func(m: Mitarbeiter, t: String) -> void: os.hinweis("%s, %s" % [m.name, m.rolle], t, "Ansehen", func() -> void: os.oeffnen("ueberwachung", m.id), 12.0))
	os.app_gewechselt.connect(func(_id: String) -> void: _zeigen())
	_ordnen.call_deferred()


## In der Überwachung stehen die Fragen schon auf den Karten
func _zeigen() -> void:
	var an: bool = not (os.offen and os.offen.info.id == "ueberwachung")
	for k: Variant in _karten.values() + [_mehr]:
		if is_instance_valid(k):
			k.visible = an


func _weg(m: Mitarbeiter, nur_weg := false) -> void:
	if _karten.has(m.id):
		if is_instance_valid(_karten[m.id]):
			_karten[m.id].queue_free()
		_karten.erase(m.id)
	if not nur_weg:
		_ordnen()


func _ordnen() -> void:
	var l := Team.fragende()
	for m in l:
		if not _karten.has(m.id) and _karten.size() < HOECHSTENS:
			_karten[m.id] = _karte(m)
	var rest := l.filter(func(m: Mitarbeiter) -> bool: return not _karten.has(m.id)).size()
	if _mehr:
		_mehr.queue_free()
		_mehr = null
	if rest > 0 and _karten.size() >= HOECHSTENS:
		_mehr = UI.knopf("%d weitere Fragen ansehen" % rest if rest > 1 else "Eine weitere Frage ansehen", func() -> void: os.oeffnen("ueberwachung"), false, 24)
		os._hinweise.add_child(_mehr)
	_zeigen()


func _karte(m: Mitarbeiter) -> Control:
	var k := UI.karte(24, Color(0.13, 0.14, 0.18, 0.985), 30)
	k.add_theme_stylebox_override("panel", UI.box(Color(0.135, 0.14, 0.175), 30, 24, Color(1.0, 0.76, 0.25, 0.85)))
	k.custom_minimum_size = Vector2(580, 0)
	var v := UI.spalte(12)
	k.add_child(v)
	var z := UI.zeile(14)
	z.add_child(TeamUI.gesicht(m.farbe, m.name, 50))
	var t := UI.spalte(0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(UI.text("%s fragt" % m.name, 27, 700))
	t.add_child(TeamUI.einzeiler(m.rolle, 21, 440, UI.LEISE))
	z.add_child(t)
	z.add_child(UI.knopf("Später", func() -> void: Team.verschieben(m.id), false, 22))
	v.add_child(z)
	v.add_child(FrageFeld.new(m, 25))
	os._hinweise.add_child(k)
	os._hinweise.move_child(k, 0)
	os._bewegt()
	return k
