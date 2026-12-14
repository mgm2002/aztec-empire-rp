# Locales v2 del mercado (Max 14-dic 06:12 UTC: "un poco más amplios, más elaborados, recuerda que son taller
# también; letreros afuera, las columnas tapan; ya son columnas nuevas").
# 4 locales en la nave sur de Workspace.Model.Mercado: Herramientas | Granero | pasillo (1 tramo) | Textiles | Cerámica.
# Cada local: tienda al frente (mostrador decorado, repisas, cosas colgadas) + taller atrás con 2 arcos abiertos.
#
# Marco de Blender: X = -(x - 845.6), Y = z - 988, Z = y - 61.1 (x, y, z de Roblox). En Studio: mundo = O + (-X, Z, Y),
# O = (845.6, 61.1, 988). La marca Locales_Origen va en Blender (0, 0, 0.5).
#
# Variables de entorno: OUT (carpeta), MODO = render | exportar, VIS = lista de tomas, SAMPLES.
import sys, os, math, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, '/home/claude/chia/codigo')
import bpy, bmesh
from mathutils import Vector, Matrix, Euler

OUT = os.environ.get('OUT', '/home/claude/locales/v2'); MODO = os.environ.get('MODO', 'render')
ATLAS = os.path.join(OUT, 'atlas_locales.png'); RG = json.load(open(os.path.join(OUT, 'atlas_locales.json')))
CX, CZ, FL, TOP = 845.6, 988.0, 61.1, 77.8
def L(x, z, y=FL): return Vector((-(x - CX), z - CZ, y - FL))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection

# ------------------------------------------------------------------ acumulador de mallas por (grupo, material)
ACC = {}
def acc(grupo, mat):
    k = (grupo, mat)
    if k not in ACC: ACC[k] = ([], [], [])
    return ACC[k]
def cara(grupo, mat, pts, uvs=None):
    V, F, U = acc(grupo, mat); i0 = len(V)
    V.extend(pts); F.append(tuple(range(i0, i0 + len(pts))))
    U.append(uvs if uvs else [(0.5, 0.5)] * len(pts))
def ruv(reg, u, v):
    """u, v (0..1) dentro de la región del atlas."""
    u0, v0, u1, v1 = RG[reg]; m = 0.002
    return (u0 + m + (u1 - u0 - 2 * m) * min(max(u, 0), 1), v0 + m + (v1 - v0 - 2 * m) * min(max(v, 0), 1))

def caja_b(grupo, mat, a, b, reg=None, urng=(0, 1), vrng=(0, 1), lados='xyztb'):
    """Caja alineada en coordenadas de Blender entre a y b. reg: región del atlas para las caras (estirada).
    urng/vrng: subrango de la región para las caras largas."""
    x0, y0, z0 = (min(a[i], b[i]) for i in range(3)); x1, y1, z1 = (max(a[i], b[i]) for i in range(3))
    def f(pts, uvs):
        cara(grupo, mat, [Vector(p) for p in pts], [ruv(reg, *uv) for uv in uvs] if reg else None)
    U0, U1 = urng; V0, V1 = vrng
    if 'y' in lados:  # caras -Y (frente a la plaza) y +Y
        f([(x1, y0, z0), (x0, y0, z0), (x0, y0, z1), (x1, y0, z1)], [(U0, V0), (U1, V0), (U1, V1), (U0, V1)])
        f([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], [(U0, V0), (U1, V0), (U1, V1), (U0, V1)])
    if 'x' in lados:
        f([(x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1)], [(U0, V0), (U1, V0), (U1, V1), (U0, V1)])
        f([(x1, y1, z0), (x1, y0, z0), (x1, y0, z1), (x1, y1, z1)], [(U0, V0), (U1, V0), (U1, V1), (U0, V1)])
    if 't' in lados: f([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], [(0, 0), (1, 0), (1, 1), (0, 1)])
    if 'b' in lados: f([(x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0)], [(0, 0), (1, 0), (1, 1), (0, 1)])
def caja(grupo, mat, x0, x1, z0, z1, y0, y1, **kw):
    """Caja en coordenadas de Roblox (x, z en planta; y altura absoluta)."""
    caja_b(grupo, mat, L(x0, z0, y0), L(x1, z1, y1), **kw)
def cajac(grupo, mat, c, s, rot=0.0, reg=None):
    """Caja de centro c (Blender), medidas s (Blender) girada rot alrededor de Z."""
    M = Matrix.Rotation(rot, 3, 'Z'); sx, sy, sz = s[0] / 2, s[1] / 2, s[2] / 2
    v = {(i, j, k): c + M @ Vector((i * sx, j * sy, k * sz)) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)}
    caras = [((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)), ((1, 1, -1), (-1, 1, -1), (-1, 1, 1), (1, 1, 1)),
             ((-1, 1, -1), (-1, -1, -1), (-1, -1, 1), (-1, 1, 1)), ((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)),
             ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)), ((-1, 1, -1), (1, 1, -1), (1, -1, -1), (-1, -1, -1))]
    for q in caras:
        cara(grupo, mat, [v[p] for p in q], [ruv(reg, *uv) for uv in ((0, 0), (1, 0), (1, 1), (0, 1))] if reg else None)
def torno(grupo, mat, c, perfil, n=12, reg=None, tapa=True, escala=(1, 1)):
    """Sólido de revolución: perfil [(r, z)] desde abajo. reg: u alrededor, v a lo largo del perfil."""
    anillos = []
    for (r, z) in perfil:
        anillos.append([c + Vector((math.cos(2 * math.pi * k / n) * r * escala[0], math.sin(2 * math.pi * k / n) * r * escala[1], z)) for k in range(n + 1)])
    m = len(perfil)
    for i in range(m - 1):
        for k in range(n):
            pts = [anillos[i][k], anillos[i][k + 1], anillos[i + 1][k + 1], anillos[i + 1][k]]
            uvs = [ruv(reg, k / n, i / (m - 1)), ruv(reg, (k + 1) / n, i / (m - 1)), ruv(reg, (k + 1) / n, (i + 1) / (m - 1)), ruv(reg, k / n, (i + 1) / (m - 1))] if reg else None
            cara(grupo, mat, pts, uvs)
    if tapa and perfil[-1][0] > 0.01:
        cara(grupo, mat, [anillos[-1][k] for k in range(n)], [ruv(reg, 0.5, 1)] * n if reg else None)
    if tapa and perfil[0][0] > 0.01:
        cara(grupo, mat, [anillos[0][k] for k in reversed(range(n))], [ruv(reg, 0.5, 0)] * n if reg else None)
def cil(grupo, mat, c, r, h, n=10, reg=None): torno(grupo, mat, c, [(r, 0), (r, h)], n, reg)
def cil_eje(grupo, mat, a, b, r, n=8, reg=None):
    """Cilindro entre los puntos a y b (Blender)."""
    d = (b - a); Lg = d.length; z = d.normalized(); x = z.orthogonal().normalized(); y = z.cross(x)
    for k in range(n):
        t0, t1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        p = lambda t, s: a + d * s + (x * math.cos(t) + y * math.sin(t)) * r
        cara(grupo, mat, [p(t0, 0), p(t1, 0), p(t1, 1), p(t0, 1)], [ruv(reg, k / n, 0), ruv(reg, (k + 1) / n, 0), ruv(reg, (k + 1) / n, 1), ruv(reg, k / n, 1)] if reg else None)
def esfera(grupo, mat, c, r, n=10, anillos=6, esc=(1, 1, 1), reg=None):
    perfil = [(math.sin(math.pi * i / anillos) * r, -math.cos(math.pi * i / anillos) * r) for i in range(anillos + 1)]
    perfil = [(max(pr, 0.0), z * esc[2]) for pr, z in perfil]
    torno(grupo, mat, c, perfil, n, reg, tapa=False, escala=(esc[0], esc[1]))
def cono(grupo, mat, c, r, h, n=12, r2=0.0): torno(grupo, mat, c, [(r, 0), (r2, h)] if r2 else [(r, 0), (0.001, h)], n)
def plano_reg(grupo, reg, pts, mat='Pintado'):
    cara(grupo, mat, [Vector(p) for p in pts], [ruv(reg, 0, 0), ruv(reg, 1, 0), ruv(reg, 1, 1), ruv(reg, 0, 1)])

