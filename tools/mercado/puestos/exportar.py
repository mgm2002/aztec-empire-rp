# Exporta los 4 puestos de plaza a GLB (1 unidad = 1 stud, origen = centro de la tarima al nivel del piso, frente = -Y de Blender).
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from lib import *
import puestos
OUT = sys.argv[sys.argv.index('--') + 1]
os.makedirs(OUT, exist_ok=True)
atl = atlas(OUT + '/atlas_puestos.png')
datos = {}
for nombre, fn in puestos.todo():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = Malla('Puesto_' + nombre); fn(m)
    me = bpy.data.meshes.new('Puesto_' + nombre); m.bm.to_mesh(me)
    for p in me.polygons: p.use_smooth = False
    o = bpy.data.objects.new('Puesto_' + nombre, me); bpy.context.scene.collection.objects.link(o)
    mt = bpy.data.materials.new('Atlas_Puestos'); mt.use_nodes = True; nt = mt.node_tree; b = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(atl); tex.interpolation = 'Closest'
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .9; b.inputs['Metallic'].default_value = 0
    me.materials.append(mt)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
    tam = [round(max(v[i] for v in bb) - min(v[i] for v in bb), 2) for i in range(3)]
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/Puesto_{nombre}.glb', use_selection=True, export_format='GLB', export_apply=True, export_yup=True)
    datos[nombre] = {'bbmin': [round(min(v[i] for v in bb),3) for i in range(3)], 'bbmax': [round(max(v[i] for v in bb),3) for i in range(3)], 'tris': tris, 'tam_studs': tam, 'puntos': {k: v for k, v in m.puntos.items()}, 'colisiones': m.col}
    print(nombre, 'tris', tris, 'tam', tam, 'colisiones', len(m.col))
json.dump(datos, open(OUT + '/puestos_datos.json', 'w'), indent=1)
