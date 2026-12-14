# Junta las 19 esculturas ligeras en un solo glb (texturas JPEG) y saca medidas/centros en studs para Roblox
import sys, os, json, glob
import bpy
from mathutils import Vector
D = sys.argv[1]; OUT = sys.argv[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
datos = {}; x = 0.0
for f in sorted(glob.glob(os.path.join(D, '*.glb'))):
    n = os.path.basename(f)[:-4]
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    nuevos = [o for o in bpy.data.objects if o not in antes]
    o = [m for m in nuevos if m.type == 'MESH'][0]
    for m in nuevos:
        if m is not o: bpy.data.objects.remove(m, do_unlink=True)
    o.parent = None; o.name = 'Esc_' + n; o.data.name = 'Esc_' + n
    for mt in o.data.materials: mt.name = 'Esc_' + n + '_Mat'
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
    s = 1/0.28; c = (lo + hi)/2*s; t = (hi - lo)*s
    # Blender (x,y,z) -> Roblox local (-x, z, y)
    datos[n] = {'tam': [round(t.x, 3), round(t.z, 3), round(t.y, 3)], 'centro': [round(-c.x, 3), round(c.z, 3), round(c.y, 3)],
                'tris': sum(len(p.vertices) - 2 for p in o.data.polygons)}
    o.location.x += x; x += 6.0   # separadas en el archivo, el script las acomoda
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_image_format='JPEG',
                          export_jpeg_quality=90, export_apply=True, export_yup=True)
json.dump(datos, open(OUT[:-4] + '_datos.json', 'w'), indent=1)
print('OK', len(datos), os.path.getsize(OUT)//1024, 'KB')
