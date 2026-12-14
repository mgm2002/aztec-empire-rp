# Borde ancho para las fuentes del recinto imperial: 3 módulos (tramo, esquina con rana, caño de serpiente)
# Unidades studs. Suelo z = 0. Agua del lado y < 0 (tramo) / cuadrante x<0,y<0 (esquina).
import sys, os, math, random
sys.path.insert(0, '/home/claude/esc')
import bpy, bmesh
from mathutils import Vector, Matrix
from ek import shot
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get('OUT', 'out'); os.makedirs(OUT, exist_ok=True)
MODO = os.environ.get('MODO', 'fotos')   # fotos | exportar
LEN = 8.0
ZC0, ZC1 = 1.9, 2.55          # cornisa
YI, YO = -2.3, 3.3            # vuelo de la cornisa: 2.3 sobre el agua, 3.3 hacia afuera
YCI, YCO = -0.6, 2.8          # cuerpo
ZB = -2.5
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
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
MATS = {n: tex(n) for n in ('Sillares', 'Losas', 'Greca')}
MATS['Piedra'] = plano('Piedra', (0.66, 0.62, 0.54), 0.9)
MATS['Talla'] = plano('Talla', (0.66, 0.62, 0.54), 0.9)
MATS['Jade'] = plano('Jade', (0.30, 0.55, 0.48), 0.5)
MATS['Roja'] = plano('Roja', (0.62, 0.30, 0.24), 0.85)
ORDEN = list(MATS)

class Mod:
    def __init__(s): s.bm = {k: bmesh.new() for k in ORDEN}
    def uvset(s, mat, f, esc, eje=None):
        uv = s.bm[mat].loops.layers.uv.verify(); f.normal_update(); n = f.normal
        for l in f.loops:
            v = l.vert.co
            if mat == 'Greca':      # banda: U a lo largo, V = alto (2 studs)
                t = Vector((-n.y, n.x, 0)).normalized() if abs(n.z) < 0.9 else Vector((1, 0, 0))
                l[uv].uv = ((v.x*t.x + v.y*t.y)/8.0, v.z/2.0)
            elif abs(n.z) > 0.7: l[uv].uv = (v.x/esc, v.y/esc)
            elif abs(n.x) > abs(n.y): l[uv].uv = (v.y/esc, v.z/esc)
            else: l[uv].uv = (v.x/esc, v.z/esc)
    def caja(s, mat, x0, x1, y0, y1, z0, z1, sin=(), mats=None, esc=6.5):
        bm = s.bm
        F = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]  # abajo, arriba, y0, y1, x0, x1
        P = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        for k, f in enumerate(F):
            if k in sin: continue
            m = (mats or {}).get(k, mat)
            vs = [bm[m].verts.new(P[i]) for i in f]
            fc = bm[m].faces.new(vs); s.uvset(m, fc, esc)
    def perfil(s, mat, pts, x0, x1, esc=6.5, tapas=True):   # extruye un perfil (y,z) de x0 a x1
        bm = s.bm[mat]
        A = [bm.verts.new((x0, y, z)) for (y, z) in pts]; B = [bm.verts.new((x1, y, z)) for (y, z) in pts]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new([A[i], A[j], B[j], B[i]]); s.uvset(mat, f, esc)
        if tapas:
            f = bm.faces.new(list(reversed(A))); s.uvset(mat, f, esc); f = bm.faces.new(B); s.uvset(mat, f, esc)
    def elip(s, mat, c, r, seg=8, ring=5, M=None):
        bm = s.bm[mat]; tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=seg, v_segments=ring, radius=1.0)
        T = Matrix.Translation(c) @ (M or Matrix.Identity(4)) @ Matrix.Diagonal((r[0], r[1], r[2], 1))
        bmesh.ops.transform(tmp, matrix=T, verts=tmp.verts)
        me = bpy.data.meshes.new('t'); tmp.to_mesh(me); tmp.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    def objetos(s, prefijo, coll=None):
        out = []
        for k in ORDEN:
            bm = s.bm[k]
            if not bm.verts: continue
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
            me = bpy.data.meshes.new(f'{prefijo}_{k}'); bm.to_mesh(me); bm.free()
            me.materials.append(MATS[k])
            for p in me.polygons: p.use_smooth = k in ('Talla', 'Jade')
            o = bpy.data.objects.new(f'{prefijo}_{k}', me); (coll or sc.collection).objects.link(o); out.append(o)
        return out