# ------------------------------------------------------------------ registros para Studio
COL = []      # cajas de colisión (mundo de Roblox): [nombre, cx, cy, cz, sx, sy, sz]
PUNTOS = {}   # puntos con nombre para el script de Studio
def colision(nombre, x0, x1, z0, z1, y0, y1):
    COL.append([nombre, round((x0 + x1) / 2, 3), round((y0 + y1) / 2, 3), round((z0 + z1) / 2, 3), round(abs(x1 - x0), 3), round(abs(y1 - y0), 3), round(abs(z1 - z0), 3)])
def punto(clave, **d): PUNTOS.setdefault(clave, []).append(d)

# ------------------------------------------------------------------ medidas de la nave sur (cajas de colisión del rbxl)
ZF = 969.0            # fila de columnas del frente
ZW0 = 970.7           # donde empiezan los muros nuevos (detrás de los ábacos de las columnas nuevas)
ZM0, ZM1 = 986.4, 989.4    # muro medio (envuelve los paneles y columnas que ya están)
ZB0, ZBm, ZB1 = 1005.3, 1006.8, 1008.3   # muro del fondo: mitad de adentro blanca, mitad de afuera como el exterior
LOCALES = {
    'herramientas': dict(xa=768.55, xb=803.0, arcos=[(768.55, 776.1), (789.4, 796.8)], tela='manta3', nombre='Herramientas'),
    'granero':      dict(xa=804.4, xb=839.05, arcos=[(810.6, 818.0), (831.3, 839.05)], tela='manta1', nombre='Granero'),
    'textiles':     dict(xa=852.15, xb=886.8, arcos=[(852.15, 859.9), (873.2, 880.6)], tela='manta0', nombre='Textiles'),
    'ceramica':     dict(xa=888.2, xb=922.7, arcos=[(894.5, 901.8), (915.1, 922.7)], tela='manta2', nombre='Ceramica'),
}
GR = {k: 'Local_' + v['nombre'] for k, v in LOCALES.items()}

# franjas de los muros (alto sobre el piso de la nave): como los paneles del mercado
FR_INT = [(0, 3.0, 'Pintura_Roja'), (3.0, 3.25, 'Pintura_Negra'), (3.25, 11.2, 'Pintura_Blanca'), (11.2, 11.45, 'Pintura_Roja'),
          (11.45, 13.85, 'FRISO'), (13.85, 14.1, 'Pintura_Roja'), (14.1, 16.7, 'Pintura_Verde_Jade')]
FR_EXT = [(a, b, 'Pintura_Amarilla' if m == 'Pintura_Blanca' else m) for a, b, m in FR_INT]

def muro(g, x0, x1, z0, z1, y0=FL, y1=TOP, franjas=FR_INT, col_nombre='Colision_Muro'):
    """Muro pintado por franjas entre y0 y y1 (alturas absolutas). El friso va en tramos de 8 studs."""
    largo_x = (x1 - x0) >= (z1 - z0)
    for a, b, m in franjas:
        ya, yb = max(FL + a, y0), min(FL + b, y1)
        if yb - ya < 0.01: continue
        if m != 'FRISO':
            caja(g, m, x0, x1, z0, z1, ya, yb); continue
        # friso: tramos de hasta 8 studs con la textura a escala
        p0, p1 = (x0, x1) if largo_x else (z0, z1)
        t = p0
        while t < p1 - 0.01:
            e = min(t + 8.0, p1); frac = (e - t) / 8.0
            va, vb = (ya - (FL + a)) / (b - a), (yb - (FL + a)) / (b - a)
            if largo_x: caja(g, 'Pintado', t, e, z0, z1, ya, yb, reg='friso', urng=(0, frac), vrng=(va, vb))
            else: caja(g, 'Pintado', x0, x1, t, e, ya, yb, reg='friso', urng=(0, frac), vrng=(va, vb))
            t = e
    if col_nombre: colision(col_nombre, x0, x1, z0, z1, y0, y1)

def muro_con_arcos(g, x0, x1, z0, z1, arcos, alto_arco=10.0):
    """Muro medio (a lo largo de x) con vanos abiertos; marco de madera y cortina enrollada arriba."""
    cortes = sorted((max(a, x0), min(b, x1)) for a, b in arcos)
    t = x0
    for a, b in cortes:
        c = (a + b) / 2; w = min(6.2, b - a - 0.4); va, vb = c - w / 2, c + w / 2
        if va - t > 0.05: muro(g, t, va, z0, z1)
        muro(g, va, vb, z0, z1, y0=FL + alto_arco, col_nombre='Colision_Dintel')
        # marco de madera: jambas, dintel y cortina enrollada
        for xx in (va, vb - 0.5):
            caja(g, 'Madera', xx, xx + 0.5, z0 - 0.15, z1 + 0.15, FL, FL + alto_arco)
        caja(g, 'Madera', va - 0.4, vb + 0.4, z0 - 0.2, z1 + 0.2, FL + alto_arco - 0.6, FL + alto_arco)
        rollo = L(c, z0 - 0.6, FL + alto_arco - 1.1)
        cil_eje(g, 'Pintado', rollo + Vector((w / 2 - 0.3, 0, 0)), rollo - Vector((w / 2 - 0.3, 0, 0)), 0.45, 10, reg=LOCALES_TELA.get(g, 'manta1'))
        t = vb
    if x1 - t > 0.05: muro(g, t, x1, z0, z1)
LOCALES_TELA = {GR[k]: v['tela'] for k, v in LOCALES.items()}

# ------------------------------------------------------------------ estructura de cada local
def estructura(k):
    d = LOCALES[k]; g = GR[k]; xa, xb = d['xa'], d['xb']
    # muro medio con 2 arcos al taller
    muro_con_arcos(g, xa, xb, ZM0, ZM1, d['arcos'])
    # fondo: mitad de adentro (blanca) y mitad de afuera (como el exterior del mercado)
    muro(g, xa, xb, ZB0, ZBm); muro(g, xa, xb, ZBm, ZB1, franjas=FR_EXT, col_nombre=None)
    colision('Colision_Fondo', xa, xb, ZBm, ZB1, FL, TOP)
    # cornisa de madera donde el muro toca las vigas (tapa la junta con el techo)
    for z0, z1 in ((ZM0 - 0.3, ZM1 + 0.3), (ZB0 - 0.3, ZB0 + 0.2)):
        caja(g, 'Madera', xa, xb, z0, z1, TOP - 0.6, TOP - 0.1)

def lado(g, x0, x1, extremo=False):
    """Muro que va del frente al fondo (división entre locales, pasillo o cierre de un extremo)."""
    muro(g, x0, x1, ZW0, ZB1)
    # remate de piedra al frente del muro (se ve desde la plaza)
    caja(g, 'Estuco_Caliza', x0 - 0.25, x1 + 0.25, ZW0 - 0.25, ZW0 + 0.6, FL, FL + 0.8)
    caja(g, 'Estuco_Caliza', x0 - 0.25, x1 + 0.25, ZW0 - 0.25, ZW0 + 0.6, TOP - 1.0, TOP)

# ------------------------------------------------------------------ piezas comunes
def mostrador(g, x0, x1, z0, z1, tela):
    """Mostrador de estuco con zoclo rojo, friso al frente y tabla de madera; colisión incluida."""
    h = 3.4
    caja(g, 'Pintura_Roja', x0, x1, z0, z1, FL, FL + 1.0)
    caja(g, 'Pintura_Blanca', x0, x1, z0, z1, FL + 1.0, FL + 1.3)
    t = x0
    while t < x1 - 0.01:  # friso al frente del mostrador
        e = min(t + 6.0, x1)
        caja(g, 'Pintado', t, e, z0, z1, FL + 1.3, FL + 2.9, reg='friso', urng=(0, (e - t) / 6.0), lados='yxb')
        t = e
    caja(g, 'Pintura_Negra', x0, x1, z0, z1, FL + 2.9, FL + 3.0)
    caja(g, 'Madera', x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, FL + 3.0, FL + h, reg=None)
    colision('Colision_Mostrador', x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, FL, FL + h)
    return FL + h

def repisa(g, x0, x1, z0, z1, alturas, postes=True):
    for y in alturas:
        caja(g, 'Madera', x0, x1, z0, z1, y, y + 0.3)
    if postes:
        for xx in (x0, x1 - 0.35):
            for zz in (z0, z1 - 0.35):
                caja(g, 'Madera', xx, xx + 0.35, zz, zz + 0.35, FL, max(alturas) + 0.3)
    colision('Colision_Repisa', x0, x1, z0, z1, FL, max(alturas) + 0.3)

