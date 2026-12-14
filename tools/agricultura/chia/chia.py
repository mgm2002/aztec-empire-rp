# Planta de chia (Salvia hispanica) con el mismo estilo que plantas.py (plantas_v3).
# Unidades = studs, arriba = +Z. Una malla por planta con SU atlas (atlas_chia.png).
import math, random
import bpy, bmesh
from mathutils import Vector
import plantas
from plantas import Malla, tris

N = 2048
REG = {
    'hojas': (0, 0, 1024, 1024), 'espiga': (1024, 0, 1536, 1024), 'espiga2': (1536, 0, 2048, 1024),
    'mata': (0, 1024, 1024, 2048), 'solidos': (1024, 1024, 1536, 1536),
    'tela': (1536, 1024, 2048, 1152), 'semillas': (1536, 1152, 2048, 1536),
    'ixtle': (1024, 1536, 1536, 2048), 'jicara': (1536, 1536, 2048, 2048),
}
SOL = ['tallo', 'tallo_osc', 'morado', 'semilla', 'semilla_clara', 'gel', 'jicara', 'jicara_osc',
       'costal', 'costal_osc', 'amarre', 'tierra', 'hoja_osc', 'blanco', 'negro', 'barro']

def uv_reg(nombre, u, v, margen=2):
    x0, y0, x1, y1 = REG[nombre]
    x0 += margen; y0 += margen; x1 -= margen; y1 -= margen
    px = x0 + u * (x1 - x0); py = y1 - v * (y1 - y0)
    return (px / N, 1 - py / N)

