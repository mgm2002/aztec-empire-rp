# Puente de vigas para las calzadas (propuesta). Unidades studs. Agua z=0, calzada z=8, tablero z=10.3
# Uso: python puente.py G OUT   (G = claro de agua en studs: 28, 40, 44, 72, 80, 84)
import sys, os, math, random
sys.path.insert(0, '/home/claude/esc')
import bpy, bmesh
from mathutils import Vector
from ek import shot
G = float(sys.argv[sys.argv.index('--') + 1]) if '--' in sys.argv else 44.0
OUT = sys.argv[sys.argv.index('--') + 2] if '--' in sys.argv else 'out'
CTX = os.environ.get('CTX', '1') == '1'
os.makedirs(OUT, exist_ok=True)
HERE = os.path.dirname(os.path.abspath(__file__))
random.seed(4)
W = 84.0; HW = W/2
AGUA, CALZ, TAB = 0.0, 8.0, 10.3
TT = 0.35; RL = 0.6           # grueso tablon, radio de las vigas rollizas
ZL = TAB - TT - RL            # centro de vigas
ZLB = ZL - RL                 # bajo de vigas (paso libre)
RAMPA = 6.0
E = G/2                       # cara del estribo
L2 = G/2 + 2                  # medio largo del tablero
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
# ---------- materiales ----------
def tex(nombre, rough=0.85):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = bpy.data.images.load(os.path.join(HERE, nombre + '_color.png'))
    nt.links.new(tc.outputs['Color'], b.inputs['Base Color'])
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = bpy.data.images.load(os.path.join(HERE, nombre + '_normal.png')); tn.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = rough
    return m
def plano(nombre, rgb, rough=0.8):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*[c**2.2 for c in rgb], 1); b.inputs['Roughness'].default_value = rough
    return m
