# Retoque de las versiones ligeras: limpia pixeles del mapa de normales que apuntan hacia adentro (rayos que pegaron
# por detras: salen como manchas negras) y vuelve a exportar el glb y la foto ligera. Uso: python retocar.py DIR N1,N2,...
import sys, os, math
sys.path.insert(0, '/home/claude/esc')
import bpy, numpy as np
from mathutils import Vector
from ek import *
D = sys.argv[1]
for n in sys.argv[2].split(','):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc, cam = escena(16)
    bpy.ops.import_scene.gltf(filepath=os.path.join(D, n + '.glb'))
    o = [x for x in bpy.context.selected_objects if x.type == 'MESH'][0]
    for x in bpy.context.selected_objects: x.select_set(x == o)
    bpy.context.view_layer.objects.active = o
    o.scale = (1/0.28,)*3; bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # limpiar normales
    ruta = os.path.join(D, n + '_normal.png')
    im = bpy.data.images.load(ruta); im.colorspace_settings.name = 'Non-Color'
    w, h = im.size; px = np.empty(w*h*4, dtype=np.float32); im.pixels.foreach_get(px); px = px.reshape(-1, 4)
    z = px[:, 2]*2 - 1
    malo = z < 0.15
    px[malo, 0] = 0.5; px[malo, 1] = 0.5; px[malo, 2] = 1.0
    medio = (z >= 0.15) & (z < 0.45)       # transicion suave
    t = ((z[medio] - 0.15)/0.3)[:, None]
    px[medio, :3] = px[medio, :3]*t + np.array([0.5, 0.5, 1.0])*(1 - t)
    im.pixels.foreach_set(px.ravel()); im.filepath_raw = ruta; im.file_format = 'PNG'; im.save()
    print('normales corregidas', n, int(malo.sum()), int(medio.sum()))
    mt = o.data.materials[0]; nt = mt.node_tree
    for nd in nt.nodes:
        if nd.type == 'NORMAL_MAP':
            for l in nt.links:
                if l.to_node == nd and l.from_node.type == 'TEX_IMAGE': l.from_node.image = im
    # foto ligera con la misma camara que hornear_esc (bbox de la pieza)
    lo = Vector((1e9,)*3); hi = Vector((-1e9,)*3)
    for c in o.bound_box:
        wv = o.matrix_world @ Vector(c); lo = Vector(map(min, lo, wv)); hi = Vector(map(max, hi, wv))
    c = (lo + hi)/2; d = max(hi - lo)*2.0
    loc = (c.x - d*0.75, c.y - d*1.05, c.z + d*0.55); look = (c.x, c.y, c.z*0.85)
    shot(sc, cam, os.path.join(D, f'{n}_ligera.png'), loc, look, 50, (900, 612))
    o.scale = (0.28,)*3; bpy.ops.object.transform_apply(scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(D, f'{n}.glb'), use_selection=True, export_format='GLB',
                              export_apply=True, export_yup=True, export_normals=True, export_texcoords=True)
