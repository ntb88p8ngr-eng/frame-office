"""Zeichnet alle Bilder für die Wände in eine Textur: Whiteboards, Plakate, Schilder, Gerätefronten.

Aufruf: python3 bilder.py ZIEL.png     Alles eigene Entwürfe. ORTE nennt die Felder (x, y, Breite, Höhe) in Pixeln.
"""
import math
import random
import sys

G = 2048
ORTE = {
    "tafel1": (0, 0, 1024, 512), "tafel2": (1024, 0, 1024, 512),
    "plakat1": (0, 512, 384, 512), "plakat2": (384, 512, 384, 512), "plakat3": (768, 512, 384, 512),
    "plakat4": (1152, 512, 384, 512), "plakat5": (1536, 512, 384, 512), "strich": (1920, 512, 128, 512),
    "plakat6": (0, 1024, 384, 512), "automat": (384, 1024, 512, 1024), "spiel_kopf": (896, 1024, 512, 192), "spiel_seite": (896, 1216, 320, 640),
    "schild_a": (1408, 1024, 320, 128), "schild_b": (1728, 1024, 320, 128), "schild_leiter": (1408, 1152, 320, 128), "schild_kantine": (1728, 1152, 320, 128),
    "schild_wc": (1408, 1280, 320, 128), "schild_fit": (1728, 1280, 320, 128), "plan": (1216, 1408, 832, 448),
    "server": (0, 1536, 384, 512), "lautsprecher": (1216, 1856, 192, 192), "zettel": (1408, 1856, 640, 192), "band": (896, 1856, 320, 192),
    "schild_archiv": (1216, 1216, 192, 77), "schild_meeting": (1216, 1294, 192, 77),
}


def text(x, y, s, g, f="#111", w=600, a="start", extra=""):
    return f'<text x="{x}" y="{y}" font-family="Inter" font-size="{g}" font-weight="{w}" fill="{f}" text-anchor="{a}" {extra}>{s}</text>'


def hand(x, y, s, g, f, w=500):
    return text(x, y, s, g, f, w, extra='font-style="italic"')


def linie(p, f, b=5, zu=False, fuell="none"):
    d = "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in p) + ("Z" if zu else "")
    return f'<path d="{d}" fill="{fuell}" stroke="{f}" stroke-width="{b}" stroke-linecap="round" stroke-linejoin="round"/>'


def kasten(x, y, b, h, f, r=8, s=None, sb=4):
    return f'<rect x="{x}" y="{y}" width="{b}" height="{h}" rx="{r}" fill="{f}"' + (f' stroke="{s}" stroke-width="{sb}"' if s else "") + "/>"


def kreis(x, y, r, f, s=None, sb=4):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}"' + (f' stroke="{s}" stroke-width="{sb}"' if s else "") + "/>"


def pixel(x, y, k, muster, farben):
    return "".join(kasten(x + i * k, y + j * k, k + .4, k + .4, farben[c], 0) for j, z in enumerate(muster) for i, c in enumerate(z) if c != ".")


def pfeil(a, b, f, s=5):
    w = math.atan2(b[1] - a[1], b[0] - a[0])
    k = [(b[0] - 18 * math.cos(w + d), b[1] - 18 * math.sin(w + d)) for d in (-.45, .45)]
    return linie([a, b], f, s) + linie([k[0], b, k[1]], f, s)


def tafel1():
    r = kasten(0, 0, 1024, 512, "#e9ebec", 0)
    B, R, K, GR = "#1c4fa8", "#c02a24", "#22262b", "#1f7d43"
    r += hand(40, 62, "Kernschleife v7", 44, K, 700)
    pos = {"Planen": (150, 170), "Bauen": (400, 130), "Testen": (420, 330), "Freuen": (150, 350)}
    for n, (x, y) in pos.items():
        r += f'<ellipse cx="{x}" cy="{y}" rx="92" ry="44" fill="none" stroke="{B}" stroke-width="5"/>' + text(x, y + 11, n, 32, B, 600, "middle")
    r += pfeil((245, 160), (308, 140), K) + pfeil((415, 178), (420, 282), K) + pfeil((326, 340), (246, 350), K) + pfeil((140, 302), (145, 218), K)
    r += hand(530, 250, "← Bug? Feature!", 28, R)
    r += hand(620, 66, "Sprunghöhe", 34, GR, 700) + hand(620, 118, "h = v² / 2g", 40, K) + hand(620, 168, "v = √(2·9,81·h)", 36, K)
    r += linie([(620, 470), (620, 300), (620, 470), (985, 470)], K, 4)
    r += linie([(620 + i * 3.6, 470 - 150 * math.sin(math.pi * i / 100)) for i in range(101)], R, 6)
    for i in range(0, 101, 20):
        r += kreis(620 + i * 3.6, 470 - 150 * math.sin(math.pi * i / 100), 8, R)
    r += hand(840, 300, "Spaß!", 32, R, 700) + hand(40, 470, "TODO: Kaffee, Kollision, Kuchen", 32, GR)
    return r


