# Piedra del Sol: mapa de alturas y de zonas (para pintura) dibujado a mano con primitivas, 2048 px.
# Estructura segun la piedra real (Museo Nacional de Antropologia): Tonatiuh al centro, Nahui Ollin con los 4 soles,
# anillo de los 20 dias, quincunces, 8 rayos grandes y 8 chicos, plumas, 2 xiuhcoatl con la fecha 13 Acatl arriba.
import math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
import os
N = int(os.environ.get('N', 4096)); K = N/2048; C = N/2; R = 1000.0*K
H = np.zeros((N, N), np.float32)        # altura 0..1
Z = np.zeros((N, N), np.uint8)          # zona para pintura
def P(r, a):            # r en fraccion de R, a en grados (0 = arriba, sentido horario)
    t = math.radians(a); return (C + r*R*math.sin(t), C - r*R*math.cos(t))
def capa(fn, h, z=None, modo='set', suave=1.2):
    global H
    im = Image.new('L', (N, N), 0); d = ImageDraw.Draw(im); fn(d)
    bb = im.getbbox()
    if not bb: return
    mg = int(4*suave*K) + 2
    x0, y0, x1, y1 = max(0, bb[0] - mg), max(0, bb[1] - mg), min(N, bb[2] + mg), min(N, bb[3] + mg)
    cr = im.crop((x0, y0, x1, y1))
    if suave: cr = cr.filter(ImageFilter.GaussianBlur(suave*K))
    m = np.asarray(cr, np.float32)/255.0
    h_ = H[y0:y1, x0:x1]
    if modo == 'set': h_[:] = h_*(1 - m) + h*m
    elif modo == 'add': h_[:] = h_ + h*m
    elif modo == 'max': h_[:] = np.maximum(h_, h*m + h_*(1 - m))
    elif modo == 'min': h_[:] = np.minimum(h_, h*m + h_*(1 - m))
    if z is not None: Z[y0:y1, x0:x1][m > 0.5] = z
def mascara(fn, suave=0):
    im = Image.new('L', (N, N), 0); d = ImageDraw.Draw(im); fn(d)
    if suave: im = im.filter(ImageFilter.GaussianBlur(suave*K))
    return np.asarray(im, np.float32)/255.0
def circ(r):
    return lambda d: d.ellipse([C - r*R, C - r*R, C + r*R, C + r*R], fill=255)
def anillo(r0, r1):
    def f(d):
        d.ellipse([C - r1*R, C - r1*R, C + r1*R, C + r1*R], fill=255)
        d.ellipse([C - r0*R, C - r0*R, C + r0*R, C + r0*R], fill=0)
    return f
def linea_circ(r, w):
    return lambda d: d.ellipse([C - r*R, C - r*R, C + r*R, C + r*R], outline=255, width=int(w*K))
def poly(pts): return lambda d: d.polygon([tuple(p) for p in pts], fill=255)
def sector(r0, r1, a0, a1, n=24):
    pts = [P(r1, a0 + (a1 - a0)*i/n) for i in range(n + 1)] + [P(r0, a1 - (a1 - a0)*i/n) for i in range(n + 1)]
    return poly(pts)
