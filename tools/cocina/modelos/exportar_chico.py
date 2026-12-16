import sys, os, json
sys.path.insert(0, '/home/claude/cocina'); sys.path.insert(0, '/home/claude/plantas')
import bpy
import cocina, platos, comedor
from plantas import Malla
OUT = '/home/claude/cocina/glb7'; os.makedirs(OUT, exist_ok=True)
A = '/home/claude/cocina/out/'
K = 1.3  # Max 14-dic 07:02: los puestos más grandes (todo x1.3)
def escalar(m):
    for v in m.bm.verts: v.co *= K
def limpiar(): bpy.ops.wm.read_factory_settings(use_empty=True)
def exportar(nombre):
    for o in bpy.context.scene.collection.objects: o.select_set(True)
    bpy.context.view_layer.objects.active = bpy.context.scene.collection.objects[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, nombre + '.glb'), use_selection=True, export_format='GLB', export_apply=True, export_yup=True)
    print('EXP', nombre, [(o.name, len(o.data.polygons)) for o in bpy.context.scene.collection.objects])
def matL():
    m = bpy.data.materials.new('Letreros'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(A + 'letreros.png')
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color'])
    return m
# puesto chico
limpiar(); col = bpy.context.scene.collection; mat = cocina.material_cocina(A + 'atlas_cocina.png'); ml = matL()
keys = comedor.chico_claves()
M = {k: Malla(k) for k in keys}
for t in comedor.CHICOS: comedor.puesto_chico(M, t)
for k in keys: escalar(M[k]); M[k].objeto(col, ml if k.startswith('Letrero') else mat)
o = Malla('Chico_Origen')
pts = [cocina.Vector(v) for v in ((0.3, 0.3, 0.8), (-0.3, -0.3, 0.8), (-0.3, 0.3, 0.2), (0.3, -0.3, 0.2))]
for f in ((0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2)):
    o.cara([pts[i] for i in f], [cocina.S('negro')] * 3)
o.objeto(col, mat)
exportar('Puesto_Chico')
json.dump({'cols': comedor.COLS, 'seats': comedor.SEATS, 'tabla': comedor.TABLA}, open(OUT + '/chico_datos.json', 'w'))
