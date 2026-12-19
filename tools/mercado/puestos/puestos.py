# 4 puestos de plaza v1 (18-dic): Códices, Plumería, Joyería, Copal y ofrendas. 34 x 32 studs, techo hasta ~22.
import math, random
from lib import *

W, D = 17.0, 16.0   # medio ancho y medio fondo
ZF = 1.2            # cara superior de la tarima
ZE = 15.0           # alero

def tarima(m, top, lado, cinta=None, escalones=True):
    m.box((0, 0, 0.6), (2 * W, 2 * D, 1.2), lado, mats={'top': top}, col=True)
    if cinta:
        for (c, s) in (((0, -D - .02, .6), (2 * W, .06, .8)), ((0, D + .02, .6), (2 * W, .06, .8)), ((-W - .02, 0, .6), (.06, 2 * D, .8)), ((W + .02, 0, .6), (.06, 2 * D, .8))):
            m.box(c, s, cinta)
    if escalones:
        m.box((0, -D - 1.2, 0.2), (10, 2.4, 0.4), lado, mats={'top': top}, col=True)
        m.box((0, -D - 0.5, 0.4), (10, 1.0, 0.8), lado, mats={'top': top}, col=True)
    m.puntos['origen'] = (0, 0, 0)

def poste(m, x, y, mat, z1=ZE, w=1.0, base=None):
    m.viga((x, y, ZF), (x, y, z1), w, mat)
    if base: m.box((x, y, ZF + .3), (w + .5, w + .5, .6), base)
    m.col.append({'c': [x, y, (ZF + z1) / 2], 's': [w, w, z1 - ZF], 'rz': 0})

def mostrador(m, mat_top, mat_frente, mat_lado, y=-8.0, ancho=20.0, alto=3.6):
    m.box((0, y, ZF + alto / 2), (ancho, 2.8, alto), mat_lado, mats={'top': mat_top, 'front': mat_frente}, col=True)
    m.puntos['vendedor'] = (0, y + 4.8, ZF); m.puntos['prompt'] = (0, y - 2.0, ZF + alto + 1.0); m.puntos['mostrador'] = (0, y, ZF + alto)

def letrero(m, nombre, cx, cy, cz, ancho, alto, fondo, marco, rot=0.0):
    m.box((cx, cy, cz), (ancho + .8, .5, alto + .8), marco, rot=(0, 0, rot))
    m.box((cx, cy - .27, cz), (ancho, .1, alto), fondo, rot=(0, 0, rot))
    m.puntos['tabla'] = {'c': (cx, cy - .35, cz), 'w': ancho, 'h': alto}

def fleco(m, x0, x1, y, z, mat, mat2, alt=1.6, paso=1.05, seed=1):
    r = random.Random(seed); n = int((x1 - x0) / paso)
    for i in range(n + 1):
        x = x0 + i * paso; L = alt * r.uniform(.6, 1.2)
        m.box((x, y, z - L / 2), (paso * .8, .25, L), mat if i % 2 else mat2)

def estante(m, cx, cy, ancho, niveles, ysz=1.6, z0=ZF + 2.0, sep=2.8, mat='madera', poste_mat='madera_osc'):
    for i in range(niveles): m.box((cx, cy, z0 + i * sep), (ancho, ysz, .35), mat)
    for sx in (-ancho / 2 + .2, ancho / 2 - .2): m.box((cx + sx, cy, z0 + (niveles - 1) * sep / 2), (.4, ysz, (niveles - 1) * sep + .35), poste_mat)

def olla(m, c, r, h, mat='barro', mat2='barro_osc', n=8):
    m.cil((c[0], c[1], c[2]), r * .6, h * .25, n, mat, r2=r)
    m.cil((c[0], c[1], c[2] + h * .25), r, h * .45, n, mat, r2=r * .95, tapa=False)
    m.cil((c[0], c[1], c[2] + h * .7), r * .95, h * .3, n, mat, r2=r * .55, tapa=False)
    m.cil((c[0], c[1], c[2] + h * .95), r * .6, h * .1, n, mat2, r2=r * .6, abierto=True)

def rollo(m, c, largo, r, mat='amate', ext='rojo', eje='x'):
    rot = (0, math.pi / 2, 0) if eje == 'x' else (-math.pi / 2, 0, 0)
    off = Vector((-largo / 2, 0, 0)) if eje == 'x' else Vector((0, -largo / 2, 0))
    m.cil(Vector(c) + off, r, largo, 8, mat, rot=rot)
    m.cil(Vector(c) + off * 1.0, r * 1.05, .25, 8, ext, rot=rot)
    m.cil(Vector(c) - off - (Vector((.25, 0, 0)) if eje == 'x' else Vector((0, .25, 0))), r * 1.05, .25, 8, ext, rot=rot)

def vela(m, c, h=1.2, r=.22):
    m.cil(c, r, h, 6, 'crema'); m.cil((c[0], c[1], c[2] + h), .12, .45, 5, 'amarillo', r2=.01)

