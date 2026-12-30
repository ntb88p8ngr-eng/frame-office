class_name KiGespraech
extends Node
## Ein Gespräch mit einem Modell, samt Werkzeugen. Verlauf bleibt im Format des Anbieters,
## damit Denkblöcke und Signaturen unverändert zurückgehen.

signal text_stueck(t: String)
signal denkt
signal werkzeug(name_: String, angaben: Dictionary)
signal fertig(antwort: String)
signal fehler(meldung: String)

const MAX_AUSGABE := 24000

var anbieter := "anthropic"
var modell := ""
var kostenstelle := ""                 ## Nur ChefAI und Desktop-Chat. Das Team zählt separat.
var system := ""
var werkzeuge: Array[Dictionary] = []      ## {"name", "text", "felder": JSON-Schema}
var ausfuehren := Callable()               ## (name, angaben) -> String oder {"text", "bild": PNG/JPG-Bytes}
var cloud := []                            ## Werkzeuge, die der Anbieter in seiner Cloud ausführt (unverändert gesendet)
var computer := false                      ## Bildschirm bedienen; bei Claude mit dessen eigenem Werkzeugsatz
var max_runden := 30
var max_tokens_auftrag := 600000           ## Kostenbremse je Auftrag
var verlauf := []
var tokens_ein := 0
var tokens_aus := 0
var laeuft := false
var _anfrage: KiAnfrage
var _halt := false
var _bloecke := {}
var _antwort := {}
var _auftrag_tokens := 0
var _kopf := ""                            ## Fingerabdruck von Anweisung und Werkzeugen, mit denen die Denkblöcke entstanden sind
var _behaelter := ""                       ## Cloud-Arbeitsumgebung, bleibt über Runden erhalten


func abbrechen() -> void:
	_halt = true
	if _anfrage:
		_anfrage.abbrechen()


func senden(text: String) -> void:
	if laeuft:
		return
	laeuft = true
	_halt = false
	_auftrag_tokens = 0
	_reparieren()
	verlauf.append({"role": "user", "content": text})
	_kuerzen()
	var gesamt := ""
	var meldung := ""
	for runde in max_runden:
		var e := await _runde()
		if _halt:
			meldung = "Abgebrochen."
			break
		if e.fehler:
			meldung = e.fehler
			break
		if e.text:
			gesamt = e.text if gesamt.is_empty() else gesamt + "\n\n" + e.text
		if e.weiter:
			continue
		if e.aufrufe.is_empty():
			break
		var ergebnisse := []
		for a: Dictionary in e.aufrufe:
			werkzeug.emit(a.name, a.angaben)
			var r: Variant = "Fehler: Die Angaben waren kein gültiges JSON." if a.kaputt else await ausfuehren.call(a.name, a.angaben)
			ergebnisse.append([a.id, r, a.get("satz", "")])
			if _halt:
				break
		if _halt:
			meldung = "Abgebrochen."
			break
		_ergebnisse_anhaengen(ergebnisse)
		_bilder_ausduennen()
		if _auftrag_tokens > max_tokens_auftrag:
			meldung = "Pause: Dieser Auftrag hat schon %d Tokens verbraucht. Schreib „weiter“, wenn es weitergehen soll." % _auftrag_tokens
			break
		if runde == max_runden - 1:
			meldung = "Pause nach %d Arbeitsschritten. Schreib „weiter“, wenn es weitergehen soll." % max_runden
	laeuft = false
	if meldung:
		fehler.emit(meldung)
	else:
		fertig.emit(gesamt)


func _format() -> String:
	return Ki.ANBIETER[anbieter].format