# --- glifos en una caja local: centro (r, a), tamano s (fraccion de R), "arriba" del glifo hacia afuera (radial)
class Caja:
    def __init__(s, r, a, tam, giro=0.0):
        s.cx, s.cy = P(r, a); s.t = tam*R; s.ang = math.radians(a + giro)
    def q(s, u, v):     # u derecha, v arriba (en -0.5..0.5)
        x, y = u*s.t, -v*s.t
        c, sn = math.cos(s.ang), math.sin(s.ang)
        return (s.cx + x*c - y*sn, s.cy + x*sn + y*c)
    def pol(s, pts): return poly([s.q(u, v) for u, v in pts])
    def elip(s, u, v, ru, rv, n=28):
        return s.pol([(u + ru*math.cos(2*math.pi*i/n), v + rv*math.sin(2*math.pi*i/n)) for i in range(n)])
    def rect(s, u0, v0, u1, v1): return s.pol([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    def barra(s, pts, w):     # linea gruesa por puntos
        def f(d):
            q = [s.q(u, v) for u, v in pts]; d.line(q, fill=255, width=max(1, int(w*s.t)), joint='curve')
            for p in (q[0], q[-1]):
                rr = w*s.t/2; d.ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=255)
        return f
ALTO, MEDIO, BAJO, FONDO = 0.78, 0.62, 0.45, 0.30
def G(k, h=ALTO, z=6, modo='max'): capa(k, h, z, modo)
def hueco(k, h=BAJO, z=None): capa(k, h, z, 'min')
# ===================== glifos de los 20 dias =====================
def g_cipactli(b):
    G(b.pol([(-0.42, -0.05), (0.38, 0.12), (0.42, 0.0), (0.38, -0.12), (-0.42, -0.3)]))
    for i in range(5): G(b.pol([(-0.25 + i*0.13, -0.12), (-0.19 + i*0.13, -0.12), (-0.22 + i*0.13, -0.22)]))
    G(b.elip(0.15, 0.25, 0.12, 0.12)); hueco(b.elip(0.15, 0.25, 0.05, 0.05))
def g_ehecatl(b):
    G(b.elip(0.08, 0.05, 0.3, 0.32)); G(b.pol([(-0.18, 0.0), (-0.45, -0.05), (-0.45, -0.18), (-0.15, -0.18)]))
    hueco(b.elip(0.0, 0.12, 0.07, 0.07)); G(b.rect(-0.1, 0.33, 0.3, 0.42))
def g_calli(b):
    G(b.rect(-0.32, -0.38, 0.32, 0.1)); G(b.pol([(-0.4, 0.1), (0.4, 0.1), (0.25, 0.38), (-0.25, 0.38)]))
    hueco(b.rect(-0.1, -0.38, 0.1, -0.05))
def g_cuetzpalin(b):
    G(b.elip(0.0, 0.0, 0.32, 0.12)); G(b.elip(0.33, 0.05, 0.1, 0.08))
    for u in (-0.15, 0.15):
        G(b.barra([(u, 0.05), (u - 0.05, 0.28)], 0.07)); G(b.barra([(u, -0.05), (u - 0.05, -0.28)], 0.07))
    G(b.barra([(-0.3, 0.0), (-0.42, 0.15), (-0.35, 0.28)], 0.06))
def g_coatl(b):
    G(b.barra([(-0.35, -0.3), (-0.05, -0.15), (-0.2, 0.1), (0.1, 0.25), (0.3, 0.15)], 0.13))
    G(b.elip(0.32, 0.2, 0.12, 0.1)); G(b.pol([(0.4, 0.15), (0.5, 0.1), (0.42, 0.08)]))
def g_miquiztli(b):
    G(b.elip(0.0, 0.08, 0.3, 0.3)); G(b.rect(-0.18, -0.35, 0.18, -0.12))
    hueco(b.elip(-0.1, 0.1, 0.08, 0.09)); hueco(b.elip(0.12, 0.1, 0.08, 0.09))
    for i in range(4): hueco(b.rect(-0.14 + i*0.08, -0.3, -0.12 + i*0.08, -0.15))
def g_mazatl(b):
    G(b.pol([(-0.25, -0.35), (0.15, -0.35), (0.35, -0.05), (0.1, 0.1), (-0.25, 0.05)]))
    G(b.barra([(-0.1, 0.05), (-0.2, 0.35), (-0.35, 0.42)], 0.06)); G(b.barra([(0.05, 0.08), (0.1, 0.38), (0.25, 0.44)], 0.06))
    G(b.barra([(-0.18, 0.28), (-0.05, 0.4)], 0.05)); hueco(b.elip(-0.02, -0.08, 0.06, 0.06))
def g_tochtli(b):
    G(b.elip(0.05, -0.12, 0.28, 0.22)); G(b.elip(-0.1, 0.25, 0.07, 0.2)); G(b.elip(0.08, 0.27, 0.07, 0.2))
    hueco(b.elip(0.1, -0.08, 0.05, 0.05)); G(b.elip(0.3, -0.2, 0.06, 0.05))
def g_atl(b):
    G(b.barra([(-0.4, -0.1), (-0.15, 0.05), (0.1, -0.1), (0.38, 0.05)], 0.16))
    for u, v in ((-0.3, -0.32), (0.0, -0.34), (0.28, -0.3), (-0.15, 0.3), (0.15, 0.32)): G(b.elip(u, v, 0.07, 0.07))
def g_itzcuintli(b):
    G(b.pol([(-0.3, -0.3), (0.2, -0.3), (0.42, -0.1), (0.35, 0.05), (0.0, 0.12), (-0.3, 0.0)]))
    G(b.pol([(-0.15, 0.08), (-0.05, 0.4), (0.08, 0.1)])); hueco(b.elip(0.08, -0.05, 0.05, 0.05))
def g_ozomatli(b):
    G(b.elip(0.0, 0.0, 0.3, 0.3)); G(b.elip(-0.3, 0.05, 0.1, 0.12))
    hueco(b.elip(0.08, 0.06, 0.06, 0.06)); hueco(b.rect(0.0, -0.18, 0.2, -0.12))
    G(b.barra([(0.1, 0.3), (0.25, 0.42), (0.38, 0.32)], 0.06))
def g_malinalli(b):
    G(b.elip(0.0, -0.18, 0.26, 0.18)); hueco(b.elip(-0.08, -0.15, 0.06, 0.06))
    for u in (-0.15, 0.0, 0.15): G(b.barra([(u, -0.02), (u*1.6, 0.42)], 0.06))
def g_acatl(b):
    for u in (-0.15, 0.0, 0.15): G(b.rect(u - 0.05, -0.4, u + 0.05, 0.25))
    G(b.rect(-0.25, -0.05, 0.25, 0.05)); G(b.pol([(-0.25, 0.25), (0.25, 0.25), (0.0, 0.45)]))
def g_ocelotl(b):
    G(b.elip(0.0, -0.05, 0.32, 0.3)); G(b.elip(-0.22, 0.25, 0.09, 0.08)); G(b.elip(0.22, 0.25, 0.09, 0.08))
    for u, v in ((-0.12, 0.08), (0.12, 0.08), (0.0, -0.08), (-0.18, -0.18), (0.18, -0.18)): hueco(b.elip(u, v, 0.045, 0.045))
    hueco(b.rect(-0.12, -0.3, 0.12, -0.25))
def g_cuauhtli(b):
    G(b.elip(-0.08, 0.02, 0.28, 0.28)); G(b.pol([(0.12, 0.12), (0.45, 0.05), (0.4, -0.2), (0.3, -0.05), (0.12, -0.08)]))
    hueco(b.elip(0.0, 0.1, 0.06, 0.06)); G(b.rect(-0.35, 0.28, 0.05, 0.38))
def g_cozcacuauhtli(b):
    G(b.elip(-0.08, 0.0, 0.26, 0.26)); G(b.pol([(0.12, 0.08), (0.42, 0.0), (0.38, -0.2), (0.12, -0.1)]))
    hueco(b.elip(-0.02, 0.06, 0.06, 0.06))
    for i in range(3): G(b.rect(-0.35, 0.22 + i*0.07, 0.1, 0.25 + i*0.07), h=MEDIO + 0.1)
def g_ollin(b):
    G(b.pol([(-0.4, 0.35), (-0.25, 0.4), (0.4, -0.35), (0.25, -0.4)]))
    G(b.pol([(0.4, 0.35), (0.25, 0.4), (-0.4, -0.35), (-0.25, -0.4)]))
    G(b.elip(0.0, 0.0, 0.14, 0.14)); hueco(b.elip(0.0, 0.0, 0.06, 0.06))
def g_tecpatl(b):
    G(b.pol([(0.0, 0.44), (0.2, 0.2), (0.22, -0.15), (0.0, -0.44), (-0.22, -0.15), (-0.2, 0.2)]))
    hueco(b.elip(-0.06, 0.06, 0.05, 0.05)); hueco(b.rect(-0.12, -0.12, 0.12, -0.08))
def g_quiahuitl(b):
    for u in (-0.15, 0.15): G(b.elip(u, 0.12, 0.13, 0.13)); hueco(b.elip(u, 0.12, 0.06, 0.06))
    G(b.rect(-0.3, -0.12, 0.3, -0.04))
    for u in (-0.15, 0.0, 0.15): G(b.pol([(u - 0.05, -0.12), (u + 0.05, -0.12), (u, -0.35)]))
def g_xochitl(b):
    for k in range(4):
        a = k*math.pi/2; G(b.elip(0.2*math.cos(a), 0.2*math.sin(a), 0.14, 0.14))
    G(b.elip(0.0, 0.0, 0.14, 0.14), h=ALTO + 0.06); hueco(b.elip(0.0, 0.0, 0.05, 0.05))
DIAS = [g_cipactli, g_ehecatl, g_calli, g_cuetzpalin, g_coatl, g_miquiztli, g_mazatl, g_tochtli, g_atl, g_itzcuintli,
        g_ozomatli, g_malinalli, g_acatl, g_ocelotl, g_cuauhtli, g_cozcacuauhtli, g_ollin, g_tecpatl, g_quiahuitl, g_xochitl]
# ===================== composicion =====================
capa(circ(1.0), MEDIO, 2, 'set', 0.8)
capa(anillo(0.975, 1.0), MEDIO + 0.06, 2)
capa(anillo(0.66, 0.975), FONDO, 1)
for k in range(180):
    G(Caja(0.9875, k*2 + 1, 0.012).elip(0, 0, 0.5, 0.5), h=MEDIO + 0.14, z=2)
# --- fecha 13 Acatl arriba, entre las colas
b = Caja(0.885, 0, 0.17)
G(b.rect(-0.5, -0.5, 0.5, 0.5), h=MEDIO + 0.08, z=11); hueco(b.rect(-0.42, -0.42, 0.42, 0.42), h=FONDO)
b2 = Caja(0.9, 0, 0.11); g_acatl(b2)
for i in range(13):
    u = -0.36 + 0.72*(i % 7)/6 if i < 7 else -0.3 + 0.6*(i - 7)/5; v = -0.33 if i < 7 else -0.24
    G(Caja(0.885, 0, 0.17).elip(u, v, 0.03, 0.03), z=11)
# --- dos xiuhcoatl (serpientes de fuego) con cuerpo en placas, llamas, nudos, cola con cascabel y cabezas abajo
def arco(r, a0, a1, w, n=40):       # linea curva en coordenadas polares
    return lambda d: d.line([P(r, a0 + (a1 - a0)*i/n) for i in range(n + 1)], fill=255, width=max(1, int(w*K)), joint='curve')
for s in (1, -1):
    def S(a): return s*a
    a0, a1 = 13.5, 141.0
    nseg = 14; paso = (a1 - a0)/nseg
    capa(sector(0.712, 0.918, min(S(a0), S(a1)), max(S(a0), S(a1)), 80), ALTO - 0.08, 5, 'set')
    capa(arco(0.722, S(a0), S(a1), 9), ALTO, 5, 'max'); capa(arco(0.908, S(a0), S(a1), 9), ALTO, 5, 'max')
    for i in range(nseg):
        aa = a0 + i*paso; am = S(aa + paso/2)
        capa(sector(0.725, 0.905, min(S(aa) - 0.35, S(aa) + 0.35), max(S(aa) - 0.35, S(aa) + 0.35), 4), MEDIO - 0.06, None, 'min')   # junta
        b = Caja(0.815, am, 0.155)
        G(b.rect(-0.36, -0.27, 0.36, 0.27), h=ALTO, z=5); hueco(b.rect(-0.29, -0.2, 0.29, 0.2), h=MEDIO - 0.03)
        for u in (-0.15, 0.15):
            G(b.elip(u, 0.04, 0.085, 0.085), h=ALTO + 0.02, z=5); hueco(b.elip(u, 0.04, 0.035, 0.035), h=MEDIO)
        G(b.rect(-0.2, -0.15, 0.2, -0.1), h=ALTO - 0.02, z=5)
        for u in (-0.4, -0.3, 0.3, 0.4): G(b.elip(u, -0.38, 0.035, 0.035), h=ALTO - 0.02, z=5)          # cuentas
        nb = Caja(0.815, S(aa + paso), 0.06)                                                             # nudo entre placas
        if i < nseg - 1:
            G(nb.rect(-0.18, -0.55, 0.18, 0.55), h=ALTO - 0.02, z=5)
            for v in (-0.3, 0.0, 0.3): hueco(nb.elip(0, v, 0.08, 0.08), h=MEDIO)
        # llama doble hacia afuera
        f = Caja(0.948, am, 0.07)
        G(f.pol([(-0.45, -0.55), (0.35, -0.55), (0.45, 0.0), (0.2, 0.42), (-0.1, 0.55), (0.05, 0.2), (-0.25, 0.25), (-0.15, -0.05), (-0.45, -0.1)]), h=ALTO - 0.06, z=10)
        hueco(f.elip(0.12, -0.15, 0.1, 0.12), h=MEDIO - 0.04)
        # llama chica hacia adentro
        f2 = Caja(0.688, am, 0.045); G(f2.pol([(-0.45, 0.55), (0.45, 0.55), (0.1, -0.2), (0.0, -0.55), (-0.15, -0.1)]), h=MEDIO + 0.04, z=10)
    # cola: cascabel de 5 anillos y punta con plumas hacia la fecha
    for k in range(5):
        ca, cb = a0 - 1.6 - k*1.15, a0 - 0.65 - k*1.15
        capa(sector(0.745, 0.885, min(S(ca), S(cb)), max(S(ca), S(cb)), 3), ALTO, 5, 'set')
    t = Caja(0.815, S(6.6), 0.09, giro=-s*90)
    G(t.pol([(-0.5, -0.45), (0.5, 0.0), (-0.5, 0.45)]), h=ALTO - 0.04, z=10)
    # ---------- cabeza ----------
    def q(r, a): return P(r, 180 - s*a)
    cab = [q(0.69, 38), q(0.93, 38), q(0.978, 30), q(0.978, 17), q(0.955, 9), q(0.9, 5.2), q(0.84, 4.6), q(0.82, 7.5), q(0.76, 8),
           q(0.75, 5.0), q(0.70, 5.5), q(0.69, 14)]
    capa(poly(cab), ALTO - 0.06, 5, 'set')
    capa(poly([q(0.76, 8), q(0.82, 7.5), q(0.815, 22), q(0.765, 22)]), FONDO, 1, 'set')                  # fauces abiertas
    capa(arco(0.82, 180 - s*7, 180 - s*24, 7), ALTO, 5, 'max'); capa(arco(0.757, 180 - s*7, 180 - s*24, 7), ALTO, 5, 'max')
    for k in range(5):                                                                                    # dientes arriba y abajo
        ak = 9 + k*2.6
        G(poly([q(0.817, ak), q(0.817, ak + 1.6), q(0.795, ak + 0.8)]), h=ALTO + 0.06, z=6)
        G(poly([q(0.761, ak + 1.2), q(0.761, ak + 2.8), q(0.781, ak + 2.0)]), h=ALTO + 0.06, z=6)
    G(poly([q(0.82, 7.6), q(0.83, 9.6), q(0.765, 9.4)]), h=ALTO + 0.08, z=6)                              # colmillo grande
    # hocico enroscado hacia arriba con estrellas
    for k in range(3):
        c = Caja(0.94 - k*0.012, 180 - s*(11 + k*3.2), 0.05)
        G(c.elip(0, 0, 0.5, 0.5), h=ALTO + 0.02, z=5); hueco(c.elip(0, 0, 0.2, 0.2), h=MEDIO)
    capa(arco(0.965, 180 - s*8, 180 - s*20, 10), ALTO + 0.04, 5, 'max')
    # ojo con ceja y orejera
    e = Caja(0.885, 180 - s*25, 0.075)
    G(e.elip(0, 0, 0.5, 0.42), h=ALTO + 0.04, z=5); hueco(e.elip(0, 0, 0.3, 0.25), h=MEDIO); G(e.elip(0.05, 0, 0.12, 0.12), h=ALTO, z=5)
    capa(arco(0.935, 180 - s*20, 180 - s*31, 12), ALTO + 0.06, 5, 'max')
    o = Caja(0.79, 180 - s*31, 0.07); G(o.elip(0, 0, 0.5, 0.5), h=ALTO, z=6); hueco(o.elip(0, 0, 0.3, 0.3), h=MEDIO); G(o.elip(0, 0, 0.12, 0.12), h=ALTO, z=6)
    for k in range(4):                                                                                    # placas del craneo
        pk = Caja(0.955, 180 - s*(22 + k*4), 0.035); G(pk.rect(-0.4, -0.4, 0.4, 0.4), h=ALTO + 0.02, z=5); hueco(pk.elip(0, 0, 0.15, 0.15), h=MEDIO)
    # mandibula inferior: placas con puntos y voluta en la mejilla
    for k in range(5):
        pk = Caja(0.722, 180 - s*(10 + k*5.2), 0.045); G(pk.rect(-0.42, -0.35, 0.42, 0.35), h=ALTO, z=5)
        hueco(pk.rect(-0.3, -0.22, 0.3, 0.22), h=MEDIO); G(pk.elip(0, 0, 0.1, 0.1), h=ALTO, z=5)
    for k in range(10):
        t0 = k/10
        capa(arco(0.86 - 0.03*math.sin(t0*6.3), 180 - s*(30 - 14*t0), 180 - s*(30 - 14*(t0 + 0.1)), 6), ALTO + 0.03, 5, 'max')
    v = Caja(0.855, 180 - s*15.5, 0.06); G(v.elip(0, 0, 0.5, 0.5), h=ALTO, z=5); hueco(v.elip(0, 0, 0.32, 0.32), h=MEDIO); G(v.elip(0.1, 0.05, 0.14, 0.14), h=ALTO, z=5)
    for k in range(6):                                                                                    # escamas del cuello
        for j in range(2):
            sc_ = Caja(0.745 + j*0.05, 180 - s*(33.5 + (k % 3)*1.4), 0.03); G(sc_.elip(0, 0, 0.45, 0.45), h=ALTO + 0.02, z=5)
    # rostro humano de perfil saliendo de las fauces (mira al centro de abajo)
    fc = Caja(0.788, 180 - s*4.0, 0.07, giro=-s*90)
    G(fc.elip(0, 0, 0.42, 0.5), h=ALTO, z=7)
    hueco(fc.elip(0.1, 0.12, 0.1, 0.06), h=MEDIO); G(fc.pol([(0.38, 0.05), (0.55, -0.05), (0.38, -0.15)]), h=ALTO, z=7)
    hueco(fc.rect(0.12, -0.3, 0.38, -0.24), h=MEDIO)
    G(fc.rect(-0.45, 0.32, 0.4, 0.52), h=ALTO + 0.05, z=7)
    G(fc.elip(-0.25, -0.05, 0.13, 0.13), h=ALTO + 0.04, z=7); hueco(fc.elip(-0.25, -0.05, 0.05, 0.05), h=MEDIO)
capa(anillo(0.655, 0.665), MEDIO + 0.04, 2)
# --- anillo de chalchihuites 0.62-0.655
capa(anillo(0.62, 0.655), MEDIO - 0.02, 9)
for k in range(80):
    b = Caja(0.6375, k*4.5, 0.03); G(b.elip(0, 0, 0.42, 0.42), h=ALTO - 0.04, z=9); hueco(b.elip(0, 0, 0.15, 0.15), h=MEDIO - 0.06)
# --- plumas 0.55-0.62
capa(anillo(0.545, 0.62), FONDO + 0.04, 4)
for k in range(120):
    b = Caja(0.585, k*3, 0.075); G(b.pol([(-0.12, -0.45), (0.12, -0.45), (0.22, 0.2), (0.0, 0.48), (-0.22, 0.2)]), h=MEDIO + 0.04, z=4)
    hueco(b.rect(-0.02, -0.4, 0.02, 0.3), h=MEDIO - 0.06)
for k in range(120):
    b = Caja(0.556, k*3 + 1.5, 0.03); G(b.elip(0, 0, 0.3, 0.5), h=MEDIO + 0.08, z=4)
capa(linea_circ(0.545, 7), MEDIO + 0.05, 2, 'max')
# --- quincunces 0.43-0.48 y banda
capa(anillo(0.425, 0.485), MEDIO - 0.02, 9)
for k in range(40):
    b = Caja(0.455, k*9 + 4.5, 0.045)
    G(b.rect(-0.42, -0.42, 0.42, 0.42), h=MEDIO + 0.08, z=9); hueco(b.rect(-0.32, -0.32, 0.32, 0.32), h=MEDIO - 0.06)
    for u, v in ((0, 0), (-0.18, -0.18), (0.18, -0.18), (-0.18, 0.18), (0.18, 0.18)): G(b.elip(u, v, 0.07, 0.07), h=MEDIO + 0.1, z=9)
capa(linea_circ(0.485, 6), MEDIO + 0.06, 2, 'max'); capa(linea_circ(0.425, 6), MEDIO + 0.06, 2, 'max')
# --- 8 rayos grandes y 8 chicos (encima de quincunces y plumas)
for k in range(8):
    a = k*45
    tri = [P(0.425, a - 8.5), P(0.655, a), P(0.425, a + 8.5)]
    capa(poly(tri), ALTO, 3, 'set')
    hueco(poly([P(0.445, a - 6.2), P(0.61, a), P(0.445, a + 6.2)]), h=ALTO - 0.12)
    G(poly([P(0.47, a - 3.5), P(0.58, a), P(0.47, a + 3.5)]), h=ALTO, z=3)
    for j in range(5):
        for sg in (-1, 1):
            rr = 0.45 + j*0.035; aj = a + sg*(6.0 - j*1.0)*(1 - (rr - 0.445)/0.165*0.15)
            G(Caja(rr, aj, 0.012).elip(0, 0, 0.5, 0.5), h=ALTO + 0.04, z=3)
    a2 = a + 22.5
    capa(poly([P(0.487, a2 - 4.2), P(0.6, a2), P(0.487, a2 + 4.2)]), ALTO - 0.06, 3, 'set')
    hueco(poly([P(0.5, a2 - 2.4), P(0.575, a2), P(0.5, a2 + 2.4)]), h=ALTO - 0.16)
# --- anillo de los 20 dias 0.31-0.42
capa(anillo(0.31, 0.42), FONDO, 1)
for k in range(20):
    a = -9 - 18*k
    capa(sector(0.312, 0.418, a - 9.4, a - 8.6, 3), MEDIO + 0.06, 2, 'max')
    DIAS[k](Caja(0.366, a, 0.1))
capa(linea_circ(0.42, 9), MEDIO + 0.08, 2, 'max'); capa(linea_circ(0.31, 9), MEDIO + 0.08, 2, 'max')
# --- centro: Nahui Ollin con los 4 soles
capa(circ(0.305), FONDO, 1)
SOLES = {45: g_ocelotl, 315: g_ehecatl, 225: g_quiahuitl, 135: g_atl}
for a, g in SOLES.items():
    b = Caja(0.215, a, 0.155)
    G(b.rect(-0.5, -0.5, 0.5, 0.5), h=MEDIO + 0.1, z=8); hueco(b.rect(-0.42, -0.42, 0.42, 0.42), h=FONDO + 0.04)
    g(Caja(0.215, a, 0.13))
    for j in range(4): G(b.elip(-0.33 + j*0.22, -0.62, 0.07, 0.07), z=8)   # 4 puntos
for a, g in ((-21, g_tecpatl), (21, g_quiahuitl), (157, g_ozomatli), (203, g_xochitl)):
    b = Caja(0.272, a, 0.062); G(b.elip(0, 0, 0.55, 0.55), h=MEDIO + 0.06, z=8); hueco(b.elip(0, 0, 0.46, 0.46), h=FONDO + 0.05)
    g(Caja(0.272, a, 0.05)); G(Caja(0.272, a, 0.062).elip(0.0, -0.72, 0.1, 0.1), z=8)
# flecha arriba y remate abajo
G(poly([P(0.13, -7), P(0.3, 0), P(0.13, 7)]), h=ALTO, z=3); hueco(poly([P(0.15, -4), P(0.26, 0), P(0.15, 4)]), h=MEDIO)
G(poly([P(0.13, 173), P(0.24, 180), P(0.13, 187)]), h=MEDIO + 0.08, z=3)
G(Caja(0.27, 180, 0.06).elip(0, 0, 0.5, 0.5), z=6); hueco(Caja(0.27, 180, 0.06).elip(0, 0, 0.2, 0.2))
# garras a los lados (pulsera, palma y 4 garras curvas) sosteniendo una cuenta de jade
for s_ in (1, -1):
    b = Caja(0.205, s_*90, 0.13)
    G(b.rect(-0.5, -0.22, -0.32, 0.22), h=ALTO, z=6)                       # pulsera
    for v in (-0.14, 0.0, 0.14): hueco(b.elip(-0.41, v, 0.04, 0.04), h=MEDIO)
    G(b.elip(-0.12, 0.0, 0.22, 0.24), h=MEDIO + 0.1, z=6)                  # palma
    for v in (-0.27, -0.09, 0.09, 0.27):
        G(b.barra([(0.0, v*0.8), (0.26, v*1.15), (0.42, v*0.75), (0.46, v*0.35)], 0.075), h=ALTO, z=6)
    G(b.elip(0.33, 0.0, 0.13, 0.13), h=ALTO + 0.04, z=8); hueco(b.elip(0.33, 0.0, 0.05, 0.05), h=MEDIO)
# --- rostro de Tonatiuh
capa(circ(0.13), MEDIO + 0.06, 7); hueco(anillo(0.112, 0.122), h=MEDIO - 0.04)
f = Caja(0.0, 0, 0.22)
G(f.rect(-0.4, 0.22, 0.4, 0.36), h=ALTO, z=7)                       # banda de la frente
for u in (-0.3, -0.15, 0.0, 0.15, 0.3): hueco(f.elip(u, 0.29, 0.04, 0.04), h=MEDIO)
for u in (-0.17, 0.17):
    G(f.elip(u, 0.1, 0.11, 0.07), h=ALTO, z=7); hueco(f.elip(u, 0.1, 0.05, 0.04), h=MEDIO)   # ojos
G(f.pol([(-0.05, 0.08), (0.05, 0.08), (0.09, -0.08), (-0.09, -0.08)]), h=ALTO + 0.06, z=7)  # nariz
for u in (-0.05, 0.05): hueco(f.elip(u, -0.07, 0.025, 0.02), h=MEDIO)
G(f.rect(-0.18, -0.24, 0.18, -0.13), h=ALTO, z=7); hueco(f.rect(-0.14, -0.22, 0.14, -0.15), h=FONDO)   # boca
for u in (-0.09, 0.09): G(f.pol([(u - 0.03, -0.15), (u + 0.03, -0.15), (u, -0.2)]), h=ALTO, z=7)
G(f.pol([(-0.06, -0.19), (0.06, -0.19), (0.0, -0.46)]), h=ALTO + 0.08, z=7)       # lengua-cuchillo
for s in (-1, 1):
    G(f.elip(s*0.44, 0.0, 0.08, 0.13), h=ALTO, z=7); hueco(f.elip(s*0.44, 0.0, 0.03, 0.05), h=MEDIO)   # orejeras
    G(f.barra([(s*0.33, -0.05), (s*0.28, -0.18)], 0.03), h=ALTO - 0.04, z=7)                          # arrugas
for u in (-0.27, -0.13, 0.13, 0.27): G(f.elip(u, -0.34, 0.05, 0.05), h=ALTO, z=7)                 # collar
for u in (-0.17, 0.17):
    G(f.pol([(u - 0.13, 0.17), (u + 0.13, 0.19), (u + 0.12, 0.215), (u - 0.13, 0.2)]), h=ALTO + 0.04, z=7)   # cejas
    G(f.elip(u*1.35, -0.07, 0.05, 0.05), h=ALTO - 0.04, z=7)                                              # mejillas
for sg in (-1, 1):
    G(f.rect(sg*0.47 - 0.025, -0.3, sg*0.47 + 0.025, -0.12), h=ALTO, z=7); G(f.elip(sg*0.47, -0.33, 0.04, 0.04), h=ALTO, z=7)   # pendientes
G(f.pol([(-0.45, 0.36), (0.45, 0.36), (0.38, 0.46), (-0.38, 0.46)]), h=ALTO + 0.03, z=7)                     # tocado
for u in (-0.3, -0.1, 0.1, 0.3): hueco(f.rect(u - 0.05, 0.39, u + 0.05, 0.43), h=MEDIO + 0.04)
# fuera del disco: nada
m = mascara(circ(1.0), 0.8); H *= m
np.save('altura.npy', H); np.save('zonas.npy', Z)
Image.fromarray((np.clip(H, 0, 1)*255).astype(np.uint8)).save('altura.png')
print('ok', H.min(), H.max())
