# Generador de puertas de 2 hojas (Aztec Empire RP). 1 unidad de Blender = 1 stud.
# Cada hoja: bisagra en x=0, ancho hacia +X, suelo en z=0, grosor centrado en y=0.
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else '/tmp/puertas_out'
os.makedirs(OUT, exist_ok=True)
random.seed(7)

# (nombre, estilo, ancho hoja, alto hoja)
LEAVES = [
    ('R_425x80', 'rustica', 4.25, 8.0),
    ('R_355x80', 'rustica', 3.55, 8.0),
    ('R_210x80', 'rustica', 2.10, 8.0),
    ('T_475x80', 'tallada', 4.75, 8.0),
    ('T_425x92', 'tallada', 4.25, 9.2),
    ('T_355x92', 'tallada', 3.55, 9.2),
    ('T_315x80', 'tallada', 3.15, 8.0),
    ('P_710x106', 'palaciega', 7.10, 10.6),
    ('P_670x106', 'palaciega', 6.70, 10.6),
    ('P_710x80', 'palaciega', 7.10, 8.0),
]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------- materiales de vista previa (en Roblox se usan MaterialVariant/colores) ----------
def mat(name, color, rough=0.8, metal=0.0, wood=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if wood:
        tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
        mp.inputs['Scale'].default_value = (6, 6, 0.4)
        n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 3; n.inputs['Detail'].default_value = 8
        n.inputs['Distortion'].default_value = 2.5
        ramp = nt.nodes.new('ShaderNodeValToRGB')
        ramp.color_ramp.elements[0].color = (color[0]*0.55, color[1]*0.55, color[2]*0.55, 1)
        ramp.color_ramp.elements[1].color = (*color, 1)
        nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], n.inputs['Vector'])
        nt.links.new(n.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    return m

MATS = {
    'rustica':   mat('Madera', (0.42, 0.29, 0.17), wood=True),
    'tallada':   mat('Madera', (0.30, 0.19, 0.10), wood=True),
    'palaciega': mat('Madera', (0.22, 0.13, 0.07), wood=True),
}
M_PINTURA = mat('Pintura', (0.62, 0.12, 0.08), rough=0.9)
M_COBRE = mat('Cobre', (0.72, 0.38, 0.20), rough=0.35, metal=1.0)
M_CUERDA = mat('Cuerda', (0.62, 0.52, 0.36), rough=1.0)

# ---------- ayudantes de geometría (todo en un bmesh por material) ----------
class Parts:
    def __init__(self): self.bm = {}
    def get(self, key):
        if key not in self.bm: self.bm[key] = bmesh.new()
        return self.bm[key]
    def box(self, key, x0, x1, y0, y1, z0, z1):
        bm = self.get(key)
        r = bmesh.ops.create_cube(bm, size=1.0)
        vs = r['verts']
        bmesh.ops.scale(bm, vec=(x1-x0, y1-y0, z1-z0), verts=vs)
        bmesh.ops.translate(bm, vec=((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), verts=vs)
    def cyl(self, key, center, radius, depth, axis='y', segs=8, cap=True):
        bm = self.get(key)
        r = bmesh.ops.create_cone(bm, cap_ends=cap, segments=segs, radius1=radius, radius2=radius, depth=depth)
        vs = r['verts']
        if axis == 'y': bmesh.ops.rotate(bm, cent=(0,0,0), matrix=Matrix.Rotation(math.pi/2, 3, 'X'), verts=vs)
        elif axis == 'x': bmesh.ops.rotate(bm, cent=(0,0,0), matrix=Matrix.Rotation(math.pi/2, 3, 'Y'), verts=vs)
        bmesh.ops.translate(bm, vec=center, verts=vs)
    def dome(self, key, center, radius, height, sign, segs=6):
        # botón de cobre: cono bajo truncado, mirando hacia +Y (sign=1) o -Y (sign=-1)
        bm = self.get(key)
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=radius, radius2=radius*0.45, depth=height)
        vs = r['verts']
        bmesh.ops.rotate(bm, cent=(0,0,0), matrix=Matrix.Rotation(-sign*math.pi/2, 3, 'X'), verts=vs)
        bmesh.ops.translate(bm, vec=(center[0], center[1] + sign*height/2, center[2]), verts=vs)
    def torus(self, key, center, R, r, axis='y', seg=10, rseg=4):
        bm = self.get(key)
        verts = []
        for i in range(seg):
            a = 2*math.pi*i/seg
            ring = []
            for j in range(rseg):
                b = 2*math.pi*j/rseg
                x = (R + r*math.cos(b))*math.cos(a); z = (R + r*math.cos(b))*math.sin(a); y = r*math.sin(b)
                v = Vector((x, y, z)) if axis == 'y' else Vector((y, x, z))
                ring.append(bm.verts.new(v + Vector(center)))
            verts.append(ring)
        for i in range(seg):
            for j in range(rseg):
                a = verts[i][j]; b = verts[(i+1)%seg][j]; c = verts[(i+1)%seg][(j+1)%rseg]; d = verts[i][(j+1)%rseg]
                bm.faces.new((a, b, c, d))
    def prism(self, key, poly, y0, y1, ox, oz, sx, sz):
        # polígono 2D (x,z) extruido entre y0 y y1
        bm = self.get(key)
        pts = [(ox + p[0]*sx, oz + p[1]*sz) for p in poly]
        bot = [bm.verts.new((x, y0, z)) for x, z in pts]
        top = [bm.verts.new((x, y1, z)) for x, z in pts]
        bm.faces.new(list(reversed(bot))); bm.faces.new(top)
        n = len(pts)
        for i in range(n):
            bm.faces.new((bot[i], bot[(i+1)%n], top[(i+1)%n], top[i]))

# ---------- estilos ----------
def rustica(p, W, H):
    T = 0.34
    n = max(3, round(W / 0.72)); bw = W / n
    for i in range(n):
        x0 = i*bw + 0.03; x1 = (i+1)*bw - 0.03
        top = H - random.uniform(0.0, 0.12)
        dz = random.uniform(-0.02, 0.02)
        p.box('Madera', x0, x1, -T/2 + dz, T/2 + dz, 0.08, top)
    # travesaños por los dos lados
    for zc in (H*0.2, H*0.78):
        for s in (1, -1):
            y0, y1 = (T/2, T/2 + 0.16) if s > 0 else (-T/2 - 0.16, -T/2)
            p.box('Madera', 0.12, W - 0.12, y0, y1, zc - 0.24, zc + 0.24)
        # amarres de cuerda donde cruzan los travesaños
        for xc in (0.45, W - 0.45) if W > 2.5 else (W/2,):
            p.box('Cuerda', xc - 0.09, xc + 0.09, -T/2 - 0.2, T/2 + 0.2, zc - 0.3, zc + 0.3)
    # perno de giro (quicio) arriba y abajo
    p.cyl('Madera', (0.12, 0, 0.05), 0.11, 0.18, axis='z', segs=6)
    p.cyl('Madera', (0.12, 0, H + 0.02), 0.11, 0.2, axis='z', segs=6)
    # jaladera de cuerda en el borde libre, por los dos lados
    for s in (1, -1):
        p.torus('Cuerda', (W - 0.45, s*(T/2 + 0.2 + 0.05), H*0.5), 0.22, 0.05, axis='y', seg=10, rseg=4)

def frame_door(p, W, H, T, stile, rails, inner_T, wood='Madera'):
    # largueros y peinazos
    p.box(wood, 0.0, stile, -T/2, T/2, 0.0, H)
    p.box(wood, W - stile, W, -T/2, T/2, 0.0, H)
    for z0, z1 in rails:
        p.box(wood, stile, W - stile, -T/2, T/2, z0, z1)
    # tablones interiores (rehundidos)
    n = max(2, round((W - 2*stile) / 0.6)); bw = (W - 2*stile) / n
    for i in range(n):
        x0 = stile + i*bw + 0.015; x1 = stile + (i+1)*bw - 0.015
        p.box(wood, x0, x1, -inner_T/2, inner_T/2, rails[0][1] - 0.01, rails[-1][0] + 0.01)

def tallada(p, W, H):
    T = 0.42; st = 0.42; rh = 0.42
    rails = [(0.0, rh*1.2), (H*0.42 - rh/2, H*0.42 + rh/2), (H - rh, H)]
    frame_door(p, W, H, T, st, rails, 0.26)
    # franja pintada sobre el peinazo central (los dos lados)
    zc = H*0.42
    for s in (1, -1):
        y0, y1 = (T/2, T/2 + 0.03) if s > 0 else (-T/2 - 0.03, -T/2)
        p.box('Pintura', st, W - st, y0, y1, zc - 0.13, zc + 0.13)
        # botones de cobre en peinazos
        for zr in (rails[0][1]/2 + 0.05, H - rh/2):
            for k in range(3):
                x = st + (W - 2*st) * (k + 0.5) / 3
                p.dome('Cobre', (x, s*T/2, zr), 0.09, 0.07, s, segs=6)
        # botones en el peinazo central, a los lados de la franja
        for k in range(4):
            x = st + (W - 2*st) * (k + 0.5) / 4
            p.dome('Cobre', (x, s*(T/2 + 0.03), zc), 0.07, 0.06, s, segs=6)
    p.cyl('Madera', (0.14, 0, -0.06), 0.12, 0.14, axis='z', segs=6)
    p.cyl('Madera', (0.14, 0, H + 0.06), 0.12, 0.14, axis='z', segs=6)
    # jaladera: anillo de cobre
    for s in (1, -1):
        p.torus('Cobre', (W - 0.42, s*(T/2 + 0.07), H*0.5), 0.2, 0.045, axis='y', seg=10, rseg=4)
        p.dome('Cobre', (W - 0.42, s*T/2, H*0.5 + 0.2), 0.08, 0.06, s, segs=6)

# espiral de greca en una rejilla de 5x5 (trazo de 1)
GRECA = [(0,0),(5,0),(5,5),(1,5),(1,2),(3,2),(3,3),(2,3),(2,4),(4,4),(4,1),(0,1)]
def escalones(steps):
    # contorno de una banda escalonada (pirámide) de ancho 2*steps, alto steps
    pts = [(0,0)]
    for i in range(steps):
        pts += [(i, i+1), (i+1, i+1)]
    for i in range(steps):
        pts += [(steps+i, steps-i), (steps+i+1, steps-i)] if i < steps-1 else [(steps+i, steps-i), (steps+i+1, steps-i-1)]
    # cerrar por abajo
    pts = [(0,0)] + pts[1:]
    return pts

def palaciega(p, W, H):
    T = 0.55; st = 0.55; rh = 0.55
    zmid = H*0.36
    rails = [(0.0, rh*1.2), (zmid - rh/2, zmid + rh/2), (H - rh, H)]
    # marco
    p.box('Madera', 0.0, st, -T/2, T/2, 0.0, H)
    p.box('Madera', W - st, W, -T/2, T/2, 0.0, H)
    for z0, z1 in rails:
        p.box('Madera', st, W - st, -T/2, T/2, z0, z1)
    # tableros rehundidos pintados (fondo) en dos paneles
    PT = 0.30
    panels = [(rails[0][1], rails[1][0]), (rails[1][1], rails[2][0])]
    for z0, z1 in panels:
        p.box('Pintura', st, W - st, -PT/2, PT/2, z0, z1)
    relief = 0.07
    for s in (1, -1):
        yb = s*PT/2; yt = s*(PT/2 + relief)
        y0, y1 = min(yb, yt), max(yb, yt)
        # tablero de abajo: fila de grecas
        z0, z1 = panels[0]
        ph = z1 - z0; pw = W - 2*st
        cell = min(ph*0.62, pw/ max(1, round(pw/ (ph*0.62))))
        nG = max(1, int(pw // (cell*1.1)))
        gap = (pw - nG*cell) / (nG + 1)
        for k in range(nG):
            ox = st + gap + k*(cell + gap); oz = z0 + (ph - cell)/2
            mirror = (k % 2 == 1)
            poly = [((5 - x) if mirror else x, y) for x, y in GRECA]
            if mirror: poly = list(reversed(poly))
            p.prism('Madera', poly, y0, y1, ox, oz, cell/5, cell/5)
        # marco de relieve del tablero de abajo
        m = 0.12
        p.box('Madera', st, W - st, y0, y1, z0, z0 + m); p.box('Madera', st, W - st, y0, y1, z1 - m, z1)
        p.box('Madera', st, st + m, y0, y1, z0, z1); p.box('Madera', W - st - m, W - st, y0, y1, z0, z1)
        # tablero de arriba: chalchihuite (disco con anillos) y borde escalonado abajo y arriba
        z0, z1 = panels[1]
        ph = z1 - z0
        p.box('Madera', st, W - st, y0, y1, z0, z0 + m); p.box('Madera', st, W - st, y0, y1, z1 - m, z1)
        p.box('Madera', st, st + m, y0, y1, z0, z1); p.box('Madera', W - st - m, W - st, y0, y1, z0, z1)
        cx = W/2; cz = z0 + ph*0.5
        R = min(pw, ph) * 0.30
        ring_y = s*(PT/2 + relief/2)
        p.torus('Madera', (cx, ring_y, cz), R, relief*0.9, axis='y', seg=20, rseg=4)
        p.torus('Madera', (cx, ring_y, cz), R*0.55, relief*0.9, axis='y', seg=16, rseg=4)
        p.cyl('Cobre', (cx, s*(PT/2 + relief*0.8), cz), R*0.25, relief*1.6, axis='y', segs=12)
        # escalones (pirámides) en las esquinas inferiores y superiores del tablero
        stp = 3; ssz = min(pw, ph) * 0.07
        for zz, flip in ((z0 + m, False), (z1 - m, True)):
            for xx in (st + m, W - st - m - 2*stp*ssz):
                poly = escalones(stp)
                if flip:
                    poly = [(x, -y) for x, y in poly]; poly = list(reversed(poly))
                p.prism('Madera', poly, y0, y1, xx, zz, ssz, ssz)
        # remates de cobre en las esquinas del marco
        for (x, z) in ((st/2, rails[0][1]/2), (W - st/2, rails[0][1]/2), (st/2, H - rh/2), (W - st/2, H - rh/2), (st/2, zmid), (W - st/2, zmid)):
            p.dome('Cobre', (x, s*T/2, z), 0.12, 0.08, s, segs=8)
        # aldaba (anillo de cobre) en el borde libre
        p.torus('Cobre', (W - st/2, s*(T/2 + 0.09), zmid - 0.55), 0.28, 0.06, axis='y', seg=12, rseg=4)
        p.dome('Cobre', (W - st/2, s*T/2, zmid - 0.27), 0.11, 0.08, s, segs=8)
    # franja pintada en el peinazo central
    for s in (1, -1):
        y0, y1 = (T/2, T/2 + 0.03) if s > 0 else (-T/2 - 0.03, -T/2)
        p.box('Pintura', st + 0.25, W - st - 0.25, y0, y1, zmid - 0.12, zmid + 0.12)
    p.cyl('Madera', (0.16, 0, -0.06), 0.14, 0.14, axis='z', segs=8)
    p.cyl('Madera', (0.16, 0, H + 0.06), 0.14, 0.14, axis='z', segs=8)

STYLE = {'rustica': rustica, 'tallada': tallada, 'palaciega': palaciega}
MATOF = {'Pintura': M_PINTURA, 'Cobre': M_COBRE, 'Cuerda': M_CUERDA}

def uv_box(bm, scale=0.25):
    # proyección de caja a escala de mundo: 1 unidad UV = 4 studs; la veta sigue el eje Z (vertical)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            co = l.vert.co
            if ax == 0: u, v = co.y, co.z
            elif ax == 1: u, v = co.x, co.z
            else: u, v = co.x, co.y
            l[uv].uv = (u*scale, v*scale)

col_all = bpy.data.collections.new('Puertas'); scene.collection.children.link(col_all)
stats = []
for i, (name, style, W, H) in enumerate(LEAVES):
    p = Parts(); STYLE[style](p, W, H)
    root = bpy.data.objects.new('Hoja_' + name, None)
    col_all.objects.link(root)
    root.location = (0, 0, 0)
    tris = 0
    for key, bm in p.bm.items():
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.normal_update()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        uv_box(bm)
        me = bpy.data.meshes.new(f'{key}_{name}')
        bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(f'{key}__{name}', me)
        ob.data.materials.append(MATS[style] if key == 'Madera' else MATOF[key])
        col_all.objects.link(ob); ob.parent = root
        tris += sum(len(pp.vertices) - 2 for pp in me.polygons)
    # marcas para el script de colocación: bisagra (0,0,0) y esquina libre de arriba (W,0,H)
    for mname, pos in (('Marca_Bisagra', (0, 0, 0)), ('Marca_Esquina', (W, 0, H))):
        bm = bmesh.new(); r = bmesh.ops.create_cube(bm, size=0.04)
        bmesh.ops.translate(bm, vec=pos, verts=r['verts'])
        me = bpy.data.meshes.new(f'{mname}_{name}'); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(f'{mname}__{name}', me); ob.data.materials.append(M_CUERDA)
        col_all.objects.link(ob); ob.parent = root
    root['estilo'] = style; root['ancho'] = W; root['alto'] = H
    stats.append((name, style, W, H, tris))

for s in stats: print('%-10s %-9s %5.2f x %5.2f  %5d tris' % s)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'Puertas.blend'))
