extends WidgetBasis
## Wechselnde Bilder aus dem Ordner Bilder und den eigenen Zeichnungen.

const WECHSEL := 60

var _bild: BildFeld
var _liste := PackedStringArray()
var _nr := 0
var _leer: Label


func bauen() -> void:
	flaeche(Color(0.05, 0.12, 0.15), 0)
	clip_children = CLIP_CHILDREN_AND_DRAW      # runde Ecken gelten auch für das Bild
	_bild = BildFeld.new(960, true)
	add_child(_bild)
	_leer = UI.text("Keine Bilder", 25, 500, UI.LEISE)
	_leer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_leer)
	_suchen()


func oeffnet() -> Array:
	return ["fotos", _liste[_nr]] if _liste else ["fotos"]


func takt(s: int) -> void:
	if s % WECHSEL == 0:
		if s % (WECHSEL * 10) == 0:
			_suchen()
		_nr += 1
		_zeigen()


func _suchen() -> void:
	_durchsuchen([OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), OS.get_environment("HOME").path_join("Bilder"), Einst.ordner("Zeichnungen")], func(l: PackedStringArray) -> void:
		if is_instance_valid(self):
			_liste = l
			if l:
				_nr = randi() % l.size()
			_zeigen())


static func _durchsuchen(o: Array, dann: Callable) -> void:
	var erg := []
	var id := WorkerThreadPool.add_task(func() -> void: erg.append(AppBasis.dateien(o, ["png", "jpg", "jpeg", "webp"], 3, 200)))
	while not WorkerThreadPool.is_task_completed(id):
		await Engine.get_main_loop().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	if dann.is_valid():
		dann.call(erg[0])


func _zeigen() -> void:
	_leer.visible = _liste.is_empty()
	if _liste:
		_nr = wrapi(_nr, 0, _liste.size())
		_bild.zeige(_liste[_nr])