def petate(g, x0, x1, z0, z1):
    caja(g, 'Pintado', x0, x1, z0, z1, FL + 0.02, FL + 0.08, reg='petate')

def canasta(g, c, r=0.8, h=0.9, grano=None):
    torno(g, 'Paja', c, [(r * 0.7, 0), (r, h * 0.7), (r * 1.05, h), (r * 0.95, h)], 12, tapa=False)
    cara(g, 'Paja', [c + Vector((math.cos(2 * math.pi * k / 12) * r * 0.7, math.sin(2 * math.pi * k / 12) * r * 0.7, 0.01)) for k in reversed(range(12))])
    if grano:
        torno(g, 'Pintado', c + Vector((0, 0, h * 0.8)), [(r * 0.98, 0), (r * 0.7, 0.25), (0.01, 0.38)], 12, reg=grano)

def olla(g, c, r=1.0, h=1.6, reg='barro_pintado', boca=0.55, mat='Pintado'):
    torno(g, mat, c, [(r * 0.45, 0), (r * 0.9, h * 0.25), (r, h * 0.5), (r * 0.8, h * 0.8), (r * boca, h * 0.92), (r * boca * 1.15, h)], 12, reg=reg)

def cantaro(g, c, r=0.8, h=2.2, reg='barro_pintado', mat='Pintado'):
    torno(g, mat, c, [(r * 0.4, 0), (r * 0.95, h * 0.3), (r, h * 0.45), (r * 0.6, h * 0.7), (r * 0.3, h * 0.82), (r * 0.32, h * 0.95), (r * 0.42, h)], 12, reg=reg)

def comal(g, c, r=1.2): torno(g, 'Barro', c, [(r * 0.9, 0), (r, 0.12), (0.01, 0.18)], 14)

def costal(g, c, rot=0.0, alto=2.2, ancho=1.0, mat='Cuerda', grano=None):
    torno(g, mat, c, [(ancho * 0.85, 0), (ancho, alto * 0.3), (ancho * 0.95, alto * 0.75), (ancho * 0.7, alto * 0.92), (ancho * 0.5, alto)], 10, tapa=True)
    if grano: torno(g, 'Pintado', c + Vector((0, 0, alto - 0.05)), [(ancho * 0.5, 0), (0.01, 0.25)], 10, reg=grano)

def mazorca(g, p, d, Lg=0.9, r=0.16):
    a = p; b = p + d.normalized() * Lg
    cil_eje(g, 'Pintado', a, b, r, 6, reg='grano_maiz')
    for s in (-1, 1):
        q = p + Vector((0.12 * s, 0.05, 0))
        cara(g, 'Paja', [a, q - d.normalized() * 0.5, a - Vector((0, 0, 0.1))])

def ristra(g, top, n=7, Lg=6.0, tipo='maiz'):
    """Ristra colgando del techo: cordón + mazorcas o chiles."""
    cil_eje(g, 'Cuerda', top, top - Vector((0, 0, Lg)), 0.05, 4)
    for i in range(n):
        p = top - Vector((0, 0, Lg * (0.35 + 0.65 * i / n)))
        for s in (0, 2.1, 4.2):
            dd = Vector((math.cos(s + i), math.sin(s + i), -1.4))
            if tipo == 'maiz': cil_eje(g, 'Pintado', p, p + dd.normalized() * 0.8, 0.14, 6, reg='grano_maiz')
            else: cil_eje(g, 'Pintado', p, p + dd.normalized() * 0.6, 0.09, 5, reg='grano_chile')

def vara_colgada(g, xa, xb, z, y):
    a, b = L(xa, z, y), L(xb, z, y)
    cil_eje(g, 'Madera', a, b, 0.14, 6)
    for xx in (xa + 0.3, xb - 0.3):
        cil_eje(g, 'Cuerda', L(xx, z, y), L(xx, z, TOP), 0.05, 4)

def banco(g, c, rot=0.0, w=1.6, d=0.9, h=1.2):
    cajac(g, 'Madera', c + Vector((0, 0, h - 0.12)), (w, d, 0.24), rot)
    for sx in (-1, 1):
        cajac(g, 'Madera', c + Matrix.Rotation(rot, 3, 'Z') @ Vector((sx * (w / 2 - 0.2), 0, (h - 0.24) / 2)), (0.25, d * 0.8, h - 0.24), rot)

def lena(g, c, n=10, Lg=2.4, rot=0.0, seed=1):
    r = random.Random(seed); M = Matrix.Rotation(rot, 3, 'Z')
    for i in range(n):
        fila = i // 4; j = i % 4 - 1.5
        p = c + M @ Vector((j * 0.42 + (fila % 2) * 0.2, 0, 0.2 + fila * 0.36))
        cil_eje(g, 'Madera_Oscura', p - M @ Vector((0, Lg / 2, 0)), p + M @ Vector((0, Lg / 2 + r.uniform(-0.2, 0.2), 0)), 0.19, 6)

def fogon(g, c, nombre_fuego, tam=1.6):
    """3 piedras (tenamaztli) con brasas; el fuego lo pone Studio (Fire + PointLight)."""
    for k in range(3):
        a = 2 * math.pi * k / 3
        esfera(g, 'Piedra', c + Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, 0.35)), 0.45, 8, 5, esc=(1, 1, 1.3))
    torno(g, 'Pintado', c, [(1.0, 0.02), (0.01, 0.2)], 10, reg='brasa')
    w = c; punto('fuego', nombre=nombre_fuego, x=round(CX - w.x, 2), y=round(FL + w.z + 0.6, 2), z=round(CZ + w.y, 2), tam=tam)

