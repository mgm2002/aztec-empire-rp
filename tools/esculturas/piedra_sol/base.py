# Plataforma redonda (cuauhxicalco) con escalinata y cabezas de serpiente; la Piedra del Sol (pintada) acostada arriba.
import sys, os, math
sys.path.insert(0, '/home/claude/esc')
import bpy, bmesh
from mathutils import Vector, Matrix
from ek import escena, shot
def mat(_):
    m = bpy.data.materials.get('Caliza_Base')
    if m: return m
    m = bpy.data.materials.new('Caliza_Base'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 1.6; nz.inputs['Detail'].default_value = 8
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.26, 0.235, 0.19, 1); ramp.color_ramp.elements[1].color = (0.36, 0.33, 0.27, 1)
    nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.92
    return m
RP, HP, NS = 13.0, 4.5, 40
def textura(nombre, base):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = bpy.data.images.load(os.path.abspath(base + '_color.png'))
    nt.links.new(tc.outputs['Color'], b.inputs['Base Color'])
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = bpy.data.images.load(os.path.abspath(base + '_normal.png')); tn.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.9
    return m            # radio 3.64 m, alto 1.26 m
SAL = 1.2                              # cuanto sobresale la piedra
bpy.ops.wm.read_factory_settings(use_empty=True)
sc, cam = escena(32)
bm = bmesh.new()
def prisma(r0, r1, z0, z1, a0, a1, n):   # sector anular (a en grados, 0 = -Y frente)
    def p(r, a, z):
        t = math.radians(a); return bm.verts.new((r*math.sin(t), -r*math.cos(t), z))
    if r0 <= 0:
        cs = [p(0, 0, z0), p(0, 0, z1)]
    out_b = [p(r1, a0 + (a1 - a0)*i/n, z0) for i in range(n + 1)]
    out_t = [p(r1, a0 + (a1 - a0)*i/n, z1) for i in range(n + 1)]
    full = abs(a1 - a0) >= 359.9
    if r0 > 0:
        in_b = [p(r0, a0 + (a1 - a0)*i/n, z0) for i in range(n + 1)]; in_t = [p(r0, a0 + (a1 - a0)*i/n, z1) for i in range(n + 1)]
    m = n if full else n
    for i in range(m):
        j = i + 1
        bm.faces.new([out_b[i], out_b[j], out_t[j], out_t[i]])
        if r0 > 0:
            bm.faces.new([in_t[i], in_t[j], in_b[j], in_b[i]]); bm.faces.new([out_t[i], out_t[j], in_t[j], in_t[i]])
            bm.faces.new([in_b[i], in_b[j], out_b[j], out_b[i]])
        else:
            bm.faces.new([out_t[i], out_t[j], cs[1]]); bm.faces.new([out_b[j], out_b[i], cs[0]])
    if r0 > 0 and not full:
        bm.faces.new([in_b[0], out_b[0], out_t[0], in_t[0]]); bm.faces.new([out_b[-1], in_b[-1], in_t[-1], out_t[-1]])
# cuerpo con zocalo y cornisa
prisma(0, RP + 0.3, 0, 0.5, 0, 360, NS)
prisma(0, RP, 0.5, HP - 0.55, 0, 360, NS)
prisma(0, RP + 0.35, HP - 0.55, HP, 0, 360, NS)
# escalinata de 5 escalones al frente (-Y), en abanico
for k in range(5):
    top = (k + 1)*HP/5 - (0.015 if k == 4 else 0)
    prisma(RP - 0.6, RP + (5 - k)*1.15, 0, top, -26 + k*0.6, 26 - k*0.6, 10)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
def uvs(bm, esc):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal; c = f.calc_center_median()
        if abs(n.z) > 0.7:
            f.material_index = 1
            for l in f.loops: l[uv].uv = (l.vert.co.x/esc, l.vert.co.y/esc)
            continue
        f.material_index = 0
        rc = math.hypot(c.x, c.y)
        radial = rc > 1e-3 and abs((n.x*c.x + n.y*c.y)/rc) > 0.8
        ac = math.atan2(c.x, -c.y)
        for l in f.loops:
            v = l.vert.co
            if radial:
                a = math.atan2(v.x, -v.y); a = ac + (a - ac + math.pi) % (2*math.pi) - math.pi
                l[uv].uv = (a*rc/esc, v.z/esc)
            else:
                t = Vector((-n.y, n.x, 0)).normalized(); l[uv].uv = ((v.x*t.x + v.y*t.y)/esc, v.z/esc)
