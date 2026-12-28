"""Erzeugt die App-Symbole (eigene Entwürfe) als SVG. Aufruf: python3 bauen.py"""
import os

HIER = os.path.dirname(os.path.abspath(__file__))
W = "#ffffff"


def icon(name, c1, c2, inhalt):
    open(os.path.join(HIER, name + ".svg"), "w").write(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">'
        f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></linearGradient></defs>'
        f'<rect x="0" y="0" width="256" height="256" rx="58" fill="url(#g)"/>{inhalt}</svg>')


def strich(d, b=14, f=W, extra=""):
    return f'<path d="{d}" fill="none" stroke="{f}" stroke-width="{b}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'


icon("steamlink", "#1f6f9e", "#0b1f38",
     f'<rect x="48" y="60" width="160" height="104" rx="14" fill="none" stroke="{W}" stroke-width="13"/>'
     f'<path d="M112 88 L112 136 L152 112 Z" fill="{W}" stroke="{W}" stroke-width="6" stroke-linejoin="round"/>'
     + strich("M92 200 Q128 178 164 200", 12) + f'<circle cx="128" cy="212" r="7" fill="{W}"/>')
icon("fenster", "#5a6275", "#262b38",
     f'<rect x="78" y="50" width="130" height="96" rx="12" fill="{W}" opacity=".45"/>'
     f'<rect x="46" y="92" width="134" height="104" rx="12" fill="{W}"/><rect x="46" y="92" width="134" height="26" rx="12" fill="#c4cbd9"/>'
     f'<circle cx="64" cy="105" r="5" fill="#f0603c"/><circle cx="82" cy="105" r="5" fill="#f2b23c"/>')
icon("notizen", "#ffd65c", "#f3a51d",
     f'<rect x="58" y="44" width="140" height="168" rx="16" fill="#fffaf0"/>'
     + strich("M82 88 H174", 9, "#d79a3a") + strich("M82 118 H174", 9, "#d9cdb4") + strich("M82 146 H174", 9, "#d9cdb4") + strich("M82 174 H138", 9, "#d9cdb4"))
icon("musik", "#ff6a4d", "#d61f56",
     strich("M102 178 V78 L182 60 V160", 14) + f'<ellipse cx="82" cy="180" rx="24" ry="19" fill="{W}"/><ellipse cx="162" cy="162" rx="24" ry="19" fill="{W}"/>')
icon("fotos", "#35c3b4", "#146d86",
     f'<rect x="44" y="58" width="168" height="140" rx="18" fill="{W}"/><circle cx="92" cy="102" r="17" fill="#f6b23b"/>'
     f'<path d="M58 184 L112 126 L144 158 L166 136 L200 184 Z" fill="#1a7f93" stroke="#1a7f93" stroke-width="6" stroke-linejoin="round"/>')
icon("dateien", "#4aa3ff", "#1c5fd0",
     f'<path d="M44 84 Q44 68 60 68 H104 L122 88 H196 Q212 88 212 104 V178 Q212 194 196 194 H60 Q44 194 44 178 Z" fill="{W}"/>'
     f'<path d="M44 116 H212" stroke="#9cc6f8" stroke-width="8"/>')
icon("uhr", "#2b2f3a", "#0c0e14",
     f'<circle cx="128" cy="128" r="84" fill="{W}"/>' + strich("M128 128 V76", 12, "#15181f") + strich("M128 128 L166 146", 12, "#15181f")
     + strich("M128 128 L92 168", 5, "#ff6a2a") + '<circle cx="128" cy="128" r="9" fill="#ff6a2a"/>')
icon("rechner", "#3c414e", "#171a21",
     "".join(f'<circle cx="{76 + c * 52}" cy="{80 + r * 50}" r="19" fill="{"#ff8a2a" if c == 2 else "#aeb5c4" if r == 0 else "#6d7587"}"/>' for r in range(3) for c in range(3)))
