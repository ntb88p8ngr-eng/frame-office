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
icon("chatgpt", "#20b696", "#086657",
     strich("M89 180 L64 203 V164 Q41 149 41 119 C41 78 79 48 128 48 C177 48 215 78 215 119 C215 160 177 190 128 190 Q107 190 89 180 Z", 13)
     + strich("M86 118 H100 L112 94 L130 142 L144 110 L153 118 H170", 11))
icon("programme", "#30343f", "#12141a",
     "".join(f'<rect x="{58 + c * 76}" y="{58 + r * 76}" width="62" height="62" rx="16" fill="{f}"/>' for r, c, f in ((0, 0, "#ff8a3c"), (0, 1, "#5aa9ff"), (1, 0, "#4fd08a")))
     + strich("M165 142 V188 M142 165 H188", 14))
icon("desktop", "#4a90e8", "#12305f",
     f'<rect x="44" y="58" width="168" height="112" rx="14" fill="{W}"/><rect x="58" y="72" width="140" height="84" rx="4" fill="#2a63b8"/><rect x="70" y="84" width="60" height="42" rx="5" fill="{W}" opacity=".9"/><rect x="108" y="104" width="74" height="40" rx="5" fill="#ffb35c"/>' + strich("M100 200 H156 M128 172 V198", 12))
icon("youtube", "#e8504a", "#7c1220",
     f'<rect x="42" y="64" width="172" height="112" rx="24" fill="{W}"/><path d="M110 92 L156 120 L110 148 Z" fill="#c8302f"/>' + strich("M96 204 H160", 12))
icon("aufgaben", "#2fb59a", "#0a4a45",
     strich("M44 140 H84 L104 84 L136 188 L160 116 L172 140 H212", 17))
icon("spotify", "#2b3a33", "#0d1411",
     strich("M62 150 V132 Q62 68 128 68 Q194 68 194 132 V150", 15, "#3ddc84")
     + f'<rect x="46" y="136" width="38" height="62" rx="17" fill="{W}"/><rect x="172" y="136" width="38" height="62" rx="17" fill="{W}"/>'
     + strich("M108 158 V176 M128 142 V192 M148 154 V180", 11, "#3ddc84"))
icon("finanzen", "#1d8f72", "#0b3446",
     f'<rect x="54" y="150" width="28" height="48" rx="8" fill="{W}" opacity=".55"/><rect x="96" y="126" width="28" height="72" rx="8" fill="{W}" opacity=".55"/><rect x="138" y="138" width="28" height="60" rx="8" fill="{W}" opacity=".55"/><rect x="180" y="102" width="28" height="96" rx="8" fill="{W}" opacity=".55"/>'
     + strich("M56 116 L104 84 L146 102 L200 54", 14, "#ffd257") + strich("M166 52 H202 V88", 14, "#ffd257"))
icon("insight", "#6a5cd6", "#251a57",
     f'<circle cx="104" cy="112" r="56" fill="none" stroke="{W}" stroke-width="22" opacity=".35"/>' + strich("M104 56 A56 56 0 0 1 152.5 140", 22, "#ffb84d")
     + "".join(f'<rect x="{x}" y="{y}" width="24" height="{202 - y}" rx="7" fill="{f}"/>' for x, y, f in ((116, 156, W), (150, 122, W), (184, 86, "#6fe0a0"))))
# Verzweigung mit Commits, kein Markenzeichen
icon("github", "#3a4252", "#12151c",
     strich("M88 72 V184", 14) + strich("M88 144 Q88 116 124 116 Q168 116 168 92 V84", 14)
     + f'<circle cx="88" cy="64" r="21" fill="{W}"/><circle cx="88" cy="192" r="21" fill="{W}"/><circle cx="168" cy="70" r="21" fill="#5fd38a"/>')
# Obstkorb: Apfel, Birne und Trauben hinter einem geflochtenen Korb
icon("fruitbasket", "#ffb25a", "#e0523a",
     strich("M62 132 Q62 44 128 44 Q194 44 194 132", 11, "#8a4a22")
     + '<circle cx="96" cy="112" r="33" fill="#e2333b"/><path d="M96 82 Q98 68 110 62" fill="none" stroke="#5b3217" stroke-width="6" stroke-linecap="round"/><path d="M104 76 Q118 62 130 72 Q120 86 104 76 Z" fill="#58b947"/>'
     + "".join(f'<circle cx="{x}" cy="{y}" r="15" fill="#7b4bd1"/>' for x, y in ((168, 86), (188, 100), (164, 108), (186, 122), (148, 98)))
     + '<path d="M132 92 Q146 92 148 110 Q162 120 158 140 H106 Q102 120 116 110 Q118 92 132 92 Z" fill="#f4d03c"/>'
     + f'<path d="M44 128 H212 L196 200 Q194 210 184 210 H72 Q62 210 60 200 Z" fill="#fff3df"/><rect x="38" y="122" width="180" height="22" rx="11" fill="{W}"/>'
     + "".join(strich(f"M{x} 146 L{x + d} 208", 6, "#dba970") for x, d in ((78, 6), (102, 3), (128, 0), (154, -3), (178, -6)))
     + strich("M54 166 H202", 6, "#dba970") + strich("M58 187 H198", 6, "#dba970"))