# ================================================================== HERRAMIENTAS (poniente)
def herramientas():
    k = 'herramientas'; d = LOCALES[k]; g = GR[k]; xa, xb = d['xa'], d['xb']
    estructura(k)
    lado(g, 765.55, 768.55, extremo=True)   # cierre del extremo poniente (envuelve el muro que ya está)
    # --- tienda
    y = mostrador(g, xa + 3.0, xb - 8.0, 976.8, 979.2, d['tela'])
    for i in range(4):  # rollos de cuerda en el mostrador
        c = L(xa + 4.5 + i * 2.0, 978.0, y)
        for j in range(3): torno(g, 'Cuerda', c + Vector((0, 0, 0.18 * j)), [(0.55, 0), (0.62, 0.09), (0.55, 0.18)], 12, tapa=(j == 2))
    for i in range(3): canasta(g, L(xa + 13.5 + i * 2.2, 978.0, y), 0.75, 0.8)
    # coas a la venta en el mostrador (mangos y puntas)
    for i in range(5):
        a = L(xa + 20 + i * 0.8, 977.3, y + 0.1); b = L(xa + 20.3 + i * 0.8, 978.9, y + 0.1)
        cil_eje(g, 'Madera', a, b, 0.07, 5)
    # bastidor contra la división oriente: coas paradas y remos
    caja(g, 'Madera', xb - 1.6, xb - 0.2, 972.5, 985.0, FL, FL + 0.4)
    caja(g, 'Madera', xb - 1.0, xb - 0.6, 972.5, 985.0, FL + 5.6, FL + 5.9)
    for i in range(11):
        z = 973.2 + i * 1.05
        if i % 4 == 3:
            a = L(xb - 0.9, z, FL + 0.4); b = L(xb - 0.7, z, FL + 9.0)
            cil_eje(g, 'Madera', a, b, 0.12, 6); cajac(g, 'Madera', b + Vector((0, 0, 0.0)) - Vector((0, 0, 7.4)), (0.25, 0.7, 1.8))
        else:
            a = L(xb - 0.9, z, FL + 0.4); b = L(xb - 0.75, z, FL + 6.6)
            cil_eje(g, 'Madera', a, b, 0.09, 6)
            cajac(g, 'Madera_Oscura', L(xb - 0.9, z, FL + 0.9), (0.18, 0.55, 1.1))
    colision('Colision_Bastidor', xb - 1.6, xb - 0.2, 972.5, 985.0, FL, FL + 6)
    # tablero con hachas y cuchillos de obsidiana colgados en el muro medio (entre los arcos)
    tx0, tx1 = 777.0, 788.5
    caja(g, 'Madera', tx0, tx1, ZM0 - 0.35, ZM0, FL + 4.0, FL + 9.5)
    for i in range(7):
        x = tx0 + 1.0 + i * 1.6
        if i % 2 == 0:
            caja(g, 'Madera', x - 0.12, x + 0.12, ZM0 - 0.6, ZM0 - 0.35, FL + 4.6, FL + 7.8)
            caja(g, 'Obsidiana', x - 0.55, x + 0.05, ZM0 - 0.65, ZM0 - 0.4, FL + 7.0, FL + 8.2)
        else:
            caja(g, 'Madera', x - 0.1, x + 0.1, ZM0 - 0.6, ZM0 - 0.35, FL + 5.0, FL + 6.6)
            caja(g, 'Obsidiana', x - 0.18, x + 0.18, ZM0 - 0.65, ZM0 - 0.4, FL + 6.6, FL + 8.8)
    # repisa poniente con canastas y redes
    repisa(g, xa + 0.2, xa + 2.2, 972.5, 984.5, [FL + 1.2, FL + 4.2, FL + 7.2])
    for i, zz in enumerate((974, 977.5, 981, 983.5)):
        canasta(g, L(xa + 1.2, zz, FL + 4.5), 0.7, 0.8)
        torno(g, 'Cuerda', L(xa + 1.2, zz, FL + 1.5), [(0.6, 0), (0.7, 0.1), (0.6, 0.2)], 12)
    # red de pesca colgada del techo (rejilla de cordel)
    for i in range(9):
        z = 973 + i * 0.8
        cil_eje(g, 'Cuerda', L(xa + 6, z, TOP - 1.0), L(xa + 6.4, z + 0.3, FL + 7.5), 0.03, 3)
    for j in range(6):
        y = FL + 7.6 + j * 0.9
        cil_eje(g, 'Cuerda', L(xa + 6.1, 973, y), L(xa + 6.1, 979.4, y + 0.2), 0.03, 3)
    vara_colgada(g, xa + 4, xa + 6.5, 972.8, FL + 13.6)
    punto('vendedor', local=k, x=round((xa + xb) / 2 - 3, 2), y=FL, z=981.0, giro=180, tipo='Comerciante')
    punto('proximamente', local=k, x=round((xa + xb) / 2 - 3, 2), y=y, z=978.0)
    # --- taller: banco de carpintero, troncos, piedra de afilar, lascas de obsidiana
    cajac(g, 'Madera', L(xa + 10, 997.5, FL + 3.0), (9.0, 2.6, 0.5))
    for sx in (-1, 1):
        for sy in (-1, 1): cajac(g, 'Madera', L(xa + 10 + sx * 4.0, 997.5 + sy * 1.0, FL + 1.4), (0.5, 0.5, 2.8))
    colision('Colision_Banco_Carpintero', xa + 5.5, xa + 14.5, 996.2, 998.8, FL, FL + 3.25)
    for i in range(4):  # coas a medio hacer sobre el banco
        cil_eje(g, 'Madera', L(xa + 7 + i * 1.6, 996.8, FL + 3.35), L(xa + 7.6 + i * 1.6, 998.4, FL + 3.35), 0.1, 6)
    for i in range(3):  # troncos
        cil_eje(g, 'Madera_Oscura', L(xa + 1.5, 1001 + i * 1.3, FL + 0.6), L(xa + 7.5, 1001.2 + i * 1.3, FL + 0.6), 0.6, 8)
    cil_eje(g, 'Madera_Oscura', L(xa + 2.5, 1001.6, FL + 1.7), L(xa + 7.0, 1001.8, FL + 1.7), 0.55, 8)
    colision('Colision_Troncos', xa + 1.0, xa + 8.0, 1000.3, 1004.6, FL, FL + 2.2)
    # piedra de afilar: rueda de piedra en un marco
    rueda = L(xa + 20, 1001.5, FL + 1.8)
    cil_eje(g, 'Piedra', rueda - Vector((0.3, 0, 0)), rueda + Vector((0.3, 0, 0)), 1.3, 14)
    for sx in (-1, 1):
        cajac(g, 'Madera', rueda + Vector((sx * 0.6, 0, -0.9)), (0.3, 0.3, 1.8))
    cajac(g, 'Madera', rueda + Vector((0, 0, -1.7)), (1.6, 2.4, 0.3))
    colision('Colision_Afiladora', xa + 18.8, xa + 21.2, 1000.0, 1003.0, FL, FL + 3.2)
    # tallado de obsidiana: petate, núcleos y lascas, banco bajo
    petate(g, xa + 24, xa + 31, 994, 1000)
    for i in range(3): esfera(g, 'Obsidiana', L(xa + 26 + i * 1.6, 997, FL + 0.3), 0.55, 7, 5, esc=(1, 0.8, 1.2))
    r = random.Random(7)
    for i in range(16):
        c = L(xa + 25 + r.uniform(0, 5), 995 + r.uniform(0, 4), FL + 0.1)
        cajac(g, 'Obsidiana', c, (0.35, 0.2, 0.05), r.uniform(0, 3))
    banco(g, L(xa + 28, 999.2), 0.0, 1.4, 0.8, 0.9)
    lena(g, L(xb - 3, 1002.5), 12, 2.6, 0.0, 3)
    # herramientas colgadas en el muro del fondo
    for i in range(6):
        x = xa + 14 + i * 1.5
        cil_eje(g, 'Madera', L(x, ZB0 - 0.25, FL + 3.5), L(x + 0.2, ZB0 - 0.25, FL + 7.5), 0.08, 5)
        caja(g, 'Obsidiana', x - 0.3, x + 0.5, ZB0 - 0.45, ZB0 - 0.15, FL + 6.8, FL + 7.6)
    punto('trabajo', local=k, nombre='Banco_Carpintero', x=xa + 10, y=FL + 3.3, z=995.7)
    # coas terminadas recargadas en la división y canastas de cuerda
    for i in range(8):
        a = L(xb - 0.8, 990.5 + i * 0.9, FL); b = L(xb - 0.3, 990.7 + i * 0.9, FL + 6.0)
        cil_eje(g, 'Madera', a, b, 0.09, 6); cajac(g, 'Madera_Oscura', a + Vector((0, 0, 0.6)), (0.2, 0.6, 1.0))
    for i in range(3):
        c = L(xb - 6 - i * 2.1, 991.2)
        canasta(g, c, 0.9, 1.0)
        for j in range(2): torno(g, 'Cuerda', c + Vector((0, 0, 0.9 + 0.18 * j)), [(0.6, 0), (0.68, 0.09), (0.6, 0.18)], 12, tapa=(j == 1))
    banco(g, L(xa + 10, 994.4), 0.0, 2.0, 0.9, 1.4)

