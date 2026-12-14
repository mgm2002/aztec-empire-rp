# Cocina (14-dic): platillos, comal, olla y puesto de comida. Unidades = studs, arriba = +Z, frente = -Y.
# Un atlas: out/atlas_cocina.png (atlas_cocina.py).
import math, random, sys
sys.path.insert(0, '/home/claude/plantas')
import bpy, bmesh
from mathutils import Vector, Euler
from plantas import Malla, tris
N = 2048; C = 512
VAR = None  # variante del puesto (platos.VARIANTES)
SIN_PINTURA = False  # puesto3: la pintura va en otra malla (Letrero_<Tipo>)
NOMBRES = [['madera', 'manta', 'petate', 'toldo'],
           ['tortilla', 'totomoxtle', 'nopal', 'atole'],
           ['guisado', 'barro', 'barro_negro', 'letrero'],
           ['cesteria', 'piedra', 'tamal', 'solidos']]
REG = {n: (j * C, i * C, (j + 1) * C, (i + 1) * C) for i, f in enumerate(NOMBRES) for j, n in enumerate(f)}
SOL = ['cordon', 'hoja_verde', 'tuna', 'totomoxtle', 'chile_rojo', 'chile_verde', 'chile_seco', 'frijol',
       'ceniza', 'carne_calab', 'brasa', 'hueso', 'madera_osc', 'cobre', 'negro', 'blanco']

def R(nombre, u, v, sub=(0, 0, 1, 1), margen=3):
    x0, y0, x1, y1 = REG[nombre]; x0 += margen; y0 += margen; x1 -= margen; y1 -= margen
    su0, sv0, su1, sv1 = sub
    uu = su0 + (su1 - su0) * u; vv = sv0 + (sv1 - sv0) * v
    return ((x0 + uu * (x1 - x0)) / N, 1 - (y1 - vv * (y1 - y0)) / N)

