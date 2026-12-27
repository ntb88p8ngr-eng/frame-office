"""Nachgebaute KI-Schnittstellen für den Selbsttest. Aufruf: python3 ki_attrappe.py PORT

Spricht Messages (Anthropic, als Stream) und Responses (OpenAI, als Stream). Kein echter Anbieter, kein Key nötig.
"""
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

gesehen = []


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
        key = self.headers.get("x-api-key") or self.headers.get("Authorization", "")
        if "falsch" in key:
            return self.antwort(401, {"type": "error", "error": {"type": "authentication_error", "message": "invalid x-api-key"}})
        if self.path.startswith("/v1/models"):
            return self.antwort(200, {"data": [{"id": "claude-sonnet-5-6", "display_name": "Claude Sonnet 5.6"}, {"id": "claude-opus-5-6", "display_name": "Claude Opus 5.6"},
                                               {"id": "gpt-6", "display_name": "GPT-6"}]})
        self.antwort(404, {"error": {"message": "unbekannt"}})

    def do_POST(self):
        d = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        gesehen.append({"pfad": self.path, "inhalt": d})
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

    def openai(self, d):
        t = "Antwort vom Kollegen"
        return [{"type": "response.output_text.delta", "delta": t},
                {"type": "response.completed", "response": {"status": "completed", "usage": {"input_tokens": 50, "output_tokens": 9},
                                                           "output": [{"type": "message", "role": "assistant", "content": [{"type": "output_text", "text": t}]}]}}]


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