icon("wetter", "#4db1ff", "#1b62c9",
     '<circle cx="100" cy="98" r="36" fill="#ffd257"/>'
     f'<path d="M92 192 Q56 192 56 160 Q56 132 86 130 Q94 98 130 98 Q164 98 172 130 Q204 130 204 162 Q204 192 172 192 Z" fill="{W}"/>')
icon("licht", "#ff9a3d", "#c23a12",
     f'<path d="M128 46 Q180 46 180 98 Q180 126 160 144 Q154 150 154 162 H102 Q102 150 96 144 Q76 126 76 98 Q76 46 128 46 Z" fill="{W}"/>'
     + strich("M106 184 H150", 11) + strich("M114 206 H142", 11))
icon("malen", "#b86bff", "#5a2bc9",
     f'<path d="M168 50 L206 88 L112 182 L74 144 Z" fill="{W}"/><path d="M66 154 L102 190 L52 206 Z" fill="#ffd257" stroke="#ffd257" stroke-width="6" stroke-linejoin="round"/>')
icon("schlange", "#2fd07a", "#0b6b4c",
     strich("M64 176 H128 Q152 176 152 152 V120 Q152 96 176 96 H192", 26) + '<circle cx="190" cy="92" r="5" fill="#0b6b4c"/><circle cx="82" cy="90" r="16" fill="#ff5a3c"/>')
icon("einstellungen", "#a3abba", "#565e6e",
     strich("M56 88 H200", 12) + strich("M56 128 H200", 12) + strich("M56 168 H200", 12)
     + "".join(f'<circle cx="{x}" cy="{y}" r="19" fill="{W}" stroke="#6d7585" stroke-width="7"/>' for x, y in ((98, 88), (158, 128), (112, 168))))
icon("claude", "#f2b48c", "#c25a34",
     f'<path d="M66 62 H190 Q212 62 212 84 V150 Q212 172 190 172 H128 L88 208 V172 H66 Q44 172 44 150 V84 Q44 62 66 62 Z" fill="{W}"/>'
     + "".join(f'<circle cx="{x}" cy="117" r="11" fill="#c25a34"/>' for x in (92, 128, 164)))
icon("programme", "#30343f", "#12141a",
     "".join(f'<rect x="{58 + c * 76}" y="{58 + r * 76}" width="62" height="62" rx="16" fill="{f}"/>' for r, c, f in ((0, 0, "#ff8a3c"), (0, 1, "#5aa9ff"), (1, 0, "#4fd08a")))
     + strich("M165 142 V188 M142 165 H188", 14))
icon("desktop", "#4a90e8", "#12305f",
     f'<rect x="44" y="58" width="168" height="112" rx="14" fill="{W}"/><rect x="58" y="72" width="140" height="84" rx="4" fill="#2a63b8"/><rect x="70" y="84" width="60" height="42" rx="5" fill="{W}" opacity=".9"/><rect x="108" y="104" width="74" height="40" rx="5" fill="#ffb35c"/>' + strich("M100 200 H156 M128 172 V198", 12))
icon("youtube", "#e8504a", "#7c1220",
     f'<rect x="42" y="64" width="172" height="112" rx="24" fill="{W}"/><path d="M110 92 L156 120 L110 148 Z" fill="#c8302f"/>' + strich("M96 204 H160", 12))
icon("aufgaben", "#2fb59a", "#0a4a45",
     strich("M44 140 H84 L104 84 L136 188 L160 116 L172 140 H212", 17))
icon("team", "#7c6bff", "#3b2bb0",
     "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{W}" opacity="{o}"/><path d="M{x - b} {y + h} Q{x - b} {y + r + 8} {x} {y + r + 8} Q{x + b} {y + r + 8} {x + b} {y + h} Z" fill="{W}" opacity="{o}"/>'
             for x, y, r, b, h, o in ((76, 104, 20, 32, 74, .6), (180, 104, 20, 32, 74, .6), (128, 96, 28, 46, 104, 1))))
