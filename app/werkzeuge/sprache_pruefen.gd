extends Node
## Prüft Sprechen im Chat mit künstlichem Mikrofon und echtem Spracherkenner, siehe sprache_pruefen.sh
var fehler := 0


class Probe extends Mikrofon:
	var ton := PackedFloat32Array()
	func start(_q: String, _v: Node) -> void: _aufnehmen(ton.duplicate())
	func lesen(_v: Node) -> bool: return true
	func stopp() -> void: pass


func soll(was: String, ok: bool, dazu: Variant = "") -> void:
	print("OK    " if ok else "FAIL  ", was, "  ", dazu)
	if not ok:
		fehler += 1


func sprich(chat: ChatAnsicht, ton: PackedFloat32Array) -> void:
	var m := Probe.new()
	m.ton = ton
	Sprache._selbst = false
	Sprache.besitzer = chat
	Sprache._fertig = chat._gehoert
	Sprache._starten(m)
	await get_tree().process_frame
	await get_tree().process_frame
	chat._sprechen()                       # zweiter Tipp aufs Mikrofon
	await ruhe()


func ruhe() -> void:
	while Sprache._z != "":
		await get_tree().process_frame


func lauf() -> void:
	var gut := OS.get_environment("SPRACHE_GUT")
	var kaputt := OS.get_environment("SPRACHE_KAPUTT")
	var ton := FileAccess.get_file_as_bytes(OS.get_environment("SPRACHE_TON")).to_float32_array()
	var chat := ChatAnsicht.new()
	add_child(chat)
	var da := []
	chat.abgeschickt.connect(func(t: String) -> void: da.append(t))
	# Hintergrund so laut, dass die Lautstärke allein keine Sprache mehr zeigt
	var laut := PackedFloat32Array()
	var pegel := 0.01
	while pegel < 0.6:
		laut = ton.duplicate()
		for i in laut.size():
			laut[i] = clampf(laut[i] + randf_range(-pegel, pegel), -0.98, 0.98)
		var m := Probe.new()
		m._aufnehmen(laut.duplicate())
		if Mikrofon.auswerten(m.stufen).gesprochen < Sprache.WENIGSTENS:
			break
		pegel *= 1.25
	soll("Hintergrund verdeckt die Sprache", pegel < 0.6, pegel)
	OS.set_environment("FRAME_OFFICE_SPRACHE", gut)
	await sprich(chat, laut)
	soll("20 s mit lautem Hintergrund kommen an", da.size() == 1 and "front" in String(da[0]).to_lower(), da)
	da.clear()
	await sprich(chat, ton)
	soll("20 s in Ruhe kommen an", da.size() == 1 and not chat._panne.visible, da)
	da.clear()
	OS.set_environment("FRAME_OFFICE_SPRACHE", kaputt)
	await sprich(chat, ton)
	soll("Ausfall zeigt Grund und Knopf", da.is_empty() and chat._panne.visible and chat._nochmal.visible, chat._panne_text.text)
	OS.set_environment("FRAME_OFFICE_SPRACHE", gut)
	chat._nochmal.pressed.emit()
	await ruhe()
	soll("Nochmal versuchen schickt den Text ab", da.size() == 1 and not chat._panne.visible and not Sprache.hat_aufnahme(chat), da)
	da.clear()
	var kurz := PackedFloat32Array()
	for i in 16000:
		kurz.append(randf_range(-0.01, 0.01))
	await sprich(chat, kurz)
	soll("Kurzes Rauschen: Grund ohne Knopf", da.is_empty() and chat._panne.visible and not chat._nochmal.visible, chat._panne_text.text)
	print("SPRACHE OK" if fehler == 0 else "SPRACHE FEHLER %d" % fehler)