# ================================================================== GRANERO
def granero():
    k = 'granero'; d = LOCALES[k]; g = GR[k]; xa, xb = d['xa'], d['xb']
    estructura(k)
    lado(g, 803.0, 804.4)                 # división con Herramientas
    lado(g, 839.05, 841.65)               # muro del pasillo (envuelve las columnas 840.4)
    # --- tienda
    y = mostrador(g, xa + 3.0, xb - 8.0, 976.8, 979.2, d['tela'])
    granos = ['grano_maiz', 'grano_frijol', 'grano_calabaza', 'grano_chile', 'grano_chia']
    for i, gr in enumerate(granos):  # canastas con cada grano (a la derecha del mostrador)
        canasta(g, L(xa + 14.0 + i * 1.9, 978.0, y), 0.75, 0.7, gr)
    # costales por cultivo junto a la división poniente (Studio pone los de verdad en Piezas)
    for i in range(5):
        punto('pieza', local=k, item='Costal_' + ['Maiz', 'Frijol', 'Calabaza', 'Chile', 'Chia'][i], x=round(xa + 1.4, 2), y=FL, z=round(973.5 + i * 2.2, 2), giro=90)
        punto('pieza', local=k, item='Costal_' + ['Maiz', 'Frijol', 'Calabaza', 'Chile', 'Chia'][i], x=round(xa + 3.0, 2), y=FL, z=round(974.2 + i * 2.2, 2), giro=60)
    # bolsitas de semilla y la comida sobre el mostrador (el aviso [E] va en Semillas_Frijol)
    for i, it in enumerate(['Semillas_Maiz', 'Semillas_Frijol', 'Semillas_Calabaza', 'Semillas_Chile', 'Semillas_Chia']):
        punto('pieza', local=k, item=it, x=round(xa + 4.5 + i * 1.5, 2), y=y, z=977.6, giro=180)
    for i, it in enumerate(['Masa_Nixtamal', 'Frijol_Desgranado', 'Calabaza_Picada', 'Chile_Molido', 'Chia_Remojada']):
        punto('pieza', local=k, item=it, x=round(xa + 4.8 + i * 1.5, 2), y=y, z=978.6, giro=180)
    punto('mostrador', local=k, x=round(xa + 12, 2), y=y, z=978.0)
    # tablero de existencias en el muro medio (entre los dos arcos) mirando a la tienda
    tx0, tx1, ty0, ty1 = 819.6, 829.6, FL + 4.2, FL + 11.2
    caja(g, 'Madera', tx0 - 0.4, tx1 + 0.4, ZM0 - 0.3, ZM0, ty0 - 0.4, ty1 + 0.4)
    plano_reg(g, 'tablero_granero', [L(tx1, ZM0 - 0.32, ty0), L(tx0, ZM0 - 0.32, ty0), L(tx0, ZM0 - 0.32, ty1), L(tx1, ZM0 - 0.32, ty1)])
    punto('pantalla', local=k, x=round((tx0 + tx1) / 2, 2), y=round((ty0 + ty1) / 2, 2), z=round(ZM0 - 0.36, 2), ancho=tx1 - tx0, alto=ty1 - ty0)
    # ristras de mazorcas y chiles colgando del techo
    for i in range(6):
        ristra(g, L(xa + 3 + i * 5.2, 972.6 if i % 2 else 984.0, TOP - 0.3), 6, 5.0, 'maiz' if i % 3 else 'chile')
    # repisa oriente con canastas de grano
    repisa(g, xb - 2.2, xb - 0.2, 972.5, 984.5, [FL + 1.2, FL + 4.2])
    for i, zz in enumerate((973.5, 976.5, 979.5, 982.5)):
        canasta(g, L(xb - 1.2, zz, FL + 4.5), 0.7, 0.7, granos[i % 5])
        canasta(g, L(xb - 1.2, zz + 0.8, FL + 1.5), 0.7, 0.7, granos[(i + 2) % 5])
    # --- taller: 2 trojes de adobe con techo de paja, metate del encargado, fogón con olla de nixtamal
    for i, xx in enumerate((xa + 5.0, xa + 13.0)):
        c = L(xx, 1000.5)
        torno(g, 'Adobe', c, [(3.2, 0), (3.4, 2.5), (3.3, 6.0), (3.0, 6.6)], 16)
        torno(g, 'Paja', c + Vector((0, 0, 6.4)), [(4.0, 0), (2.4, 1.6), (0.01, 3.4)], 16)
        cajac(g, 'Madera', c + Vector((0, -3.25, 2.2)), (1.6, 0.25, 1.6))   # boca de la troje
        colision('Colision_Troje', xx - 3.4, xx + 3.4, 997.1, 1003.9, FL, FL + 9.8)
    # costales apilados junto a las trojes
    for i in range(6):
        costal(g, L(xa + 18.5 + (i % 3) * 1.8, 1003.5 - (i // 3) * 1.9), 0, 2.0, 0.85, grano=granos[i % 5])
    colision('Colision_Costales', xa + 17.3, xa + 23.6, 1000.4, 1004.5, FL, FL + 2.1)
    # metate del encargado (donde muele): petate, metate de piedra, mano, jícara
    mx, mz = xb - 7.5, 996.8
    petate(g, mx - 3.0, mx + 3.0, mz - 2.0, mz + 2.5)
    cajac(g, 'Piedra', L(mx, mz, FL + 0.55), (2.6, 1.4, 0.35), 0.0)
    for sx in (-1, 1): cajac(g, 'Piedra', L(mx + sx * 1.0, mz, FL + 0.2), (0.4, 1.2, 0.4))
    cil_eje(g, 'Piedra', L(mx - 0.8, mz - 0.1, FL + 0.9), L(mx + 0.8, mz - 0.1, FL + 0.9), 0.18, 8)
    punto('metate', local=k, x=round(mx, 2), y=FL + 1.5, z=round(mz - 1.4, 2))
    # fogón con olla de nixtamal
    fx, fz = xb - 3.5, 1002.5
    fogon(g, L(fx, fz), 'Fuego_Granero')
    olla(g, L(fx, fz, FL + 0.7), 1.1, 1.7, reg='barro_crudo')
    lena(g, L(xb - 8.5, 1003.6), 8, 2.2, math.pi / 2, 5)
    colision('Colision_Fogon', fx - 1.5, fx + 1.5, fz - 1.5, fz + 1.5, FL, FL + 2.5)
    # olotes y mazorcas en una canasta grande (desgranar)
    canasta(g, L(xa + 25, 995.5), 1.3, 1.2, 'grano_maiz')
    for i in range(8):
        mazorca(g, L(xa + 23 + i * 0.4, 993.5 + (i % 2) * 0.5, FL + 0.18), Vector((0.2, 1, 0)), 0.9)
    petate(g, xa + 22, xa + 28, 992, 994.8)

# ================================================================== TEXTILES
def textiles():
    k = 'textiles'; d = LOCALES[k]; g = GR[k]; xa, xb = d['xa'], d['xb']
    estructura(k)
    lado(g, 849.55, 852.15)               # muro del pasillo (envuelve las columnas 850.8)
    # --- tienda
    y = mostrador(g, xa + 8.0, xb - 3.0, 976.8, 979.2, d['tela'])
    for i in range(6):  # rollos de tela sobre el mostrador
        c = L(xa + 9.5 + i * 3.6, 978.0, y + 0.5)
        cil_eje(g, 'Pintado', c - Vector((0, 1.2, 0)), c + Vector((0, 1.2, 0)), 0.48, 10, reg='manta%d' % (i % 4))
    # varas con mantas colgadas a lo ancho de la tienda (se ven desde la plaza)
    for j, z in enumerate((973.2, 983.0)):
        vara_colgada(g, xa + 1.5, xb - 1.5, z, FL + 11.0)
        for i in range(4):
            x = xa + 2.5 + i * 8.0
            plano_reg(g, 'manta%d' % ((i + j) % 4), [L(x + 6.5, z, FL + 5.0 + (i % 2) * 0.8), L(x, z, FL + 5.0 + (i % 2) * 0.8), L(x, z, FL + 10.9), L(x + 6.5, z, FL + 10.9)])
            plano_reg(g, 'manta%d' % ((i + j) % 4), [L(x, z + 0.02, FL + 5.0 + (i % 2) * 0.8), L(x + 6.5, z + 0.02, FL + 5.0 + (i % 2) * 0.8), L(x + 6.5, z + 0.02, FL + 10.9), L(x, z + 0.02, FL + 10.9)])
    # repisa poniente con mantas dobladas
    repisa(g, xa + 0.2, xa + 2.6, 972.5, 984.5, [FL + 1.2, FL + 3.8, FL + 6.4])
    for nivel in range(3):
        for i in range(4):
            caja(g, 'Pintado', xa + 0.5, xa + 2.3, 973 + i * 2.9, 975.2 + i * 2.9, FL + 1.5 + nivel * 2.6, FL + 2.3 + nivel * 2.6, reg='manta%d' % ((i + nivel) % 4))
    punto('vendedor', local=k, x=round((xa + xb) / 2 + 2, 2), y=FL, z=981.0, giro=180, tipo='Comerciante')
    punto('proximamente', local=k, x=round((xa + xb) / 2 + 2, 2), y=y, z=978.0)
    # --- taller: 2 telares de cintura, tinas de tinte, madejas, algodón
    for i, xx in enumerate((xa + 5.0, xa + 13.0)):
        # poste en el muro del fondo con la barra de arriba; la tela baja inclinada hasta la tejedora (petate)
        cajac(g, 'Madera', L(xx, ZB0 - 0.4, FL + 4.0), (0.4, 0.4, 8.0))
        top = L(xx, ZB0 - 0.8, FL + 6.5); bot = L(xx, 997.2, FL + 1.6)
        cil_eje(g, 'Madera', top - Vector((1.8, 0, 0)), top + Vector((1.8, 0, 0)), 0.1, 6)
        cil_eje(g, 'Madera', bot - Vector((1.8, 0, 0)), bot + Vector((1.8, 0, 0)), 0.1, 6)
        plano_reg(g, 'manta%d' % (i + 1), [bot + Vector((1.6, 0, 0)), bot - Vector((1.6, 0, 0)), top - Vector((1.6, 0, 0)), top + Vector((1.6, 0, 0))])
        plano_reg(g, 'manta%d' % (i + 1), [bot - Vector((1.6, 0, 0)), bot + Vector((1.6, 0, 0)), top + Vector((1.6, 0, 0)), top - Vector((1.6, 0, 0))])
        petate(g, xx - 2.0, xx + 2.0, 993.5, 996.8)
        punto('trabajo', local=k, nombre='Telar_%d' % (i + 1), x=xx, y=FL + 1.0, z=995.4)
        colision('Colision_Telar', xx - 2.0, xx + 2.0, 997.0, ZB0, FL, FL + 7.0)
    # tinas de tinte (rojo grana, azul añil, amarillo)
    for i, t in enumerate(('tinte_rojo', 'tinte_azul', 'tinte_amarillo')):
        c = L(xa + 21 + i * 3.0, 1002.0)
        olla(g, c, 1.25, 1.5, reg='barro_crudo', boca=0.85)
        torno(g, 'Pintado', c + Vector((0, 0, 1.25)), [(1.0, 0), (0.01, 0.02)], 12, reg=t)
    colision('Colision_Tinas', xa + 19.5, xa + 28.5, 1000.6, 1003.4, FL, FL + 1.6)
    fogon(g, L(xb - 3.0, 1002.5), 'Fuego_Textiles', 1.2)
    olla(g, L(xb - 3.0, 1002.5, FL + 0.7), 1.0, 1.5, reg='barro_crudo')
    # madejas colgadas de una vara
    vara_colgada(g, xa + 19, xa + 31, 996.5, FL + 9.5)
    for i in range(10):
        x = xa + 19.6 + i * 1.15; c = L(x, 996.5, FL + 9.5)
        plano_reg(g, 'madejas', [c + Vector((-0.35, 0, -2.6)), c + Vector((0.35, 0, -2.6)), c + Vector((0.35, 0, 0)), c + Vector((-0.35, 0, 0))])
        plano_reg(g, 'madejas', [c + Vector((0.35, 0.02, -2.6)), c + Vector((-0.35, 0.02, -2.6)), c + Vector((-0.35, 0.02, 0)), c + Vector((0.35, 0.02, 0))])
    # canastas de algodón y malacates
    for i in range(3):
        c = L(xa + 21 + i * 2.4, 993.0)
        canasta(g, c, 0.95, 1.0)
        esfera(g, 'Pintado', c + Vector((0, 0, 0.95)), 0.85, 10, 5, esc=(1, 1, 0.5), reg='algodon')
    banco(g, L(xa + 27, 993.0), 0.0, 1.6, 0.9, 1.1)

# ================================================================== CERAMICA (oriente)
def ceramica():
    k = 'ceramica'; d = LOCALES[k]; g = GR[k]; xa, xb = d['xa'], d['xb']
    estructura(k)
    lado(g, 886.8, 888.2)                 # división con Textiles
    lado(g, 922.7, 925.7, extremo=True)   # cierre del extremo oriente
    # --- tienda
    y = mostrador(g, xa + 8.0, xb - 3.0, 976.8, 979.2, d['tela'])
    for i in range(4): comal(g, L(xa + 9.5 + i * 2.8, 978.0, y), 1.1)
    for i in range(4): olla(g, L(xa + 21 + i * 2.0, 978.0, y), 0.7, 1.1)
    # anaqueles con ollas, cántaros y cajetes a los dos lados de la tienda
    for (x0, x1) in ((xa + 0.2, xa + 2.6), (xb - 2.6, xb - 0.2)):
        repisa(g, x0, x1, 972.5, 984.5, [FL + 0.8, FL + 3.6, FL + 6.4])
        for nivel in range(3):
            for i in range(5):
                c = L((x0 + x1) / 2, 973.6 + i * 2.4, FL + 1.1 + nivel * 2.8)
                if (i + nivel) % 3 == 0: cantaro(g, c, 0.6, 1.6)
                elif (i + nivel) % 3 == 1: olla(g, c, 0.8, 1.2)
                else: torno(g, 'Pintado', c, [(0.4, 0), (0.75, 0.45), (0.8, 0.55)], 12, reg='barro_pintado', tapa=False)
    # tinajas grandes al frente (se ven desde la plaza)
    for i in range(3):
        cantaro(g, L(xa + 3.5 + i * 2.6, 973.2), 1.2, 3.2)
    colision('Colision_Tinajas', xa + 2.2, xa + 10.0, 971.9, 974.5, FL, FL + 3.2)
    punto('vendedor', local=k, x=round((xa + xb) / 2 + 2, 2), y=FL, z=981.0, giro=180, tipo='Comerciante')
    punto('proximamente', local=k, x=round((xa + xb) / 2 + 2, 2), y=y, z=978.0)
    # --- taller: horno de adobe con fuego, mesa de modelado, piezas secándose, barro, leña
    hx, hz = xb - 6.5, 1000.5
    c = L(hx, hz)
    torno(g, 'Adobe', c, [(3.6, 0), (3.7, 1.0), (3.4, 2.8), (2.4, 4.4), (0.9, 5.2), (0.7, 5.6)], 16)
    cajac(g, 'Pintura_Negra', c + Vector((0, -3.3, 1.1)), (1.8, 0.6, 1.6))   # boca del horno
    punto('fuego', nombre='Fuego_Horno', x=round(hx, 2), y=FL + 1.0, z=round(hz - 3.4, 2), tam=2.0)
    colision('Colision_Horno', hx - 3.7, hx + 3.7, hz - 3.7, hz + 3.7, FL, FL + 5.6)
    lena(g, L(hx - 6.5, 1003.6), 12, 2.4, math.pi / 2, 9)
    # mesa de modelado con barro y piezas a medio hacer
    cajac(g, 'Madera', L(xa + 10, 996.5, FL + 2.6), (8.0, 2.6, 0.4))
    for sx in (-1, 1):
        for sy in (-1, 1): cajac(g, 'Madera', L(xa + 10 + sx * 3.6, 996.5 + sy * 1.0, FL + 1.2), (0.4, 0.4, 2.4))
    colision('Colision_Mesa', xa + 6, xa + 14, 995.2, 997.8, FL, FL + 2.8)
    for i in range(4):
        cc = L(xa + 7.5 + i * 1.7, 996.5, FL + 2.8)
        if i == 0: esfera(g, 'Pintado', cc, 0.6, 8, 5, esc=(1.2, 1, 0.6), reg='barro_crudo')
        else: olla(g, cc, 0.55, 0.8, reg='barro_crudo')
    banco(g, L(xa + 10, 994.3), 0.0, 1.6, 0.9, 1.1)
    punto('trabajo', local=k, nombre='Mesa_Barro', x=xa + 10, y=FL + 1.2, z=994.3)
    # repisa del fondo con piezas crudas secándose
    repisa(g, xa + 1.0, xa + 18.0, ZB0 - 2.0, ZB0 - 0.2, [FL + 1.0, FL + 3.8, FL + 6.6])
    for nivel in range(3):
        for i in range(7):
            cc = L(xa + 2.2 + i * 2.3, ZB0 - 1.1, FL + 1.3 + nivel * 2.8)
            if (i + nivel) % 2: olla(g, cc, 0.7, 1.0, reg='barro_crudo')
            else: cantaro(g, cc, 0.55, 1.5, reg='barro_crudo')
    # montón de barro y tinaja de agua
    esfera(g, 'Pintado', L(xa + 22, 995.0), 1.6, 10, 6, esc=(1.3, 1, 0.5), reg='barro_crudo')
    cantaro(g, L(xa + 25.5, 995.0), 1.1, 2.6, reg='barro_crudo')
    petate(g, xa + 3, xa + 13, 999.5, 1003.2)
    for i in range(10):
        cc = L(xa + 4 + (i % 5) * 2.0, 1000.4 + (i // 5) * 1.8)
        if i % 3: olla(g, cc, 0.6, 0.9, reg='barro_crudo')
        else: comal(g, cc, 0.8)
    for j in range(6): comal(g, L(hx - 4.6, 996.0, FL + j * 0.19), 1.1)
    for i in range(3): torno(g, 'Pintado', L(xa + 18 + i * 1.3, 993.2), [(0.4, 0), (0.55, 0.3), (0.6, 0.35)], 10, reg=['tinte_rojo', 'brasa', 'grano_frijol'][i], tapa=True)

# ================================================================== letreros de fachada (afuera, sobre el friso)
def letreros():
    for k, d in LOCALES.items():
        g = GR[k]; c = (d['xa'] + d['xb']) / 2
        x0, x1, y0, y1 = c - 10, c + 10, 77.55, 82.15
        z = 966.55   # delante de la cenefa del techo (z 967.36): no la tapa ninguna columna
        caja(g, 'Madera', x0 - 0.35, x1 + 0.35, z, z + 0.75, y0 - 0.35, y1 + 0.35)
        plano_reg(g, 'letrero_' + k, [L(x1, z - 0.02, y0), L(x0, z - 0.02, y0), L(x0, z - 0.02, y1), L(x1, z - 0.02, y1)])
        for xx in (x0 + 1.5, x1 - 1.5):   # ménsulas de madera
            caja(g, 'Madera', xx - 0.3, xx + 0.3, z, 967.4, y0 - 1.2, y0 - 0.35)
        # cordones con borlas de su color colgando a los lados
        for xx in (x0 - 0.6, x1 + 0.6):
            cil_eje(g, 'Cuerda', L(xx, z + 0.3, y1), L(xx, z + 0.3, y0 - 1.4), 0.06, 4)
            torno(g, 'Pintado', L(xx, z + 0.3, y0 - 2.4), [(0.01, 0), (0.35, 0.5), (0.2, 1.0)], 8, reg=d['tela'])
        punto('letrero', local=k, x=round(c, 2), y=round((y0 + y1) / 2, 2), z=round(z - 0.06, 2), ancho=13.0, alto=3.4, texto='SHOP_' + k.upper())

herramientas(); granero(); textiles(); ceramica(); letreros()

# ------------------------------------------------------------------ materiales y objetos
def srgb(r, g, b): return tuple((v / 255) ** 2.2 for v in (r, g, b))
COLORES = {  # colores aproximados (en Studio se copian de las mallas Pintura_* del mercado si existen)
    'Pintura_Roja': (150, 40, 30), 'Pintura_Negra': (26, 24, 22), 'Pintura_Blanca': (232, 226, 212), 'Pintura_Amarilla': (176, 166, 74),
    'Pintura_Verde_Jade': (35, 124, 96), 'Estuco_Caliza': (214, 206, 190), 'Madera': (118, 80, 48), 'Madera_Oscura': (80, 54, 34),
    'Adobe': (172, 124, 88), 'Paja': (196, 164, 96), 'Barro': (164, 92, 56), 'Obsidiana': (22, 22, 28), 'Piedra': (92, 90, 86), 'Cuerda': (176, 150, 104),
}
MATS = {}
for n, c in COLORES.items():
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*srgb(*c), 1); b.inputs['Roughness'].default_value = 0.2 if n == 'Obsidiana' else 0.85
    MATS[n] = m
m = bpy.data.materials.new('Pintado'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(ATLAS); t.interpolation = 'Closest' if False else 'Linear'
nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.85; MATS['Pintado'] = m

grupos = {}
TRIS = {}
for (g, mat), (V, F, U) in ACC.items():
    if g not in grupos:
        e = bpy.data.objects.new(g, None); col.objects.link(e); grupos[g] = e
    me = bpy.data.meshes.new(mat); me.from_pydata([tuple(v) for v in V], [], F)
    uvl = me.uv_layers.new(name='UVMap')
    k = 0
    for p, uvs in zip(me.polygons, U):
        for li, uv in zip(p.loop_indices, uvs): uvl.data[li].uv = uv
    me.materials.append(MATS[mat]); me.validate(); me.update()
    ob = bpy.data.objects.new(mat, me); col.objects.link(ob); ob.parent = grupos[g]
    nt_ = sum(len(f) - 2 for f in F); TRIS[(g, mat)] = nt_
# marca de origen
me = bpy.data.meshes.new('Locales_Origen'); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bm.to_mesh(me); bm.free()
o = bpy.data.objects.new('Locales_Origen', me); o.location = (0, 0, 0.5); col.objects.link(o); me.materials.append(MATS['Estuco_Caliza'])

tot = {}
for (g, mat), n in sorted(TRIS.items()):
    tot[g] = tot.get(g, 0) + n
    if n > 15000: print('OJO malla grande', g, mat, n)
print('tris por local', tot, 'total', sum(tot.values()))
json.dump({'colisiones': COL, 'puntos': PUNTOS, 'tris': {f'{g}/{m}': n for (g, m), n in TRIS.items()}}, open(os.path.join(OUT, 'locales_datos.json'), 'w'), indent=1)

if MODO == 'exportar':
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'Locales_Mercado.glb'), export_format='GLB', export_yup=True, export_apply=True)
    print('exportado')
    sys.exit(0)

# ================================================================== SOLO RENDER: la nave como está + columnas nuevas + piezas del juego
import json as _j
from plantas import Malla
import objetos as O
import chia as CH
rcol = bpy.data.collections.new('Contexto'); sc.collection.children.link(rcol)
def rmat(n, c, rough=0.85):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*srgb(*c), 1); b.inputs['Roughness'].default_value = rough; return m
RM = {'piso': rmat('piso_nave', (214, 206, 190)), 'losas': rmat('losas', (200, 194, 180)), 'techo': rmat('techo', (226, 220, 206)),
      'viga': rmat('viga', (96, 64, 40)), 'jade': rmat('jade', (35, 124, 96)), 'blanco': rmat('blanco', (232, 226, 212)),
      'rojo': rmat('rojo', (150, 40, 30)), 'amar': rmat('amar', (190, 154, 40)), 'muro': rmat('muro_viejo', (232, 226, 212))}
def rcaja(m, a, b):
    bpy.ops.mesh.primitive_cube_add(size=1, location=tuple((a + b) / 2)); o = bpy.context.object
    o.scale = tuple(abs(b[i] - a[i]) for i in range(3)); o.data.materials.append(m)
    bpy.context.collection.objects.unlink(o) if False else None
    return o
bpy.ops.mesh.primitive_plane_add(size=900, location=(0, -150, -1.15)); bpy.context.object.data.materials.append(RM['losas'])
boxes = _j.load(open('/home/claude/work/hall_boxes.json'))
for (x0, x1, y0, y1, z0, z1) in boxes:
    w, dd, h = x1 - x0, z1 - z0, y1 - y0
    if w * dd > 300:
        if h < 3 and y1 < 62: rcaja(RM['piso'], L(x0, z0, y0), L(x1, z1, y1))
        elif y0 > 70: rcaja(RM['techo'], L(x0, z0, y0), L(x1, z1, y1))
        continue
    if h > 9 and abs(w - dd) < 0.5 and w < 3:   # pilar -> columna nueva del mercado (aprox.)
        cx_, cz_ = (x0 + x1) / 2, (z0 + z1) / 2; u = h / 20.0; s = u * max(1, (w * 1.06) / (0.169 * h))
        c = L(cx_, cz_, y0)
        prof = [(2.3, 0), (2.3, 0.7), (2.05, 0.7), (2.05, 2.1), (1.72, 3.3), (1.6, 13.0), (1.6, 16.4), (2.2, 17.4), (2.35, 17.4), (2.35, 18.5), (1.9, 18.5), (1.9, 20)]
        bands = [(0, 0.7, 'blanco'), (0.7, 2.2, 'rojo'), (2.2, 3.3, 'blanco'), (3.3, 13.0, 'jade'), (13.0, 16.4, 'amar'), (16.4, 17.4, 'jade'), (17.4, 20, 'blanco')]
        for a, b_, mm in bands:
            pr = [(r * s, (z - a) * u) for r, z in prof if a <= z <= b_]
            if len(pr) < 2: pr = [(1.7 * s, 0), (1.7 * s, (b_ - a) * u)]
            bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=max(r for r, _ in pr), depth=(b_ - a) * u, location=(c.x, c.y, c.z + (a + (b_ - a) / 2) * u))
            bpy.context.object.data.materials.append(RM[mm])
    elif h > 9 and not (760 < x0 < 930 and z0 > 975):
        rcaja(RM['muro'], L(x0, z0, y0), L(x1, z1, y1))
# vigas de madera bajo el techo de la nave (como en Studio)
for i in range(16):
    x = 766 + i * 10.47
    rcaja(RM['viga'], L(x - 0.6, 967.6, 72.6), L(x + 0.6, 1008.5, 74.2))
# friso exterior del frente de la nave
fm = MATS['Pintado']
for i in range(21):
    x = 765.2 + i * 8
    caja_b('_ctx', 'Pintado', L(x, 966.95, 77.85), L(min(x + 8, 926.1), 967.4, 81.95), reg='friso', urng=(0, min(8, 926.1 - x) / 8))
V, F, U = ACC.pop(('_ctx', 'Pintado'))
me = bpy.data.meshes.new('friso_ctx'); me.from_pydata([tuple(v) for v in V], [], F); uvl = me.uv_layers.new(name='UVMap')
for p, uvs in zip(me.polygons, U):
    for li, uv in zip(p.loop_indices, uvs): uvl.data[li].uv = uv
me.materials.append(fm); o = bpy.data.objects.new('friso_ctx', me); col.objects.link(o)
rcaja(RM['rojo'], L(765.1, 966.9, 81.95), L(926.1, 967.4, 82.4)); rcaja(RM['jade'], L(765.1, 966.9, 82.4), L(926.1, 967.4, 84.9))
# piezas del juego (en Studio son copias de ServerStorage.Agricultura.Objetos)
MATO = O.material_obj('/mnt/project-files/agricultura/objetos_v1/atlas_objetos.png')
MATC = CH.material_chia('/home/claude/chia/out/atlas_chia.png')
FN = {'Costal_Maiz': (O.costal_maiz, MATO), 'Costal_Frijol': (O.costal_frijol, MATO), 'Costal_Calabaza': (O.red_calabazas, MATO), 'Costal_Chile': (O.canasta_chiles, MATO),
      'Costal_Chia': (CH.costal_chia, MATC), 'Masa_Nixtamal': (O.masa_jicara, MATO), 'Frijol_Desgranado': (O.frijol_jicara, MATO), 'Calabaza_Picada': (O.calabaza_cajete, MATO),
      'Chile_Molido': (O.chile_cajete, MATO), 'Chia_Remojada': (CH.chia_remojada, MATC), 'Semillas_Maiz': (lambda m: O.bolsita(m, 'Maiz'), MATO),
      'Semillas_Frijol': (lambda m: O.bolsita(m, 'Frijol'), MATO), 'Semillas_Calabaza': (lambda m: O.bolsita(m, 'Calabaza'), MATO),
      'Semillas_Chile': (lambda m: O.bolsita(m, 'Chile'), MATO), 'Semillas_Chia': (CH.semillas_chia, MATC)}
for p in PUNTOS.get('pieza', []):
    fn, mt = FN[p['item']]; mm = Malla(p['item']); fn(mm); o = mm.objeto(col, mt)
    o.location = L(p['x'], p['z'], p['y']); o.rotation_euler = (0, 0, math.radians(p.get('giro', 0)))
# vendedores (maniquí sencillo) y texto de los letreros (en el juego lo pone el código, traducible)
for p in PUNTOS.get('vendedor', []):
    c = L(p['x'], p['z'], p['y'])
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.7, depth=3.2, location=(c.x, c.y, c.z + 1.6)); bpy.context.object.data.materials.append(MATS['Pintura_Blanca'])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.55, location=(c.x, c.y, c.z + 3.75)); bpy.context.object.data.materials.append(rmat('piel', (150, 100, 70)))
def texto(cuerpo, c, tam, color=(60, 30, 18), giro_x=90, plano_y=None):
    bpy.ops.object.text_add(location=c); t = bpy.context.object; t.data.body = cuerpo; t.data.size = tam
    t.data.align_x = 'CENTER'; t.data.align_y = 'CENTER'; t.rotation_euler = (math.radians(giro_x), 0, 0)
    t.data.materials.append(rmat('tx', color)); return t