PERFIL_CORNISA = [(YI + 0.25, ZC0), (YI, ZC0 + 0.2), (YI, ZC1 - 0.2), (YI + 0.25, ZC1), (YO - 0.25, ZC1), (YO, ZC1 - 0.2), (YO, ZC0 + 0.2), (YO - 0.25, ZC0)]
def tramo(m, x0, x1):
    m.perfil('Losas', PERFIL_CORNISA, x0, x1, tapas=False)
    # cuerpo: cara al agua de sillares, cara de afuera con greca (z 0..1.9), zócalo
    m.caja('Sillares', x0, x1, YCI, YCO - 0.05, ZB, ZC0, sin=(0, 1, 3, 4, 5))
    m.caja('Greca', x0, x1, YCO - 0.05, YCO, ZB, ZC0, sin=(0, 2, 4, 5))       # banda (con canto arriba: malla con grosor)
    m.caja('Sillares', x0, x1, YCO, YCO + 0.3, ZB, 0.3, sin=(0, 2, 4, 5))   # zócalo
    m.caja('Roja', x0, x1, YCO - 0.03, YCO + 0.015, ZC0 - 0.12, ZC0 - 0.02, sin=(0, 2, 4, 5))
def esquina(m):
    # poste cuadrado en la esquina (agua en x<0, y<0)
    a0, a1 = YI - 0.4, YO + 0.4
    m.caja('Sillares', a0, a1, a0, a1, ZB, 3.0, sin=(0, 1))
    m.caja('Greca', a0 - 0.05, a1 + 0.05, a0 - 0.05, a1 + 0.05, 0.6, 2.6, sin=(0, 1))
    m.perfil('Losas', [(a0 - 0.5, 3.0), (a0 - 0.5, 3.45), (a1 + 0.5, 3.45), (a1 + 0.5, 3.0)], a0 - 0.5, a1 + 0.5)
    # disco de jade (chalchihuite) en los dos lados de afuera
    for (c, ax) in [((a1 + 0.06, (a0 + a1)/2, 1.6), 'x'), (((a0 + a1)/2, a1 + 0.06, 1.6), 'y')]:
        M = Matrix.Rotation(math.pi/2, 4, 'Y' if ax == 'x' else 'X')
        m.elip('Jade', Vector(c), (0.55, 0.55, 0.08), seg=10, ring=3, M=M)
    # rana de piedra mirando al agua (diagonal -x -y)
    cx = cy = (a0 + a1)/2; z = 3.45
    R = Matrix.Rotation(math.radians(-45), 4, 'Z')    # frente local -Y -> (-1,-1)
    def P(x, y, zz): return Vector((cx, cy, z)) + (R @ Vector((x, y, zz, 0))).xyz
    m.elip('Talla', P(0, 0.1, 0.75), (1.25, 1.45, 0.8), seg=10, ring=6, M=R)          # cuerpo
    m.elip('Talla', P(0, -1.0, 1.3), (1.0, 0.8, 0.6), seg=10, ring=5, M=R)            # cabeza
    for sx in (-1, 1):
        m.elip('Talla', P(sx*0.55, -1.25, 1.85), (0.32, 0.32, 0.32), seg=8, ring=4)  # ojos
        m.elip('Jade', P(sx*0.55, -1.45, 1.9), (0.14, 0.1, 0.14), seg=6, ring=3)
        m.elip('Talla', P(sx*1.15, 0.7, 0.45), (0.55, 0.95, 0.45), seg=8, ring=4, M=R)  # muslo
        m.elip('Talla', P(sx*0.95, -0.85, 0.25), (0.35, 0.55, 0.25), seg=6, ring=3, M=R)  # mano
    m.elip('Talla', P(0, 0, 0.12), (1.5, 1.7, 0.18), seg=10, ring=3, M=R)              # base
