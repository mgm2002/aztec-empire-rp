import bpy, sys, os
OUT = sys.argv[sys.argv.index('--')+1]
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, 'Puertas.blend'))
# separar las hojas en X para que no se encimen al importarlas
x = 0
for ob in sorted([o for o in bpy.data.objects if o.name.startswith('Hoja_')], key=lambda o: o.name):
    ob.location = (x, 0, 0); x += ob['ancho'] + 3
for ob in bpy.data.objects:
    if ob.type == 'MESH':
        m = ob.modifiers.new('Tri', 'TRIANGULATE'); m.quad_method = 'BEAUTY'; m.ngon_method = 'BEAUTY'
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, 'Puertas.fbx'), object_types={'EMPTY', 'MESH'},
    use_mesh_modifiers=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS',
    axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', add_leaf_bones=False, bake_anim=False, path_mode='STRIP')
# comprobar: volver a importar y contar
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.join(OUT, 'Puertas.fbx'))
roots = [o for o in bpy.data.objects if o.parent is None]
for r in sorted(roots, key=lambda o: o.name):
    ch = r.children
    tris = sum(sum(len(p.vertices)-2 for p in c.data.polygons) for c in ch)
    dims = [round(max(c.dimensions[i] for c in ch),2) for i in range(3)]
    print(r.name, [c.name for c in ch], tris, 'dims', dims, 'scale', [round(s,3) for s in r.scale])
