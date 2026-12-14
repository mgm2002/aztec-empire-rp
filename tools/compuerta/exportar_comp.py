# Compuerta del Canal Imperial -> Compuerta_Canal.glb en STUDS (1 m = 3.5714 studs), cerrada.
# Objetos: <Material>__OBRA, <Material>__PANEL, Marca_Origen/Marca_X/Marca_Arriba/Marca_Y__COMP
import sys, json; sys.path.insert(0, '/home/claude/comp')
import bpy, bmesh
from mathutils import Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
from kit import *
import compuerta_v2 as CP
OUT = sys.argv[-1]; S = 1/0.28
C = coleccion('Compuerta'); tris = {}
def volcar(K, tag):
    n = 0
    for k, bm in K.bm.items():
        bmesh.ops.scale(bm, vec=(S, S, S), verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f'{k}__{tag}'); bm.to_mesh(me); bm.free()
        me.materials.append(mat(k)); o = bpy.data.objects.new(f'{k}__{tag}', me); C.objects.link(o)
        n += sum(len(p.vertices) - 2 for p in me.polygons)
    tris[tag] = n
K = Kit(); CP.torre(K, 1); CP.torre(K, -1); CP.viga(K); CP.cuerdas(K); colsO = K.cols; volcar(K, 'OBRA')
K = Kit(); CP.panel(K, -3.4); colsP = K.cols; volcar(K, 'PANEL')
for nm, pos in (('Marca_Origen', (0, 0, 0)), ('Marca_X', (S, 0, 0)), ('Marca_Arriba', (0, 0, S)), ('Marca_Y', (0, S, 0))):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=0.1)
    me = bpy.data.meshes.new(nm + '__COMP'); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(nm + '__COMP', me); o.location = pos; C.objects.link(o)
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True, export_yup=True)
# cajas de colision en studs, marco local: X = eje del canal (+ hacia el canal publico), Y = arriba, Z = -y de Blender
def caja(c):
    x0, x1, y0, y1, z0, z1 = [v*S for v in c]
    return [round((x0+x1)/2, 3), round((z0+z1)/2, 3), round(-(y0+y1)/2, 3), round(x1-x0, 3), round(z1-z0, 3), round(y1-y0, 3)]
json.dump({'obra': [caja(c) for c in colsO], 'panel': [caja(c) for c in colsP], 'tris': tris, 'S': S, 'subir_m': 4.4}, open(OUT.replace('.glb', '_cols.json'), 'w'))
print('TRIS', tris, 'cols', len(colsO), len(colsP))