def canio(m):
    # bloque sobre la cornisa con cabeza de serpiente que escupe agua (hacia -y)
    m.caja('Sillares', -1.6, 1.6, -0.6, 2.4, ZC1, ZC1 + 1.1, sin=(0,))
    m.perfil('Losas', [(-0.8, ZC1 + 1.1), (-0.8, ZC1 + 1.35), (2.6, ZC1 + 1.35), (2.6, ZC1 + 1.1)], -1.8, 1.8)
    # cabeza en bloque: cráneo, hocico, mandíbula, ojos, colmillos, voluta de la nariz
    m.caja('Piedra', -1.1, 1.1, -2.2, -0.5, ZC1 - 0.2, ZC1 + 1.0, sin=(5,) if False else ())
    m.caja('Piedra', -0.9, 0.9, -3.4, -2.2, ZC1 + 0.25, ZC1 + 0.85)          # hocico
    m.caja('Piedra', -0.85, 0.85, -3.1, -2.2, ZC1 - 0.25, ZC1 + 0.05)        # mandíbula
    m.caja('Roja', -0.7, 0.7, -3.25, -2.2, ZC1 + 0.05, ZC1 + 0.25, sin=(1,))  # boca
    for sx in (-1, 1):
        m.caja('Piedra', sx*0.55 - 0.3, sx*0.55 + 0.3, -2.0, -1.4, ZC1 + 0.95, ZC1 + 1.35)   # ceja
        m.elip('Jade', Vector((sx*0.55, -2.05, ZC1 + 0.85)), (0.22, 0.08, 0.22), seg=6, ring=3)
        m.caja('Piedra', sx*0.55 - 0.1, sx*0.55 + 0.1, -3.2, -3.0, ZC1 - 0.05, ZC1 + 0.25, sin=(0,))   # colmillo
    m.caja('Piedra', -0.35, 0.35, -3.7, -3.3, ZC1 + 0.6, ZC1 + 1.25)          # voluta de la nariz
    for k, (y0, y1, h) in enumerate([(-1.4, -0.9, 1.75), (-0.9, -0.4, 2.0)]):
        m.caja('Piedra', -1.0 + 0.15*k, 1.0 - 0.15*k, y0, y1, ZC1 + 1.0, ZC1 + h)   # plumas en escalón
    m.caja('Roja', -1.12, 1.12, -2.0, -0.6, ZC1 + 0.55, ZC1 + 0.7, sin=(0, 1))
    m.caja('Piedra', -0.6, 0.6, -3.6, -3.2, ZC1 + 0.85, ZC1 + 1.25)

def pilar(m):
    # poste junto a un paso (puente o piedras): como el de la esquina pero simétrico en x, con remate y bola de jade
    a0, a1, h = YI - 0.4, YO + 0.4, 3.2
    cy = (a0 + a1)/2
    m.caja('Sillares', -h, h, a0, a1, ZB, 3.0, sin=(0, 1))
    m.caja('Greca', -h - 0.05, h + 0.05, a0 - 0.05, a1 + 0.05, 0.6, 2.6, sin=(0, 1))
    m.perfil('Losas', [(a0 - 0.5, 3.0), (a0 - 0.5, 3.45), (a1 + 0.5, 3.45), (a1 + 0.5, 3.0)], -h - 0.5, h + 0.5)
    M = Matrix.Rotation(math.pi/2, 4, 'X')
    m.elip('Jade', Vector((0, a1 + 0.06, 1.6)), (0.55, 0.55, 0.08), seg=10, ring=3, M=M)
    m.caja('Piedra', -1.7, 1.7, cy - 1.7, cy + 1.7, 3.45, 4.05, sin=(0,))
    m.caja('Piedra', -1.2, 1.2, cy - 1.2, cy + 1.2, 4.05, 4.55, sin=(0,))
    m.caja('Roja', -1.22, 1.22, cy - 1.22, cy + 1.22, 4.2, 4.35, sin=(0, 1))
    m.elip('Talla', Vector((0, cy, 5.05)), (0.62, 0.62, 0.55), seg=10, ring=6)

