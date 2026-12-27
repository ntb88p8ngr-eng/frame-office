"""Nachgebaute KI-Schnittstellen für den Selbsttest. Aufruf: python3 ki_attrappe.py PORT

Spricht Messages (Anthropic, als Stream) und Responses (OpenAI, als Stream), dazu Managed Agents, Files, Ton und GitHub-Inhalte. Kein echter Anbieter, kein Key nötig.
"""
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import cloud_attrappe as cloud

gesehen = []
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
        if self.path == "/v1/messages":
            return self.strom(self.claude(d))
        if self.path == "/v1/responses":
            return self.strom(self.openai(d))
        self.antwort(404, {"error": {"message": "unbekannt"}})

    def claude(self, d):
        letzte = d["messages"][-1]["content"]
        kopf = [{"type": "message_start", "message": {"id": "m", "usage": {"input_tokens": 100}}}]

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