## Eine Anfrage samt Wiederholung bei Überlastung. Ergebnis: {"text", "aufrufe", "fehler"}
func _runde() -> Dictionary:
	denkt.emit()
	_anfang_pruefen()
	var entdacht := false
	for versuch in 5:
		_bloecke = {}
		_antwort = {}
		_anfrage = KiAnfrage.new()
		_anfrage.ereignis.connect(_ereignis)
		var pfad: String = {"anthropic": "/messages", "responses": "/responses", "chat": "/chat/completions"}[_format()]
		var e: Dictionary = await _anfrage.senden(Ki.url(anbieter) + pfad, Ki.kopf(anbieter), _inhalt())
		_anfrage = null
		if _halt:
			return {"text": "", "aufrufe": [], "fehler": "", "weiter": false}
		if e.code == 200 and _antwort.has("error"):
			e.code = 529 if String(_antwort.error.get("type", "")) == "overloaded_error" else 500
			e.text = JSON.stringify(_antwort)
		if e.code == 200:
			return _auswerten(e)
		if e.code in [429, 500, 502, 503, 504, 529] and versuch < 3:
			await get_tree().create_timer(clampf(e.warten if e.warten > 0 else pow(2, versuch + 1), 1, 40)).timeout
			if _halt:
				break
			continue
		if e.code == 400 and not entdacht and _format() == "anthropic" and "thinking" in String(e.text) and _denken_weg():
			entdacht = true                       # ein Denkblock passt nicht mehr zum Gespräch: ohne ihn weiter, statt stehen zu bleiben
			continue
		return {"text": "", "aufrufe": [], "fehler": Ki.fehlertext(anbieter, e), "weiter": false}
	return {"text": "", "aufrufe": [], "fehler": "", "weiter": false}


func _inhalt() -> Dictionary:
	match _format():
		"anthropic":
			var i := {"model": modell, "max_tokens": MAX_AUSGABE, "stream": true, "messages": verlauf, "cache_control": {"type": "ephemeral"}}
			if system:
				i["system"] = system
			var w1: Array = werkzeuge.map(func(w: Dictionary) -> Dictionary: return {"name": w.name, "description": w.text, "input_schema": w.felder}) + cloud
			if computer:
				w1.append({"type": "computer_toolset_20260801"})
			if w1:
				i["tools"] = w1
			if _behaelter:
				i["container"] = _behaelter
			return i
		"responses":
			var i := {"model": modell, "max_output_tokens": MAX_AUSGABE, "stream": true, "store": false, "input": verlauf}
			if system:
				i["instructions"] = system
			var w2: Array = _alle().map(func(w: Dictionary) -> Dictionary: return {"type": "function", "name": w.name, "description": w.text, "parameters": w.felder, "strict": false}) + cloud
			if w2:
				i["tools"] = w2
			return i
	var m := verlauf.duplicate()
	if system:
		m.push_front({"role": "system", "content": system})
	var i := {"model": modell, "messages": m}
	if _alle():
		i["tools"] = _alle().map(func(w: Dictionary) -> Dictionary: return {"type": "function", "function": {"name": w.name, "description": w.text, "parameters": w.felder}})
	return i


## Eigene Werkzeuge, bei Bedarf mit denen für den Bildschirm
func _alle() -> Array:
	return werkzeuge + (KiBildschirm.WERKZEUGE if computer else [])


func _ereignis(d: Dictionary) -> void:
	match String(d.get("type", "")):
		"message_start":
			_antwort["usage"] = d.message.get("usage", {})
			_merke_behaelter(d.message)
		"content_block_start":
			_bloecke[int(d.index)] = (d.content_block as Dictionary).duplicate(true)
		"content_block_delta":
			var b: Dictionary = _bloecke.get(int(d.index), {})
			match String(d.delta.get("type", "")):
				"text_delta":
					b["text"] = String(b.get("text", "")) + d.delta.text
					text_stueck.emit(d.delta.text)
				"input_json_delta":
					b["_json"] = String(b.get("_json", "")) + d.delta.partial_json
				"thinking_delta":
					b["thinking"] = String(b.get("thinking", "")) + d.delta.thinking
				"signature_delta":
					b["signature"] = String(b.get("signature", "")) + d.delta.signature
				"citations_delta":
					if not b.get("citations") is Array:
						b["citations"] = []
					b.citations.append(d.delta.citation)
		"message_delta":
			_antwort["stop"] = d.delta.get("stop_reason")
			_merke_behaelter(d.delta)
			_antwort["usage"] = (_antwort.get("usage", {}) as Dictionary).merged(d.get("usage", {}), true)
		"error":
			_antwort["error"] = d.error if d.get("error") is Dictionary else {"type": "", "message": str(d.get("message", ""))}
		"response.output_text.delta":
			text_stueck.emit(d.delta)
		"response.completed", "response.incomplete", "response.failed":
			_antwort["response"] = d.response