def S(nombre):
    i = SOL.index(nombre); x0, y0 = REG['solidos'][:2]
    return ((x0 + (i % 4) * 128 + 64) / N, 1 - (y0 + (i // 4) * 128 + 64) / N)

def torno(m, perfil, lados, uvf, centro=Vector((0, 0, 0)), arruga=None, giro=0.0):
    n = len(perfil); P, U = [], []
    largo = [0.0]
    for i in range(1, n):
        largo.append(largo[-1] + math.hypot(perfil[i][0] - perfil[i - 1][0], perfil[i][1] - perfil[i - 1][1]))
    for i, (r, z) in enumerate(perfil):
        fila, fu = [], []
        for k in range(lados + 1):
            a = giro + 2 * math.pi * k / lados
            rr = r * (arruga(k % lados, i, a, z) if arruga else 1.0)
            fila.append(centro + Vector((math.cos(a) * rr, math.sin(a) * rr, z)))
            fu.append(uvf(k / lados, largo[i] / max(largo[-1], 1e-6)))
        P.append(fila); U.append(fu)
    m.rejilla(P, U)

def disco(m, centro, radio, lados, uvc, z_dome=0.0, anillos=2, arr=None):
    P, U = [], []
    for i in range(anillos + 1):
        t = i / anillos; rr = radio * t; h = z_dome * (1 - t * t)
        fila, fu = [], []
        for k in range(lados + 1):
            a = -2 * math.pi * k / lados
            f = arr(k % lados) if (arr and 0 < i) else 1.0
            fila.append(centro + Vector((math.cos(a) * rr * f, math.sin(a) * rr * f, h)))
            fu.append(uvc(math.cos(a) * t, math.sin(a) * t))
        P.append(fila); U.append(fu)
    for k in range(lados):
        m.cara([P[0][0], P[1][k + 1], P[1][k]], [U[0][0], U[1][k + 1], U[1][k]])
    m.rejilla(P[1:], U[1:])

def caja(m, c, s, rot, reg, rep=(1, 1, 1), sin_abajo=True):
    """Caja con textura 'reg' repetida rep veces por eje (u a lo largo, v alto)."""
    M = Euler(rot).to_matrix()
    sx, sy, sz = s[0] / 2, s[1] / 2, s[2] / 2
    v = [c + M @ Vector((x, y, z)) for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)]
    caras = [(1, 5, 7, 3), (0, 2, 6, 4), (0, 4, 5, 1), (2, 3, 7, 6), (0, 1, 3, 2), (4, 6, 7, 5)]
    for i, f in enumerate(caras):
        if i == 1 and sin_abajo: continue
        uvq = [(0, 0), (1, 0), (1, 1), (0, 1)]
        if reg.startswith('S:'):
            m.cara([v[j] for j in f], [S(reg[2:])] * 4)
        else:
            m.cara([v[j] for j in f], [R(reg, a * min(1, rep[0]), b * min(1, rep[2])) for a, b in uvq])

def viga(m, a, b, r, reg='madera', lados=5):
    m.tubo([a, b], [r, r * 0.95], lados, lambda u, v: R(reg, u, v * 0.9))

# ------------------------------------------------------------------ RECIPIENTES
def cajete(m, rad=0.62, alto=0.36, lados=14, reg='barro'):
    ext = [(0.0, 0.06), (rad * 0.6, 0.06), (rad * 0.92, alto * 0.5), (rad, alto), (rad * 1.04, alto * 1.02)]
    torno(m, ext, lados, lambda u, v: R(reg, u, 0.1 + 0.88 * v))
    inte = [(rad * 1.04, alto * 1.02), (rad * 0.95, alto * 0.96), (rad * 0.8, alto * 0.35), (0.0, alto * 0.2)]
    torno(m, inte, lados, lambda u, v: R(reg, u, 0.2 + 0.3 * v))
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.3
        p = Vector((math.cos(a) * rad * 0.5, math.sin(a) * rad * 0.5, 0.07))
        m.tubo([p, p - Vector((0, 0, 0.07))], [0.06, 0.04], 4, lambda u, v: R(reg, 0.5, 0.2))

def asa(m, centro, ang, alto, radio=0.12, grosor=0.05, reg='barro'):
    d = Vector((math.cos(ang), math.sin(ang), 0))
    eje = [centro + d * (radio * math.sin(t * math.pi)) + Vector((0, 0, alto * (t - 0.5))) for t in [i / 3 for i in range(4)]]
    m.tubo(eje, [grosor] * 4, 4, lambda u, v: R(reg, u, 0.5))

# ------------------------------------------------------------------ PLATILLOS
def tortillas(m):
    """Canasta de tortillas con su servilleta de manta (item, ~1.3 studs)."""
    rad, alto = 0.72, 0.42
    ext = [(rad * 0.82, 0.0), (rad * 0.95, alto * 0.5), (rad, alto), (rad * 0.96, alto + 0.03)]
    torno(m, ext, 14, lambda u, v: R('cesteria', u * 2 % 1, 0.1 + 0.8 * v))
    inte = [(rad * 0.96, alto + 0.03), (rad * 0.9, alto * 0.9), (rad * 0.8, 0.06)]
    torno(m, inte, 14, lambda u, v: R('cesteria', u * 2 % 1, 0.3 + 0.3 * v))
    disco(m, Vector((0, 0, 0.0)), rad * 0.82, 10, lambda x, y: R('cesteria', 0.5 + x * 0.4, 0.5 + y * 0.4))
    # pila de tortillas: orillas y la de arriba con sus manchas del comal
    for k in range(5):
        z = 0.12 + k * 0.06; rr = 0.6 - 0.01 * k
        torno(m, [(rr, z), (rr, z + 0.05)], 14, lambda u, v: R('tortilla', u, 0.1 + 0.1 * v))
    disco(m, Vector((0, 0, 0.12 + 4 * 0.06 + 0.05)), 0.56, 14, lambda x, y: R('tortilla', 0.5 + x * 0.48, 0.5 + y * 0.48), z_dome=0.02)
    # servilleta doblada encima de la mitad
    P, U = [], []
    for i in range(5):
        t = i / 4; y = 0.05 + t * 0.85
        fila, fu = [], []
        for j in range(6):
            s = j / 5; x = -0.8 + 1.6 * s
            z = 0.5 + 0.06 * math.sin(s * math.pi) - (0.0 if y < 0.66 else (y - 0.66) * 2.2) + 0.03 * math.sin(j * 2.1 + i)
            if abs(x) > 0.62: z -= (abs(x) - 0.62) * 1.8
            fila.append(Vector((x, y, z))); fu.append(R('manta', s, t))
        P.append(fila); U.append(fu)
    m.rejilla(P, U)
    return m

def un_tamal(m, c, giro, largo=0.95, ancho=0.3, abierto=False, relleno=0.0):
    """Tamal envuelto en hoja: huso aplanado con puntas atadas."""
    d = Vector((math.cos(giro), math.sin(giro), 0))
    eje = [c + d * (largo * (t - 0.5)) + Vector((0, 0, ancho * 0.45)) for t in [i / 6 for i in range(7)]]
    radios = [ancho * 0.12, ancho * 0.42, ancho * 0.52, ancho * 0.54, ancho * 0.52, ancho * 0.42, ancho * 0.12]
    if abierto:
        # la hoja abierta como barca y la masa encima
        n = 6; P, U = [], []
        for i in range(7):
            t = i / 6; w = math.sin(t * math.pi) * ancho * 0.9
            centro = c + d * (largo * 1.2 * (t - 0.5))
            lado = Vector((-d.y, d.x, 0))
            fila = [centro + lado * (w * math.cos(math.pi * k / n)) + Vector((0, 0, 0.03 + w * 0.55 * math.sin(math.pi * k / n) ** 0.5 * 0.4 + (0.1 if k in (0, n) else 0) * math.sin(t * math.pi))) for k in range(n + 1)]
            P.append(fila); U.append([R('totomoxtle', k / n, t) for k in range(n + 1)])
        m.rejilla(P, U)
        eje2 = [c + d * (largo * 0.8 * (t - 0.5)) + Vector((0, 0, 0.1)) for t in [i / 4 for i in range(5)]]
        m.tubo(eje2, [0.03, ancho * 0.38, ancho * 0.42, ancho * 0.38, 0.03], 8,
               lambda u, v: R('tamal', 0.05 + 0.4 * v + relleno, 0.6 + 0.35 * abs(u - 0.5) * 2))
        return
    m.tubo(eje, radios, 8, lambda u, v: R('totomoxtle', u, v))
    for e in (eje[1], eje[-2]):  # amarres de tira de hoja
        lado = Vector((-d.y, d.x, 0))
        m.tubo([e + lado * ancho * 0.2 + Vector((0, 0, -0.06)), e + Vector((0, 0, ancho * 0.25)), e - lado * ancho * 0.2 + Vector((0, 0, -0.06))],
               [0.025, 0.03, 0.025], 4, lambda u, v: S('cordon'))

def tamales(m):
    """Plato de barro con 4 tamales (uno abierto)."""
    cajete(m, rad=0.82, alto=0.18, lados=16)
    un_tamal(m, Vector((-0.2, 0.22, 0.08)), 0.5)
    un_tamal(m, Vector((0.24, 0.2, 0.08)), 1.2)
    un_tamal(m, Vector((0.02, 0.18, 0.36)), 0.85)
    un_tamal(m, Vector((-0.05, -0.32, 0.08)), -0.15, abierto=True)
    return m

def atole(m, lados=14):
    """Jarro de barro con atole y su asa."""
    perfil = [(0.0, 0.0), (0.3, 0.0), (0.4, 0.15), (0.43, 0.38), (0.36, 0.62), (0.3, 0.74), (0.34, 0.82), (0.36, 0.84)]
    torno(m, perfil, lados, lambda u, v: R('barro', u, 0.1 + 0.88 * v))
    inte = [(0.36, 0.84), (0.31, 0.82), (0.27, 0.74)]
    torno(m, inte, lados, lambda u, v: R('barro', u, 0.3))
    disco(m, Vector((0, 0, 0.74)), 0.28, lados, lambda x, y: R('atole', 0.5 + x * 0.45, 0.75 + y * 0.22))
    asa(m, Vector((0.4, 0, 0.47)), 0.0, 0.42, radio=0.2, grosor=0.045)
    return m

def guisado(m):
    """Cajete de calabaza guisada en chile."""
    cajete(m, rad=0.66, alto=0.34)
    disco(m, Vector((0, 0, 0.27)), 0.62, 14, lambda x, y: R('guisado', 0.5 + x * 0.45, 0.5 + y * 0.45), z_dome=0.05)
    r = random.Random(7)
    for k in range(8):
        a = r.uniform(0, 6.28); rr = 0.4 * math.sqrt(r.uniform(0, 1))
        c = Vector((math.cos(a) * rr, math.sin(a) * rr, 0.33))
        s = r.uniform(0.13, 0.19)
        caja(m, c, (s, s * 0.9, s * 0.7), (r.uniform(-0.4, 0.4), r.uniform(-0.4, 0.4), r.uniform(0, 3)), 'S:carne_calab' if k % 3 else 'S:chile_verde')
    return m

# ------------------------------------------------------------------ COCINA
def comal(m, centro=Vector((0, 0, 0)), rad=1.5):
    """Comal de barro (disco casi plano con orilla), para el fogón de la casa y el puesto."""
    perfil = [(0.0, 0.1), (rad * 0.7, 0.09), (rad * 0.97, 0.13), (rad, 0.17), (rad * 0.96, 0.15), (rad * 0.7, 0.04), (0.0, 0.03)]
    torno(m, perfil, 20, lambda u, v: R('barro_negro', 0.5 + 0.48 * math.cos(u * 6.28) * min(1, v * 2), 0.5 + 0.48 * math.sin(u * 6.28) * min(1, v * 2)), centro=centro)
    return m

def olla(m, centro=Vector((0, 0, 0)), s=1.0, con_atole=True, lados=16):
    """Olla grande de barro con dos asas (atole)."""
    p = [(0.0, 0.0), (0.45, 0.0), (0.85, 0.35), (1.0, 0.8), (0.9, 1.25), (0.62, 1.5), (0.58, 1.62), (0.66, 1.7), (0.68, 1.74)]
    torno(m, [(r * s, z * s) for r, z in p], lados, lambda u, v: R('barro', u, 0.1 + 0.88 * v), centro=centro)
    torno(m, [(0.68 * s, 1.74 * s), (0.6 * s, 1.7 * s), (0.55 * s, 1.6 * s)], lados, lambda u, v: R('barro', u, 0.3), centro=centro)
    if con_atole:
        disco(m, centro + Vector((0, 0, 1.6 * s)), 0.56 * s, lados, lambda x, y: R('atole', 0.5 + x * 0.45, 0.75 + y * 0.22))
    for a in (0, math.pi):
        asa(m, centro + Vector((math.cos(a) * 0.98 * s, math.sin(a) * 0.98 * s, 1.15 * s)), a, 0.3 * s, radio=0.16 * s, grosor=0.06 * s)
    return m

def piedras_fogon(m, centro, rad=1.1):
    r = random.Random(3)
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.5
        c = centro + Vector((math.cos(a) * rad, math.sin(a) * rad, 0))
        perfil = [(0.0, 0.0), (0.42, 0.0), (0.46, 0.35), (0.38, 0.8), (0.18, 1.0), (0.0, 1.02)]
        torno(m, perfil, 7, lambda u, v: R('piedra', u, v), centro=c, arruga=lambda kk, i, aa, z: 1 + 0.12 * math.sin(aa * 3 + kk), giro=r.uniform(0, 1))
    # ceniza y brasas
    disco(m, centro + Vector((0, 0, 0.02)), rad * 0.9, 10, lambda x, y: S('ceniza'), z_dome=0.08)
    for k in range(6):
        a = r.uniform(0, 6.28); rr = r.uniform(0, 0.45)
        caja(m, centro + Vector((math.cos(a) * rr, math.sin(a) * rr, 0.12)), (0.3, 0.16, 0.1), (0, 0, r.uniform(0, 3)), 'S:brasa')

def puesto(m, M=None):
    """M = {'Estructura','Mostrador','Fogon','Loza'} -> Malla; sin M todo va en m."""
    M = M or {k: m for k in ('Estructura', 'Mostrador', 'Fogon', 'Loza')}
    m = M['Estructura']
    """Puesto de comida del mercado: 12 x 8 studs, toldo de manta, mostrador con comal y ollas. Frente = -Y."""
    W, D, H = 12.0, 8.0, 9.0
    r = random.Random(11)
    # piso de petate
    m.rejilla([[Vector((-W / 2, -D / 2, 0.05)), Vector((W / 2, -D / 2, 0.05))], [Vector((-W / 2, D / 2, 0.05)), Vector((W / 2, D / 2, 0.05))]],
              [[R('petate', 0, 0), R('petate', 1, 0)], [R('petate', 0, 1), R('petate', 1, 1)]])
    # 4 postes de madera rolliza y 2 extra al frente (más altos atrás: toldo inclinado)
    postes = [(-W / 2 + 0.3, -D / 2 + 0.3, H - 1.2), (W / 2 - 0.3, -D / 2 + 0.3, H - 1.2), (-W / 2 + 0.3, D / 2 - 0.3, H), (W / 2 - 0.3, D / 2 - 0.3, H)]
    for x, y, h in postes:
        viga(m, Vector((x, y, 0)), Vector((x + r.uniform(-0.05, 0.05), y, h)), 0.22, lados=6)
    # largueros arriba
    viga(m, Vector((-W / 2, -D / 2 + 0.3, H - 1.3)), Vector((W / 2, -D / 2 + 0.3, H - 1.3)), 0.16)
    viga(m, Vector((-W / 2, D / 2 - 0.3, H - 0.1)), Vector((W / 2, D / 2 - 0.3, H - 0.1)), 0.16)
    for x in (-W / 2 + 0.3, 0, W / 2 - 0.3):
        viga(m, Vector((x, -D / 2 - 0.4, H - 1.25)), Vector((x, D / 2 + 0.2, H - 0.05)), 0.12)
    # toldo de manta a rayas, con caída al frente y orilla de picos
    P, U = [], []
    for i in range(7):
        t = i / 6
        fila, fu = [], []
        for j in range(9):
            s = j / 8; x = -W / 2 - 0.3 + (W + 0.6) * s
            y = -D / 2 - 0.6 + (D + 0.9) * t
            z = (H - 1.15) + 1.15 * t + 0.12 + (-0.18 * math.sin(s * math.pi * 4) ** 2 if 0 < t < 1 else 0)
            fila.append(Vector((x, y, z))); fu.append(R('toldo', s, 0.1 + 0.8 * t))
        P.append(fila); U.append(fu)
    m.rejilla(P, U)
    # faldón del frente (con los picos de la tela)
    P, U = [], []
    for i in range(2):
        fila, fu = [], []
        for j in range(9):
            s = j / 8; x = -W / 2 - 0.3 + (W + 0.6) * s
            fila.append(Vector((x, -D / 2 - 0.6, H - 1.03 - 0.9 * (1 - i)))); fu.append(R('toldo', s, 0.0 + 0.1 * i))
        P.append(fila); U.append(fu)
    m.rejilla(P, U)
    # mostrador: tablas sobre dos cajones, con petate al frente
    m = M['Mostrador']
    mz = 3.0; my = -D / 2 + 1.6
    caja(m, Vector((0, my, mz - 0.15)), (W - 1.6, 1.8, 0.3), (0, 0, 0), 'madera')
    for x in (-W / 2 + 1.3, W / 2 - 1.3):
        caja(m, Vector((x, my, (mz - 0.3) / 2)), (0.4, 1.6, mz - 0.3), (0, 0, 0), 'madera')
    m.rejilla([[Vector((-W / 2 + 0.9, my - 0.85, 0.1)), Vector((W / 2 - 0.9, my - 0.85, 0.1))],
               [Vector((-W / 2 + 0.9, my - 0.85, mz - 0.3)), Vector((W / 2 - 0.9, my - 0.85, mz - 0.3))]],
              [[R('petate', 0, 0), R('petate', 1, 0)], [R('petate', 0, 0.3), R('petate', 1, 0.3)]])
    # en el mostrador: canasta de tortillas, plato de tamales, jarros de atole, cajete
    m = M['Loza']
    def pon(fn, pos, giro=0.0, esc=1.0):
        sub = Malla('tmp'); fn(sub)
        for v in sub.bm.verts:
            co = Euler((0, 0, giro)).to_matrix() @ (v.co * esc)
            v.co = co + pos
        me = bpy.data.meshes.new('tmp'); sub.bm.to_mesh(me); sub.bm.free()
        bm = m.bm; uvl = m.uv
        vmap = [bm.verts.new(v.co) for v in me.vertices]
        uvd = me.uv_layers[0].data
        for p in me.polygons:
            f = bm.faces.new([vmap[i] for i in p.vertices])
            for l, li in zip(f.loops, p.loop_indices): l[uvl].uv = uvd[li].uv
        bpy.data.meshes.remove(me)
    pon(tortillas, Vector((-3.6, my, mz)), 0.3)
    pon(tamales, Vector((-1.6, my, mz)), -0.2)
    pon(guisado, Vector((3.8, my - 0.1, mz)), 0.0)
    for k, x in enumerate((1.2, 1.9, 2.6)):
        pon(atole, Vector((x, my - 0.4 + 0.2 * (k % 2), mz)), k * 0.8)
    # atrás: fogón con comal y olla grande de atole
    m = M['Fogon']
    piedras_fogon(m, Vector((-2.5, D / 2 - 2.0, 0.05)))
    comal(m, Vector((-2.5, D / 2 - 2.0, 1.02)))
    piedras_fogon(m, Vector((1.8, D / 2 - 2.0, 0.05)), rad=0.9)
    m = M['Loza']
    olla(m, Vector((1.8, D / 2 - 2.0, 0.9)), s=1.0)
    olla(m, Vector((4.6, D / 2 - 1.2, 0.05)), s=0.8, con_atole=False)
    # banca para el cliente
    m = M['Estructura']
    caja(m, Vector((0, -D / 2 - 1.4, 1.3)), (5.0, 1.1, 0.25), (0, 0, 0), 'madera')
    for x in (-2.1, 2.1):
        caja(m, Vector((x, -D / 2 - 1.4, 0.6)), (0.35, 0.9, 1.2), (0, 0, 0), 'madera')
    return m


# ------------------------------------------------------------------ PUESTO v2 (más grande y elaborado)
def tabla_pintada(m, c, ancho, alto, grueso=0.15):
    """Letrero: frente con la pintura (mitad de arriba de la celda letrero), lo demás madera. Frente = -Y."""
    x0, x1 = c.x - ancho / 2, c.x + ancho / 2; z0, z1 = c.z - alto / 2, c.z + alto / 2
    yf, yb = c.y - grueso / 2, c.y + grueso / 2
    L = lambda u, v: R('letrero', u, 0.5 + 0.5 * v)
    if not SIN_PINTURA: m.cara([Vector((x0, yf, z0)), Vector((x1, yf, z0)), Vector((x1, yf, z1)), Vector((x0, yf, z1))], [L(0, 0), L(1, 0), L(1, 1), L(0, 1)])
    caja(m, Vector((c.x, c.y + grueso * 0.25, c.z)), (ancho + 0.1, grueso * 0.5, alto + 0.1), (0, 0, 0), 'madera', sin_abajo=False)

def panel_carrizo(m, a, b, z0, alto, rep=1.0):
    """Pared de carrizo vertical entre a y b (en planta), de z0 a z0+alto."""
    largo = (b - a).length; n = max(1, round(largo / 8 * rep))
    for k in range(n):
        p0 = a + (b - a) * (k / n); p1 = a + (b - a) * ((k + 1) / n)
        uv = lambda u, v: R('letrero', u, 0.5 * v)
        m.cara([Vector((p0.x, p0.y, z0)), Vector((p1.x, p1.y, z0)), Vector((p1.x, p1.y, z0 + alto)), Vector((p0.x, p0.y, z0 + alto))], [uv(0, 0), uv(1, 0), uv(1, 1), uv(0, 1)])
        m.cara([Vector((p1.x, p1.y, z0)), Vector((p0.x, p0.y, z0)), Vector((p0.x, p0.y, z0 + alto)), Vector((p1.x, p1.y, z0 + alto))], [uv(0, 0), uv(1, 0), uv(1, 1), uv(0, 1)])
    # remate de madera arriba
    viga(m, Vector((a.x, a.y, z0 + alto)), Vector((b.x, b.y, z0 + alto)), 0.1, lados=4)

def ristra_chiles(m, top, largo=2.2, seed=0):
    r = random.Random(seed)
    m.tubo([top, top - Vector((0, 0, largo))], [0.03, 0.03], 4, lambda u, v: S('cordon'))
    n = int(largo / 0.16)
    for i in range(n):
        z = top.z - 0.15 - i * 0.16; a = r.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), -0.6)).normalized()
        p = Vector((top.x, top.y, z))
        col = 'chile_rojo' if r.random() < 0.7 else 'chile_seco'
        m.tubo([p, p + d * 0.22, p + d * 0.42], [0.06, 0.07, 0.01], 4, lambda u, v, col=col: S(col))

