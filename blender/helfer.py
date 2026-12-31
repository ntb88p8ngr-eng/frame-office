"""ChefAI aus der Blender-Szene für Frame Office aufbereiten.

blender -b --python-exit-code 1 --python blender/helfer.py [-- ZIELORDNER]
Die App steuert die Gelenke, die zwei Monitorachsen und den Schub selbst.
Je Gelenk nur eine Zeichenfläche mit den Attributen von ding.gdshader.
"""
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Vector

HIER = Path(__file__).resolve().parent
ZIEL = Path(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else HIER.parent / "app/assets"
ZIEL.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(HIER / "helfer.blend"))
szene = bpy.context.scene
szene.frame_set(1)
stoff = bpy.data.materials.new("ding")


def farbe(mat):
    bs = mat.node_tree.nodes.get("Principled BSDF").inputs
    leucht = bs["Emission Strength"].default_value
    rgb = bs["Emission Color" if leucht else "Base Color"].default_value[:3]
    c = [min(1.0, x) ** (1 / 2.2) for x in rgb] + [1.0]
    uv = [bs["Roughness"].default_value, 1.0 - bs["Metallic"].default_value]
    return c, uv, [min(2.5, leucht * 0.6), 1.0]  # glTF dreht die zweite Koordinate um


def netz(name, teile, ort, skala, graph):
    punkte, normalen, flaechen, farben, uv, uv2 = [], [], [], [], [], []
    for o in teile:
        obj = o.evaluated_get(graph)
        me = obj.to_mesh()
        m = o.matrix_world
        rot = m.to_3x3().inverted().transposed()
        start = len(punkte)
        punkte.extend((m @ v.co - ort) * skala for v in me.vertices)
        flaechen.extend([start + i for i in p.vertices] for p in me.polygons)
        normalen.extend((rot @ n.vector).normalized() for n in me.corner_normals)
        if name != "visier":
            c, u, v = farbe(o.data.materials[0])
            farben.extend([c] * len(me.loops))
            uv.extend([u] * len(me.loops))
            uv2.extend([v] * len(me.loops))
        obj.to_mesh_clear()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(punkte, [], flaechen)
    mesh.materials.append(stoff)
    mesh.polygons.foreach_set("use_smooth", [True] * len(flaechen))
    mesh.normals_split_custom_set(normalen)
    if name == "visier":
        # Lokale Bildschirmkoordinaten, unabhängig von Kopfneigung und Scheibenwölbung.
        breite, hoehe = teile[0].dimensions.x, teile[0].dimensions.z
        uv = [[0.5 + p.x / (skala * breite), 0.5 + p.z / (skala * hoehe)] for p in (punkte[l.vertex_index] for l in mesh.loops)]
    else:
        col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        col.data.foreach_set("color", np.asarray(farben, np.float32).ravel())
    for key, werte in [("UVMap", uv), ("UV1", uv2)]:
        if werte:
            mesh.uv_layers.new(name=key).data.foreach_set("uv", np.asarray(werte, np.float32).ravel())
    mesh.update()
    return mesh


def bauen(name, datei, skala):
    gruppe = next(c for c in szene.collection.children if c.name.endswith(name))
    objekte = list(gruppe.all_objects)

    nach_name = {o.name: o for o in objekte}

    def ort(n):
        return nach_name[name + "  |  " + n]

    # Nur die neutralen Posen übernehmen. Godot animiert die Teile passend zum Gespräch.
    for o in objekte:
        if o.animation_data:
            o.animation_data_clear()
    for n in ["START", "Schwebeflug"]:
        ort(n).location = (0, 0, 0)
        ort(n).rotation_euler = (0, 0, 0)
    ort("Halsgelenk").rotation_euler = (0, 0, 0)
    knoten = {ort("Schwebeflug"): "rumpf", ort("Halsgelenk"): "kopf", ort("Gewölbtes Display"): "visier"}
    for i, seite in enumerate(["R", "L"]):
        for alt, neu in [("Schulter", "arm"), ("Ellbogen", "elle"), ("Handgelenk", "hand")]:
            knoten[ort(alt + "." + seite)] = neu + str(i)
        if name == "KITE":
            knoten[ort("Flügel • Drehung" + (".001" if i else ""))] = "fluegel" + str(i)
        if name == "BOLT":
            for j, backe in enumerate("AB"):
                knoten[ort("Greifbacke " + backe + (".001" if i else ""))] = "zange%d%d" % (i, j)
    duesen = [o for o in objekte if "Plasmadüse" in o.name]
    for j, o in enumerate(duesen):
        knoten[o] = "duese" + str(j)
    teile = {k: [] for k in knoten}
    for o in objekte:
        if o.type not in ("MESH", "CURVE"):
            continue
        k = o
        while k not in knoten and k != ort("Display") and "Plasmastrahl" not in k.name:
            k = k.parent
        if k not in knoten:  # Monitor und Plasma erhalten eigene Shader
            if o == ort("Dichtung"):
                teile[ort("Halsgelenk")].append(o)
            continue
        teile[k].append(o)
        # Große Radien bleiben rund. Kleine Schrauben, Leitungen und Kanten sparen Dreiecke.
        if o.type == "CURVE":
            o.data.bevel_resolution = 0
            o.data.resolution_u = 2
        else:
            for mod in o.modifiers:
                if mod.type == "BEVEL":
                    mod.segments = 2 if max(o.dimensions) > 0.35 else 1
            if len(o.data.polygons) > 60:
                mod = o.modifiers.new("Mobil", "DECIMATE")
                mod.ratio = 0.22 if max(o.dimensions) > 0.57 else 0.105
                if k == ort("Gewölbtes Display"):
                    mod.ratio = 0.13
    graph = bpy.context.evaluated_depsgraph_get()
    # Der Ursprung des Helfers bleibt 94 mm über dem Schreibtisch.
    punkte = {o: o.matrix_world.translation.copy() for o in knoten}
    for o in duesen:
        punkte[o] = o.matrix_world @ Vector((0, 0, -0.73))
    bpy.ops.object.select_all(action="DESELECT")
    export = {}
    for k, n in knoten.items():
        mesh = netz(n, teile[k], punkte[k], skala, graph)
        neu = bpy.data.objects.new(n, mesh)
        szene.collection.objects.link(neu)
        export[k] = neu
        neu.select_set(True)
    # Bei den geneigten Doppeldüsen liegt der äußere Rand tiefer als die Mitte.
    unten = min(punkte[o].z * skala + v.co.z for o in duesen for v in export[o].data.vertices)
    offset = Vector((0, 0, -0.094 - unten))
    for k, neu in export.items():
        p = k.parent
        while p and p not in knoten:
            p = p.parent
        if p:
            neu.parent = export[p]
            neu.location = (punkte[k] - punkte[p]) * skala
        else:
            neu.location = punkte[k] * skala + offset
    dst = ZIEL / datei
    bpy.ops.export_scene.gltf(filepath=str(dst), export_format="GLB", use_selection=True,
                              export_texcoords=True, export_normals=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_animations=False)
    print(datei, dst.stat().st_size, "Bytes", sum(len(o.data.loop_triangles) for o in export.values()), "Dreiecke")
    for o in export.values():
        bpy.data.objects.remove(o, do_unlink=True)


bauen("PIP", "helfer.glb", 0.052)
bauen("BOLT", "helfer_kugel.glb", 0.056)
bauen("KITE", "helfer_geist.glb", 0.051)