if MODO == 'exportar':
    import json
    datos = {}
    def exportar(nombre, fn):
        m = Mod(); fn(m); objs = m.objetos(nombre)
        for o in objs:
            vs = [v.co for v in o.data.vertices]
            lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
            c = (lo + hi)/2; t = hi - lo
            datos[o.name] = {'tam': [round(t.x, 3), round(t.z, 3), round(t.y, 3)], 'centro': [round(-c.x, 3), round(c.z, 3), round(c.y, 3)],
                             'tris': sum(len(p.vertices) - 2 for p in o.data.polygons)}
        return objs
    todos = exportar('FT_Tramo', lambda m: tramo(m, -LEN/2, LEN/2)) + exportar('FT_Esquina', esquina) + exportar('FT_Canio', canio) + exportar('FT_Pilar', pilar)
    for i, o in enumerate(todos): o.scale = (0.28,)*3; o.location.x = i*4
    bpy.ops.object.select_all(action='DESELECT')
    for o in todos: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'Fuentes_Borde.glb'), export_format='GLB', use_selection=True,
                              export_image_format='JPEG', export_jpeg_quality=88, export_apply=True, export_yup=True)
    json.dump(datos, open(os.path.join(OUT, 'Fuentes_Borde_datos.json'), 'w'), indent=1)
    for k, v in sorted(datos.items()): print(k, v['tris'])
    sys.exit(0)

# ---------- fotos: estanque completo de AxB (agua) ----------
A_, B_ = float(os.environ.get('A', 72)), float(os.environ.get('B', 83))
m = Mod()
def lado(x0, x1, y, rot):   # tramos a lo largo de un lado
    pass
# armamos con transformaciones: cada lado = rectángulo de tramos rotado
objs = []
def colocar(fn, M):
    mm = Mod(); fn(mm)
    for k in ORDEN:
        bmesh.ops.transform(mm.bm[k], matrix=M, verts=mm.bm[k].verts)
        me = bpy.data.meshes.new('x'); mm.bm[k].to_mesh(me); m.bm[k].from_mesh(me); bpy.data.meshes.remove(me)
lados = [((0, -B_/2), (1, 0), A_), ((A_/2, 0), (0, 1), B_), ((0, B_/2), (-1, 0), A_), ((-A_/2, 0), (0, -1), B_)]
tris_tot = 0
HUECO = float(os.environ.get('HUECO', 0))
def segmentos(L, conhueco):
    if not conhueco: return [(-L/2, L/2)]
    e = HUECO/2 + 3.2
    return [(-L/2, -e), (e, L/2)]
for li, (c, d, L) in enumerate(lados):
  for (s0, s1) in segmentos(L, HUECO > 0 and li == 0):
    Ls = s1 - s0
    n = max(1, math.ceil(Ls/LEN)); k = Ls/n
    ang = math.atan2(d[1], d[0])
    R = Matrix.Rotation(ang, 4, 'Z')
    out = Vector((d[1], -d[0], 0))      # normal hacia afuera (derecha del sentido)
    for i in range(n):
        xm = s0 + (i + 0.5)*k
        p = Vector((c[0], c[1], 0)) + (R @ Vector((xm, 0, 0, 0))).xyz
        M = Matrix.Translation(p) @ R @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Diagonal((k/LEN, 1, 1, 1))
        # tramo: agua en -y local; tras girar 180 el agua queda hacia adentro
        colocar(lambda mm: tramo(mm, -LEN/2, LEN/2), M)
  if HUECO > 0 and li == 0:
    for xm in (-(HUECO/2 + 3.2), HUECO/2 + 3.2):
        p = Vector((c[0], c[1], 0)) + (R @ Vector((xm, 0, 0, 0))).xyz
        colocar(pilar, Matrix.Translation(p) @ R @ Matrix.Rotation(math.pi, 4, 'Z'))
  else:
    pm = Vector((c[0], c[1], 0))
    colocar(canio, Matrix.Translation(pm) @ R @ Matrix.Rotation(math.pi, 4, 'Z'))
