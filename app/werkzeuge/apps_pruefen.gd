extends SceneTree
## Prüft Widgets, Spotify, Finanzen, FruitBasket, Insight und GitHub ohne die 3D-Welt, schnell und mit wenig Speicher.
## Aufruf: godot --headless --path app -s werkzeuge/apps_pruefen.gd


class Helfer extends Node:
	var _os: Node
	var _haupt := {}
	var fehler := 0

	func _soll(was: String, gut: bool, zusatz: Variant = "") -> void:
		print("  %s  %s %s" % ["ok    " if gut else "FEHLER", was, "" if gut else str(zusatz)])
		fehler += 0 if gut else 1

	func _warte(s: float) -> void:
		await get_tree().create_timer(s).timeout

	func _warte_auf(was: Callable, s := 6.0) -> bool:
		var ende := Time.get_ticks_msec() + int(s * 1000)
		while Time.get_ticks_msec() < ende:
			if was.call():
				return true
			await get_tree().process_frame
		return false

	func _knopf(wurzel: Node, text: String) -> Button:
		for b: Button in wurzel.find_children("*", "Button", true, false):
			if b.text == text and b.is_visible_in_tree():
				return b
		return null

	func _klick(k: Control) -> void:
		if k == null:
			_soll("Bedienelement ist da", false)
			return
		if _os.offen == null and _os._start and _os._start.band.is_ancestor_of(k):
			_os._start.blaettern(floori((k.global_position.x - _os._start.band.global_position.x) / _os._start.seiten_feld.size.x))
			await _warte(0.4)
		var px := k.get_global_rect().get_center()
		_haupt.monitor.zeigen(px)
		_haupt.monitor.druecken(true, px)
		await get_tree().process_frame
		_haupt.monitor.druecken(false, px)
		await get_tree().process_frame


class Platz extends Node:
	func setzen(_wo: String) -> void:
		pass


func _initialize() -> void:
	_lauf.call_deferred()


func _lauf() -> void:
	var a: Object = load("res://skripte/pruefung_apps.gd").new()
	a.vorbereiten()
	var p := Helfer.new()
	root.add_child(p)
	var s: Node = load("res://skripte/schirm.gd").new(Vector2i(1920, 1080), Vector2(1.7, 0.956))
	p._os = load("res://skripte/chefos.gd").new()
	p._os.kennung = "chef"
	s.ansicht.add_child(p._os)
	root.add_child(s)
	s.rate = p._os.bildrate
	p._haupt = {"monitor": s, "spieler": Platz.new()}
	await p._warte(1.5)
	await a.lauf(p)
	p._haupt.spieler.free()
	print("APPS BESTANDEN" if p.fehler == 0 else "APPS FEHLGESCHLAGEN: %d" % p.fehler)
	quit(0 if p.fehler == 0 else 1)