# ============================================================================ CÓDICES
def codices(m):
    tarima(m, 'petate', 'piedra_bloque', cinta='greca')
    for x in (-W + 1, W - 1):
        for y in (-D + 1.2, D - 1.2): poste(m, x, y, 'madera_osc', base='piedra_osc')
    # techo de dos aguas (cumbrera sobre X) de paja con friso de amate
    for (a, b, c_, d_) in (((-W - 2, -D - 3, 14.4), (W + 2, -D - 3, 14.4), (W + 2, 0, 21.4), (-W - 2, 0, 21.4)),
                           ((W + 2, D + 3, 14.4), (-W - 2, D + 3, 14.4), (-W - 2, 0, 21.4), (W + 2, 0, 21.4))):
        m.losa(a, b, c_, d_, .7, 'paja_hebra', 'paja_osc', 'madera_osc')
    for x in (-W - 2, W + 2):  # frontones triangulares
        m.tri_prisma((x, -D - 3, 14.4), (x, 0, 21.4), (x, D + 3, 14.4), (0.3 if x < 0 else -0.3, 0, 0), 'madera')
    m.viga((-W - 2, 0, 21.2), (W + 2, 0, 21.2), .9, 'rojo_osc')
    fleco(m, -W - 1.5, W + 1.5, -D - 3, 14.5, 'paja', 'paja_osc', alt=1.7, seed=3)
    fleco(m, -W - 1.5, W + 1.5, D + 3, 14.5, 'paja', 'paja_osc', alt=1.7, seed=5)
    # friso pintado con greca bajo el alero frontal
    m.box((0, -D + .3, 13.0), (2 * W, .5, 2.3), 'rojo_osc', mats={'front': 'greca'})
    # cenefa de glifos grande sobre el techo (cresta) con tres discos
    for i, x in enumerate((-8, 0, 8)):
        zc = 21.6 + (3.4 if i == 1 else 2.4)
        m.cil((x * 1.5, -.3, zc), 2.5 if i == 1 else 1.9, .5, 14, 'amate_g%d' % (i + 1), rot=(math.pi / 2, 0, 0))
        m.cil((x * 1.5, .1, zc), 2.8 if i == 1 else 2.15, .3, 14, 'rojo_osc', rot=(math.pi / 2, 0, 0))
        m.viga((x * 1.5, 0, 21.3), (x * 1.5, 0, zc - 1.5), .5, 'rojo_osc')
    # letrero colgado del alero
    letrero(m, 'CODICES', 0, -D - .4, 11.0, 17.0, 3.2, 'amate', 'rojo_osc')
    for x in (-7, 7): m.viga((x, -D - .4, 12.6), (x, -D - .4, 14.5), .22, 'cobre')
    # muro del fondo de carrizo con hojas de amate pintadas
    m.box((0, D - .3, ZF + 6.4), (2 * W - 2.2, .7, 12.8), 'carrizo', col=True)
    for i in range(7):
        x = -14.3 + i * 4.75
        m.box((x, D - .85, ZF + 7.0), (3.9, .15, 5.4), 'amate_g%d' % (i % 3 + 1), rot=(0, 0, 0))
    m.viga((-W + 1.2, D - 1.0, ZF + 10.4), (W - 1.2, D - 1.0, ZF + 10.4), .4, 'madera_osc')
    # mostrador de madera con greca; sobre él, pilas de papel amate y tintas
    mostrador(m, 'madera_cl', 'greca', 'madera_osc', y=-7.5, ancho=21)
    for i, x in enumerate((-8.2, -5.4)):
        for k in range(3): m.box((x, -7.5, ZF + 3.6 + .18 + k * .34), (2.6, 2.0, .3), 'amate', rot=(0, 0, .05 * (k - 1)))
    for i, (x, c) in enumerate(((3.0, 'negro'), (4.2, 'rojo'), (5.4, 'tinta_azul'), (6.6, 'ocre'))):
        olla(m, (x, -7.8, ZF + 3.6), .55, .8, 'barro', c, 7)
    for k in range(3): rollo(m, (-1.5, -7.2, ZF + 3.6 + .38 + k * .72), 4.2, .38, 'amate', 'rojo')
    # códice gigante sobre atril (esquina derecha frontal): páginas pintadas en V, tapas rojas
    cx, cy = 11.6, -11.8
    m.cil((cx, cy, ZF), .9, 2.8, 8, 'madera_osc', r2=.6); m.box((cx, cy, ZF + .3), (3.6, 3.6, .6), 'piedra_osc', col=True)
    m.viga((cx, cy, ZF + 2.8), (cx, cy, ZF + 3.6), 1.1, 'madera_osc')
    for sg, g in ((-1, 'amate_g1'), (1, 'amate_g2')):
        m.push(Matrix.Translation((cx + sg * 2.6, cy + .2, ZF + 6.4)) @ Euler((-0.42, 0, sg * -0.22)).to_matrix().to_4x4())
        m.box((0, 0, 0), (5.0, .35, 5.8), 'rojo_osc'); m.box((0, -.22, 0), (4.6, .1, 5.4), g)
        m.pop()
    m.box((cx, cy + .45, ZF + 6.3), (.6, .6, 5.9), 'rojo_osc', rot=(-0.42, 0, 0))
    m.col.append({'c': [cx, cy, ZF + 4], 's': [7, 3, 8], 'rz': 0})
    # estandartes de códice colgando de las esquinas frontales del techo
    for k, x in enumerate((-W - 1.2, W + 1.2)):
        m.box((x, -D - 2.9, 10.2), (2.8, .2, 8.2), 'rojo_osc'); m.box((x, -D - 3.05, 10.2), (2.3, .12, 7.7), 'amate_g%d' % (k * 2 + 1))
        m.viga((x - 1.4, -D - 2.9, 14.4), (x + 1.4, -D - 2.9, 14.4), .25, 'madera_osc')
    # tendedero de amate (izquierda): dos postes con un travesaño y hojas colgadas por ambos lados
    for yy in (-12.0, 9.0): m.viga((-14.7, yy, ZF), (-14.7, yy, 11.0), .55, 'madera_osc')
    m.viga((-14.7, -12.3, 10.8), (-14.7, 9.3, 10.8), .3, 'madera')
    for i in range(9):
        y = -10.6 + i * 2.3
        m.box((-14.7, y, 8.0), (.14, 1.9, 5.2), 'amate_g%d' % (i % 3 + 1), rot=(0, 0, 0))
    m.col.append({'c': [-14.7, -1.5, 6], 's': [.8, 22, 10], 'rz': 0})
    # biombo-códice (acordeón) contra el muro trasero a la derecha
    for i in range(8):
        x = 4.0 + i * 1.6
        m.push(Matrix.Translation((x, D - 2.4, ZF + 3.2)) @ Euler((0, 0, 0.55 if i % 2 else -0.55)).to_matrix().to_4x4())
        m.box((0, 0, 0), (1.9, .18, 6.2), 'amate_g%d' % (i % 3 + 1)); m.pop()
    # estante de rollos (izquierda del fondo)
    estante(m, -6.5, D - 2.4, 9.0, 3, z0=ZF + 1.2, sep=2.8)
    for lvl in range(3):
        for k in range(6): rollo(m, (-6.5 + (k - 2.5) * 1.35, D - 2.4, ZF + 1.2 + lvl * 2.8 + .5), 1.2, .45, 'amate' if k % 2 else 'crema', 'rojo', eje='y')
    # mesa del escriba (derecha, cerca) con taburete
    m.box((12.6, -1.5, ZF + 2.5), (5.0, 8.0, .5), 'madera_cl')
    for sx in (-2.2, 2.2):
        for sy in (-3.5, 3.5): m.viga((12.6 + sx, -1.5 + sy, ZF), (12.6 + sx, -1.5 + sy, ZF + 2.4), .45, 'madera_osc')
    m.box((12.6, -1.0, ZF + 2.9), (3.0, 4.0, .08), 'amate_g2')
    olla(m, (12.2, 2.0, ZF + 2.75), .45, .7, 'barro', 'negro', 6)
    m.cil((14.3, -4.0, ZF), .9, 1.6, 8, 'madera', r2=.8)
    m.puntos['fuego'] = [(-W + 1, -D + 1.2, 11.5), (W - 1, -D + 1.2, 11.5)]
    for x in (-W + 1, W - 1): m.cil((x, -D + 1.2, 11.6), .45, .5, 7, 'negro', r2=.6)