for (sx, sy) in [(1, 1), (-1, 1), (-1, -1), (1, -1)]:
    ang = math.atan2(sy, sx) - math.radians(45)
    colocar(esquina, Matrix.Translation((sx*A_/2, sy*B_/2, 0)) @ Matrix.Rotation(ang, 4, 'Z'))
objs = m.objetos('Fuente')
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs); print('TRIS estanque', tris)
# contexto
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.55, 0.68, 0.85, 1); bg.inputs['Strength'].default_value = 0.8
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 4.0; sun.data.angle = math.radians(3); sun.rotation_euler = (math.radians(48), 0, math.radians(40))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 40; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
mg = plano('Pasto', (0.33, 0.45, 0.22), 1.0)
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0)); bpy.context.object.data.materials.append(mg)
ma = bpy.data.materials.new('Agua'); ma.use_nodes = True; b = ma.node_tree.nodes['Principled BSDF']
b.inputs['Base Color'].default_value = (0.05, 0.16, 0.15, 1); b.inputs['Roughness'].default_value = 0.06
# agua "de terreno" con orilla dentada (celdas de 4) que llega hasta 1.5 studs dentro del borde viejo
bm = bmesh.new()
for i in range(int(A_//4) + 2):
    for j in range(int(B_//4) + 2):
        x, y = -A_/2 - 2 + i*4, -B_/2 - 2 + j*4
        if abs(x + 2) > A_/2 + 1.5 or abs(y + 2) > B_/2 + 1.5: continue
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=2, matrix=Matrix.Translation((x + 2, y + 2, 1.6)))
me = bpy.data.meshes.new('Agua'); bm.to_mesh(me); o = bpy.data.objects.new('Agua', me); sc.collection.objects.link(o); me.materials.append(ma)
# borde viejo (para ver que lo tapa)
bpy.ops.mesh.primitive_cube_add(location=(0, -B_/2 - 0.6, 0.8)); c = bpy.context.object; c.scale = (A_/2, 0.6, 0.8); c.data.materials.append(plano('Viejo', (0.95, 0.2, 0.9)))
# figura de escala
fig = plano('Fig', (0.62, 0.62, 0.64))
bpy.ops.mesh.primitive_cylinder_add(radius=0.75, depth=3.2, location=(A_/2 + 8, -B_/2 + 10, 2.9)); bpy.context.object.data.materials.append(fig)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.7, location=(A_/2 + 8, -B_/2 + 10, 4.9)); bpy.context.object.data.materials.append(fig)
S = max(A_, B_)
if not os.environ.get('SOLO'): shot(sc, cam, f'{OUT}/f_arriba.png', (S*0.9, -S*1.05, S*0.75), (0, 0, 0), lens=35)
if not os.environ.get('SOLO'): shot(sc, cam, f'{OUT}/f_esquina.png', (A_/2 + 9, -B_/2 - 9, 6), (A_/2 - 3, -B_/2 + 3, 2.5), lens=30)
if not os.environ.get('SOLO'): shot(sc, cam, f'{OUT}/f_canio.png', (A_*0.18, -B_/2 + 12, 4.5), (0, -B_/2, 2.6), lens=32)
if HUECO > 0: shot(sc, cam, f'{OUT}/f_hueco.png', (6, -B_/2 - 16, 7), (0, -B_/2 + 2, 2), lens=32)
if not os.environ.get('SOLO'): shot(sc, cam, f'{OUT}/f_borde.png', (-A_/4, -B_/2 - 14, 4), (-A_/4 + 6, -B_/2, 1.5), lens=35)