func _merke_behaelter(d: Dictionary) -> void:
	if d.get("container") is Dictionary and d.container.get("id"):
		_behaelter = d.container.id


func _auswerten(e: Dictionary) -> Dictionary:
	var erg := {"text": "", "aufrufe": [], "fehler": "", "weiter": false}
	var ein := 0
	var aus := 0
	var gemerkt := 0
	match _format():
		"anthropic":
			var inhalt := []
			var nr := _bloecke.keys()
			nr.sort()
			for n: int in nr:
				var b: Dictionary = _bloecke[n]
				if b.type == "tool_use":
					var roh: String = b.get("_json", "")
					b.erase("_json")
					var j: Variant = JSON.parse_string(roh) if roh.strip_edges() else {}
					b["input"] = _ganze_zahlen(j) if j is Dictionary else {}
					erg.aufrufe.append({"id": b.id, "name": b.name, "angaben": b.input, "kaputt": not j is Dictionary, "satz": b.get("toolset_name", "")})
				elif b.type == "server_tool_use":
					var roh2: String = b.get("_json", "")
					b.erase("_json")
					var j2: Variant = JSON.parse_string(roh2) if roh2.strip_edges() else {}
					b["input"] = _ganze_zahlen(j2) if j2 is Dictionary else {}
					werkzeug.emit("cloud:" + String(b.name), b.input)
				elif b.type == "text":
					if String(b.text).strip_edges().is_empty():
						continue
					erg.text += b.text
				inhalt.append(b)
			var u: Dictionary = _antwort.get("usage", {})
			ein = int(u.get("input_tokens", 0)) + int(u.get("cache_read_input_tokens", 0)) + int(u.get("cache_creation_input_tokens", 0))
			aus = int(u.get("output_tokens", 0))
			gemerkt = int(u.get("cache_read_input_tokens", 0))
			if _antwort.get("stop") == "refusal":
				erg.fehler = "Claude hat diese Anfrage abgelehnt. Formuliere sie anders oder fang neu an."
				verlauf.pop_back()
			elif inhalt.is_empty():
				erg.fehler = "Es kam keine Antwort an. Versuch es nochmal."
			else:
				verlauf.append({"role": "assistant", "content": inhalt})
			erg.weiter = _antwort.get("stop") == "pause_turn"
			if _antwort.get("stop") == "max_tokens" and erg.aufrufe.is_empty() and not erg.fehler:
				# Mitten im Denken oder Schreiben abgeschnitten: Das ist kein Ende. Unfertige Denkblöcke nimmt der Anbieter nicht zurück.
				var ganz := inhalt.filter(func(b: Dictionary) -> bool: return b.type != "thinking" or b.get("signature", "") != "")
				if ganz:
					verlauf[-1].content = ganz
				else:
					verlauf[-1].content = [{"type": "text", "text": "(abgeschnitten)"}]
				verlauf.append({"role": "user", "content": [{"type": "text", "text": "Deine Antwort wurde abgeschnitten. Mach dort weiter, denk kürzer und handle."}]})
				erg.weiter = true
			if _antwort.get("stop") == "max_tokens" and erg.aufrufe:
				# Abgeschnittener Werkzeugaufruf: nicht ausführen
				erg.aufrufe[-1].kaputt = true
		"responses":
			var r: Dictionary = _antwort.get("response", {})
			if r.is_empty() or r.get("status") == "failed":
				var f: Variant = r.get("error")
				erg.fehler = "ChatGPT meldet einen Fehler. %s" % (String(f.get("message", "")).left(200) if f is Dictionary else "")
				return erg
			for o: Dictionary in r.get("output", []):
				verlauf.append(o)
				if o.type == "function_call":
					var j: Variant = JSON.parse_string(String(o.arguments)) if String(o.arguments) else {}
					erg.aufrufe.append({"id": o.call_id, "name": o.name, "angaben": j if j is Dictionary else {}, "kaputt": not j is Dictionary})
				elif o.type == "message":
					for c: Dictionary in o.content:
						erg.text += String(c.get("text", c.get("refusal", "")))
			var u: Dictionary = r.get("usage", {}) if r.get("usage") is Dictionary else {}
			ein = int(u.get("input_tokens", 0))
			aus = int(u.get("output_tokens", 0))
		_:
			var d: Variant = JSON.parse_string(e.text)
			if not d is Dictionary or not d.get("choices") is Array or d.choices.is_empty():
				erg.fehler = "%s hat eine unlesbare Antwort geschickt." % Ki.ANBIETER[anbieter].programm
				return erg
			var m: Dictionary = d.choices[0].message
			verlauf.append(m)
			erg.text = String(m.get("content")) if m.get("content") is String else ""
			if erg.text:
				text_stueck.emit(erg.text)
			for t: Dictionary in m.get("tool_calls", []) if m.get("tool_calls") is Array else []:
				var j: Variant = JSON.parse_string(String(t.function.arguments)) if String(t.function.arguments) else {}
				erg.aufrufe.append({"id": t.id, "name": t.function.name, "angaben": j if j is Dictionary else {}, "kaputt": not j is Dictionary})
			var u: Dictionary = d.get("usage", {}) if d.get("usage") is Dictionary else {}
			ein = int(u.get("prompt_tokens", 0))
			aus = int(u.get("completion_tokens", 0))
	tokens_ein += ein
	tokens_aus += aus
	if kostenstelle:
		var daten: Variant = _antwort.get("response", {}).get("usage") if _format() == "responses" else _antwort.get("usage")
		Kosten.gespraech(kostenstelle, anbieter, modell, daten if daten is Dictionary else {}, ein, aus)
	_auftrag_tokens += ein - gemerkt + gemerkt / 10 + aus          # was der Anbieter noch weiß, kostet ein Zehntel
	return erg