def tafel2():
    r = kasten(0, 0, 1024, 512, "#e9ebec", 0)
    K, B, R = "#22262b", "#1c4fa8", "#c02a24"
    for i, t in enumerate(["Offen", "In Arbeit", "Fertig"]):
        r += text(60 + i * 220, 56, t, 34, K, 700)
        if i:
            r += linie([(40 + i * 220, 24), (40 + i * 220, 480)], K, 3)
    random.seed(4)
    for i, n in enumerate((4, 3, 5)):
        for k in range(n):
            f = random.choice(["#ffd84a", "#ff9ec0", "#8fe08a", "#8ecbff", "#ffb35c"])
            x, y, w = 52 + i * 220 + (k % 2) * 92, 80 + (k // 2) * 118 + random.randint(-5, 5), random.randint(-5, 5)
            r += f'<g transform="rotate({w} {x + 40} {y + 45})">' + kasten(x, y, 82, 92, f, 2)
            for q in range(3):
                r += linie([(x + 10, y + 24 + q * 20), (x + random.randint(38, 70), y + 24 + q * 20)], "#333", 4)
            r += "</g>"
    r += hand(720, 60, "Level 3", 36, B, 700)
    m = ["##########", "#..#.....#", "#..#..#..#", "#.....#..#", "####..#..#", "#.....#..#", "##########"]
    for j, z in enumerate(m):
        for i, c in enumerate(z):
            if c == "#":
                r += kasten(716 + i * 28, 84 + j * 28, 26, 26, B, 2)
    r += kreis(756, 126, 10, R) + pfeil((775, 126), (775, 200), R, 4) + text(955, 120, "★", 34, "#d99a00", 700, "middle")
    r += hand(716, 330, "Spieler findet Schatz", 26, K) + hand(716, 366, "in 3 min 10 s", 26, K)
    r += linie([(716, 470), (760, 440), (804, 452), (850, 400), (900, 412), (970, 380)], "#1f7d43", 6) + hand(716, 420, "FPS", 24, "#1f7d43")
    return r


def plakat1():                                   # Pixelschiff
    f = {"a": "#ff7a2a", "b": "#ffd29a", "c": "#c23a1a", "d": "#6ee6ff"}
    m = ["......aa......", ".....abba.....", ".....abba.....", "....aabbaa....", "....addda.....".replace("addda.", "adddda"), "...aaddddaa...", "..aaabbbbaaa..", ".aaaabbbbaaaa.",
         "aa.aabbbbaa.aa", "a..acbbbbca..a", "...cc.cc.cc...", "...c..cc..c...", "......cc......"]
    r = kasten(0, 0, 384, 512, "#0b1026", 0)
    random.seed(2)
    for _ in range(70):
        r += kasten(random.randint(0, 380), random.randint(0, 400), 4, 4, random.choice(["#fff", "#8ab4ff", "#ffcf9a"]), 0)
    return r + pixel(52, 70, 20, m, f) + text(192, 420, "WEITER,", 54, "#ffd29a", 900, "middle") + text(192, 474, "NUR WEITER", 44, "#ff7a2a", 900, "middle")


def plakat2():                                   # Berge bei Nacht
    r = '<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1b1140"/><stop offset=".6" stop-color="#b8386a"/><stop offset="1" stop-color="#ff9a4a"/></linearGradient></defs>'
    r += '<rect width="384" height="512" fill="url(#g)"/>' + kreis(192, 235, 88, "#ffd27a")
    for i in range(6):
        r += kasten(96, 238 + i * 16, 192, 3 + i * 1.6, "#d9506a", 0)
    r += linie([(0, 330), (70, 250), (120, 300), (190, 210), (260, 310), (320, 260), (384, 330), (384, 512), (0, 512)], "none", 0, True, "#2a1450")
    r += linie([(0, 390), (90, 320), (170, 380), (250, 310), (384, 400), (384, 512), (0, 512)], "none", 0, True, "#170a33")
    return r + text(192, 462, "ETAGE 42", 56, "#ffe9c8", 900, "middle") + text(192, 492, "Aussicht inklusive", 22, "#ffb98a", 600, "middle")


def plakat3():                                   # Bauplan eines Controllers
    r = kasten(0, 0, 384, 512, "#123a6b", 0)
    for i in range(0, 390, 24):
        r += linie([(i, 0), (i, 512)], "#1d4c86", 1)
    for i in range(0, 520, 24):
        r += linie([(0, i), (384, i)], "#1d4c86", 1)
    W = "#e7f1ff"
    r += f'<path d="M96 200 Q60 200 48 262 Q36 344 74 350 Q104 352 122 310 L262 310 Q280 352 310 350 Q348 344 336 262 Q324 200 288 200 Z" fill="none" stroke="{W}" stroke-width="4"/>'
    r += kreis(112, 250, 24, "none", W, 3) + kreis(232, 288, 20, "none", W, 3) + kreis(152, 288, 20, "none", W, 3)
    for x, y in ((272, 226), (296, 250), (272, 274), (248, 250)):
        r += kreis(x, y, 10, "none", W, 3)
    r += linie([(112, 250), (60, 130), (150, 130)], W, 2) + text(64, 120, "Daumen hoch", 20, W, 500) + linie([(296, 250), (330, 150)], W, 2) + text(250, 140, "Wichtig", 20, W, 500)
    return r + text(32, 60, "BAUPLAN 07", 38, W, 800) + text(32, 440, "Gehäuse, zweiteilig", 22, W, 500) + text(32, 470, "Maßstab 1 : Spaß", 22, W, 500)


def plakat4():                                   # Periodensystem der Spielideen
    r = kasten(0, 0, 384, 512, "#f1ead9", 0) + text(192, 52, "ELEMENTE", 40, "#222", 900, "middle") + text(192, 78, "guter Spiele", 22, "#555", 600, "middle")
    e = ["Sp", "Lv", "Xp", "Hp", "Mp", "Cr", "Bo", "Ge", "Sc", "Kr", "Tu", "Ko", "Ri", "Zu", "Ka", "Fl", "Wu", "Pu", "La", "Ho"]
    f = ["#e8603c", "#f0a93a", "#4aa37c", "#3e7cb8", "#8a5fb0"]
    for i, s in enumerate(e):
        x, y = 26 + i % 4 * 84, 98 + i // 4 * 78
        r += kasten(x, y, 78, 72, f[i // 4], 5) + text(x + 39, y + 46, s, 34, "#fff", 800, "middle") + text(x + 7, y + 17, i + 1, 13, "#fff", 600)
    return r


def plakat5():
    r = kasten(0, 0, 384, 512, "#111418", 0)
    f = {"b": "#c9d3dc", "k": "#7c4a24", "d": "#5a6570", "s": "#8a9aa8"}
    m = ["...s..s..s..", "..s..s..s...", "...s..s..s..", "............", ".bbbbbbbbb..", ".bkkkkkkkbbb", ".bbbbbbbbb.b", ".bbbbbbbbb.b", ".bbbbbbbbbbb", ".bbbbbbbbb..", "..bbbbbbb...", "ddddddddddd."]
    return r + pixel(60, 86, 22, m, f) + text(192, 60, "FEHLER 418", 44, "#ff7a2a", 900, "middle") + text(192, 408, "Kaffee nicht gefunden.", 27, "#e9edf1", 700, "middle") + \
        text(192, 446, "Bitte Kanne neu starten", 22, "#9aa6b1", 500, "middle") + text(192, 474, "und zehn Minuten warten.", 22, "#9aa6b1", 500, "middle")


def plakat6():                                   # Rakete
    r = kasten(0, 0, 384, 512, "#e85a2c", 0) + kreis(192, 236, 150, "#f7c46a")
    r += '<path d="M192 78 Q246 150 240 292 L144 292 Q138 150 192 78Z" fill="#f6f2e8"/><path d="M144 236 L104 318 L144 306Z M240 236 L280 318 L240 306Z" fill="#23304a"/>'
    r += kreis(192, 180, 24, "#23304a") + kreis(192, 180, 15, "#7ecbe8") + '<path d="M162 296 Q192 420 222 296Z" fill="#fff2c0"/>'
    return r + text(192, 448, "MACH ES", 50, "#fff7e6", 900, "middle") + text(192, 490, "EINFACH", 50, "#23304a", 900, "middle")


def automat():
    r = kasten(0, 0, 512, 1024, "#15181d", 0) + kasten(24, 24, 464, 90, "#ff6a1f", 14) + text(256, 86, "SNACK-LAGER", 50, "#fff7ec", 900, "middle")
    r += kasten(24, 134, 350, 690, "#e9f2f7", 10)
    random.seed(9)
    f = ["#e8423c", "#f2b632", "#3aa56e", "#3c7fd0", "#8f56c0", "#f07a2a", "#e85a9a"]
    for z in range(6):
        y = 152 + z * 112
        for s in range(5):
            c, x = random.choice(f), 40 + s * 66
            if z < 3:
                r += kasten(x, y, 52, 78, c, 8) + kasten(x + 6, y + 24, 40, 26, "#ffffff", 4) + kreis(x + 26, y + 37, 8, c)
            else:
                r += kasten(x + 10, y + 6, 32, 72, c, 9) + kasten(x + 17, y - 4, 18, 14, "#dfe6ea", 3) + kasten(x + 10, y + 32, 32, 20, "#fff", 0)
        r += kasten(30, y + 82, 338, 10, "#8b98a3", 3)
    r += kasten(396, 150, 92, 120, "#05070a", 8) + text(442, 220, "2,50", 34, "#5dff9a", 700, "middle")
    for i in range(12):
        r += kasten(400 + i % 3 * 30, 300 + i // 3 * 36, 24, 28, "#39424d", 5) + text(412 + i % 3 * 30, 321 + i // 3 * 36, "123456789C0E"[i], 18, "#fff", 700, "middle")
    return r + kasten(400, 470, 84, 16, "#000", 6) + kasten(24, 850, 464, 130, "#05070a", 12) + text(256, 926, "Bitte drücken und staunen", 26, "#6c7783", 600, "middle")


def spiel_kopf():
    return kasten(0, 0, 512, 192, "#120a2a", 0) + kasten(12, 12, 488, 168, "none", 16, "#ff6a1f", 7) + text(256, 118, "NEON-SCHLANGE", 51, "#5dffb0", 900, "middle") + text(256, 156, "1 Spieler  ·  1 Leben  ·  0 Ausreden", 20, "#ffb98a", 600, "middle")


def spiel_seite():
    r = kasten(0, 0, 320, 640, "#120a2a", 0)
    p = [(40, 600), (40, 480), (280, 480), (280, 340), (90, 340), (90, 200), (250, 200), (250, 90)]
    return r + linie(p, "#1d6a52", 54) + linie(p, "#5dffb0", 36) + kreis(250, 86, 34, "#5dffb0") + kreis(240, 78, 7, "#120a2a") + kreis(262, 78, 7, "#120a2a") + kreis(120, 90, 22, "#ff4a3a")


def schild(t, u, f, k=1.0):
    return lambda: f'<g transform="scale({k})">' + kasten(0, 0, 320, 128, "#14171c", 0) + kasten(0, 0, 14, 128, f, 0) + text(34, 66, t, 40, "#f4f6f8", 800) + text(34, 102, u, 24, "#9aa4af", 500) + "</g>"


def plan():
    r = kasten(0, 0, 832, 448, "#f7f4ec", 0) + text(30, 60, "So läuft das hier", 42, "#1b1e24", 900)
    f = ["#e8603c", "#f0a93a", "#4aa37c", "#3e7cb8", "#8a5fb0"]
    for i, (a, b) in enumerate((("Idee", "auf Serviette"), ("Prototyp", "hässlich, schnell"), ("Spielen", "alle zusammen"), ("Kürzen", "die Hälfte weg"), ("Fertig", "wirklich jetzt"))):
        x = 34 + i * 158
        r += kasten(x, 130, 140, 170, f[i], 16) + text(x + 70, 196, i + 1, 56, "#fff", 900, "middle") + text(x + 70, 242, a, 26, "#fff", 800, "middle") + text(x + 70, 272, b, 16, "#fff", 500, "middle")
    return r + text(30, 366, "Und dann von vorn. Jedes Mal ein bisschen besser.", 28, "#444", 600) + text(30, 408, "Kuchen gibt es donnerstags.", 24, "#888", 500)


def server():
    r = kasten(0, 0, 384, 512, "#0c0e12", 0)
    for i in range(14):
        y = 10 + i * 36
        r += kasten(12, y, 360, 31, "#1a1e25", 3, "#2a303a", 1.5)
        for k in range(22):
            r += kasten(120 + k * 9, y + 8, 5, 15, "#0a0c10", 1)
        r += kasten(22, y + 10, 40, 11, "#2c343f", 2)
    return r


def strich():                                    # Holzlineal für die Größe der Belegschaft
    r = kasten(0, 0, 128, 512, "#d8b078", 0)
    for i in range(33):
        r += linie([(0, 16 + i * 15), (60 if i % 4 == 0 else 30, 16 + i * 15)], "#3a2410", 3)
    return r


def lautsprecher():
    r = kasten(0, 0, 192, 192, "#0d0f13", 0)
    return r + kreis(96, 96, 84, "#1b1f26", "#333b46", 5) + kreis(96, 96, 56, "#101318", "#262d36", 4) + kreis(96, 96, 22, "#2a313b")


def zettel():
    r = kasten(0, 0, 640, 192, "#b98d5a", 0)
    random.seed(5)
    t = ["Wer hat meinen\nJoghurt?", "Katze entlaufen\n(war nie da)", "Suche Band,\nspiele Triangel", "Yoga: Mittwoch\nKeller", "Drucker: bitte\nnicht füttern", "Kickerturnier!\nEinsatz: Kekse"]
    for i, s in enumerate(t):
        x, w = 18 + i * 103, random.randint(-6, 6)
        r += f'<g transform="rotate({w} {x + 46} 90)">' + kasten(x, 36, 94, 110, random.choice(["#fff6c8", "#ffe0ea", "#dff3ff", "#e6ffd9", "#fff"]), 1)
        for k, z in enumerate(s.split("\n")):
            r += text(x + 47, 84 + k * 18, z, 11.5, "#333", 600, "middle")
        r += kreis(x + 47, 44, 6, random.choice(["#d22", "#26c", "#2a4"])) + "</g>"
    return r


def band():
    return kasten(0, 0, 320, 192, "#ff6a1f", 0) + text(160, 92, "ZUM SPIELEN", 40, "#fff7ec", 900, "middle") + text(160, 140, "HIER DRÜCKEN", 36, "#2a1206", 900, "middle")


MALER = {"schild_a": schild("Team Ost", "Vier Plätze, viel Kaffee", "#ff6a1f"), "schild_b": schild("Team West", "Vier Plätze, mehr Kaffee", "#4aa3ff"),
         "schild_leiter": schild("Büroleitung", "Hat den Überblick", "#ffd24a"), "schild_kantine": schild("Cafeteria", "Kuchen am Donnerstag", "#5dd68a"),
         "schild_wc": schild("Toiletten", "Hände waschen!", "#8ecbff"), "schild_fit": schild("Fitness", "Gewichte zurücklegen", "#ff5a7a"),
         "schild_archiv": schild("Archiv", "Alles, was wir je bauten", "#c58bff", .6), "schild_meeting": schild("Besprechung", "Kurz halten!", "#ffb35c", .6)}


def alles():
    s = f'<svg xmlns="http://www.w3.org/2000/svg" width="{G}" height="{G}" viewBox="0 0 {G} {G}"><rect width="{G}" height="{G}" fill="#222"/>'
    for n, (x, y, b, h) in ORTE.items():
        s += f'<svg x="{x}" y="{y}" width="{b}" height="{h}" viewBox="0 0 {b} {h}">{MALER.get(n) and MALER[n]() or globals()[n]()}</svg>'
    return s + "</svg>"


if __name__ == "__main__":
    import cairosvg
    cairosvg.svg2png(bytestring=alles().encode(), write_to=sys.argv[1], output_width=G, output_height=G)