uvs(bm, 6.5)
plat = bpy.data.meshes.new('Base_Plataforma'); bm.to_mesh(plat); bm.free()
o_plat = bpy.data.objects.new('Base_Plataforma', plat); sc.collection.objects.link(o_plat)
plat.materials.append(textura('Base_Sillares', 'Sillares')); plat.materials.append(textura('Base_Losas', 'Losas'))
# cabezas de serpiente chicas
bm = bmesh.new()
def caja(cx, cy, cz, sx, sy, sz, M):
    r = bmesh.ops.create_cube(bm, size=1.0); vs = r['verts']
    for v in vs:
        v.co = M @ Vector((cx + v.co.x*sx, cy + v.co.y*sy, cz + v.co.z*sz))
nc = 0
for k in range(20):
    a = k*18 + 9
    if a < 34 or a > 326: continue
    t = math.radians(a); M = Matrix.Translation((RP*math.sin(t), -RP*math.cos(t), 0)) @ Matrix.Rotation(-t, 4, 'Z')
    z = HP*0.52
    caja(0, -0.55, z, 1.1, 1.1, 0.95, M)           # craneo (hacia afuera = -Y local)
    caja(0, -1.25, z - 0.12, 0.85, 0.5, 0.6, M)    # hocico
    caja(0, -1.2, z + 0.32, 1.2, 0.35, 0.25, M)    # ceja
    for s in (-0.3, 0.3):
        caja(s, -1.12, z + 0.12, 0.22, 0.12, 0.2, M)   # ojos
        caja(s*0.8, -1.42, z - 0.45, 0.12, 0.12, 0.28, M)   # colmillos
    nc += 1
bm.normal_update(); uvs(bm, 1.5)
for f in bm.faces: f.material_index = 0
cab = bpy.data.meshes.new('Base_Cabezas'); bm.to_mesh(cab); bm.free()
o_cab = bpy.data.objects.new('Base_Cabezas', cab); sc.collection.objects.link(o_cab); cab.materials.append(textura('Base_Cabezas', 'Losas'))
for o in (o_plat, o_cab):
    for p in o.data.polygons: p.use_smooth = False
# piedra pintada acostada arriba
antes = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.abspath('Piedra_Sol_pintada.glb'))
piedra = [o for o in bpy.data.objects if o not in antes and o.type == 'MESH']
for o in piedra:
    o.parent = None
    o.matrix_world = Matrix.Rotation(math.radians(-90), 4, 'X') @ Matrix.Scale(1/0.28, 4) @ o.matrix_world
bpy.context.view_layer.update()
pts = [o.matrix_world @ Vector(c) for o in piedra for c in o.bound_box]
lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
d = Vector((-(lo.x + hi.x)/2, -(lo.y + hi.y)/2, HP + SAL - hi.z))
for o in piedra: o.location += d
tris = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
print('tris plataforma', tris(o_plat), 'cabezas', tris(o_cab), nc, 'piedra', sum(tris(o) for o in piedra))
os.makedirs('fotos_base', exist_ok=True)
shot(sc, cam, 'fotos_base/base_frente.png', (-14, -40, 16), (0, 0, 3), 50, (1400, 1050))
shot(sc, cam, 'fotos_base/base_arriba.png', (-4, -20, 26), (0, 0, 4), 50, (1400, 1050))
shot(sc, cam, 'fotos_base/base_lado.png', (30, -18, 6), (0, 0, 3.5), 50, (1400, 1050))
# exportar el conjunto (plataforma, cabezas y piedra) en metros
todo = [o_plat, o_cab] + piedra
bpy.ops.object.select_all(action='DESELECT')
for o in todo: o.select_set(True)
bpy.context.view_layer.objects.active = o_plat
for o in todo:
    o.matrix_world = Matrix.Scale(0.28, 4) @ o.matrix_world
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in todo: o.name = 'PS_' + o.name
bpy.ops.export_scene.gltf(filepath=os.path.abspath('Piedra_Sol_Conjunto.glb'), use_selection=True, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=90)
