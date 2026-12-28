"""Nachgebaute KI-Schnittstellen für den Selbsttest. Aufruf: python3 ki_attrappe.py PORT

Spricht Messages (Anthropic, als Stream) und Responses (OpenAI, als Stream), dazu Managed Agents, Files, Ton und GitHub-Inhalte. Kein echter Anbieter, kein Key nötig.
"""
import hashlib
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import cloud_attrappe as cloud

gesehen = []
gebrochen = []          # Anfragen, deren Denkblöcke nicht mehr zum Gespräch passten


def anfang(d, bis, stelle=0):
    """Fingerabdruck von allem, was vor einem Denkblock steht, so wie es der echte Anbieter in der Signatur festhält"""
    vorher = [dict(m) for m in d["messages"][:bis]]
    if bis < len(d["messages"]):
        vorher.append({"role": "assistant", "content": d["messages"][bis]["content"][:stelle]})
    ohne = [[b for b in m["content"] if b.get("type") != "thinking"] if isinstance(m["content"], list) else m["content"] for m in vorher]
    return hashlib.sha256(json.dumps([d.get("system"), d.get("tools"), [o for o in ohne if o]], sort_keys=True).encode()).hexdigest()


def denkfehler(d):
    for i, m in enumerate(d["messages"]):
        for k, b in enumerate(m["content"] if isinstance(m["content"], list) else []):
            if b.get("type") == "thinking" and b.get("signature") != anfang(d, i, k):
                return f"messages.{i}.content.{k}: Invalid `signature` in `thinking` block. The block is bound to a different conversation. Remove the block, or set `thinking.block_binding.prefix_mismatch_behavior` to \"drop_block\"."
    return ""


def glatt(d):
    """Claude Code schickt Anweisung und Texte in Blöcken und eigene Hinweise dazwischen: für die Antworten hier vereinfacht"""
    if not isinstance(d.get("system"), list):
        return d
    nur = lambda c: "\n".join(b["text"] for b in c) if isinstance(c, list) and c and all(b["type"] == "text" for b in c) else c
    return {**d, "system": d["system"][-1]["text"], "messages": [{**m, "content": nur(m["content"]) if m["role"] == "user" else m["content"]} for m in d["messages"] if m["role"] != "system"]}


def mit_denken(d, ereignisse):
    """Stellt jeder Antwort einen Denkblock mit Signatur voran"""
    ereignisse = list(ereignisse)
    if any(e.get("content_block", {}).get("type") == "thinking" for e in ereignisse):
        return ereignisse
    aus = []
    for e in ereignisse:
        if "index" in e:
            e = {**e, "index": e["index"] + 1}
        aus.append(e)
        if e["type"] == "message_start":
            aus += [{"type": "content_block_start", "index": 0, "content_block": {"type": "thinking", "thinking": "", "signature": ""}},
                    {"type": "content_block_delta", "index": 0, "delta": {"type": "signature_delta", "signature": anfang(d, len(d["messages"]))}}, {"type": "content_block_stop", "index": 0}]
    return aus


