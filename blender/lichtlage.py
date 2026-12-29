"""Zweite UV-Ebene und Glättung für vorberechnetes Licht.

Blenders Smart Project trennt überall, wo Ecken doppelt vorkommen: jede Diele, jede Fase, jede Falte wurde eine eigene Insel von wenigen
Bildpunkten. Das Entrauschen mischte dann Nachbarn im Bild, die im Raum nichts miteinander zu tun haben, und überall standen fremde Schatten.

  auslegen()   verschweißt nach Lage und legt zusammenhängende Flächen als ganze Karten nebeneinander, alle im selben Maßstab
  bildpunkte() Ort und Richtung im Raum für jeden Bildpunkt, Rand eingeschlossen
  glaetten()   mittelt Lichtproben nach ihrer Lage im Raum statt im Bild: Nachbarn sind, was nah ist und in dieselbe Richtung schaut
"""
import math

import numba as nb
import numpy as np
from scipy.spatial import cKDTree


@nb.njit(cache=True)
def _wachsen(nach, N, F, ordnung, cosw):
    """Karten: von der größten freien Fläche aus über Kanten weiter, solange die Richtung passt"""
    n = len(F)
    karte = np.full(n, -1, np.int64)
    stapel = np.empty(n, np.int64)
    k = 0
    for s in ordnung:
        if karte[s] >= 0:
            continue
        karte[s] = k
        r = N[s] * F[s]
        m = 1
        stapel[0] = s
        a = 0
        while a < m:
            i = stapel[a]
            a += 1
            rr = r / max(np.sqrt((r ** 2).sum()), 1e-20)
            for j in nach[i]:
                if j >= 0 and karte[j] < 0 and N[j] @ rr > cosw and N[j] @ N[s] > cosw:
                    karte[j] = k
                    r += N[j] * F[j]
                    stapel[m] = j
                    m += 1
        k += 1
    return karte


def _nachbarn(t):
    """je Dreieck die drei Dreiecke über den Kanten (-1: keins)"""
    n = len(t)
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    e = np.sort(e, 1)
    o = np.lexsort((e[:, 1], e[:, 0]))
    g = (np.diff(e[o], axis=0) == 0).all(1)
    nach = np.full(3 * n, -1)
    i = np.flatnonzero(g)
    nach[o[i]] = o[i + 1] % n
    nach[o[i + 1]] = o[i] % n
    return nach.reshape(3, n).T


def _drehen(p):
    """kleinstes Rechteck um die Punkte: Drehung, breite Seite waagerecht"""
    q = p - p.mean(0)
    best = None
    for w in np.linspace(0, np.pi / 2, 13)[:-1]:
        c, s = math.cos(w), math.sin(w)
        x = q @ np.array([[c, -s], [s, c]])
        d = x.max(0) - x.min(0)
        if best is None or d[0] * d[1] < best[0] * .999:
            best = (d[0] * d[1], w)
    w0 = best[1]
    for w in np.linspace(w0 - np.pi / 24, w0 + np.pi / 24, 9):
        c, s = math.cos(w), math.sin(w)
        x = q @ np.array([[c, -s], [s, c]])
        d = x.max(0) - x.min(0)
        if d[0] * d[1] < best[0]:
            best = (d[0] * d[1], w)
    c, s = math.cos(best[1]), math.sin(best[1])
    x = q @ np.array([[c, -s], [s, c]])
    d = x.max(0) - x.min(0)
    return x if d[0] >= d[1] else np.stack([-x[:, 1], x[:, 0]], 1)