def uv_hoja(k, u, v):
    x0, y0, _, _ = REG['hojas']
    cx, cy = x0 + (k % 2) * 512, y0 + (k // 2) * 512
    px = cx + 3 + u * 506; py = cy + 509 - v * 506
    return (px / N, 1 - py / N)

def uv_sol(nombre):
    i = SOL.index(nombre); x0, y0 = REG['solidos'][0], REG['solidos'][1]
    px = x0 + (i % 4) * 128 + 64; py = y0 + (i // 4) * 128 + 64
    return (px / N, 1 - py / N)

def tarjeta(m, base, ancho, alto, giro, uvf, inclina=0.0, curva=0.0, filas=1):
    h = Vector((math.cos(giro), math.sin(giro), 0)); n = Vector((-h.y, h.x, 0))
    up = (Vector((0, 0, 1)) * math.cos(inclina) + n * math.sin(inclina)).normalized()
    P, U = [], []
    for i in range(filas + 1):
        t = i / filas; off = n * curva * (t ** 2)
        P.append([base + h * (j - 0.5) * ancho + up * t * alto + off for j in range(2)])
        U.append([uvf(j, t) for j in range(2)])
    m.rejilla(P, U)

def hoja(m, r, p, d, L):
    """Hoja ovada con peciolo corto: base en p, apunta en d (algo caida), doblada en V por el nervio."""
    k = r.randrange(4)
    lado = d.cross(Vector((0, 0, 1)))
    if lado.length < 1e-3: lado = Vector((1, 0, 0))
    lado.normalize()
    tw = r.uniform(-0.7, 0.7)  # gira la lamina sobre el nervio para que se vea de lado y de frente
    n0 = lado.cross(d).normalized()
    lado = (lado * math.cos(tw) + n0 * math.sin(tw)).normalized()
    nrm = lado.cross(d).normalized()
    if nrm.z < 0: nrm = -nrm
    W = L * 0.66
    P, U = [], []
    for i in range(3):
        t = i / 2
        caida = -0.18 * L * t * t  # la punta cae un poco
        c = p + d * L * t + Vector((0, 0, caida))
        pli = 0.12 * W
        P.append([c - lado * W / 2 + nrm * pli, c, c + lado * W / 2 + nrm * pli])
        U.append([uv_hoja(k, 0, t), uv_hoja(k, 0.5, t), uv_hoja(k, 1, t)])
    m.rejilla(P, U)

def espiga(m, r, top, d, L, S):
    reg = 'espiga' if r.random() < 0.85 else 'espiga2'
    g = r.uniform(0, math.pi)
    for k in range(2):  # 2 tarjetas cruzadas
        a = g + k * math.pi / 2
        h = Vector((math.cos(a), math.sin(a), 0))
        P = [[top - h * 0.16 * S, top + h * 0.16 * S], [top + d * L - h * 0.16 * S, top + d * L + h * 0.16 * S]]
        U = [[uv_reg(reg, 0.3, 0), uv_reg(reg, 0.7, 0)], [uv_reg(reg, 0.3, 1), uv_reg(reg, 0.7, 1)]]
        m.rejilla(P, U)

def chia(m, base=Vector((0, 0, 0)), seed=1, escala=1.0):
    r = random.Random(seed); S = escala
    H = 5.0 * S * r.uniform(0.92, 1.08)
    ct = uv_sol('tallo')
    lean = Vector((r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12), 0))
    eje = [base + lean * (i / 4) ** 1.5 + Vector((0, 0, H * i / 4)) for i in range(5)]
    m.tubo(eje, [0.09 * S, 0.08 * S, 0.065 * S, 0.05 * S, 0.04 * S], 4, lambda u, v: ct)  # tallo cuadrado (4 lados)
    def en_tallo(t):
        k = min(3.999, t * 4); i = int(k); f = k - i
        return eje[i].lerp(eje[i + 1], f)
    # hojas opuestas y cruzadas (decusadas) en 7 nudos del tallo
    g0 = r.uniform(0, math.pi)
    for n in range(7):
        t = 0.15 + 0.72 * n / 6
        q = en_tallo(t); a = g0 + n * math.pi / 2
        L = S * (1.45 - 0.6 * n / 6) * r.uniform(0.9, 1.1)
        for sg in (1, -1):
            h = Vector((math.cos(a) * sg, math.sin(a) * sg, 0))
            d = (h + Vector((0, 0, r.uniform(-0.1, 0.3)))).normalized()
            hoja(m, r, q + h * 0.05 * S, d, L)
    espiga(m, r, eje[-1], Vector((0, 0, 1)), 1.25 * S, S)
    # ramas que salen de los nudos bajos y medios, abiertas en 4 direcciones
    nr = 5
    for k in range(nr):
        t = 0.18 + 0.12 * k + r.uniform(-0.03, 0.03)
        q0 = en_tallo(t); a = g0 + k * 2.4 + r.uniform(-0.3, 0.3)
        h = Vector((math.cos(a), math.sin(a), 0))
        Lr = H * (0.78 - 0.1 * k) * r.uniform(0.9, 1.05)
        e1 = q0 + h * 0.85 * S + Vector((0, 0, Lr * 0.3))
        e2 = e1 + h * 0.45 * S + Vector((0, 0, Lr * 0.55))
        m.tubo([q0, e1, e2], [0.05 * S, 0.04 * S, 0.028 * S], 3, lambda u, v: ct)
        for j in range(4):
            tt = 0.25 + 0.22 * j
            q = q0.lerp(e1, tt * 2) if tt < 0.5 else e1.lerp(e2, (tt - 0.5) * 2)
            aa = a + math.pi / 2 + j * math.pi / 2
            L = S * (1.1 - 0.15 * j) * r.uniform(0.9, 1.1)
            for sg in (1, -1):
                hh = Vector((math.cos(aa) * sg, math.sin(aa) * sg, 0))
                hoja(m, r, q, (hh + Vector((0, 0, r.uniform(-0.1, 0.3)))).normalized(), L)
        dd = (e2 - e1).normalized()
        espiga(m, r, e2, dd, r.uniform(0.8, 1.05) * S, S * 0.9)
    # relleno: 2 tarjetas cruzadas con la silueta de ramas, para que no se vea hueca
    for k in range(2):
        tarjeta(m, base + Vector((0, 0, 0.05)), 2.6 * S, H * 0.82, g0 + 0.4 + k * math.pi / 2,
                lambda u, v: uv_reg('mata', 0.05 + 0.9 * u, v))
    return m

def parcela_chia(m, seed=100):
    r = random.Random(seed); nx, ny = 4, 4
    W, D = 15.0, 14.0
    for i in range(nx):
        for j in range(ny):
            x = -W / 2 + W * (i + 0.5) / nx + r.uniform(-0.35, 0.35)
            y = -D / 2 + D * (j + 0.5) / ny + r.uniform(-0.35, 0.35)
            chia(m, Vector((x, y, 0)), seed=seed + i * 13 + j * 7, escala=r.uniform(0.88, 1.06))
    return m

def material_chia(ruta):
    mat = plantas.material_atlas(ruta); mat.name = 'Chia_Atlas'
    return mat

# ---------------------------------------------------------------- OBJETOS (bolsita, costal, chia remojada)
# Mismas formas que objetos.py (objetos_v1), con texturas del atlas de la chia.
import objetos as O

def R(nombre, u, v, margen=3):
    x0, y0, x1, y1 = REG[nombre]; x0 += margen; y0 += margen; x1 -= margen; y1 -= margen
    return ((x0 + u * (x1 - x0)) / N, 1 - (y1 - v * (y1 - y0)) / N)

def semillas_chia(m):
    r = random.Random(15)
    perfil = [(0.0, 0.0), (0.26, 0.02), (0.42, 0.16), (0.47, 0.38), (0.42, 0.6), (0.27, 0.76), (0.17, 0.86), (0.2, 0.93), (0.3, 1.04), (0.27, 0.99)]
    fase = [r.uniform(0, 6.28) for _ in range(4)]
    def arruga(kk, i, a, z):
        if i in (7, 8, 9): return 1.0 + (0.16 if kk % 2 else -0.1)
        if i == 6: return 1.0 + (0.08 if kk % 2 else -0.08)
        return 1.0 + 0.05 * math.sin(a * 3 + fase[0]) + 0.03 * math.sin(a * 5 + fase[1] + z * 6)
    O.torno(m, perfil, 12, lambda u, v: R('tela', u, v), arruga=arruga)
    O.disco(m, Vector((0, 0, 0.96)), 0.24, 10, lambda x, y: R('semillas', 0.5 + x * 0.3, 0.5 + y * 0.3), z_dome=0.05)
    cu = uv_sol('amarre')
    pts = [Vector((math.cos(2 * math.pi * i / 8) * 0.19, math.sin(2 * math.pi * i / 8) * 0.19, 0.86)) for i in range(9)]
    m.tubo(pts, [0.028] * 9, 4, lambda u, v: cu)
    for s in (-1, 1):
        e = [Vector((0.19, 0, 0.86)), Vector((0.25, s * 0.05, 0.74)), Vector((0.28, s * 0.09, 0.6))]
        m.tubo(e, [0.026, 0.024, 0.02], 4, lambda u, v: cu, cerrar_punta=True)
    return m

def costal_chia(m):
    # costal abierto con el borde doblado y las semillas a la vista (como el de maiz, sin mazorcas)
    ancho = 0.95; r = random.Random(51)
    perfil = [(0, 0), (0.6, 0.04), (0.9, 0.3), (ancho, 0.8), (ancho * 0.97, 1.4), (ancho * 0.9, 1.85), (ancho * 0.86, 2.05), (ancho * 0.98, 2.18), (ancho * 0.93, 2.06)]
    fase = [r.uniform(0, 6.28) for _ in range(3)]
    def arr(kk, i, a, z): return 1.0 + 0.06 * math.sin(a * 2 + fase[0] + z * 1.5) + 0.04 * math.sin(a * 5 + fase[1])
    O.torno(m, perfil, 14, lambda u, v: R('ixtle', u, v), arruga=arr)
    O.disco(m, Vector((0, 0, 1.95)), 0.84, 12, lambda x, y: R('semillas', 0.5 + x * 0.45, 0.5 + y * 0.45), z_dome=0.16)
    # jicarita medidora clavada en las semillas
    c = Vector((0.25, -0.15, 2.12))
    ext = [(0.0, 0.0), (0.18, 0.01), (0.26, 0.09), (0.3, 0.2)]
    O.torno(m, ext, 10, lambda u, v: R('jicara', u, 0.42 + v * 0.55), centro=c)
    inte = [(0.3, 0.2), (0.27, 0.19), (0.2, 0.08), (0.0, 0.05)]
    O.torno(m, inte, 10, lambda u, v: R('semillas', u, 0.3 + 0.3 * v), centro=c)
    return m

def chia_remojada(m):
    # jicara con chia hinchada en agua (gel gris claro moteado)
    rad, prof = 0.62, 0.38; n = 14
    O.torno(m, [(0.0, 0.0), (rad * 0.55, 0.03), (rad * 0.85, prof * 0.35), (rad, prof)], n, lambda u, v: R('jicara', u, 0.42 + v * 0.55))
    O.torno(m, [(rad, prof), (rad * 0.94, prof * 0.98), (rad * 0.86, prof * 0.7)], n, lambda u, v: R('jicara', u, 0.05 + 0.3 * (1 - v)))
    O.disco(m, Vector((0, 0, prof * 0.72)), rad * 0.86, n, lambda x, y: R('semillas', 0.5 + x * 0.25, 0.5 + y * 0.25), z_dome=0.03)
    return m

OBJETOS = {'Semillas_Chia': semillas_chia, 'Costal_Chia': costal_chia, 'Chia_Remojada': chia_remojada}