# ============================================================================ PLUMERÍA
def abanico(m, c, r, n=14, mats=('pluma_verde', 'pluma_turq', 'pluma_azul'), plano='y', largo=None):
    """Abanico de plumas en el plano XZ mirando -Y, con mango."""
    c = Vector(c); L = largo or r
    for i in range(n):
        a = math.radians(-80 + 160 * i / (n - 1)); d = Vector((math.sin(a), 0, math.cos(a)))
        m.pluma(c, d, L, L * .34, mats[i % len(mats)], curva=0, seg=3, lado=(0, 1, 0) if False else (math.cos(a), 0, -math.sin(a)))
    m.cil(c - Vector((0, 0, r * .55)), .12, r * .6, 6, 'madera_osc')
    m.cil(c + Vector((0, -.06, -.1)), r * .18, .12, 10, 'oro', rot=(math.pi / 2, 0, 0))

def penacho(m, c, esc=1.0, n=30):
    """Penacho de quetzal gigante, abanico de 3 anillos de plumas mirando -Y, con banda de oro y turquesa."""
    c = Vector(c)
    cfg = [(1.0, 'pluma_verde', n, 0.0), (0.78, 'pluma_turq', n - 6, -.18), (0.56, 'pluma_azul', n - 12, -.36), (0.36, 'pluma_roja', n - 18, -.54), (0.2, 'pluma_amar', 8, -.72)]
    for k, (f, mt, nn, yo) in enumerate(cfg):
        for i in range(nn):
            a = math.radians(-82 + 164 * i / (nn - 1)); L = 9.5 * esc * f * (1 - .18 * abs(math.sin(a)) ** 3)
            d = Vector((math.sin(a), 0, math.cos(a)))
            m.pluma(c + Vector((0, yo * .2 - .02 * k, 0)), d, L, 1.6 * esc * f + .5, mt, curva=0.0, seg=4, lado=(math.cos(a), 0, -math.sin(a)))
    # banda de la frente
    m.cil(c + Vector((0, .5, -.4 * esc)), 2.3 * esc, .6 * esc, 14, 'penacho_banda', r2=2.1 * esc)
    for k in (-1, 0, 1): m.esfera(c + Vector((k * 1.0 * esc, -.5, .0)), .36 * esc, 'turquesa', 6)

def macaw(m, c, giro=0.0):
    c = Vector(c)
    m.push(Matrix.Translation(c) @ Euler((0, 0, giro)).to_matrix().to_4x4())
    m.esfera((0, 0, .1), 1.05, 'rojo', 8, esc=(.85, 1.0, 1.35))
    m.esfera((0, -.35, 1.45), .62, 'rojo', 8)
    m.cil((0, -.75, 1.55), .30, .5, 6, 'blanco', r2=.12, rot=(math.pi / 2 + .5, 0, 0))
    m.esfera((.3, -.8, 1.7), .12, 'negro', 5); m.esfera((-.3, -.8, 1.7), .12, 'negro', 5)
    for sg in (-1, 1):
        m.pluma((sg * .75, .1, .7), (sg * .3, .2, -1), 2.8, 1.3, 'pluma_azul', seg=3, lado=(1, 0, 0))
        m.pluma((sg * .85, .0, 1.0), (sg * .4, .1, -1), 2.0, 1.1, 'pluma_amar', seg=3, lado=(1, 0, 0))
    for sg in (-1, 0, 1): m.pluma((sg * .2, .8, -.2), (sg * .12, .5, -1), 4.6, 1.0, 'pluma_roja', seg=4, lado=(1, 0, 0))
    m.pop()

