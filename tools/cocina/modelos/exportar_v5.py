import sys, os
sys.path.insert(0, '/home/claude/cocina'); sys.path.insert(0, '/home/claude/plantas')
import bpy
import cocina, platos, comedor, json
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
# 1) objetos (platillos + comal + olla)
limpiar(); col = bpy.context.scene.collection; mat = cocina.material_cocina(A + 'atlas_cocina.png')
FN = dict(cocina.CONSTRUCTORES); FN.pop('Puesto_Comida')
FN.update({'Tacos_Frijol': platos.tacos, 'Elote_Asado': platos.elote_asado, 'Agua_Tuna': platos.agua_tuna,
           'Caldo_Pescado': platos.caldo, 'Tuna': platos.una_tuna})
x = 0.0
for nombre in ['Tortillas', 'Tamales', 'Atole', 'Calabaza_Guisada', 'Tacos_Frijol', 'Elote_Asado', 'Agua_Tuna', 'Caldo_Pescado', 'Tuna', 'Comal', 'Olla_Atole']:
    m = Malla(nombre); FN[nombre](m); o = m.objeto(col, mat); o.location = (x, 0, 0); x += 4.0
exportar('Cocina_Objetos')
# 2) puesto con 6 letreros y 6 comidas
limpiar(); col = bpy.context.scene.collection; mat = cocina.material_cocina(A + 'atlas_cocina.png'); ml = matL()
keys = comedor.claves()
M = {k: Malla('Puesto_' + k if k in ('Fogon', 'Loza') else k) for k in keys}
comedor.puesto4(M)
json.dump({'cols': comedor.COLS, 'seats': comedor.SEATS, 'tabla': comedor.TABLA}, open(OUT + '/comedor_datos.json', 'w'))
for k in keys: escalar(M[k]); M[k].objeto(col, ml if k.startswith('Letrero') else mat)
o = Malla('Puesto_Origen')
pts = [cocina.Vector(v) for v in ((0.3, 0.3, 0.8), (-0.3, -0.3, 0.8), (-0.3, 0.3, 0.2), (0.3, -0.3, 0.2))]
for f in ((0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2)):
    o.cara([pts[i] for i in f], [cocina.S('negro')] * 3)
o.objeto(col, mat)
exportar('Puesto_Comida')
# 3) nopalera (Nopal + Tunas)
limpiar(); col = bpy.context.scene.collection; mat = cocina.material_cocina(A + 'atlas_cocina.png')
a, b = Malla('Nopal'), Malla('Tunas'); platos.nopalera(a, b)
oa = a.objeto(col, mat); ob = b.objeto(col, mat)
import mathutils
bb = [oa.matrix_world @ mathutils.Vector(c) for c in oa.bound_box]
print('NOPAL alto', max(v.z for v in bb), 'ancho', max(v.x for v in bb) - min(v.x for v in bb), max(v.y for v in bb) - min(v.y for v in bb))
exportar('Nopalera')