# Eine knappe Sekunde Stille als MP3
STILLE = (bytes.fromhex("fffb10c4") + bytes(100)) * 30


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def antwort(self, code, d):
        b = json.dumps(d).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def roh(self, code, art, b):
        self.send_response(code)
        self.send_header("Content-Type", art)
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    @staticmethod
    def json_inhalt(b):
        try:
            return json.loads(b or b"{}")
        except ValueError:
            return {}

    def strom(self, ereignisse, pause=0.01):
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Connection", "close")
        self.end_headers()
        for e in ereignisse:
            self.wfile.write(f"event: {e.get('type')}\ndata: {json.dumps(e)}\n\n".encode())
            self.wfile.flush()
            time.sleep(pause)
        self.close_connection = True

    def do_GET(self):
        if self.path == "/gesehen":
            return self.antwort(200, gesehen)
        if self.path == "/gebrochen":
            return self.antwort(200, gebrochen)
        if self.path == "/sitzungen":
            return self.antwort(200, [{"id": s.id, "d": s.d, "status": s.status, "archiviert": s.archiviert, "grenze": s.grenze} for s in cloud.sitzungen.values()])
        if cloud.zustaendig(self.path):
            return cloud.bearbeiten(self, "GET", b"")
        key = self.headers.get("x-api-key") or self.headers.get("Authorization", "")
        if "falsch" in key:
            return self.antwort(401, {"type": "error", "error": {"type": "authentication_error", "message": "invalid x-api-key"}})
        if self.path.startswith("/v1/models"):
            return self.antwort(200, {"data": [{"id": "claude-sonnet-5-6", "display_name": "Claude Sonnet 5.6"}, {"id": "claude-opus-5-6", "display_name": "Claude Opus 5.6"}, {"id": "claude-haiku-5-5", "display_name": "Claude Haiku 5.5"},
                                               {"id": "gpt-6", "display_name": "GPT-6"}]})
        self.antwort(404, {"error": {"message": "unbekannt"}})

    def do_PUT(self):
        cloud.bearbeiten(self, "PUT", self.rfile.read(int(self.headers.get("Content-Length", 0))))

    def do_POST(self):
        roh = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        d = self.json_inhalt(roh)
        gesehen.append({"pfad": self.path, "inhalt": d})
        if cloud.zustaendig(self.path):
            return cloud.bearbeiten(self, "POST", roh)
        if self.path == "/v1/audio/speech":
            return self.roh(200, "audio/mpeg", STILLE)
        if self.path == "/v1/audio/transcriptions":
            return self.antwort(200, {"text": "Mach den Himmel bitte blau"})
        if self.path.split("?")[0] == "/v1/messages":
            f = "" if isinstance(d.get("system"), list) else denkfehler(d)      # Claude Code führt sein Gespräch selbst
            if f:
                gebrochen.append({"system": str(d.get("system"))[:60], "fehler": f})
                return self.antwort(400, {"type": "error", "error": {"type": "invalid_request_error", "message": f}})
            return self.strom(mit_denken(d, self.claude(glatt(d))))
        if self.path == "/v1/responses":
            return self.strom(self.openai(d))
        self.antwort(404, {"error": {"message": "unbekannt"}})

    def claude(self, d):
        letzte = d["messages"][-1]["content"]
        kopf = [{"type": "message_start", "message": {"id": f"msg_{time.time_ns()}", "usage": {"input_tokens": 100}}}]

        def text(t, i=0):
            yield {"type": "content_block_start", "index": i, "content_block": {"type": "text", "text": ""}}
            for k in range(0, len(t), 7):
                yield {"type": "content_block_delta", "index": i, "delta": {"type": "text_delta", "text": t[k:k + 7]}}
            yield {"type": "content_block_stop", "index": i}

        def ende(grund):
            return [{"type": "message_delta", "delta": {"stop_reason": grund}, "usage": {"output_tokens": 20}}, {"type": "message_stop"}]

        def rufe(*aufrufe, vorher=""):
            yield from kopf
            i = 0
            if vorher:
                yield from text(vorher)
                i = 1
            for k, (name, angaben) in enumerate(aufrufe):
                yield {"type": "content_block_start", "index": i + k, "content_block": {"type": "tool_use", "id": f"t{time.time_ns()}{k}", "name": name, "input": {}}}
                yield {"type": "content_block_delta", "index": i + k, "delta": {"type": "input_json_delta", "partial_json": json.dumps(angaben)}}
                yield {"type": "content_block_stop", "index": i + k}
            yield from ende("tool_use")

        rolle = self.rolle(d, letzte, rufe, lambda t: [*kopf, *text(t), *ende("end_turn")])
        if rolle:
            return rolle
        if isinstance(letzte, list):
            r = letzte[0]["content"]
            r = r if isinstance(r, str) else r[0]["text"] + " +Bild"
            return [*kopf, *text("Ergebnis: " + r), *ende("end_turn")]
        for wort, name, angaben in (("befehl", "befehl", {"befehl": "echo hallo-welt", "zweck": "Gruß ausgeben"}), ("schau", "bildschirm_ansehen", {"monitor": 0})):
            if wort in letzte.lower() and d.get("tools"):
                j = json.dumps(angaben)
                return [*kopf, *text("Ich kümmere mich darum."), {"type": "content_block_start", "index": 1, "content_block": {"type": "tool_use", "id": "t1", "name": name, "input": {}}},
                        *({"type": "content_block_delta", "index": 1, "delta": {"type": "input_json_delta", "partial_json": j[k:k + 9]}} for k in range(0, len(j), 9)),
                        {"type": "content_block_stop", "index": 1}, *ende("tool_use")]
        return [*kopf, *text("**Hallo!** Du hast geschrieben: " + letzte), *ende("end_turn")]

    def rolle(self, d, letzte, rufe, sagt):
        """Büroleiter, Assistent und Vortrag, erkannt am System-Text"""
        s = d.get("system", "")
        zuletzt = [b["name"] for m in d["messages"][-2:-1] if isinstance(m["content"], list) for b in m["content"] if b.get("type") == "tool_use"]
        if s.startswith("Du leitest das Büro"):
            if "Testfall Stillstand" in str(d["messages"][-7:]) or "Testfall Stillstand" in str(letzte):
                # Erst bricht er mitten im Denken ab, dann kündigt er nur an, statt zu handeln
                if "Neues Ziel vom Chef" in str(letzte):
                    return [{"type": "message_start", "message": {"id": f"msg_{time.time_ns()}", "usage": {"input_tokens": 100}}}, {"type": "content_block_start", "index": 0, "content_block": {"type": "thinking", "thinking": "", "signature": ""}},
                            {"type": "content_block_delta", "index": 0, "delta": {"type": "thinking_delta", "thinking": "Ich überlege noch"}}, {"type": "content_block_stop", "index": 0},
                            {"type": "message_delta", "delta": {"stop_reason": "max_tokens"}, "usage": {"output_tokens": 20}}, {"type": "message_stop"}]
                if "abgeschnitten" in str(letzte):
                    return rufe(("plan_setzen", {"projektname": "Stillstand", "schritte": [{"titel": "Bauen", "stand": "laeuft"}, {"titel": "Testen", "stand": "offen"}]}),
                                ("einstellen", {"rolle": "Recherche", "anbieter": "anthropic", "aufgabe": "Such freie Musik"}))
                if zuletzt:
                    return sagt("Geschafft." if "ziel_abschliessen" in zuletzt else "Ich warte auf das Team.")
                if "steht still" in str(letzte):
                    if sum("steht still" in str(m["content"]) for m in d["messages"]) < 2:
                        return sagt("Als Nächstes müsste jemand testen.")
                    return rufe(("ziel_abschliessen", {"zusammenfassung": "Nach dem Anstoß fertig geworden."}))
                return sagt("Gut, dann kommt jetzt der Test.")
            if zuletzt:
                if "einstellen" in zuletzt and "auftrag" not in str(letzte):
                    return rufe(("chef_fragen", {"frage": "Soll das Spiel bunt oder düster aussehen?", "optionen": ["Bunt", "Düster"]}))
                if "ziel_abschliessen" in zuletzt:
                    return sagt("Geschafft, Chef. Alles liegt im Archiv.")
                return sagt("Alles klar. Ich warte jetzt auf das Team.")
            if "Neues Ziel vom Chef" in letzte:
                return rufe(("plan_setzen", {"projektname": "Pixelsprung", "schritte": [{"titel": "Figur und Steuerung bauen", "wer": "", "stand": "laeuft"}, {"titel": "Drei Levels entwerfen", "wer": "", "stand": "laeuft"}, {"titel": "Alles zusammen testen", "stand": "offen"}]}),
                            ("einstellen", {"rolle": "Gameplay-Programmierung", "anbieter": "anthropic", "aufgabe": "Bau die Sprungmechanik"}),
                            ("einstellen", {"rolle": "Leveldesign", "anbieter": "anthropic", "modell": "claude-sonnet-5-6", "aufgabe": "Entwirf drei Levels"}), vorher="Ich plane das und hole zwei Leute.")
            fertig = sum(m["content"].count("ist fertig mit") for m in d["messages"] if isinstance(m["content"], str))
            if fertig >= 2:
                return rufe(("ziel_abschliessen", {"zusammenfassung": "Ein kleines Sprungspiel mit drei Levels. Es startet und ist getestet."}))
            return sagt("Danke, ich warte noch auf die anderen.")
        if s.startswith("Du bist der ChefAI") and not zuletzt and "raumlicht" in str(letzte):
            n = next(t["name"] for t in d["tools"] if t["name"].endswith("raumlicht"))
            return rufe((n, {"an": True}), vorher="Ich mache Licht.")
        if s.startswith("Du bist der ChefAI") and not zuletzt and "geheimbefehl" in str(letzte):
            n = next(t["name"] for t in d["tools"] if t["name"].endswith("befehl"))
            return rufe((n, {"befehl": "mkdir -p /tmp/frame-office-probe-nie", "zweck": "Ordner anlegen"}))
        if s.startswith("Du bist der Assistent"):
            if zuletzt:
                return sagt("Mach ich. Es kommt dran, sobald der jetzige Schritt fertig ist.")
            if "bitte" in letzte.lower():
                return rufe(("weitergeben", {"text": letzte}))
            return sagt("Ich baue gerade am Level. Wie lange es noch dauert, kann ich nicht sicher sagen.")
        if s.startswith("Du stellst deinem Chef"):
            if not zuletzt:
                return rufe(("bild_ansehen", {"nummer": 1}))
            if "bild_ansehen" in zuletzt:
                return rufe(("vortrag_halten", {"folien": [{"titel": "Worum es geht", "text": "Das ist unser Sprungspiel. Du läufst, springst und sammelst Münzen.", "punkte": ["Jump-and-Run", "Drei Levels"], "bild": 1},
                                                           {"titel": "Was noch fehlt", "text": "Der Ton fehlt noch. Das wäre der nächste Schritt.", "punkte": ["Musik", "Geräusche"]}]}))
            return sagt("Danke fürs Zuhören.")
        return None

    def openai(self, d):
        letzte = d["input"][-1]
        if "keine eigene Maschine" in d.get("instructions", ""):
            schritt = sum(1 for x in d["input"] if x.get("type") == "function_call_output")
            folge = [("datei_schreiben", {"pfad": "../../ausbruch.txt", "inhalt": "böse"}),
                     ("datei_schreiben", {"pfad": "skizzen/held.svg", "inhalt": "<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64'><rect width='64' height='64' fill='#335'/><circle cx='32' cy='30' r='18' fill='#fa4'/></svg>"}),
                     ("dateien_auflisten", {})]
            if letzte.get("role") == "user" or letzte.get("type") == "function_call_output":
                if schritt < len(folge):
                    n, a = folge[schritt]
                    return [{"type": "response.completed", "response": {"status": "completed", "usage": {"input_tokens": 90, "output_tokens": 20},
                                                                        "output": [{"type": "function_call", "call_id": f"c{schritt}", "name": n, "arguments": json.dumps(a)}]}}]
        t = "Antwort vom Kollegen"
        return [{"type": "response.output_text.delta", "delta": t},
                {"type": "response.completed", "response": {"status": "completed", "usage": {"input_tokens": 50, "output_tokens": 9},
                                                           "output": [{"type": "message", "role": "assistant", "content": [{"type": "output_text", "text": t}]}]}}]


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