MATS = {n: tex(n) for n in ('Sillares', 'Losas', 'Tablon', 'Tablones', 'Tronco')}
MATS['Roja'] = plano('Roja', (196/255, 69/255, 56/255)); MATS['Ocre'] = plano('Ocre', (0.80, 0.60, 0.25))
MATS['Turquesa'] = plano('Turquesa', (0.20, 0.58, 0.55)); MATS['Papel'] = plano('Papel', (0.90, 0.86, 0.76), 0.9)
MATS['Pluma'] = plano('Pluma', (0.16, 0.50, 0.30), 0.6); MATS['Cuerda'] = plano('Cuerda', (0.62, 0.52, 0.34), 0.95)
ORDEN = list(MATS)
partes = {k: bmesh.new() for k in ORDEN}
# ---------- primitivas con UV ----------
def caja(mat, x0, x1, y0, y1, z0, z1, esc=6.5, eje=None, bev=0.0, vq=None, uo=0.0, sin=()):
    bm = partes[mat]; uv = bm.loops.layers.uv.verify()
    vs = [bm.verts.new((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    F = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    for k, f in enumerate(F):
        if k in sin: continue
        fc = bm.faces.new([vs[i] for i in f])
        fc.normal_update(); n = fc.normal
        for l in fc.loops:
            v = l.vert.co
            if eje == 'x':          # tablon: veta a lo largo de x, V = ancho
                if abs(n.z) > 0.5: u, w = v.x/8, (v.y - y0)/(y1 - y0)
                elif abs(n.y) > 0.5: u, w = v.x/8, (v.z - z0)/(z1 - z0)*0.3
                else: u, w = v.y/8, (v.z - z0)/(z1 - z0)*0.3
            elif eje == 'y':
                if abs(n.z) > 0.5: u, w = v.y/8, (v.x - x0)/(x1 - x0)
                elif abs(n.x) > 0.5: u, w = v.y/8, (v.z - z0)/(z1 - z0)*0.3
                else: u, w = v.x/8, (v.z - z0)/(z1 - z0)*0.3
            elif eje == 'z':
                if abs(n.z) > 0.5: u, w = v.x/8, v.y/8
                elif abs(n.x) > 0.5: u, w = v.z/8, (v.y - y0)/(y1 - y0)
                else: u, w = v.z/8, (v.x - x0)/(x1 - x0)
            else:
                if abs(n.z) > 0.5: u, w = v.x/esc, v.y/esc
                elif abs(n.x) > 0.5: u, w = v.y/esc, v.z/esc
                else: u, w = v.x/esc, v.z/esc
            if vq is not None: w = (vq + 0.06 + 0.88*min(max(w, 0), 1))/4
            l[uv].uv = (u + uo, w)
def cil(mat, p0, p1, r, n=8, tapa=True, r1=None, tapa0=None, tapa1=None):
    bm = partes[mat]; uv = bm.loops.layers.uv.verify()
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; L = d.length; a = d.normalized()
    t = a.orthogonal().normalized(); b = a.cross(t)
    r1 = r if r1 is None else r1
    A = [bm.verts.new(p0 + (t*math.cos(2*math.pi*i/n) + b*math.sin(2*math.pi*i/n))*r) for i in range(n)]
    B = [bm.verts.new(p1 + (t*math.cos(2*math.pi*i/n) + b*math.sin(2*math.pi*i/n))*r1) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new([A[i], A[j], B[j], B[i]])
        for l, (u, w) in zip(f.loops, [(0, i/n), (0, (i + 1)/n), (L/8, (i + 1)/n), (L/8, i/n)]): l[uv].uv = (u, w)
    t0 = tapa if tapa0 is None else tapa0; t1 = tapa if tapa1 is None else tapa1
    if t0: bm.faces.new(list(reversed(A)))
    if t1: bm.faces.new(B)
def cuna(mat, x0, x1, y0, y1, zb, zt0, zt1):      # rampa: alto zt0 en y0, zt1 en y1
    bm = partes[mat]; uv = bm.loops.layers.uv.verify()
    v = [bm.verts.new(p) for p in [(x0, y0, zb), (x1, y0, zb), (x1, y1, zb), (x0, y1, zb), (x0, y0, zt0), (x1, y0, zt0), (x1, y1, zt1), (x0, y1, zt1)]]
    for f in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]:
        fc = bm.faces.new([v[i] for i in f]); fc.normal_update(); n = fc.normal
        for l in fc.loops:
            p = l.vert.co
            l[uv].uv = (p.x/6.5, p.y/6.5) if abs(n.z) > 0.5 else ((p.y/6.5, p.z/6.5) if abs(n.x) > 0.5 else (p.x/6.5, p.z/6.5))
# ---------- estribos y rampas (piedra) ----------
for s in (-1, 1):
    ya, yb = sorted((s*(E - 0.3), s*(E + 3.0)))
    caja('Sillares', -HW + 0.5, HW - 0.5, ya, yb, -3, CALZ - 0.5, sin=(0, 1))
    yc0, yc1 = sorted((s*(E - 0.7), s*(E + 3.0)))
    caja('Losas', -HW + 0.5, HW - 0.5, yc0, yc1, CALZ - 0.5, CALZ + 0.1)             # cornisa
    caja('Roja', -HW + 0.5, HW - 0.5, yc0 - (0.02 if s < 0 else 0), yc1 + (0.02 if s > 0 else 0), CALZ - 0.42, CALZ - 0.22)  # franja roja
    # rampa de piedra de la calzada al tablero
    y0, y1 = s*L2, s*(L2 + RAMPA)
    if s > 0: cuna('Losas', -HW, HW, y0, y1, CALZ - 0.5, TAB, CALZ)
    else: cuna('Losas', -HW, HW, y1, y0, CALZ - 0.5, CALZ, TAB)
    yr0, yr1 = sorted((s*(E + 3.0), s*L2))
    if yr1 > yr0: caja('Losas', -HW, HW, yr0, yr1, CALZ, TAB - TT - 2*RL)
    # durmiente (viga labrada sobre el estribo)
    yd0, yd1 = sorted((s*(E + 0.2), s*(L2 - 0.1)))
    caja('Tablon', -HW + 0.3, HW - 0.3, yd0, yd1, CALZ + 0.1, ZLB, eje='x')
# ---------- vigas rollizas a lo largo ----------
NL = 24
xs = [-HW + 1.75 + i*(W - 3.5)/(NL - 1) for i in range(NL)]
for x in xs:
    rr = RL*random.uniform(0.92, 1.05)
    cil('Tronco', (x, -L2 - random.uniform(0.2, 0.6), ZLB + rr), (x, L2 + random.uniform(0.2, 0.6), ZLB + rr), rr, n=6, tapa=False)
# ---------- caballetes de pilotes (claros > 32) ----------
nb = max(0, math.ceil(G/30) - 1)
pil = []
for k in range(nb):
    y = -G/2 + G*(k + 1)/(nb + 1); pil.append(y)
    caja('Tablon', -HW - 0.6, HW + 0.6, y - 0.45, y + 0.45, ZLB - 0.9, ZLB, eje='x')   # cabezal
    for i in range(7):
        x = -HW + 1.5 + i*(W - 3)/6
        cil('Tronco', (x, y, -2), (x + random.uniform(-0.1, 0.1), y + random.uniform(-0.1, 0.1), ZLB - 0.9), 0.6, n=6, tapa=False)
    for sx in (-1, 1):                                      # tornapuntas en los extremos
        cil('Tronco', (sx*(HW - 1.5), y, 1.0), (sx*(HW - 7.5), y, ZLB - 0.9), 0.3, n=4, tapa=False)
# ---------- tablones atravesados ----------
y = -L2; i = 0
while y < L2 - 0.05:
    w = min(random.uniform(1.25, 1.6), L2 - y)
    dz = random.uniform(-0.03, 0.03); dx0 = random.uniform(-0.4, 0.2); dx1 = random.uniform(-0.2, 0.4)
    caja('Tablones', -HW - 0.4 + dx0, HW + 0.4 + dx1, y + 0.04, y + w - 0.04, TAB - TT + dz, TAB + dz, eje='x', vq=random.randrange(4), uo=random.random(), sin=(0, 2, 3))
    y += w; i += 1
caja('Tablon', -HW, HW, -L2, L2, TAB - TT - 0.02, TAB - TT - 0.01, eje='x', sin=(1, 2, 3, 4, 5))   # fondo de tablones
# ---------- barandal ----------
RH = 3.3
for sx in (-1, 1):
    x = sx*(HW - 0.45)
    n = max(2, round(2*L2/6.5)); ys = [-L2 + 0.4 + k*(2*L2 - 0.8)/n for k in range(n + 1)]
    for yy in ys:
        caja('Tablon', x - 0.28, x + 0.28, yy - 0.28, yy + 0.28, ZL, TAB + RH, eje='z', sin=(0,))
        caja('Cuerda', x - 0.31, x + 0.31, yy - 0.31, yy + 0.31, TAB + RH - 0.55, TAB + RH - 0.35, sin=(0, 1))   # amarre
    for k in range(len(ys) - 1):
        ya_, yb_ = ys[k] + 0.3, ys[k + 1] - 0.3
        cil('Tronco', (x, ya_, TAB + 0.2), (x, yb_, TAB + 1.45), 0.1, n=4, tapa=False)
        cil('Tronco', (x, ya_, TAB + 1.45), (x, yb_, TAB + 0.2), 0.1, n=4, tapa=False)
    cil('Tronco', (x, -L2 - 0.3, TAB + RH - 0.15), (x, L2 + 0.3, TAB + RH - 0.15), 0.22, n=5)
    cil('Tronco', (x, -L2 - 0.3, TAB + 1.5), (x, L2 + 0.3, TAB + 1.5), 0.16, n=4)
# ---------- bastiones en las 4 esquinas: brasero + poste con bandera (fuera del paso) ----------
for s_ in (-1, 1):
    for sx in (-1, 1):
        xa, xb = sorted((sx*(HW - 0.5), sx*(HW + 5.5)))
        ya, yb = sorted((s_*(E - 1.0), s_*(E + 9.0)))
        caja('Sillares', xa, xb, ya, yb, -3, CALZ - 0.5, sin=(0,))
        caja('Losas', xa - 0.4, xb + 0.4, ya - 0.4, yb + 0.4, CALZ - 0.5, CALZ + 0.1)
        caja('Roja', xa - 0.45, xb + 0.45, ya - 0.45, yb + 0.45, CALZ - 0.42, CALZ - 0.22, sin=(0, 1))
        zb = CALZ + 0.1
        # brasero de piedra (tlecuil) junto al puente
        xbr, ybr = sx*(HW + 2.6), s_*(E + 2.2)
        cil('Sillares', (xbr, ybr, zb), (xbr, ybr, zb + 1.6), 1.0, n=8, r1=0.8, tapa=False)
        cil('Sillares', (xbr, ybr, zb + 1.6), (xbr, ybr, zb + 2.6), 0.8, n=8, r1=1.3, tapa0=False)
        cil('Roja', (xbr, ybr, zb + 1.9), (xbr, ybr, zb + 2.15), 0.92, n=8, tapa=False, r1=1.0)
        # poste pintado con bandera de papel (pantli)
        x, y = sx*(HW + 2.6), s_*(E + 6.2)
        caja('Sillares', x - 1.3, x + 1.3, y - 1.3, y + 1.3, zb, zb + 1.2)
        caja('Roja', x - 1.32, x + 1.32, y - 1.32, y + 1.32, zb + 0.75, zb + 1.0, sin=(0, 1))
        z = zb + 1.2
        caja('Tablon', x - 0.6, x + 0.6, y - 0.6, y + 0.6, z, z + 9.5, eje='z')
        for (a_, b2, mm) in [(7.0, 7.7, 'Roja'), (7.7, 8.1, 'Ocre'), (8.1, 8.8, 'Turquesa'), (8.8, 9.5, 'Roja')]:
            caja(mm, x - 0.63, x + 0.63, y - 0.63, y + 0.63, z + a_, z + b2, sin=(0, 1))
        caja('Ocre', x - 0.8, x + 0.8, y - 0.8, y + 0.8, z + 9.5, z + 9.8)
        zt = z + 9.8
        cil('Tronco', (x, y, zt), (x, y, zt + 5.0), 0.13, n=4, tapa0=False)
        cil('Tronco', (x, y, zt + 4.8), (x - sx*3.4, y, zt + 4.8), 0.09, n=4)
        x0b, x1b = sorted((x, x - sx*3.3))
        caja('Papel', x0b, x1b, y - 0.04, y + 0.04, zt + 1.6, zt + 4.75)
        caja('Roja', x0b, x1b, y - 0.05, y + 0.05, zt + 4.3, zt + 4.6)
        caja('Roja', x0b, x1b, y - 0.05, y + 0.05, zt + 1.9, zt + 2.15)
        caja('Turquesa', (x0b + x1b)/2 - 0.5, (x0b + x1b)/2 + 0.5, y - 0.06, y + 0.06, zt + 2.7, zt + 3.7)
        for kf in range(8):
            xa_ = x - sx*(0.1 + kf*0.4); bm = partes['Pluma']
            v = [bm.verts.new(p) for p in [(xa_, y, zt + 1.6), (xa_ - sx*0.4, y, zt + 1.6), (xa_ - sx*0.2, y, zt + 0.7)]]
            bm.faces.new(v if sx < 0 else list(reversed(v)))
# ---------- objetos ----------
objs = []
for k in ORDEN:
    bm = partes[k]
    if not bm.verts: continue
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new('PT_' + k); bm.normal_update(); bm.to_mesh(me); bm.free()
    me.materials.append(MATS[k])
    o = bpy.data.objects.new('PT_' + k, me); sc.collection.objects.link(o); objs.append(o)
    for p in me.polygons: p.use_smooth = k in ('Tronco',)
if os.environ.get('EXPORT'):
    import json
    for o in objs:
        k = o.name[3:]; o.name = f'PB{int(G)}_{k}'; o.data.name = o.name
    datos = {}
    for o in objs:
        vs = [v.co for v in o.data.vertices]
        lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
        c = (lo + hi)/2; t = hi - lo
        datos[o.name] = {'tam': [round(t.x, 3), round(t.z, 3), round(t.y, 3)], 'centro': [round(-c.x, 3), round(c.z, 3), round(c.y, 3)],
                         'tris': sum(len(p.vertices) - 2 for p in o.data.polygons)}
        o.scale = (0.28, 0.28, 0.28)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f'Puente_{int(G)}.glb'), export_format='GLB', use_selection=True,
                              export_image_format='JPEG', export_jpeg_quality=88, export_apply=True, export_yup=True)
    json.dump(datos, open(os.path.join(OUT, f'Puente_{int(G)}.json'), 'w'), indent=1)
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)
print('TRIS', tris, 'pilotes', len(pil))
open(os.path.join(OUT, f'tris_{int(G)}.txt'), 'w').write(str(tris))
# ---------- contexto para fotos ----------
if CTX:
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.55, 0.68, 0.85, 1); bg.inputs['Strength'].default_value = 0.8
    sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 4.0; sun.data.angle = math.radians(3); sun.rotation_euler = (math.radians(50), 0, math.radians(60))
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 40; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
    ma = bpy.data.materials.new('Agua'); ma.use_nodes = True; b = ma.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (0.05, 0.16, 0.15, 1); b.inputs['Roughness'].default_value = 0.08
    bpy.ops.mesh.primitive_plane_add(size=900, location=(0, 0, 0)); bpy.context.object.data.materials.append(ma)
    mt = bpy.data.materials.new('Tierra'); mt.use_nodes = True; nt = mt.node_tree; b = nt.nodes['Principled BSDF']
    nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 0.08; nz.inputs['Detail'].default_value = 10; rp = nt.nodes.new('ShaderNodeValToRGB')
    rp.color_ramp.elements[0].color = (0.25, 0.19, 0.12, 1); rp.color_ramp.elements[1].color = (0.36, 0.29, 0.19, 1)
    nt.links.new(nz.outputs['Fac'], rp.inputs['Fac']); nt.links.new(rp.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 1
    for s in (-1, 1):
        y0, y1 = sorted((s*(E + 0.5), s*(E + 260)))
        bpy.ops.mesh.primitive_cube_add(location=(0, (y0 + y1)/2, (CALZ - 12)/2)); c = bpy.context.object
        c.scale = (HW, (y1 - y0)/2, (CALZ + 12)/2); c.data.materials.append(mt)
    # canoa (acalli) y figura de escala
    def canoa(x0, y0, L=20, Wc=3.2, Hc=1.5):
        bm = bmesh.new(); ring = []
        for i in range(9):
            t = i/8; xx = x0 - L/2 + L*t; k = math.sin(math.pi*t)**0.45
            ring.append([bm.verts.new((xx, y0 + yy*Wc/2*k, zz)) for (yy, zz) in [(-1, Hc*0.9), (-0.8, 0.15), (0, -0.25), (0.8, 0.15), (1, Hc*0.9)]])
        for i in range(8):
            for j in range(4): bm.faces.new([ring[i][j], ring[i + 1][j], ring[i + 1][j + 1], ring[i][j + 1]])
        me = bpy.data.meshes.new('Canoa'); bm.to_mesh(me); o = bpy.data.objects.new('Canoa', me); sc.collection.objects.link(o)
        me.materials.append(MATS['Tronco'])
        mod = o.modifiers.new('s', 'SOLIDIFY'); mod.thickness = 0.25
    def figura(x, y, z, h=5.5):
        mg = plano('Fig', (0.62, 0.62, 0.64))
        bpy.ops.mesh.primitive_cylinder_add(radius=0.75*h/5.5, depth=3.2*h/5.5, location=(x, y, z + 2.9*h/5.5)); bpy.context.object.data.materials.append(mg)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.7*h/5.5, location=(x, y, z + 4.9*h/5.5)); bpy.context.object.data.materials.append(mg)
        for sx in (-0.4, 0.4):
            bpy.ops.mesh.primitive_cylinder_add(radius=0.3*h/5.5, depth=1.5*h/5.5, location=(x + sx*h/5.5, y, z + 0.75*h/5.5)); bpy.context.object.data.materials.append(mg)
    yl = (pil[0] - G/2)/2 if pil else 0
    canoa(30, yl); figura(27, yl, 0.0)
    figura(-10, 3, TAB); figura(-4, -L2 - 9, CALZ)
    D = G
    shot(sc, cam, f'{OUT}/p{int(G)}_tres_cuartos.png', (95, -85 - D*0.3, 38), (0, 0, 6), lens=32)
    shot(sc, cam, f'{OUT}/p{int(G)}_desde_canoa.png', (78, yl - 2, 4.5), (0, yl + 4, 8.5), lens=24)
    shot(sc, cam, f'{OUT}/p{int(G)}_calzada.png', (14, -L2 - 40, CALZ + 5), (0, 0, TAB + 3), lens=28)
    shot(sc, cam, f'{OUT}/p{int(G)}_lado.png', (140, 0, 9), (0, 0, 7), lens=40)
