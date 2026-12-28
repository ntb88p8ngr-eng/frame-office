"""Schreibt auf, wo im Gebäude welche Pflanze steht: führt die Bauskripte aus und merkt sich nur die Aufrufe.

Aufruf: python3 pflanzen_orte.py AUS.json
Je Eintrag: Raum, Art, Ort (x, y, z im Maß der App), Größe, Drehung, Richtung.
"""
import json
import os
import sys

sys_ziel = sys.argv[1]
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HIER)
import formen  # noqa: E402

liste, raum = [], ["chef"]


def merken(art):
    def f(g, p, *a, **k):
        n = getattr(g, "name", "pflanze")
        werte = [x for x in a if isinstance(x, (int, float))]
        eintrag = {"raum": n.replace("pfl_", "") if n.startswith("pfl_") else "chef", "art": art, "ort": [round(p[0], 4), round(p[2], 4), round(-p[1], 4)],
                   "gr": round(float(werte[0]) if werte else 1.0, 3), "werte": [round(float(x), 3) for x in werte]}
        if art == "ranke":
            fall = werte[1] if len(werte) > 1 else k.get("fall", 1.0)
            eintrag["gr"] = round(float(fall), 3)
            if len(werte) > 3:
                eintrag["seite"] = round(werte[3], 3)
        if "geige" in a:
            eintrag["art"] = "geigenfeige"
        liste.append(eintrag)
    return f


for a in ("monstera", "ficus", "palme", "bogenhanf", "farn", "ranke", "busch"):
    setattr(formen, a, merken(a))
for datei, ende in (("buero.py", "gruppen = ["), ("fluegel.py", None)):
    q = open(os.path.join(HIER, datei)).read()
    if ende:
        q = q[:q.index(ende)]
    else:
        q = q[:q.index("if MODUS == \"anker\"")]
    sys.argv = [datei, "vorschau", "/tmp/orte_bau", "x"]
    try:
        exec(compile(q, os.path.join(HIER, datei), "exec"), {"__name__": "__main__", "__file__": os.path.join(HIER, datei)})
    except (SystemExit, FileNotFoundError, RuntimeError) as e:
        print("Ende bei", type(e).__name__, e)
json.dump(liste, open(sys_ziel, "w"), indent=0)
print(len(liste), {a: sum(x["art"] == a for x in liste) for a in sorted({x["art"] for x in liste})}, {r: sum(x["raum"] == r for x in liste) for r in sorted({x["raum"] for x in liste})})