def mazorca(m, base, d, largo=0.9):
    d = d.normalized(); lado = d.orthogonal().normalized()
    m.tubo([base + d * (largo * t) for t in (0, 0.25, 0.8, 1.0)], [0.1, 0.17, 0.15, 0.03], 5, lambda u, v: S('carne_calab'))
    for k in range(3):  # hojas abiertas hacia atrás
        a = k * 2.1
        o = (lado * math.cos(a) + d.cross(lado) * math.sin(a))
        m.tubo([base + d * 0.05, base - d * 0.25 + o * 0.25, base - d * 0.45 + o * 0.45], [0.06, 0.05, 0.01], 3, lambda u, v: R('totomoxtle', u, v))

def manojo_mazorcas(m, top, seed=0):
    r = random.Random(seed)
    m.tubo([top, top - Vector((0, 0, 0.7))], [0.03, 0.03], 4, lambda u, v: S('cordon'))
    b = top - Vector((0, 0, 0.75))
    for k in range(4):
        a = k * 1.57 + r.uniform(-0.3, 0.3)
        mazorca(m, b, Vector((math.cos(a) * 0.35, math.sin(a) * 0.35, -1)))

def metate(m, c, giro=0.0):
    M_ = Euler((0, 0, giro)).to_matrix()
    T = lambda v: c + M_ @ v
    # losa inclinada
    caja(m, T(Vector((0, 0, 0.55))), (1.0, 1.7, 0.2), (math.radians(-10) * 0 + 0, math.radians(0), giro), 'piedra', sin_abajo=False)
    for p in (Vector((-0.35, -0.6, 0)), Vector((0.35, -0.6, 0)), Vector((0, 0.65, 0))):
        h = 0.45 if p.y < 0 else 0.6
        m.tubo([T(p), T(p + Vector((0, 0, h)))], [0.12, 0.1], 5, lambda u, v: R('piedra', u, v))
    q = T(Vector((0, -0.2, 0.75)))
    lado = M_ @ Vector((1, 0, 0))
    m.tubo([q - lado * 0.55, q, q + lado * 0.55], [0.08, 0.11, 0.08], 6, lambda u, v: R('piedra', u, v))