func _ergebnisse_anhaengen(l: Array) -> void:
	match _format():
		"anthropic":
			verlauf.append({"role": "user", "content": l.map(func(r: Array) -> Dictionary:
				var t := {"type": "tool_result", "tool_use_id": r[0], "content": _inhalt_anthropic(r[1])}
				if r[2]:
					t["toolset_name"] = r[2]
				return t)})
		"responses":
			for r: Array in l:
				var o: Variant = r[1]
				if o is Dictionary:
					o = [{"type": "input_text", "text": o.text}, {"type": "input_image", "image_url": _datenadresse(o.bild)}]
				verlauf.append({"type": "function_call_output", "call_id": r[0], "output": o})
		_:
			for r: Array in l:
				verlauf.append({"role": "tool", "tool_call_id": r[0], "content": r[1].text if r[1] is Dictionary else r[1]})
			for r: Array in l:          # Bilder dürfen hier nur vom Nutzer kommen
				if r[1] is Dictionary:
					verlauf.append({"role": "user", "content": [{"type": "text", "text": "Bildschirmfoto:"}, {"type": "image_url", "image_url": {"url": _datenadresse(r[1].bild)}}]})


static func _bildart(b: PackedByteArray) -> String:
	return "image/jpeg" if b.size() > 2 and b[0] == 0xff else "image/png"


static func _datenadresse(b: PackedByteArray) -> String:
	return "data:%s;base64,%s" % [_bildart(b), Marshalls.raw_to_base64(b)]


static func _inhalt_anthropic(r: Variant) -> Variant:
	if r is Dictionary:
		return [{"type": "text", "text": r.text if r.text else "OK"}, {"type": "image", "source": {"type": "base64", "media_type": _bildart(r.bild), "data": Marshalls.raw_to_base64(r.bild)}}]
	return r


## Denkblöcke gelten nur, solange alles vor ihnen unverändert ist: Anweisung, Werkzeuge und ältere Nachrichten. Sonst lehnt der
## Anbieter das ganze Gespräch ab („bound to a different conversation“). Hat sich dort etwas geändert, gehen sie ohne Denkblöcke weiter.
func _anfang_pruefen() -> void:
	if _format() != "anthropic":
		return
	var jetzt := JSON.stringify([system, werkzeuge, cloud, computer]).sha256_text()
	if jetzt != _kopf and verlauf.size() > 1:
		_denken_weg()
	_kopf = jetzt


