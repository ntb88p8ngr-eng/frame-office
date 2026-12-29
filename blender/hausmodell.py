"""Das Beispiel in der Modellgalerie: die kleine Knetfigur aus dem Vorfilm als GLB.

Aufruf: python3 hausmodell.py ../app/assets/hausmodell.bin      (Endung .bin, sonst wandelt Godot die Datei beim Import um)
"""
import os
import sys

ZIEL = os.path.abspath(sys.argv[1])
sys.argv = [sys.argv[0], "/tmp"]
q = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "vorfilm.py")).read()
exec(q[:q.index("# ---- Bühne")])
f = Figur((.05, .34, .38))
f.pose((0, 0), 0, druck=1, arme=(.2, 1.7), wink=.2, wippe=.35, lach=1.3)
f.wurzel.rotation_euler = (0, 0, -math.pi / 2)              # schaut nach -Y
for o in sc.objects:
    for m in o.modifiers:
        m.levels = 1
sockel = drehteil("sockel", [(.001, -.030), (.125, -.030), (.130, -.024), (.130, -.008), (.122, 0), (.001, 0)], stoff("sockel", (.62, .16, .05), .5), None, 48)
for o in sc.objects:
    if o.parent is None:
        o.location.z += .030
bpy.context.view_layer.update()
v = ZIEL + ".glb"
bpy.ops.export_scene.gltf(filepath=v, export_format="GLB", export_apply=True, export_yup=True, export_animations=False, export_materials="EXPORT", export_image_format="NONE", export_texcoords=False)
os.replace(v, ZIEL)
print(ZIEL, os.path.getsize(ZIEL))