NOMBRES = {'herramientas': 'HERRAMIENTAS', 'granero': 'GRANERO', 'textiles': 'TEXTILES', 'ceramica': 'CERÁMICA'}
for p in PUNTOS['letrero']:
    texto(NOMBRES[p['local']], L(p['x'], p['z'] - 0.08, p['y']) , 2.2, (120, 34, 24))
for p in PUNTOS.get('proximamente', []):
    c = L(p['x'], p['z'], p['y'])
    bpy.ops.mesh.primitive_cube_add(size=1, location=(c.x, c.y, c.z + 1.3)); o = bpy.context.object; o.scale = (4.6, 0.2, 2.0); o.data.materials.append(MATS['Madera'])
    texto('Próximamente', c + Vector((0, -0.12, 1.3)), 0.75, (240, 226, 190))
p = PUNTOS['pantalla'][0]
c = L(p['x'], p['z'], p['y'])
for i, s in enumerate(['Existencias (costales)', 'Maíz  12 / 30', 'Frijol  8 / 30', 'Calabaza  5 / 30', 'Chile  20 / 30', 'Chía  3 / 30', 'Se busca encargado']):
    fy = [0.055, 0.17, 0.3375, 0.505, 0.6725, 0.84, 0.95][i]
    t = texto(s, c + Vector((-p['ancho'] / 2 + 0.4, -0.05, p['alto'] * (0.5 - fy))), 0.55 if i in (0, 6) else 0.75)
    t.data.align_x = 'LEFT'; t.location.x = c.x - p['ancho'] / 2 + 0.4
    t.rotation_euler = (math.radians(90), 0, 0)
    t.scale = (-1, 1, 1) if False else (1, 1, 1)