def escudo(m, c, r, giro=0.0):
    c = Vector(c)
    m.cil(c, r, .35, 14, 'tejido', rot=(math.pi / 2, 0, 0)); m.cil(c + Vector((0, -.2, 0)), r * .55, .12, 12, 'rojo_osc', rot=(math.pi / 2, 0, 0))
    m.cil(c + Vector((0, -.3, 0)), r * .22, .12, 10, 'oro', rot=(math.pi / 2, 0, 0))
    for i in range(16):
        a = i / 16 * 2 * math.pi; d = Vector((math.sin(a), 0, math.cos(a)))
        m.pluma(c + d * r * .95, d, r * .75, r * .35, ('pluma_verde', 'pluma_roja', 'pluma_turq', 'pluma_amar')[i % 4], seg=2, lado=(math.cos(a), 0, -math.sin(a)))

def plumeria(m):
    tarima(m, 'madera_veta', 'madera_osc', cinta='rayas')
    for x in (-W + 1, W - 1):
        for y in (-D + 1.2, D - 1.2): poste(m, x, y, 'madera_osc', base='piedra_osc')
    # copete de plumas en cada poste
    for x in (-W + 1, W - 1):
        for y in (-D + 1.2, D - 1.2):
            for i in range(10):
                a = i / 10 * 2 * math.pi; d = Vector((math.cos(a) * .5, math.sin(a) * .5, 1.0)).normalized()
                m.pluma((x, y, ZE), d, 3.6, 1.0, ('pluma_verde', 'pluma_turq', 'pluma_roja', 'pluma_azul')[i % 4], curva=.9, seg=3, lado=(math.cos(a + 1.57), math.sin(a + 1.57), 0))
    # techo de cuatro aguas cubierto de plumas
    A = 14.4; Z1 = 22.0; ox, oy = W + 2.0, D + 3.0
    cumb = 6.0
    cuatro = ((-ox, -oy, A), (ox, -oy, A), (cumb, 0, Z1), (-cumb, 0, Z1))
    m.losa(*cuatro, .6, 'rojo_osc', 'rojo_osc')
    m.losa((ox, oy, A), (-ox, oy, A), (-cumb, 0, Z1), (cumb, 0, Z1), .6, 'rojo_osc', 'rojo_osc')
    m.poly([(-ox, -oy, A), (-cumb, 0, Z1), (-ox, oy, A)], 'rojo_osc', doble=True); m.poly([(ox, oy, A), (cumb, 0, Z1), (ox, -oy, A)], 'rojo_osc', doble=True)
    rows = [(0.34, 'pluma_verde'), (0.55, 'pluma_turq'), (0.76, 'pluma_azul'), (0.96, 'pluma_roja')]
    def plumas_losa(P0, P1, ancho_n, Pt0, Pt1, lado, mats):
        # P0..P1 = línea del alero; Pt0..Pt1 = línea de la cumbrera correspondiente
        for r_i, (t, mt) in enumerate(mats):
            n = ancho_n
            for i in range(n):
                u = (i + .5 + (.5 if r_i % 2 else 0)) / n
                if u > 1: continue
                bajo = P0.lerp(P1, u); alto = Pt0.lerp(Pt1, u); pos = bajo.lerp(alto, t); d = (bajo - alto).normalized()
                m.pluma(pos + Vector((0, 0, .12 + .06 * r_i)), d, 7.6, 3.1, mt, seg=3, lado=lado, curva=0.0)
    V = Vector
    plumas_losa(V((-ox, -oy, A)), V((ox, -oy, A)), 19, V((-cumb, 0, Z1)), V((cumb, 0, Z1)), (1, 0, 0), rows)
    plumas_losa(V((ox, oy, A)), V((-ox, oy, A)), 19, V((cumb, 0, Z1)), V((-cumb, 0, Z1)), (1, 0, 0), rows)
    plumas_losa(V((-ox, oy, A)), V((-ox, -oy, A)), 17, V((-cumb, 0, Z1)), V((-cumb, 0, Z1)), (0, 1, 0), rows)
    plumas_losa(V((ox, -oy, A)), V((ox, oy, A)), 17, V((cumb, 0, Z1)), V((cumb, 0, Z1)), (0, 1, 0), rows)
    letrero(m, 'PLUMERIA', 0, -D + .2, 9.6, 17.0, 3.2, 'mosaico_turq', 'oro')
    for x in (-7, 7): m.viga((x, -D + .2, 11.2), (x, -D + .2, 12.6), .22, 'oro_osc')
    # faldón: flecos largos de plumas colgando
    for i in range(26):
        x = -W - 1.2 + i * (2 * W + 2.4) / 25
        m.pluma((x, -oy + .1, A + .1), (0, -.06, -1), 2.6 + (i % 3) * .4, 1.5, ('pluma_roja', 'pluma_amar', 'pluma_turq')[i % 3], seg=3, lado=(1, 0, 0))
    # penacho gigante (pieza estrella) en atril, esquina izquierda frontal, mirando al frente
    px, py = -10.6, -11.6
    m.cil((px, py, ZF), 1.7, .8, 10, 'piedra_bloque', r2=1.4, col=True); m.cil((px, py, ZF + .8), .55, 3.4, 8, 'madera_osc', r2=.45)
    m.esfera((px, py, ZF + 4.4), .75, 'oro', 8)
    penacho(m, (px, py, ZF + 5.0), .78)
    m.col.append({'c': [px, py, ZF + 3], 's': [4, 4, 6], 'rz': 0})
    # segundo penacho chico, derecha
    px2 = 11.0
    m.cil((px2, py, ZF), 1.4, .6, 10, 'piedra_bloque', r2=1.2, col=True); m.cil((px2, py, ZF + .6), .45, 2.6, 8, 'madera_osc')
    penacho(m, (px2, py, ZF + 3.8), .5, n=24)
    # mostrador con tejido
    mostrador(m, 'madera_cl', 'tejido', 'madera_osc', y=-7.0, ancho=19)
    # abanicos y escudos sobre el mostrador / contra el muro trasero
    m.box((0, D - .3, ZF + 6.4), (2 * W - 2.2, .6, 12.8), 'tejido', col=True)
    for i in range(5):
        abanico(m, (-12.5 + i * 6.25, D - .9, ZF + 5.5 + (1.5 if i % 2 else 0)), 3.1, 12, mats=[('pluma_verde', 'pluma_turq', 'pluma_azul'), ('pluma_roja', 'pluma_amar', 'pluma_roja')][i % 2])
    for x in (-13, 13): escudo(m, (x, D - 1.0, ZF + 8.5), 2.2)
    # estante de abanicos redondos y cintas
    for i in range(4): abanico(m, (-4.5 + i * 3, -7.4, ZF + 3.6 + .6), 1.5, 9, mats=('pluma_amar', 'pluma_roja', 'pluma_turq'))
    # guacamaya en su percha (derecha-fondo)
    m.viga((11.5, 2.0, ZF), (11.5, 2.0, ZF + 6.2), .5, 'madera_osc'); m.viga((9.7, 2.0, ZF + 6.2), (13.3, 2.0, ZF + 6.2), .35, 'madera'); m.col.append({'c': [11.5, 2.0, ZF + 3], 's': [1, 1, 6], 'rz': 0})
    macaw(m, (11.5, 2.0, ZF + 6.9), giro=math.pi)
    # tendedero de plumas sueltas (izquierda-fondo)
    m.viga((-14.5, -2.0, ZF + 8.4), (-14.5, 11.0, ZF + 8.4), .3, 'madera')
    for yy in (-2.0, 11.0): m.viga((-14.5, yy, ZF), (-14.5, yy, ZF + 8.4), .5, 'madera_osc')
    for i in range(9): m.pluma((-14.5, -1.0 + i * 1.3, ZF + 8.2), (0, 0, -1), 3.8, 1.1, ('pluma_verde', 'pluma_azul', 'pluma_morada', 'pluma_roja')[i % 4], seg=3, lado=(1, 0, 0) if i % 2 else (0, 1, 0))
    m.puntos['fuego'] = []

