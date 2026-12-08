import bpy, math, sys, os
from mathutils import Vector, Matrix
OUT = sys.argv[sys.argv.index('--')+1]
SHOTS = [('R_425x80', None, 'rustica'), ('T_425x92', (0.70, 0.40, 0.10), 'tallada'), ('P_710x106', (0.05, 0.42, 0.40), 'palaciega')]

def mat(name, color, rough=0.9):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*color, 1); b.inputs['Roughness'].default_value = rough
    return m

def box(x0, x1, y0, y1, z0, z1, m):
    me = bpy.data.meshes.new('b'); import bmesh
    bm = bmesh.new(); r = bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=(x1-x0, y1-y0, z1-z0), verts=r['verts']); bmesh.ops.translate(bm, vec=((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), verts=r['verts'])
    bm.to_mesh(me); o = bpy.data.objects.new('tmp', me); o.data.materials.append(m); bpy.context.scene.collection.objects.link(o); o['tmp'] = 1; return o

def shot(leaf, paint, tag, open_, cam_loc, cam_rot, lens, fname, res=(1200, 1000)):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, 'Puertas.blend'))
    sc = bpy.context.scene
    for o in bpy.data.objects: o.hide_render = True
    estuco = mat('Estuco', (0.86, 0.82, 0.74)); rojo = mat('Zocalo', (0.55, 0.13, 0.09)); piso = mat('Piso', (0.50, 0.46, 0.40))
    root = bpy.data.objects['Hoja_' + leaf]; W = root['ancho']; H = root['alto']
    hw = W + 0.05; wt = 2.2; top = H + 3.5
    box(-hw - 8, -hw, 0, wt, 0, top, estuco); box(hw, hw + 8, 0, wt, 0, top, estuco); box(-hw, hw, 0, wt, H + 0.05, top, estuco)
    box(-hw - 8, -hw, -0.03, wt + 0.03, 0, 1.6, rojo); box(hw, hw + 8, -0.03, wt + 0.03, 0, 1.6, rojo)
    box(-30, 30, -30, 30, -0.1, 0, piso)
    # cuarto interior (paredes laterales y fondo) para ver las hojas abiertas
    inter = mat('Interior', (0.62, 0.58, 0.52))
    box(-hw - 8, hw + 8, 14, 14.5, 0, top, inter)
    T = 0.6; y_leaf = wt - 0.35
    for side in (-1, 1):
        for ch in root.children:
            o = ch.copy(); o.parent = None; sc.collection.objects.link(o); o.hide_render = False
            if ch.name.startswith('Marca'): o.hide_render = True
            if ch.name.startswith('Pintura') and paint:
                m = ch.data.materials[0].copy(); m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*paint, 1)
                o.data = ch.data.copy(); o.data.materials[0] = m
            pivot_shift = 0.3 if open_ else 0.0
            hinge = Vector((side*hw, y_leaf, 0))
            rot = Matrix.Rotation(0 if side < 0 else math.pi, 4, 'Z')
            ang = (math.pi/2) if open_ else 0
            swing = Matrix.Rotation(-side*ang, 4, 'Z')
            o.matrix_world = Matrix.Translation(hinge) @ swing @ rot
    world = bpy.data.worlds.new('W'); sc.world = world; world.use_nodes = True
    bg = world.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.55, 0.65, 0.8, 1); bg.inputs['Strength'].default_value = 0.7
    sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 3.2; sun.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-35))
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = cam_loc; cam.rotation_euler = [math.radians(a) for a in cam_rot]; cam.data.lens = lens
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 40; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = os.path.join(OUT, fname); bpy.ops.render.render(write_still=True)

for leaf, paint, tag in SHOTS:
    H = {'R': 8.0, 'T': 9.2, 'P': 10.6}[leaf[0]]; W = float(leaf.split('_')[1].split('x')[0]) / 100
    d = max(H, 2*W) * 1.9
    pass
    # abierta: desde fuera en diagonal, para ver las hojas giradas hacia adentro
    shot(leaf, paint, tag, True, (0, -d*0.85, H*1.3), (75, 0, 0), 36, f'vista_{tag}_abierta.png')