# luz y cámaras
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
sky = w.node_tree.nodes.new('ShaderNodeTexSky')
try: sky.sky_type = 'NISHITA'
except Exception: pass
try: sky.sun_elevation = math.radians(40); sky.sun_rotation = math.radians(200)
except Exception: pass
w.node_tree.links.new(sky.outputs['Color'], w.node_tree.nodes['Background'].inputs['Color'])
w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.12
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); col.objects.link(sun)
sun.data.energy = 2.6; sun.data.angle = math.radians(3); sun.rotation_euler = (math.radians(50), 0, math.radians(160))
for k, d in LOCALES.items():
    for zz, e in ((979, 1500), (997, 1300)):
        lu = bpy.data.objects.new('Luz', bpy.data.lights.new('Luz', 'POINT')); col.objects.link(lu)
        lu.data.energy = e; lu.data.color = (1.0, 0.82, 0.6); lu.location = L((d['xa'] + d['xb']) / 2, zz, FL + 11)
for p in PUNTOS.get('fuego', []):
    lu = bpy.data.objects.new('Fuego', bpy.data.lights.new('Fuego', 'POINT')); col.objects.link(lu)
    lu.data.energy = 300; lu.data.color = (1.0, 0.55, 0.25); lu.location = L(p['x'], p['z'], p['y'])
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = int(os.environ.get('SAMPLES', 32)); sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'
try: sc.view_settings.look = 'AgX - Medium High Contrast'
except Exception: pass
sc.view_settings.exposure = -0.6
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); col.objects.link(cam); sc.camera = cam
def shot(fname, loc, look, lens=35, res=(1800, 1000)):
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = loc; cam.data.lens = lens
    dd = Vector(look) - Vector(loc); cam.rotation_euler = dd.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, 'fotos', fname); bpy.ops.render.render(write_still=True); print('ok', fname)