# ============================================================================ JOYERÍA
def hueco(m, cx, cz, an, al, prof=1.6, y0=None):
    y0 = D - .6 if y0 is None else y0
    m.box((cx, y0 - .05, cz), (an, .2, al), 'negro')

def joyeria(m):
    tarima(m, 'piedra_bloque', 'piedra_osc_bloque', cinta='greca_oro')
    for x in (-W + 1.2, W - 1.2):
        for y in (-D + 1.4, D - 1.4):
            m.cil((x, y, ZF), 1.25, ZE - ZF, 12, 'piedra_bloque', r2=1.05, col=False)
            m.cil((x, y, ZF), 1.7, .7, 12, 'piedra_osc_bloque', r2=1.4)
            m.box((x, y, ZE - .3), (3.0, 3.0, .6), 'greca_oro', mats={'top': 'piedra_osc_bloque'})
            m.col.append({'c': [x, y, (ZF + ZE) / 2], 's': [2.6, 2.6, ZE - ZF], 'rz': 0})
    # techo plano rojo con cornisa de oro, y cresta escalonada con disco solar
    m.box((0, 0, 15.8), (2 * W + 4, 2 * D + 5, 1.6), 'rojo_osc', mats={'top': 'rojo', 'front': 'greca_oro', 'back': 'greca_oro', 'left': 'greca_oro', 'right': 'greca_oro'})
    for k, (a, b, h) in enumerate(((30, 24, 1.2), (22, 17, 1.2), (14, 11, 1.4))):
        m.box((0, 0, 16.6 + 1.2 * k + .6 + k * .0), (a, b, h), 'piedra_bloque', mats={'top': 'estuco_mota'})
    for k, (a, b) in enumerate(((30, 24), (22, 17), (14, 11))):
        m.box((0, 0, 16.6 + 1.2 * k + .25), (a + .15, b + .15, .35), 'mosaico_turq', mats={'top': 'oro_brillo'})
    m.cil((0, -4.0, 19.5), 3.2, .6, 16, 'oro_brillo', rot=(math.pi / 2, 0, 0)); m.cil((0, -3.6, 19.5), 2.2, .5, 16, 'oro_osc', rot=(math.pi / 2, 0, 0))
    for i in range(12):
        a = i / 12 * 2 * math.pi
        m.poly([(math.cos(a - .09) * 3.3, -4.45, 19.5 + math.sin(a - .09) * 3.3), (math.cos(a + .09) * 3.3, -4.45, 19.5 + math.sin(a + .09) * 3.3), (math.cos(a) * 4.7, -4.45, 19.5 + math.sin(a) * 4.7)], 'oro')
    for x in (-W - 1.5, W + 1.5): m.cil((x, -D - 2.0, 16.6), .7, 2.2, 8, 'piedra_bloque', r2=.5); m.esfera((x, -D - 2.0, 19.1), .7, 'jade', 6)
    # letrero de mosaico turquesa con marco de oro
    letrero(m, 'JOYERIA', 0, -D - 2.65, 13.4, 16.0, 3.0, 'mosaico_turq', 'oro')
    # muro trasero de piedra con 3 nichos de vitrina
    m.box((0, D - .4, ZF + 6.5), (2 * W - 3.6, .9, 13), 'piedra_bloque', col=True)
    for i, x in enumerate((-9.5, 0, 9.5)):
        m.box((x, D - 1.0, ZF + 6.5), (7.6, .3, 9.4), 'piedra_osc_bloque')
        m.box((x, D - 1.15, ZF + 6.5), (6.4, .3, 8.2), 'carbon')
        m.cil((x, D - 1.0, ZF + 9.8), 3.2, .3, 14, 'piedra_osc_bloque', rot=(math.pi / 2, 0, 0))
        m.cil((x, D - 1.15, ZF + 9.8), 2.7, .3, 14, 'carbon', rot=(math.pi / 2, 0, 0))
        m.box((x, D - 1.7, ZF + 4.1), (5.2, 1.6, .6), 'estuco')
    # joyas expuestas: máscara de jade (izq), disco de oro (centro), escudo turquesa (der)
    mx = -9.5
    m.box((mx, D - 2.3, ZF + 7.3), (3.6, .7, 4.4), 'jade_vetas'); m.box((mx, D - 2.3, ZF + 9.4), (3.0, .7, .9), 'jade_vetas')
    for sg in (-1, 1): m.box((mx + sg * .9, D - 2.0, ZF + 7.9), (.9, .2, .6), 'negro'); m.box((mx + sg * .9, D - 2.0, ZF + 7.9), (.45, .25, .3), 'oro')
    m.box((mx, D - 2.0, ZF + 6.5), (.7, .2, 1.1), 'negro'); m.box((mx, D - 2.0, ZF + 5.5), (1.8, .2, .35), 'negro')
    m.cil((0, D - 2.2, ZF + 7.3), 2.6, .5, 18, 'oro_brillo', rot=(math.pi / 2, 0, 0)); m.cil((0, D - 1.95, ZF + 7.3), 1.5, .4, 14, 'oro_osc', rot=(math.pi / 2, 0, 0)); m.cil((0, D - 1.75, ZF + 7.3), .7, .3, 10, 'turquesa', rot=(math.pi / 2, 0, 0))
    m.cil((9.5, D - 2.2, ZF + 7.2), 2.8, .5, 8, 'mosaico_turq', rot=(math.pi / 2, 0, 0)); m.cil((9.5, D - 1.9, ZF + 7.2), 1.4, .4, 8, 'oro', rot=(math.pi / 2, 0, 0))
    # mostrador de piedra con vitrinas (pedestales con collares y orejeras)
    mostrador(m, 'estuco', 'greca_oro', 'piedra_bloque', y=-7.5, ancho=21)
    def collar(c, col1, col2, r=1.4):
        for i in range(13):
            a = math.pi * 1.0 * i / 12; m.esfera((c[0] + r * math.cos(a), c[1], c[2] - r * .5 * math.sin(a) + r * .4), .22, col1 if i % 3 else col2, 5)
    for i, x in enumerate((-8.2, -4.0, 4.0, 8.2)):
        m.box((x, -7.5, ZF + 3.6 + .6), (2.4, 2.0, 1.2), 'piedra_osc_bloque', mats={'top': 'estuco'})
        collar((x, -7.5, ZF + 5.2), ('jade', 'turquesa', 'oro', 'turquesa')[i], 'oro')
        for sg in (-1, 1): m.cil((x + sg * .6, -7.9, ZF + 4.8), .35, .25, 8, 'oro_brillo', rot=(math.pi / 2, 0, 0))
    m.box((0, -7.5, ZF + 3.6 + .3), (4.4, 2.0, .6), 'rojo_osc', mats={'top': 'tejido'})
    m.esfera((-1.0, -7.5, ZF + 4.45), .45, 'jade', 6); m.esfera((0.0, -7.5, ZF + 4.45), .45, 'turquesa', 6); m.esfera((1.0, -7.5, ZF + 4.45), .45, 'oro', 6)
    # banco de lapidario (derecha): rueda de pulir con pedal, mesa con piedras en bruto
    bx = 12.2
    m.box((bx, 0, ZF + 2.4), (5.0, 9.0, .6), 'madera_cl', col=True)
    for sx in (-2.0, 2.0):
        for sy in (-4.0, 4.0): m.viga((bx + sx, sy, ZF), (bx + sx, sy, ZF + 2.4), .5, 'madera_osc')
    m.cil((bx, -2.0, ZF + 2.7 + 1.0), 1.9, .7, 16, 'piedra_osc_bloque', rot=(0, math.pi / 2, 0)); m.viga((bx - 1.4, -2.0, ZF + 3.7), (bx + 1.4, -2.0, ZF + 3.7), .3, 'madera_osc')
    m.box((bx, 1.5, ZF + 2.7 + .3), (2.8, 1.6, .6), 'madera_osc')
    r_ = random.Random(7)
    for k in range(6):
        m.esfera((bx - 1.4 + k * .6, 3.3 + r_.uniform(-.4, .4), ZF + 3.3 + .25), .3 + r_.random() * .15, ('jade', 'turquesa', 'negro', 'oro', 'jade', 'turquesa')[k], 5, esc=(1, 1.2, .8))
    m.box((bx + 1.6, -3.4, ZF + 1.0), (.5, 2.0, .3), 'madera')  # pedal
    # cofre del tesoro con oro (izquierda), con ruma de joyas
    cx = -12.6
    m.box((cx, -1.0, ZF + 1.1), (4.8, 3.2, 2.2), 'madera_osc', mats={'front': 'greca_oro'}, col=True)
    m.cil((cx - 2.4, -1.0, ZF + 2.2), 1.6, 4.8, 10, 'madera', rot=(0, math.pi / 2, 0), r2=1.6)
    m.box((cx, -1.0, ZF + 2.3), (4.9, .35, 1.0), 'oro_osc')
    for k in range(9): m.cil((cx - 1.5 + (k % 5) * .7, -1.1 + (k // 5) * .5, ZF + 2.4 + (k % 3) * .22), .42, .14, 10, 'oro_brillo', rot=(0.3 + k * .1, 0.2, 0))
    for k in range(6): m.esfera((cx + 1.8 - (k % 3) * .5, -1.6 + (k // 3) * .6, ZF + 3.1), .24, ('jade', 'turquesa')[k % 2], 5)
    # braseros de piedra en las esquinas frontales (fuego por código)
    for x in (-W + 3.8, W - 3.8):
        m.cil((x, -D + 3.0, ZF), .5, 2.6, 8, 'piedra_bloque'); m.cil((x, -D + 3.0, ZF + 2.4), 1.0, 1.0, 10, 'piedra_osc_bloque', r2=1.5, abierto=True); m.cil((x, -D + 3.0, ZF + 2.9), 1.1, .15, 10, 'carbon')
    m.puntos['fuego'] = [(-W + 3.8, -D + 3.0, ZF + 3.3), (W - 3.8, -D + 3.0, ZF + 3.3)]

# ============================================================================ COPAL Y OFRENDAS
def flor(m, c, r=.55, mat='naranja', centro=False):
    mat = {'flor_naranja': 'naranja', 'flor_amarilla': 'amarillo'}.get(mat, mat)
    m.esfera(c, r, mat, 6, esc=(1, 1, .8))
    if centro: m.esfera((c[0], c[1], c[2] + r * .55), r * .45, 'naranja_osc' if mat == 'amarillo' else 'amarillo', 5)

def flor_plana(m, c, nrm, r, mat, giro=0.0):
    """Flor plana (octágono con textura de cempasúchil) apoyada en el techo; nrm = normal del techo."""
    nrm = Vector(nrm).normalized(); a = nrm.orthogonal().normalized(); b = nrm.cross(a)
    pts, uv = [], []
    for i in range(8):
        t = giro + i * math.pi / 4; pts.append(Vector(c) + (a * math.cos(t) + b * math.sin(t)) * r); uv.append((.5 + .5 * math.cos(i * math.pi / 4), .5 + .5 * math.sin(i * math.pi / 4)))
    m.poly(pts, mat, uv)

def guirnalda(m, a, b, n, r=.5, caida=0.0, mats=('flor_naranja', 'flor_amarilla')):
    a, b = Vector(a), Vector(b)
    for i in range(n + 1):
        t = i / n; p = a.lerp(b, t) - Vector((0, 0, caida * 4 * t * (1 - t)))
        flor(m, p, r, mats[i % 2])

def braseros(m, c, r=1.8, h=3.0):
    m.cil((c[0], c[1], c[2]), .55, h * .55, 8, 'piedra_osc_bloque', r2=.5)
    for k in range(3):
        a = k * 2.094; m.viga((c[0], c[1], c[2] + h * .5), (c[0] + math.cos(a) * r * .9, c[1] + math.sin(a) * r * .9, c[2]), .35, 'madera_osc')
    m.cil((c[0], c[1], c[2] + h * .55), r * .6, h * .45, 12, 'barro', r2=r, abierto=True)
    m.cil((c[0], c[1], c[2] + h), r * .95, .12, 12, 'carbon')
    for k in range(6): m.esfera((c[0] + math.cos(k) * r * .45, c[1] + math.sin(k) * r * .45, c[2] + h + .1), .25, 'brasa', 5)

def cesto(m, c, r, h, mat='paja_osc', bolas=True, col='crema'):
    m.cil(c, r * .8, h, 10, 'carrizo', r2=r, abierto=True)
    if bolas:
        rr = random.Random(int(c[0] * 10))
        for k in range(10): m.esfera((c[0] + rr.uniform(-r * .6, r * .6), c[1] + rr.uniform(-r * .6, r * .6), c[2] + h + rr.uniform(0, .35)), .32, col, 5)

def copal(m):
    tarima(m, 'petate', 'madera_osc', cinta='rayas_ocre')
    for x in (-W + 1, W - 1):
        for y in (-D + 1.2, D - 1.2): poste(m, x, y, 'madera_osc', base='piedra_osc')
    # techo de dos aguas (cumbrera sobre X) cubierto de cempasúchil
    for (a, b, c_, d_) in (((-W - 2, -D - 3, 14.4), (W + 2, -D - 3, 14.4), (W + 2, 0, 21.0), (-W - 2, 0, 21.0)),
                           ((W + 2, D + 3, 14.4), (-W - 2, D + 3, 14.4), (-W - 2, 0, 21.0), (W + 2, 0, 21.0))):
        m.losa(a, b, c_, d_, .6, 'naranja_osc', 'naranja_osc', 'madera_osc')
    for x in (-W - 2, W + 2): m.tri_prisma((x, -D - 3, 14.4), (x, 0, 21.0), (x, D + 3, 14.4), (0.3 if x < 0 else -0.3, 0, 0), 'naranja_osc')
    r_ = random.Random(11)
    for sg in (-1, 1):
        nrm = (0, sg * 6.6, 19.0)
        for row in range(7):
            t = (row + .5) / 7; yy = sg * (D + 3) * (1 - t); zz = 14.4 + 6.6 * t
            nx = 14
            for i in range(nx):
                x = -W - 1.2 + i * (2 * W + 2.4) / (nx - 1) + (1.2 if row % 2 else 0)
                flor_plana(m, (x, yy, zz + .12 + .02 * ((i + row) % 2)), nrm, 1.45, ('flor_naranja', 'flor_amarilla')[(i + row) % 2], giro=r_.random())
    m.viga((-W - 2, 0, 21.0), (W + 2, 0, 21.0), .8, 'madera_osc')
    # guirnaldas colgando del alero frontal
    for i in range(9):
        x = -15.5 + i * 3.9
        if abs(x) < 8.5: continue
        for k in range(5): flor(m, (x, -D - 3.1, 14.1 - k * .85), .48, ('flor_naranja', 'flor_amarilla')[(i + k) % 2])
    letrero(m, 'COPAL', 0, -D - .6, 12.2, 15.0, 3.0, 'amate', 'naranja_osc')
    # arco de cempasúchil a la entrada (sobre los escalones)
    for sx in (-6.0, 6.0):
        m.viga((sx, -D - 2.5, 0), (sx, -D - 2.5, 7.6), .6, 'madera_osc')
        for k in range(8): flor(m, (sx, -D - 2.5, .8 + k * .95), .5, ('flor_naranja', 'flor_amarilla')[k % 2])
    for i in range(17):
        a = math.pi * i / 16; flor(m, (-6.0 * math.cos(a), -D - 2.5, 7.6 + 4.0 * math.sin(a)), .78 if i % 2 else .6, ('flor_naranja', 'flor_amarilla')[i % 2], centro=True)
        m.esfera((-6.0 * math.cos(a), -D - 2.5, 7.6 + 4.0 * math.sin(a) - .5), .4, 'verde', 5)
    # mostrador con cestos de copal, sahumadores y manojos de incienso
    mostrador(m, 'madera_cl', 'rayas_ocre', 'madera_osc', y=-7.5, ancho=21)
    for i, x in enumerate((-8.3, -4.1, 4.1, 8.3)): cesto(m, (x, -7.5, ZF + 3.6), 1.4, 1.1)
    for k in range(5): m.cil((-1.6 + k * .8, -7.4, ZF + 3.6), .12, 2.2, 5, 'madera', r2=.08, rot=(0.0, .05 * (k - 2), 0)) if False else None
    for k in range(5): m.viga((-1.6 + k * .8, -7.4, ZF + 3.6), (-1.6 + k * .8 + (k - 2) * .15, -7.4, ZF + 3.6 + 2.4), .14, 'madera' if k % 2 else 'cafe_ave')
    for k in (-1, 1): m.cil((1.2 * k, -6.6, ZF + 3.6), .55, .45, 8, 'barro_osc', r2=.8, abierto=True)
    # braseros grandes en el frente (humo por código)
    for sx in (-11.2, 11.2): braseros(m, (sx, -D + 2.2, ZF), 1.9, 3.4)
    m.puntos['humo'] = [(-11.2, -D + 2.2, ZF + 3.6), (11.2, -D + 2.2, ZF + 3.6), (-2.0, 3.5, ZF + 2.6), (2.0, 3.5, ZF + 2.6)]
    m.col.append({'c': [-11.2, -D + 2.2, ZF + 1.7], 's': [3.8, 3.8, 3.4], 'rz': 0}); m.col.append({'c': [11.2, -D + 2.2, ZF + 1.7], 's': [3.8, 3.8, 3.4], 'rz': 0})
    # altar escalonado al fondo con pintura de dios, velas, frutas y petates
    m.box((0, D - .35, ZF + 6.2), (2 * W - 3.2, .7, 12.4), 'madera', mats={'front': 'carrizo'}, col=True)
    m.box((0, D - 1.0, ZF + 7.8), (8.2, .3, 9.2), 'rojo_osc'); m.box((0, D - 1.2, ZF + 7.8), (7.4, .2, 8.4), 'amate_g3')
    for (an, pr, h, z) in ((14.0, 5.0, 1.2, 0), (11.0, 4.0, 1.2, 1.2), (8.0, 3.0, 1.2, 2.4)):
        m.box((0, D - 2.0 - (5.0 - pr) * .1 - pr / 2 + 1.2, ZF + z + h / 2), (an, pr, h), 'estuco_osc', mats={'top': 'petate', 'front': 'greca'}, col=(z == 0))
    for x in (-5.4, -3.2, 3.2, 5.4): vela(m, (x, D - 4.8, ZF + 1.2), 1.4); 
    for x in (-3.3, 3.3): vela(m, (x, D - 4.9, ZF + 2.4), 1.6)
    olla(m, (-1.2, D - 5.0, ZF + 2.4), .7, 1.2, 'barro', 'barro_osc'); olla(m, (1.2, D - 5.0, ZF + 2.4), .7, 1.2, 'barro', 'barro_osc')
    for k, (x, c) in enumerate(((-5.0, 'rojo'), (-3.7, 'naranja'), (-2.7, 'verde'), (4.0, 'amarillo'), (5.2, 'naranja'), (6.2, 'rojo'))): m.esfera((x, D - 3.2, ZF + 1.55), .42, c, 6)
    for x in (-6.2, 6.2): m.cil((x, D - 4.6, ZF + 1.2), .5, 1.0, 8, 'blanco', r2=.7)
    for x in (-3, 0, 3): flor(m, (x, D - 3.4, ZF + 2.8 - .1), .45, 'flor_amarilla')
    # canastas con bolsas de copal y flores sueltas en el piso, petates en las esquinas
    for (x, y, rz) in ((-11.0, 4.0, .2), (11.0, 3.0, -.2)): m.box((x, y, ZF + .06), (6.0, 4.2, .12), 'petate', rot=(0, 0, rz))
    cesto(m, (-13.0, 9.0, ZF), 1.6, 1.8, col='naranja'); cesto(m, (13.2, 9.5, ZF), 1.5, 1.6, col='amarillo')
    for k in range(32): m.cil((r_.uniform(-14, 14), r_.uniform(-14, 7), ZF + .04), .35, .04, 6, ('naranja', 'amarillo')[k % 2])
    # tendedero de ramilletes (derecha)
    m.col.extend([])
    m.puntos['fuego'] = []

def todo():
    return [('Codices', codices), ('Plumeria', plumeria), ('Joyeria', joyeria), ('Copal', copal)]
