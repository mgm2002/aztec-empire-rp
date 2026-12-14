import sys, os, json, glob
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
datos = {}; x = 0.0
for f in sorted(glob.glob('exp/Puente_*.glb')):
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    nuevos = [o for o in bpy.data.objects if o not in antes]
    for o in nuevos:
        if o.type == 'MESH': o.location.x += x
    x += 40.0
    datos.update(json.load(open(f[:-4] + '.json')))
import re
for m in list(bpy.data.materials):
    base = re.sub(r'\.\d{3}$', '', m.name)
    if base != m.name and base in bpy.data.materials:
        m.user_remap(bpy.data.materials[base])
for im in list(bpy.data.images):
    base = re.sub(r'\.\d{3}$', '', im.name)
    if base != im.name and base in bpy.data.images:
        im.user_remap(bpy.data.images[base])
print('materiales', sorted(m.name for m in bpy.data.materials if m.users))
names = sorted(o.name for o in bpy.data.objects if o.type == 'MESH')
print(len(names), names[:12])
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath='exp/Puentes_Calzadas.glb', export_format='GLB', use_selection=True, export_image_format='JPEG',
                          export_jpeg_quality=88, export_apply=True, export_yup=True)
json.dump(datos, open('exp/Puentes_Calzadas_datos.json', 'w'), indent=1)
print('OK', os.path.getsize('exp/Puentes_Calzadas.glb')//1024, 'KB', len(datos))