icon("poster", "#f0668c", "#7a1f58",
     f'<rect x="66" y="44" width="124" height="168" rx="10" fill="{W}"/><rect x="80" y="58" width="96" height="104" rx="4" fill="#2b1b4d"/><circle cx="128" cy="104" r="27" fill="#ffb347"/>'
     + '<path d="M80 162 V138 L104 112 L126 138 L146 120 L176 150 V162 Z" fill="#7a3fa0"/>' + strich("M88 180 H168", 9, "#7a1f58") + strich("M104 197 H152", 7, "#c58aa9"))
icon("team", "#7c6bff", "#3b2bb0",
     "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{W}" opacity="{o}"/><path d="M{x - b} {y + h} Q{x - b} {y + r + 8} {x} {y + r + 8} Q{x + b} {y + r + 8} {x + b} {y + h} Z" fill="{W}" opacity="{o}"/>'
             for x, y, r, b, h, o in ((76, 104, 20, 32, 74, .6), (180, 104, 20, 32, 74, .6), (128, 96, 28, 46, 104, 1))))
icon("ueberwachung", "#4a5bd8", "#1c2358",
     "".join(f'<rect x="{x}" y="{y}" width="{b}" height="{h}" rx="13" fill="{f}"/>' for x, y, b, h, f in ((48, 54, 94, 66, W), (154, 54, 54, 66, "#ffb347"), (48, 132, 54, 66, "#6fe0a0"), (114, 132, 94, 66, W)))
     + "".join(f'<circle cx="{x}" cy="{y}" r="9" fill="#3a49b8"/><path d="M{x - 15} {y + 28} Q{x} {y + 6} {x + 15} {y + 28} Z" fill="#3a49b8"/>' for x, y in ((95, 78), (143, 156), (179, 156))))
icon("app", "#20242f", "#07080c",
     strich("M52 196 H204", 14, "#ff7a2a") + f'<rect x="62" y="64" width="132" height="86" rx="12" fill="none" stroke="{W}" stroke-width="13"/>' + strich("M128 150 V194", 13))