def auslegen(teile, S, rand=2, winkel=52, sag=print):
    """teile: Liste von (P, T). Liefert UV je Dreiecksecke (v nach oben wie in Blender), so groß es in S x S passt"""
    cosw = math.cos(math.radians(winkel))
    karten, o = [], 0
    for P, T in teile:
        p = P[T].astype(np.float64)
        _, ecke = np.unique(np.round(P / 1e-4).astype(np.int64), axis=0, return_inverse=True)
        t = ecke.ravel()[T]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        f = np.linalg.norm(n, axis=1)
        n /= np.maximum(f, 1e-20)[:, None]
        k = _wachsen(_nachbarn(t), n, np.maximum(f, 1e-14), np.argsort(-f), cosw)
        ord_ = np.argsort(k, kind="stable")
        g = np.searchsorted(k[ord_], np.arange(k.max() + 2))
        for i in range(k.max() + 1):
            w = ord_[g[i]:g[i + 1]]
            r = (n[w] * np.maximum(f[w], 1e-14)[:, None]).sum(0)
            r /= max(np.linalg.norm(r), 1e-20)
            if np.linalg.norm(r) < .5:
                r = np.array([0., 0, 1])
            a = np.cross(r, [1., 0, 0] if abs(r[0]) < .8 else [0, 1., 0])
            a /= np.linalg.norm(a)
            karten.append((w + o, _drehen(p[w].reshape(-1, 3) @ np.stack([a, np.cross(r, a)], 1))))
        o += len(T)
    mass = np.array([x.max(0) - x.min(0) for _, x in karten])
    ordnung = np.argsort(-mass[:, 1], kind="stable")

    def packen(d):
        """Regale: nach Höhe sortiert, d Bildpunkte je Meter"""
        g = np.maximum(np.ceil(mass * d), 1).astype(int) + 1 + 2 * rand
        ort = np.zeros((len(g), 2), int)
        x = y = h = 0
        for i in ordnung:
            if g[i, 0] > S:
                return None
            if x + g[i, 0] > S:
                y, x, h = y + h, 0, 0
            if h == 0:
                h = g[i, 1]
                if y + h > S:
                    return None
            ort[i] = x, y
            x += g[i, 0]
        return ort
    lo, hi = 1.0, 2000.0
    while hi / lo > 1.004:
        d = math.sqrt(lo * hi)
        lo, hi = (d, hi) if packen(d) is not None else (lo, d)
    ort = packen(lo)
    uv = np.zeros((o, 3, 2))
    for (w, x), a in zip(karten, ort):
        uv[w] = ((x - x.min(0)) * lo + a + rand + .5).reshape(-1, 3, 2) / S
    sag(f"  {o} Dreiecke in {len(karten)} Karten, {1000 / lo:.1f} mm je Bildpunkt")
    return uv