## Nimmt alle Denkblöcke heraus. Nur einzelne wegzulassen ist nicht erlaubt. Liefert, ob welche da waren.
func _denken_weg() -> bool:
	var da := false
	for m: Dictionary in verlauf:
		if m.get("role") != "assistant" or not m.get("content") is Array:
			continue
		var rest: Array = (m.content as Array).filter(func(b: Dictionary) -> bool: return b.get("type") not in ["thinking", "redacted_thinking"])
		if rest.size() < m.content.size():
			da = true
			m.content = rest if rest else [{"type": "text", "text": "…"}]
	return da


## Nimmt dieser Anbieter einen Verlauf aus einfachen Texten? Bei „responses“ sehen Antworten anders aus.
static func neutral(a: String) -> bool:
	return Ki.ANBIETER[a].format != "responses"


## Einen gespeicherten Verlauf weiterführen
func fortsetzen(v: Array) -> void:
	verlauf = _ganze_zahlen(v)
	_kopf = ""


## Aus JSON kommen alle Zahlen mit Komma zurück. Der Anbieter vergleicht aber, ob ältere Nachrichten gleich geblieben sind.
static func _ganze_zahlen(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) and absf(v) < 9.0e15 else v
		TYPE_ARRAY:
			return (v as Array).map(_ganze_zahlen)
		TYPE_DICTIONARY:
			var d := {}
			for k: Variant in v:
				d[k] = _ganze_zahlen(v[k])
			return d
	return v


## Nur die letzten Bildschirmfotos behalten, ältere kosten Tokens und helfen nicht mehr. Erst ab einem Dutzend, denn jede Änderung
## an alten Nachrichten kostet die Denkblöcke.
func _bilder_ausduennen(behalten := 3) -> void:
	var gesehen := 0
	var da := 0
	for m: Dictionary in verlauf:
		da += JSON.stringify(m).count("base64") if m.get("role") != "assistant" else 0
	if da <= 12:
		return
	_denken_weg()
	for i in range(verlauf.size() - 1, -1, -1):
		var m: Dictionary = verlauf[i]
		var teile: Array = []
		if m.get("content") is Array:
			teile.append(m.content)
			for b: Dictionary in m.content:
				if b.get("type") == "tool_result" and b.get("content") is Array:
					teile.append(b.content)
		if m.get("output") is Array:
			teile.append(m.output)
		for t: Array in teile:
			for k in t.size():
				if t[k].get("type") in ["image", "input_image", "image_url"]:
					gesehen += 1
					if gesehen > behalten:
						t[k] = {"type": "input_text" if m.has("output") else "text", "text": "(älteres Bildschirmfoto entfernt)"}


func _ist_auftrag(m: Dictionary) -> bool:
	return m.get("role") == "user" and m.get("content") is String


## Nach Abbruch oder Fehler kann der Verlauf mitten in einem Werkzeugaufruf enden: dort sauber abschneiden
func _reparieren() -> void:
	while verlauf:
		var l: Dictionary = verlauf[-1]
		var gut := false
		match _format():
			"anthropic":
				gut = l.role == "assistant" and (l.content is String or not (l.content as Array).any(func(b: Dictionary) -> bool: return b.type == "tool_use"))
			"responses":
				gut = l.get("type") == "message"
			_:
				gut = l.role == "assistant" and not l.get("tool_calls")
		if gut:
			return
		verlauf.pop_back()


## Alte Aufträge vergessen, wenn der Verlauf zu groß wird. Schneidet nur vor einem neuen Auftrag.
func _kuerzen(grenze := 400000) -> void:
	while JSON.stringify(verlauf).length() > grenze:
		var i := 1
		while i < verlauf.size() and not _ist_auftrag(verlauf[i]):
			i += 1
		if i >= verlauf.size():
			return
		verlauf = verlauf.slice(i)
		_denken_weg()