def ocultar_techo(sí=True):
    for o in col.objects:
        if o.type == 'MESH' and o.data.materials and o.data.materials[0].name in ('techo', 'viga') : o.hide_render = sí
VIS = os.environ.get('VIS', 'frente').split(',')
if 'frente' in VIS: shot('v2_frente.png', tuple(L(845.6, 905, 75)), tuple(L(845.6, 985, 68)), lens=24)
for k, d in LOCALES.items():
    c = (d['xa'] + d['xb']) / 2
    if 'tienda_' + k in VIS: shot(f'v2_tienda_{k}.png', tuple(L(c, 958, FL + 9)), tuple(L(c, 984, FL + 3)), lens=22, res=(1500, 1000))
    if 'corte_' + k in VIS:
        ocultar_techo()
        shot(f'v2_corte_{k}.png', tuple(L(c, 972, FL + 62)), tuple(L(c, 990, FL)), lens=34, res=(1600, 1150))
if 'arriba' in VIS:
    ocultar_techo()
    for o in col.objects:
        if o.type == 'MESH' and o.data.materials and o.data.materials[0].name in ('viga',): o.hide_render = True
    shot('v2_arriba.png', tuple(L(845.6, 975, 150)), tuple(L(845.6, 988, 61)), lens=28, res=(2000, 900))
