# Piedra del Sol ligera: cara en 4 cuartos (cada uno con su textura de 1024 -> 2048 efectivos) + cuerpo liso. Fotos y glb.
import sys, os, math
sys.path.insert(0, '/home/claude/esc')
import bpy, bmesh
from ek import escena, shot
VAR = sys.argv[1] if len(sys.argv) > 1 else 'piedra'
D, T, SEG = 4.0/0.28, 3.4, 48
bpy.ops.wm.read_factory_settings(use_empty=True)
sc, cam = escena(32)
def material(nombre, color, normal=None):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = bpy.data.images.load(os.path.abspath(color))
    nt.links.new(tc.outputs['Color'], b.inputs['Base Color'])
    if normal:
        tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = bpy.data.images.load(os.path.abspath(normal)); tn.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.9
    return m
def P(i, y):
    t = 2*math.pi*i/SEG; return (D/2*math.cos(t), y, D/2 + D/2*math.sin(t))
objs = []
Q = {0: (12, 24, 0.0, 0.5), 1: (0, 12, 0.5, 0.5), 2: (24, 36, 0.0, 0.0), 3: (36, 48, 0.5, 0.0)}   # i0, i1, u0, v0
for q, (i0, i1, u0, v0) in Q.items():
    me = bpy.data.meshes.new(f'Piedra_Sol_Q{q}'); bm = bmesh.new(); uv = bm.loops.layers.uv.new('UV')
    c = bm.verts.new((0, -T/2, D/2)); arc = [bm.verts.new(P(i, -T/2)) for i in range(i0, i1 + 1)]
    for a, b in zip(arc[:-1], arc[1:]):
        f = bm.faces.new([c, b, a])
        for l in f.loops:
            x, z = l.vert.co.x, l.vert.co.z
            l[uv].uv = ((0.5 + x/D - u0)*2, (z/D - v0)*2)
    bm.normal_update()
    for f in bm.faces:
        if f.normal.y > 0: f.normal_flip()
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(f'Piedra_Sol_Q{q}', me); sc.collection.objects.link(o)
    me.materials.append(material(f'Piedra_Sol_Q{q}', f'Piedra_Sol_color_{VAR}_{q}.png', f'Piedra_Sol_normal_{q}.png'))
    objs.append(o)
me = bpy.data.meshes.new('Piedra_Sol_Cuerpo'); bm = bmesh.new(); uv = bm.loops.layers.uv.new('UV')
fr = [bm.verts.new(P(i, -T/2)) for i in range(SEG)]; at = [bm.verts.new(P(i, T/2)) for i in range(SEG)]
fb = bm.faces.new(at)
for l in fb.loops: l[uv].uv = (l.vert.co.x/D*2, l.vert.co.z/D*2)
for i in range(SEG):
    f = bm.faces.new([fr[i], fr[(i + 1) % SEG], at[(i + 1) % SEG], at[i]])
    for l in f.loops:
        k = fr.index(l.vert) if l.vert in fr else at.index(l.vert)
        kk = k if not (i == SEG - 1 and k == 0) else SEG
        l[uv].uv = (kk/SEG*8, 0.0 if l.vert in fr else T/D*2)
bm.normal_update()
for f in bm.faces:
    cc = f.calc_center_median()
    out = (cc.x, cc.y if f is fb else 0, cc.z - D/2) if f is not fb else (0, 1, 0)
    if f.normal.dot(__import__('mathutils').Vector(out)) < 0: f.normal_flip()
bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
for p_ in me.polygons: p_.use_smooth = abs(p_.normal.y) < 0.5
o = bpy.data.objects.new('Piedra_Sol_Cuerpo', me); sc.collection.objects.link(o)
me.materials.append(material('Piedra_Sol_Cuerpo', 'Piedra_Sol_cuerpo.png')); objs.append(o)
tot = sum(len(x.data.polygons) for x in objs); print('triangulos', tot)
os.makedirs('fotos2', exist_ok=True)
shot(sc, cam, f'fotos2/{VAR}_frente.png', (-5, -27, 7.5), (0, 0, 6.4), 50, (1400, 1050))
shot(sc, cam, f'fotos2/{VAR}_lado.png', (-17, -16, 5), (0, 0, 6.2), 50, (1400, 1050))
shot(sc, cam, f'fotos2/{VAR}_cerca.png', (-2.0, -8.5, 7.5), (0, 0, 6.9), 50, (1400, 1050))
shot(sc, cam, f'fotos2/{VAR}_serpientes.png', (1.5, -7.5, 2.4), (0, 0, 1.7), 50, (1400, 1050))
bpy.ops.object.select_all(action='DESELECT')
for x in objs:
    x.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
for x in objs: x.scale = (0.28,)*3
bpy.ops.object.transform_apply(scale=True)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(f'Piedra_Sol_{VAR}.glb'), use_selection=True, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=92)