@nb.njit(cache=True)
def _malen(uv, P, N, S, rand, ort, richt, art, nr):
    """art: 2 im Dreieck, 1 Rand (nächster Punkt des Dreiecks), 0 leer. uv in Bildpunkten, y nach unten"""
    weit = np.full((S, S), 1e9)
    for i in range(len(uv)):
        a, b, c = uv[i, 0], uv[i, 1], uv[i, 2]
        x0 = max(0, int(np.floor(min(a[0], b[0], c[0]) - rand - .5)))
        x1 = min(S - 1, int(np.ceil(max(a[0], b[0], c[0]) + rand)))
        y0 = max(0, int(np.floor(min(a[1], b[1], c[1]) - rand - .5)))
        y1 = min(S - 1, int(np.ceil(max(a[1], b[1], c[1]) + rand)))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + .5, y + .5
                innen = False
                if abs(den) > 1e-12:
                    u = ((b[1] - c[1]) * (px - c[0]) + (c[0] - b[0]) * (py - c[1])) / den
                    v = ((c[1] - a[1]) * (px - c[0]) + (a[0] - c[0]) * (py - c[1])) / den
                    w = 1 - u - v
                    innen = u >= -1e-9 and v >= -1e-9 and w >= -1e-9
                if innen:
                    d = 0.0
                else:
                    d = 1e9
                    for e in range(3):
                        p, q = uv[i, e], uv[i, (e + 1) % 3]
                        l = (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2
                        t = 0.0 if l < 1e-18 else min(1.0, max(0.0, ((px - p[0]) * (q[0] - p[0]) + (py - p[1]) * (q[1] - p[1])) / l))
                        g = (p[0] + t * (q[0] - p[0]) - px) ** 2 + (p[1] + t * (q[1] - p[1]) - py) ** 2
                        if g < d:
                            d = g
                            z = np.zeros(3)
                            z[e], z[(e + 1) % 3] = 1 - t, t
                            u, v, w = z[0], z[1], z[2]
                if d < weit[y, x] and d <= (rand + .8) ** 2:
                    weit[y, x] = d
                    art[y, x] = 2 if innen else 1
                    nr[y, x] = i
                    for k in range(3):
                        ort[y, x, k] = u * P[i, 0, k] + v * P[i, 1, k] + w * P[i, 2, k]
                        richt[y, x, k] = u * N[i, 0, k] + v * N[i, 1, k] + w * N[i, 2, k]


def bildpunkte(uv, P, N, S, rand=2):
    """uv je Ecke (v nach oben), P und N je Ecke. Liefert Ort, Richtung, Art und Dreieck je Bildpunkt, Zeile 0 oben"""
    ort, richt, art, nr = np.zeros((S, S, 3), np.float32), np.zeros((S, S, 3), np.float32), np.zeros((S, S), np.uint8), np.zeros((S, S), np.int32)
    q = np.stack([uv[..., 0], 1 - uv[..., 1]], -1) * S
    _malen(q.astype(np.float64), P.astype(np.float64), N.astype(np.float64), S, float(rand), ort, richt, art, nr)
    richt /= np.maximum(np.linalg.norm(richt, axis=2, keepdims=True), 1e-9)
    return ort, richt, art, nr


def stueck_nr(P, T):
    """zusammenhängendes Stück je Dreieck, Ecken nach Lage verschweißt"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, e = np.unique(np.round(P / 1e-4).astype(np.int64), axis=0, return_inverse=True)
    t = e.ravel()[T]
    m = t.max() + 1
    _, l = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(m, m)), directed=False)
    return l[t[:, 0]]


def _raum(P, N, S, radius, dreh, fremd):
    """Abstand aus Ort, Richtung und Stück: Proben desselben Stücks zuerst, fremde nur, wo die eigenen nicht reichen"""
    q = [P / radius, N / dreh]
    if S is not None:
        w = np.random.default_rng(11).normal(size=(int(S.max()) + 1, 3))
        q.append((w / np.linalg.norm(w, axis=1)[:, None] * fremd / 1.4)[S])
    return np.concatenate(q, 1).astype(np.float32)


def glaetten(P, N, W, Pz, Nz, radius=.02, dreh=.4, k=24, S=None, Sz=None, fremd=1.6, kante=0.0, mitte=None, unsicher=None, eigen=0.0, stapel=250000):
    """Proben (P, N, W) an den Stellen (Pz, Nz) ablesen: gewichtetes Mittel der k nächsten und dessen Standardfehler.
    kante > 0 schont Grenzen von Licht und Schatten: Es zählt nur mit, was näher an mitte liegt als kante oder als das, was Rauschen erklärt"""
    baum = cKDTree(_raum(P, N, S, radius, dreh, fremd), leafsize=24, balanced_tree=False, compact_nodes=False)
    Q = _raum(Pz, Nz, Sz, radius, dreh, fremd)
    aus, fehler = np.zeros((len(Pz), W.shape[1]), np.float32), np.zeros(len(Pz), np.float32)
    for a in range(0, len(Q), stapel):
        d, i = baum.query(Q[a:a + stapel], k=k, workers=-1)
        g = np.exp(-.5 * np.minimum(d, 50) ** 2 / np.maximum(1.0, (d[:, :1] * 1.5) ** 2)).astype(np.float32)
        w = W[i]
        m = (w * g[..., None]).sum(1) / g.sum(1)[:, None] if mitte is None else mitte[a:a + stapel]
        if kante:
            t = kante * (m.sum(1) + .02)
            if unsicher is not None:
                t = np.maximum(t, 2.0 * unsicher[a:a + stapel])
            g = g * np.exp(-.5 * np.minimum((w - m[:, None]).sum(2) ** 2 / np.maximum(t ** 2, 1e-9)[:, None], 60))
            m = ((w * g[..., None]).sum(1) + m * eigen) / np.maximum(g.sum(1)[:, None] + eigen, 1e-9)
        s = np.maximum(g.sum(1), 1e-9)
        v = (g * (w.sum(2) - m.sum(1)[:, None]) ** 2).sum(1) / s
        fehler[a:a + stapel] = np.sqrt(v * (g ** 2).sum(1)) / s
        aus[a:a + stapel] = m
    return aus, fehler


def ruhig(P, N, W, Pz, Nz, S=None, Sz=None, radius=.018, dreh=.4, k=24):
    """Erst fein und stückweise, dann dreimal weiträumiger, aber nur unter Stellen, die sich nicht stärker unterscheiden, als das Rauschen
    erklärt. Nimmt Wänden und Decken das Wolkige, ohne die Kanten von Licht und Schatten anzufassen"""
    grob, _ = glaetten(P, N, W, P, N, radius * 2, dreh, 32)
    hell = W.sum(1) / np.maximum(grob.sum(1) * 3.5 + .05, 1e-9)                       # einzelne Ausreißer kappen
    W = W / np.maximum(hell, 1)[:, None]
    aus, u = glaetten(P, N, W, Pz, Nz, radius, dreh, k, S, Sz, kante=.8)
    hier, v = glaetten(P, N, W, P, N, radius, dreh, k, S, S, kante=.8)
    zufall = np.random.default_rng(1).permutation(len(P))
    for teil, r, grenze in ((6, .06, .13), (30, .14, .08), (110, .28, .05)):
        t = zufall[:len(P) // teil]
        if len(t) < 300:
            break
        (aus, u), (hier, v) = (glaetten(P[t], N[t], hier[t], a, b, r, dreh * .5, 24, kante=grenze, mitte=m, unsicher=x, eigen=.4) for a, b, m, x in ((Pz, Nz, aus, u), (P, N, hier, v)))
    return aus


# ------------------------------------------------------------------ Welche Proben zählen?
def szene(dreiecke):
    """Strahlenszene aus einseitigen Dreiecken, dazu das Vorzeichen, mit dem embree die Vorderseite meldet"""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    s = rtcore_scene.EmbreeScene()
    for d in dreiecke:
        TriangleMesh(s, np.asarray(d).reshape(-1, 3, 3).astype(np.float32))
    p = np.asarray(max(dreiecke, key=len)).reshape(-1, 3, 3).astype(np.float64)
    p = p[np.linspace(0, len(p) - 1, 500).astype(int)]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f = np.linalg.norm(n, axis=1)
    p, n = p[f > 1e-8], (n / np.maximum(f, 1e-20)[:, None])[f > 1e-8]
    h = s.run((p.mean(1) + n * 1e-3).astype(np.float32), -n.astype(np.float32), query="INTERSECT", output=True)
    return s, (1 if np.median(((h["Ng"] * -n).sum(1))[h["primID"] >= 0]) < 0 else -1)


def frei(sz, P, N, strahlen=24):
    """Proben, die in einem anderen Teil stecken oder verdeckt anliegen, sind schwarz und liefen als Schatten in die sichtbaren Nachbarn"""
    s, seite = sz
    D = np.random.default_rng(3).normal(size=(strahlen, 3))
    D /= np.linalg.norm(D, axis=1)[:, None]
    gut = np.zeros(len(P), np.int32)
    for d in D:
        q = np.where((N @ d)[:, None] < 0, -d, d) + N * .1
        q /= np.linalg.norm(q, axis=1)[:, None]
        h = s.run((P + N * .0002).astype(np.float32), q.astype(np.float32), query="INTERSECT", output=True)
        gut += (h["primID"] < 0) | ((h["Ng"] * q).sum(1) * seite < 0) & (h["tfar"] > .012)
    return gut >= strahlen * .2