for n, d in {"zurueck": "M150 60 L82 128 L150 196", "plus": "M128 60 V196 M60 128 H196", "loeschen": "M70 84 H186 M84 84 L92 200 H164 L172 84 M106 84 V62 H150 V84",
             "vor": "M106 60 L174 128 L106 196", "shift": "M128 56 L56 134 H94 V196 H162 V134 H200 Z", "anfang": "M72 64 V192 M196 66 L104 128 L196 190 Z", "rueck": "M96 66 H208 V190 H96 L42 128 Z M126 102 L176 154 M176 102 L126 154",
             "tastatur_zu": "M44 60 H212 V150 H44 Z M96 190 L128 214 L160 190", "wlan": "M40 110 Q128 34 216 110 M72 146 Q128 96 184 146 M104 180 Q128 160 152 180",
             "akku": "M36 84 H196 V172 H36 Z M216 112 V144", "lautsprecher": "M48 104 H84 L128 66 V190 L84 152 H48 Z M160 100 Q180 128 160 156 M186 78 Q220 128 186 178",
             "pause": "M92 60 V196 M164 60 V196", "voll": "M52 98 V52 H98 M158 52 H204 V98 M204 158 V204 H158 M98 204 H52 V158", "mikro": "M128 48 Q156 48 156 76 V120 Q156 148 128 148 Q100 148 100 120 V76 Q100 48 128 48 Z M70 118 Q70 178 128 178 Q186 178 186 118 M128 178 V212", "senden": "M128 200 V60 M70 116 L128 58 L186 116", "stopp": "M84 84 H172 V172 H84 Z", "schweben": "M52 84 H172 V164 H52 Z M196 72 L216 52 M216 52 V92 M216 52 H176", "hand": "M92 132 V72 Q92 56 106 56 Q120 56 120 72 V116 M120 112 V84 Q120 70 134 70 Q148 70 148 84 V120 M148 116 V96 Q148 84 160 84 Q174 84 174 98 V152 Q174 206 128 206 Q100 206 84 176 L62 138 Q70 122 92 140", "kino": "M44 64 H212 V160 H44 Z M80 200 H176", "bogen": "M44 72 Q128 104 212 72 V184 Q128 152 44 184 Z", "griff": "M60 128 H196", "einfuegen": "M96 64 H64 V208 H192 V64 H160 M96 48 H160 V84 H96 Z M100 128 H156 M100 162 H140", "handy": "M84 44 H172 V212 H84 Z M116 184 H140", "tastatur": "M44 76 H212 V180 H44 Z M76 108 H78 M112 108 H114 M148 108 H150 M180 108 H182 M92 148 H164", "zu": "M72 72 L184 184 M184 72 L72 184", "groesse": "M60 100 V60 H100 M196 156 V196 H156 M60 60 L112 112 M196 196 L144 144", "suche": "M112 56 A56 56 0 1 1 111 56 M154 154 L202 202", "haken": "M56 136 L106 184 L200 76", "laden": "M128 52 V152 M84 112 L128 156 L172 112 M56 172 V200 H200 V172",
             "zufall": "M44 84 H84 L164 180 H212 M44 180 H84 L104 156 M144 104 L164 84 H212 M188 58 L214 84 L188 110 M188 154 L214 180 L188 206", "schleife": "M60 128 V100 Q60 76 84 76 H196 M172 50 L198 76 L172 102 M196 128 V156 Q196 180 172 180 H60 M84 154 L58 180 L84 206",
             "schleife_eins": "M60 128 V100 Q60 76 84 76 H196 M172 50 L198 76 L172 102 M196 128 V156 Q196 180 172 180 H60 M84 154 L58 180 L84 206 M116 116 L130 106 V152", "neu": "M200 128 A72 72 0 1 1 176 74 M180 36 V80 H136"}.items():
    open(os.path.join(HIER, "z_" + n + ".svg"), "w").write(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256">{strich(d, 20)}</svg>')
open(os.path.join(HIER, "z_play.svg"), "w").write(
    f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256"><path d="M88 56 L204 128 L88 200 Z" fill="{W}" stroke="{W}" stroke-width="16" stroke-linejoin="round"/></svg>')
# Zeichen für die Auswahl der Widgets
KREIS = "M128 52 A76 76 0 1 1 127 52"
for n, d in {"uhr": KREIS + " M128 84 V128 L160 148", "wetter": "M84 188 Q52 188 52 158 Q52 130 82 128 Q90 92 128 92 Q164 92 172 128 Q204 130 204 160 Q204 188 174 188 Z", "musik": "M104 176 V76 L180 60 V160 M104 176 A22 18 0 1 1 103 170 M180 160 A22 18 0 1 1 179 154",
             "finanzen": "M52 184 L104 124 L144 152 L204 76 M164 72 H206 V114", "kalender": "M56 72 H200 V200 H56 Z M56 112 H200 M92 48 V84 M164 48 V84", "notiz": "M64 48 H192 V208 H64 Z M92 92 H164 M92 128 H164 M92 164 H132",
             "system": "M40 140 H84 L104 84 L140 188 L164 116 L176 140 H216", "agents": "M128 60 A28 28 0 1 1 127 60 M68 200 Q68 140 128 140 Q188 140 188 200", "schnell": "M144 40 L76 140 H124 L112 216 L184 112 H134 Z", "weltuhr": KREIS + " M52 128 H204 M128 52 Q172 128 128 204 Q84 128 128 52", "commits": "M88 88 V168 M88 136 Q88 116 118 116 Q168 116 168 92 M88 60 A18 18 0 1 1 87 60 M88 176 A18 18 0 1 1 87 176 M168 56 A18 18 0 1 1 167 56", "foto": "M48 64 H208 V192 H48 Z M56 184 L104 128 L136 160 L160 138 L200 180 M164 96 A8 8 0 1 1 163 96"}.items():
    open(os.path.join(HIER, "w_" + n + ".svg"), "w").write(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 256 256">{strich(d, 17)}</svg>')
icon("testraum", "#1d8a93", "#0b2f3a",
     f'<path d="M52 92 H204 V188 H52 Z" fill="none" stroke="{W}" stroke-width="13" stroke-linejoin="round"/>'
     + strich("M82 96 V184 M174 96 V184", 9, W, 'opacity=".55"') + f'<path d="M112 114 L112 166 L154 140 Z" fill="#ffb03a" stroke="#ffb03a" stroke-width="7" stroke-linejoin="round"/>'
     + strich("M96 92 V66 H160 V92", 12))
icon("kino", "#b3202c", "#3a070f",
     f'<path d="M50 60 H206 V160 H50 Z" fill="{W}" opacity=".95"/>' + f'<path d="M112 84 L112 136 L156 110 Z" fill="#b3202c" stroke="#b3202c" stroke-width="7" stroke-linejoin="round"/>'
     + f'<path d="M66 204 a18 18 0 0 1 36 0 Z M110 204 a18 18 0 0 1 36 0 Z M154 204 a18 18 0 0 1 36 0 Z" fill="#ffb03a"/>')
icon("modelle", "#1b6fa8", "#0a2238",
     f'<path d="M128 44 L196 82 V160 L128 198 L60 160 V82 Z M60 82 L128 120 L196 82 M128 120 V198" fill="none" stroke="{W}" stroke-width="13" stroke-linejoin="round"/>'
     + '<path d="M70 222 H186" fill="none" stroke="#ffb03a" stroke-width="12" stroke-linecap="round"/>')