def banquito(m, c, r_=0.45, h=1.3):
    torno(m, [(0.0, 0.0), (r_, 0.0), (r_ * 0.8, h * 0.5), (r_, h), (r_ * 0.9, h + 0.05), (0.0, h + 0.07)], 10, lambda u, v: R('cesteria', u * 2 % 1, v), centro=c)

def puesto2(m, M=None):
    """Puesto de comida v2: 16 x 10 studs sobre tarima, 6 postes, toldo con faldones, pared de carrizo,
    letrero pintado, repisas, fogón grande con comal, metate, ristras de chiles y mazorcas. Frente = -Y."""
    M = M or {k: m for k in ('Estructura', 'Mostrador', 'Fogon', 'Loza')}
    W, D = 16.0, 10.0
    r = random.Random(21)
    e = M['Estructura']
    # tarima: base de piedra, entablado y escalón al frente
    caja(e, Vector((0, 0, 0.2)), (W + 0.4, D + 0.4, 0.4), (0, 0, 0), 'piedra')
    caja(e, Vector((0, 0, 0.47)), (W, D, 0.15), (0, 0, 0), 'madera')
    caja(e, Vector((0, -D / 2 - 0.6, 0.13)), (7.0, 1.0, 0.26), (0, 0, 0), 'piedra')
    z0 = 0.55
    e.rejilla([[Vector((-6.5, -1.0, z0 + 0.01)), Vector((6.5, -1.0, z0 + 0.01))], [Vector((-6.5, 4.2, z0 + 0.01)), Vector((6.5, 4.2, z0 + 0.01))]],
              [[R('petate', 0, 0), R('petate', 1, 0)], [R('petate', 0, 1), R('petate', 1, 1)]])
    # 6 postes con base de piedra y amarres
    HF, HB = 8.6, 10.2
    postes = [(x, y, h) for y, h in ((-D / 2 + 0.4, HF), (D / 2 - 0.4, HB)) for x in (-W / 2 + 0.4, 0.0, W / 2 - 0.4) if not (x == 0.0 and y < 0)]
    for x, y, h in postes:
        caja(e, Vector((x, y, z0 + 0.25)), (0.8, 0.8, 0.5), (0, 0, 0), 'piedra')
        viga(e, Vector((x, y, z0 + 0.5)), Vector((x + r.uniform(-0.04, 0.04), y, z0 + h)), 0.26, lados=7)
        for zz in (h - 0.5, h - 0.8):
            e.tubo([Vector((x, y, z0 + zz)), Vector((x, y, z0 + zz + 0.12))], [0.3, 0.3], 7, lambda u, v: S('cordon'))
    # largueros y vigas del techo
    viga(e, Vector((-W / 2 - 0.3, -D / 2 + 0.4, z0 + HF - 0.15)), Vector((W / 2 + 0.3, -D / 2 + 0.4, z0 + HF - 0.15)), 0.2)
    viga(e, Vector((-W / 2 - 0.3, D / 2 - 0.4, z0 + HB - 0.15)), Vector((W / 2 + 0.3, D / 2 - 0.4, z0 + HB - 0.15)), 0.2)
    for i in range(9):
        x = -W / 2 + 0.4 + (W - 0.8) * i / 8
        viga(e, Vector((x, -D / 2 - 0.6, z0 + HF - 0.15 - 0.15)), Vector((x, D / 2 + 0.2, z0 + HB - 0.05)), 0.12, lados=4)
    # toldo a rayas, con caída entre vigas
    P, U = [], []
    for i in range(9):
        t = i / 8; y = -D / 2 - 0.8 + (D + 1.1) * t
        fila, fu = [], []
        for j in range(17):
            sj = j / 16; x = -W / 2 - 0.4 + (W + 0.8) * sj
            z = z0 + HF - 0.15 + (HB - HF) * t + 0.1 - (0.12 * math.sin(sj * math.pi * 8) ** 2 if 0 < t < 1 else 0)
            fila.append(Vector((x, y, z))); fu.append(R('toldo', (sj * 2) % 1.0001 if j < 16 else 1, 0.12 + 0.75 * t))
        P.append(fila); U.append(fu)
    V = VAR or {}
    tela = V.get('tela', 'multi')
    def franja(k, a, v):  # una raya del toldo (0 rojo, 1 crudo, 2 ocre, 3 turquesa)
        return R('toldo', k / 8 + 0.02 + a * (1 / 8 - 0.04), v)
    if tela == 'multi':
        e.rejilla(P, U)
    else:
        for i in range(8):
            for j in range(16):
                q = [P[i][j], P[i][j + 1], P[i + 1][j + 1], P[i + 1][j]]
                t0, t1 = 0.12 + 0.75 * i / 8, 0.12 + 0.75 * (i + 1) / 8
                if tela == 'manta':
                    uv = [R('manta', j / 16, i / 8), R('manta', (j + 1) / 16, i / 8), R('manta', (j + 1) / 16, (i + 1) / 8), R('manta', j / 16, (i + 1) / 8)]
                elif tela == 'petate':
                    uv = [R('petate', j / 16, i / 8), R('petate', (j + 1) / 16, i / 8), R('petate', (j + 1) / 16, (i + 1) / 8), R('petate', j / 16, (i + 1) / 8)]
                else:
                    k = tela[j % len(tela)]
                    uv = [franja(k, 0, t0), franja(k, 1, t0), franja(k, 1, t1), franja(k, 0, t1)]
                e.cara(q, uv)
    # faldones con picos: frente y lados
    def faldon(a, b, za, zb, drop):
        P = [[a + Vector((0, 0, za - drop)), b + Vector((0, 0, zb - drop))], [a + Vector((0, 0, za)), b + Vector((0, 0, zb))]]
        n = max(1, round((b - a).length / 4))
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n
            q = [P[0][0].lerp(P[0][1], t0), P[0][0].lerp(P[0][1], t1), P[1][0].lerp(P[1][1], t1), P[1][0].lerp(P[1][1], t0)]
            fk = V.get('faldon', 'picos')
            if fk == 'picos':
                uv = [R('toldo', 0, 0.0), R('toldo', 1, 0.0), R('toldo', 1, 0.11), R('toldo', 0, 0.11)]
            else:
                kk = fk[k % len(fk)]
                uv = [franja(kk, 0, 0.3), franja(kk, 1, 0.3), franja(kk, 1, 0.6), franja(kk, 0, 0.6)]
            e.cara(q, uv); e.cara([q[1], q[0], q[3], q[2]], [uv[0], uv[1], uv[2], uv[3]])
    zf = z0 + HF + 0.05
    faldon(Vector((-W / 2 - 0.4, -D / 2 - 0.8, 0)), Vector((W / 2 + 0.4, -D / 2 - 0.8, 0)), zf, zf, 1.1)
    for sx in ((-1, 1) if V.get('lados', True) else ()):
        faldon(Vector((sx * (W / 2 + 0.4), -D / 2 - 0.8, 0)), Vector((sx * (W / 2 + 0.4), D / 2 + 0.3, 0)), zf, z0 + HB + 0.15, 0.8)
    # pared de carrizo atrás y medias paredes a los lados
    panel_carrizo(e, Vector((-W / 2 + 0.4, D / 2 - 0.45, 0)), Vector((W / 2 - 0.4, D / 2 - 0.45, 0)), z0, 5.0)
    for sx in (-1, 1):
        panel_carrizo(e, Vector((sx * (W / 2 - 0.45), 0.5, 0)), Vector((sx * (W / 2 - 0.45), D / 2 - 0.4, 0)), z0, 3.2)
    # letrero pintado colgando del larguero del frente
    # letrero pintado parado sobre el frente del techo, con 2 postes cortos
    tabla_pintada(e, Vector((0, -D / 2 - 0.5, z0 + HF + 1.55)), 5.4, 2.6)
    for x in (-2.4, 2.4):
        viga(e, Vector((x, -D / 2 - 0.35, z0 + HF - 0.3)), Vector((x, -D / 2 - 0.35, z0 + HF + 2.6)), 0.12, lados=4)
    # asientos para los clientes (banca + 2 banquitos, 4 banquitos o banca larga)
    asientos = V.get('asientos', 'banca')
    if asientos in ('banca', 'larga'):
        L = 6.0 if asientos == 'banca' else 9.0
        caja(e, Vector((0, -D / 2 - 2.2, 1.3)), (L, 1.1, 0.25), (0, 0, 0), 'madera')
        for x in (-L / 2 + 0.4, L / 2 - 0.4):
            caja(e, Vector((x, -D / 2 - 2.2, 0.6)), (0.35, 0.9, 1.2), (0, 0, 0), 'madera')
    if asientos == 'banca':
        banquito(e, Vector((-5.0, -D / 2 - 2.0, 0)))
        banquito(e, Vector((5.0, -D / 2 - 2.0, 0)))
    if asientos == 'banquitos':
        for x in (-4.5, -1.5, 1.5, 4.5):
            banquito(e, Vector((x, -D / 2 - 2.0, 0)))

    # mostrador al frente (madera, frente de petate con cenefa) y mostrador lateral
    mo = M['Mostrador']
    mz = z0 + 3.0; my = -D / 2 + 2.1
    caja(mo, Vector((0, my, mz - 0.12)), (12.4, 2.0, 0.24), (0, 0, 0), 'madera', sin_abajo=False)
    for x in (-5.9, -2.0, 2.0, 5.9):
        caja(mo, Vector((x, my, z0 + 1.38)), (0.4, 1.8, 2.76), (0, 0, 0), 'madera')
    frente = V.get('frente', 'petate')
    yfr = my - 0.95
    if frente == 'petate':
        mo.rejilla([[Vector((-6.1, yfr, z0 + 0.05)), Vector((6.1, yfr, z0 + 0.05))], [Vector((-6.1, yfr, mz - 0.9)), Vector((6.1, yfr, mz - 0.9))]],
                   [[R('petate', 0, 0), R('petate', 1, 0)], [R('petate', 0, 0.35), R('petate', 1, 0.35)]])
    elif frente == 'carrizo':
        for k in range(3):
            x0_, x1_ = -6.1 + 12.2 * k / 3, -6.1 + 12.2 * (k + 1) / 3
            mo.cara([Vector((x0_, yfr, z0 + 0.05)), Vector((x1_, yfr, z0 + 0.05)), Vector((x1_, yfr, mz - 0.9)), Vector((x0_, yfr, mz - 0.9))],
                    [R('letrero', 0, 0), R('letrero', 1, 0), R('letrero', 1, 0.45), R('letrero', 0, 0.45)])
    else:  # tablas de madera horizontales
        for k in range(4):
            zz = z0 + 0.05 + (mz - 0.95 - z0) * (k + 0.5) / 4
            caja(mo, Vector((0, yfr + 0.04, zz)), (12.2, 0.1, (mz - 0.95 - z0) / 4 - 0.06), (0, 0, 0), 'madera')
    cen = V.get('cenefa', 'picos')
    if cen == 'picos':
        mo.rejilla([[Vector((-6.1, my - 0.96, mz - 0.9)), Vector((6.1, my - 0.96, mz - 0.9))], [Vector((-6.1, my - 0.96, mz - 0.24)), Vector((6.1, my - 0.96, mz - 0.24))]],
                   [[R('toldo', 0, 0.0), R('toldo', 1, 0.0)], [R('toldo', 0, 0.09), R('toldo', 1, 0.09)]])
    else:
        for k in range(12):
            kk = cen[k % len(cen)]; xa, xb = -6.1 + 12.2 * k / 12, -6.1 + 12.2 * (k + 1) / 12
            mo.cara([Vector((xa, my - 0.96, mz - 0.9)), Vector((xb, my - 0.96, mz - 0.9)), Vector((xb, my - 0.96, mz - 0.24)), Vector((xa, my - 0.96, mz - 0.24))],
                    [franja(kk, 0, 0.3), franja(kk, 1, 0.3), franja(kk, 1, 0.6), franja(kk, 0, 0.6)])
    caja(mo, Vector((6.6, 0.6, z0 + 1.35)), (1.6, 3.6, 2.7), (0, 0, 0), 'madera', sin_abajo=False)
    # repisas en la pared de carrizo (izquierda)
    for zz in (3.6, 5.2):
        caja(mo, Vector((-4.6, D / 2 - 0.95, z0 + zz)), (5.0, 0.9, 0.15), (0, 0, 0), 'madera', sin_abajo=False)
        for x in (-6.9, -2.3):
            caja(mo, Vector((x, D / 2 - 0.95, z0 + zz - 0.4)), (0.12, 0.8, 0.8), (0.5, 0, 0), 'madera')

    # fogón grande (base de piedra con comal) y fogón de 3 piedras con la olla
    f = M['Fogon']
    caja(f, Vector((3.4, D / 2 - 2.2, z0 + 0.7)), (3.6, 2.2, 1.4), (0, 0, 0), 'piedra')
    disco(f, Vector((3.4, D / 2 - 2.2, z0 + 1.41)), 1.05, 10, lambda x, y: S('ceniza'))
    comal(f, Vector((3.4, D / 2 - 2.2, z0 + 1.4)), rad=1.35)
    for k in range(5):
        caja(f, Vector((3.4 + r.uniform(-1.4, 1.4), D / 2 - 3.35, z0 + 0.12)), (0.25, 0.25, 1.6), (math.radians(90), 0, r.uniform(-0.3, 0.3)), 'madera')  # leña
    piedras_fogon(f, Vector((-1.2, D / 2 - 2.0, z0)), rad=0.95)
    metate(f, Vector((0.9, D / 2 - 3.9, z0)), giro=0.3)

    lo = M['Loza']
    def pon(fn, pos, giro=0.0, esc=1.0):
        sub = Malla('tmp'); fn(sub)
        for v in sub.bm.verts:
            v.co = Euler((0, 0, giro)).to_matrix() @ (v.co * esc) + pos
        me = bpy.data.meshes.new('tmp'); sub.bm.to_mesh(me); sub.bm.free()
        vmap = [lo.bm.verts.new(v.co) for v in me.vertices]
        uvd = me.uv_layers[0].data
        for p in me.polygons:
            fc = lo.bm.faces.new([vmap[i] for i in p.vertices])
            for l, li in zip(fc.loops, p.loop_indices): l[lo.uv].uv = uvd[li].uv
        bpy.data.meshes.remove(me)
    # en el mostrador
    pon(tortillas, Vector((-5.0, my, mz)), 0.3)
    pon(tortillas, Vector((-3.6, my + 0.2, mz)), -0.6)
    pon(tamales, Vector((-1.6, my, mz)), -0.2)
    for k, x in enumerate((1.0, 1.8, 2.6)):
        pon(lambda mm: atole(mm, 9), Vector((x, my - 0.35 + 0.3 * (k % 2), mz)), k * 0.8)
    pon(guisado, Vector((5.2, my, mz)), 0.0)
    # mostrador lateral: olla de atole y cajetes apilados
    olla(lo, Vector((6.6, 1.4, z0 + 2.7)), s=0.75, lados=12)
    for k in range(3):
        pon(lambda mm: cajete(mm, rad=0.5, alto=0.22, lados=10), Vector((6.6, -0.6, z0 + 2.7 + k * 0.14)), k * 0.5)
    # repisas
    for k, x in enumerate((-6.3, -5.4, -4.5)):
        pon(lambda mm: atole(mm, 8), Vector((x, D / 2 - 0.95, z0 + 3.68)), k)
    for k, x in enumerate((-3.6, -2.8)):
        pon(lambda mm: cajete(mm, rad=0.42, alto=0.2, lados=10), Vector((x, D / 2 - 0.95, z0 + 3.68)), k)
    olla(lo, Vector((-5.9, D / 2 - 0.95, z0 + 5.28)), s=0.45, con_atole=False, lados=9)
    olla(lo, Vector((-4.6, D / 2 - 0.95, z0 + 5.28)), s=0.5, con_atole=False, lados=9)
    pon(tortillas, Vector((-3.2, D / 2 - 0.95, z0 + 5.28)), 0.0, 0.8)
    # olla grande en el fogón de piedras y ollas en el piso
    olla(lo, Vector((-1.2, D / 2 - 2.0, z0 + 0.85)), s=1.0, lados=12)
    olla(lo, Vector((-6.4, 1.6, z0)), s=0.8, con_atole=False, lados=11)
    olla(lo, Vector((-5.3, 2.3, z0)), s=0.6, con_atole=False, lados=10)
    # colgando del techo: ristras de chiles, manojos de mazorcas y una canasta
    for x in (-6.0, 6.0):
        ristra_chiles(lo, Vector((x, -D / 2 + 0.4, z0 + HF - 0.35)), largo=2.4, seed=int(x))
    for x, y in ((-3.0, 0.5), (3.0, 1.5), (-0.2, 2.8)):
        zt = z0 + HF + (HB - HF) * ((y + D / 2) / D) - 0.4
        manojo_mazorcas(lo, Vector((x, y, zt)), seed=int(x * 10))
    return m

CONSTRUCTORES = {
    'Tortillas': tortillas, 'Tamales': tamales, 'Atole': atole, 'Calabaza_Guisada': guisado,
    'Comal': comal, 'Olla_Atole': olla, 'Puesto_Comida': puesto2,
}

def material_cocina(ruta):
    mat = bpy.data.materials.new('Cocina_Atlas'); mat.use_nodes = True
    nt = mat.node_tree; b = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(ruta); tex.interpolation = 'Linear'
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.8
    return mat
