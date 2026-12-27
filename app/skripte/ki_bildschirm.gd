class_name KiBildschirm
extends RefCounted
## Werkzeuge zum Bedienen eines Bildschirms, für Anbieter ohne eigenen Werkzeugsatz.
## Namen und Felder entsprechen dem Satz von Claude, dadurch gibt es nur eine Ausführung.

const _ORT := {"type": "array", "items": {"type": "integer"}, "description": "[x, y] in Pixeln des Bildschirmfotos"}
const WERKZEUGE: Array[Dictionary] = [
	{"name": "screenshot", "text": "Macht ein Foto vom Bildschirm.", "felder": {"type": "object", "properties": {}}},
	{"name": "left_click", "text": "Linksklick.", "felder": {"type": "object", "properties": {"coordinate": _ORT}, "required": ["coordinate"]}},
	{"name": "right_click", "text": "Rechtsklick.", "felder": {"type": "object", "properties": {"coordinate": _ORT}, "required": ["coordinate"]}},
	{"name": "double_click", "text": "Doppelklick.", "felder": {"type": "object", "properties": {"coordinate": _ORT}, "required": ["coordinate"]}},
	{"name": "left_click_drag", "text": "Ziehen mit gedrückter Maustaste.", "felder": {"type": "object", "properties": {"start_coordinate": _ORT, "coordinate": _ORT}, "required": ["start_coordinate", "coordinate"]}},
	{"name": "mouse_move", "text": "Bewegt den Zeiger.", "felder": {"type": "object", "properties": {"coordinate": _ORT}, "required": ["coordinate"]}},
	{"name": "scroll", "text": "Rollt.", "felder": {"type": "object", "properties": {"coordinate": _ORT, "scroll_direction": {"type": "string", "enum": ["up", "down", "left", "right"]}, "scroll_amount": {"type": "integer"}}, "required": ["scroll_direction", "scroll_amount"]}},
	{"name": "type", "text": "Tippt Text.", "felder": {"type": "object", "properties": {"text": {"type": "string"}}, "required": ["text"]}},
	{"name": "key", "text": "Drückt eine Taste oder Kombination, z. B. Return oder ctrl+s.", "felder": {"type": "object", "properties": {"text": {"type": "string"}, "repeat": {"type": "integer"}}, "required": ["text"]}},
	{"name": "wait", "text": "Wartet einige Sekunden.", "felder": {"type": "object", "properties": {"duration": {"type": "number"}}, "required": ["duration"]}},
]
