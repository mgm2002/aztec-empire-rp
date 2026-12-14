# Simula ColocarFuentes.lua (mismos marcos) y lo dibuja en Blender para revisar
import os, sys, math
sys.argv = [sys.argv[0]]
os.environ['MODO'] = 'lib'
src = open('fuente.py').read().split("if MODO == 'exportar':")[0]
exec(src)
import numpy as np
from mathutils import Matrix, Vector
UP = np.array([0, 1, 0.])
def fromMatrix(p, vX, vY, vZ=None):
    if vZ is None: vZ = np.cross(vX, vY)
    M = np.eye(4); M[:3, 0] = vX; M[:3, 1] = vY; M[:3, 2] = vZ; M[:3, 3] = p; return M
LEN, YI, YO, YCO = 8, -2.3, 3.3, 2.8
A0, A1, PH = YI - 0.4, YO + 0.4, 3.2
F = {'Kiosco': ([1352.45, 1423.55, 22.45, 104.55], [('z0', 1388, 8.4)], ['x0', 'x1', 'z0', 'z1']),
     'EmpN': ([1814.3, 1830.7, 147.3, 196.7], [('x0', 172, 5), ('x1', 172, 5)], ['z0', 'z1']),
     'Altar': ([1813.33, 1831.67, 210.33, 228.67], [], [])}
def lados(l):
    cx, cz = (l[0] + l[1]) / 2, (l[2] + l[3]) / 2
    return {'x0': (np.array([l[0], 0, cz]), np.array([-1, 0, 0.]), l[3] - l[2]), 'x1': (np.array([l[1], 0, cz]), np.array([1, 0, 0.]), l[3] - l[2]),
            'z0': (np.array([cx, 0, l[2]]), np.array([0, 0, -1.]), l[1] - l[0]), 'z1': (np.array([cx, 0, l[3]]), np.array([0, 0, 1.]), l[1] - l[0])}
def marcoLado(s, base, xm):
    c, sale, _ = s; along = np.cross(sale, UP); p = c + along * xm; p[1] = base
    return fromMatrix(p, np.cross(UP, sale), UP)
def marcoEsquina(x, z, sx, sz, base):
    a, b = np.array([sx, 0, 0.]), np.array([0, 0, sz * 1.])
    if sz != -sx: a, b = b, a
    M = fromMatrix(np.array([x, base, z]), -a, UP, b)
    assert np.allclose(np.cross(-a, UP), b), 'mano'
    return M
def piezas(l, pasos, canios, base=0):
    out = []
    for nombre, s in lados(l).items():
        c, sale, largo = s; along = np.cross(sale, UP)
        cortes, huecos = [-largo / 2, largo / 2], []
        for (ln, w0, an) in pasos:
            if ln == nombre:
                w = np.array([w0 if nombre[0] == 'z' else c[0], 0, w0 if nombre[0] == 'x' else c[2]])
                xm = (w - c) @ along; e = an / 2 + PH
                cortes += [xm - e, xm + e]; huecos.append((xm - e, xm + e))
                out += [('pilar', marcoLado(s, base, xm - e), 1), ('pilar', marcoLado(s, base, xm + e), 1)]
        cortes.sort()
        for a, b in zip(cortes, cortes[1:]):
            mid = (a + b) / 2
            if any(h[0] < mid < h[1] for h in huecos) or b - a <= 0.5: continue
            n = max(1, math.ceil((b - a) / LEN)); k = (b - a) / n
            out += [('tramo', marcoLado(s, base, a + (j + 0.5) * k), k / LEN) for j in range(n)]
        if nombre in canios and not any(h[0] < 3 and h[1] > -3 for h in huecos):
            out.append(('canio', marcoLado(s, base, 0), 1))
    for sx in (-1, 1):
        for sz in (-1, 1):
            out.append(('esquina', marcoEsquina(l[0] if sx < 0 else l[1], l[2] if sz < 0 else l[3], sx, sz, base), 1))
    return out
FN = {'tramo': lambda m: tramo(m, -LEN/2, LEN/2), 'esquina': esquina, 'pilar': pilar, 'canio': canio}
cual = os.environ.get('F', 'EmpN'); l, pasos, canios = F[cual]
m = Mod()
B2R = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]])   # Blender local -> Roblox local
for tipo, cf, k in piezas(l, pasos, canios):
    mm = Mod(); FN[tipo](mm)
    S = np.diag([k, 1, 1.])          # escala en x de Blender (= X local de Roblox)
    Rw = B2R.T @ cf[:3, :3] @ B2R    # rot en coords Blender
    pw = B2R.T @ cf[:3, 3]           # wait: world mapping Roblox->Blender es (X,Y,Z)->(-X,Z,Y)
    W = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]])  # Roblox world -> Blender world (involutiva)
    Mb = np.eye(4); Mb[:3, :3] = W @ cf[:3, :3] @ B2R @ S; Mb[:3, 3] = W @ cf[:3, 3]
    for kk in ORDEN:
        bmesh.ops.transform(mm.bm[kk], matrix=Matrix(Mb.tolist()), verts=mm.bm[kk].verts)
        me = bpy.data.meshes.new('x'); mm.bm[kk].to_mesh(me); m.bm[kk].from_mesh(me); bpy.data.meshes.remove(me)
objs = m.objetos('F')
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.8
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); sc.collection.objects.link(sun); sun.data.energy = 4; sun.rotation_euler = (math.radians(40), 0, math.radians(30))
sc.render.engine = 'CYCLES'
if sc.render.engine == 'CYCLES': sc.cycles.samples = 16
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
# agua: Blender (-X, Z) del rectangulo linea
ma = plano('Agua', (0.1, 0.35, 0.4), 0.1)
bpy.ops.mesh.primitive_plane_add(size=1, location=(-(l[0] + l[1]) / 2, (l[2] + l[3]) / 2, 1.6)); o = bpy.context.object; o.scale = (l[1] - l[0], l[3] - l[2], 1); o.data.materials.append(ma)
cx, cy = -(l[0] + l[1]) / 2, (l[2] + l[3]) / 2; S_ = max(l[1] - l[0], l[3] - l[2])
shot(sc, cam, f'sim_{cual}_arriba.png', (cx + 0.01, cy + 0.01, S_ * 1.6), (cx, cy, 0), lens=35)
shot(sc, cam, f'sim_{cual}_3q.png', (cx + S_ * 0.5, cy - S_ * 0.7, S_ * 0.45), (cx, cy, 0), lens=35)
print('ok', len(piezas(l, pasos, canios)))