icon("ueberwachung", "#4a5bd8", "#1c2358",
     "".join(f'<rect x="{x}" y="{y}" width="{b}" height="{h}" rx="13" fill="{f}"/>' for x, y, b, h, f in ((48, 54, 94, 66, W), (154, 54, 54, 66, "#ffb347"), (48, 132, 54, 66, "#6fe0a0"), (114, 132, 94, 66, W)))
     + "".join(f'<circle cx="{x}" cy="{y}" r="9" fill="#3a49b8"/><path d="M{x - 15} {y + 28} Q{x} {y + 6} {x + 15} {y + 28} Z" fill="#3a49b8"/>' for x, y in ((95, 78), (143, 156), (179, 156))))
icon("app", "#20242f", "#07080c",
     strich("M52 196 H204", 14, "#ff7a2a") + f'<rect x="62" y="64" width="132" height="86" rx="12" fill="none" stroke="{W}" stroke-width="13"/>' + strich("M128 150 V194", 13))
for n, d in {"zurueck": "M150 60 L82 128 L150 196", "plus": "M128 60 V196 M60 128 H196", "loeschen": "M70 84 H186 M84 84 L92 200 H164 L172 84 M106 84 V62 H150 V84",
             "vor": "M106 60 L174 128 L106 196", "shift": "M128 56 L56 134 H94 V196 H162 V134 H200 Z", "rueck": "M96 66 H208 V190 H96 L42 128 Z M126 102 L176 154 M176 102 L126 154",
             "tastatur_zu": "M44 60 H212 V150 H44 Z M96 190 L128 214 L160 190", "wlan": "M40 110 Q128 34 216 110 M72 146 Q128 96 184 146 M104 180 Q128 160 152 180",
             "akku": "M36 84 H196 V172 H36 Z M216 112 V144", "lautsprecher": "M48 104 H84 L128 66 V190 L84 152 H48 Z M160 100 Q180 128 160 156 M186 78 Q220 128 186 178",
             "pause": "M92 60 V196 M164 60 V196", "voll": "M52 98 V52 H98 M158 52 H204 V98 M204 158 V204 H158 M98 204 H52 V158", "mikro": "M128 48 Q156 48 156 76 V120 Q156 148 128 148 Q100 148 100 120 V76 Q100 48 128 48 Z M70 118 Q70 178 128 178 Q186 178 186 118 M128 178 V212", "senden": "M128 200 V60 M70 116 L128 58 L186 116", "stopp": "M84 84 H172 V172 H84 Z", "schweben": "M52 84 H172 V164 H52 Z M196 72 L216 52 M216 52 V92 M216 52 H176", "hand": "M92 132 V72 Q92 56 106 56 Q120 56 120 72 V116 M120 112 V84 Q120 70 134 70 Q148 70 148 84 V120 M148 116 V96 Q148 84 160 84 Q174 84 174 98 V152 Q174 206 128 206 Q100 206 84 176 L62 138 Q70 122 92 140", "kino": "M44 64 H212 V160 H44 Z M80 200 H176", "bogen": "M44 72 Q128 104 212 72 V184 Q128 152 44 184 Z", "griff": "M60 128 H196", "tastatur": "M44 76 H212 V180 H44 Z M76 108 H78 M112 108 H114 M148 108 H150 M180 108 H182 M92 148 H164", "zu": "M72 72 L184 184 M184 72 L72 184", "neu": "M200 128 A72 72 0 1 1 176 74 M180 36 V80 H136"}.items():
    open(os.path.join(HIER, "z_" + n + ".svg"), "w").write(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256">{strich(d, 20)}</svg>')
open(os.path.join(HIER, "z_play.svg"), "w").write(
    f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256"><path d="M88 56 L204 128 L88 200 Z" fill="{W}" stroke="{W}" stroke-width="16" stroke-linejoin="round"/></svg>')
