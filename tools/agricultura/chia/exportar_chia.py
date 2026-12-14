# Exporta la chia: Chia.glb con 5 piezas en fila (Planta_Chia, Parcela_Chia, Semillas_Chia, Costal_Chia,
# Chia_Remojada), en metros (1 stud = 0.28 m) y con atlas_chia.png embebido. Igual que exportar.py de plantas_v3.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from plantas import Malla, tris
import chia as C

OUT = os.environ['OUT']; ATLAS = os.environ['ATLAS_CHIA']; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
col = bpy.context.scene.collection
mat = C.material_chia(ATLAS)
try: mat.blend_method = 'HASHED'
except Exception: pass
piezas = [('Planta_Chia', lambda m: C.chia(m, Vector((0, 0, 0)), seed=3), 0),
          ('Parcela_Chia', lambda m: C.parcela_chia(m), 14),
          ('Semillas_Chia', C.semillas_chia, 28), ('Costal_Chia', C.costal_chia, 32), ('Chia_Remojada', C.chia_remojada, 36)]
for nombre, fn, x in piezas:
    m = Malla(nombre); fn(m); o = m.objeto(col, mat); o.location.x = x
    d = o.dimensions; print('PIEZA', nombre, tris(o), 'studs %.2f x %.2f x %.2f' % (d.x, d.z, d.y))
for o in col.objects:
    o.location *= 0.28; o.scale = (0.28,) * 3; o.select_set(True)
bpy.context.view_layer.objects.active = col.objects[0]
bpy.ops.object.transform_apply(scale=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'Chia.glb'), use_selection=True, export_format='GLB',
                          export_apply=True, export_yup=True, export_normals=True, export_texcoords=True)
print('EXP Chia.glb')
