# Compuerta imperial entre el Canal Imperial y el canal publico (metros). Eje del canal = x (+x hacia el canal publico),
# ancho en y, z = 0 en la plaza. Agua -2.56, fondo -5.2 (1 m mas hondo). Panel levadizo: cerrado z -3.4..1.0, abierto +4.4
import math, sys; sys.path.insert(0, '/home/claude/comp')
from kit import *
GRECA = [(0,0),(5,0),(5,5),(1,5),(1,2),(3,2),(3,3),(2,3),(2,4),(4,4),(4,1),(0,1)]
WL, BED = -2.56, -4.8
YW = 6.30            # medio ancho del agua medido en MALLAS (45 studs)
YT0, YT1 = 7.05, 10.2   # torres sobre las orillas
XT = 1.7             # medio fondo de las torres
HT = 8.2             # alto de las torres
ZL0, ZL1 = 6.0, 7.3  # viga/puente de piedra
def chimalli(K, cx, cz, xf, sg, R=1.0):
    """escudo en un plano x = xf mirando hacia sg (+1 = +x)"""
    M = Matrix.Translation((xf, 0, 0)) @ Matrix.Rotation(math.radians(90 if sg > 0 else -90), 4, 'Z')
    def MM(): return M
    K.cyl('Pintura_Turquesa', (cx * (1 if sg < 0 else -1), -0.03, cz), R-0.1, 0.06, axis='y', segs=16, M=M)
    K.ring('Oro', (cx * (1 if sg < 0 else -1), cz), R, R-0.12, -0.09, 0.0, segs=24, M=M)
    K.ring('Oro', (cx * (1 if sg < 0 else -1), cz), 0.5, 0.42, -0.11, -0.03, segs=16, M=M)
    K.cyl('Pintura_Roja', (cx * (1 if sg < 0 else -1), -0.07, cz), 0.42, 0.06, axis='y', segs=16, M=M)
    s_ = 0.065; c0 = cx * (1 if sg < 0 else -1)
    K.prism('Oro', [(c0 - 2.5*s_ + p[0]*s_, cz - 2.5*s_ + p[1]*s_) for p in GRECA], -0.14, -0.1, M=M)
    for a in (0, 90, 180, 270):
        K.sphere('Pintura_Blanca', (c0 + 0.72*math.cos(math.radians(a)), -0.12, cz + 0.72*math.sin(math.radians(a))), 0.1, M=M, segs=(6,4))
    for i in range(11):
        a = math.radians(-75 + i*15); L = 0.75 if i % 2 == 0 else 0.6
        Rm = M @ Matrix.Translation((c0 + (R-0.15)*math.sin(a), 0, cz - (R-0.15)*math.cos(a))) @ Matrix.Rotation(a, 4, 'Y')
        K.box('Plumas_Verde', -0.07, 0.07, -0.07, -0.02, -L, 0, M=Rm); K.box('Oro', -0.05, 0.05, -0.09, -0.06, -L-0.02, -L+0.12, M=Rm)
def almenas(K, axis, a0, a1, c, z, n_paso=1.15):
    x = a0 + 0.35
    while x < a1 - 0.3:
        if axis == 'y': K.box('Caliza_Cornisa', c-0.12, c+0.12, x-0.28, x+0.28, z, z+0.55)
        else: K.box('Caliza_Cornisa', x-0.28, x+0.28, c-0.12, c+0.12, z, z+0.55)
        x += n_paso
def torre(K, sgn):
    y0, y1 = sorted((sgn*YT0, sgn*YT1))
    pass  # (sin cimiento: la torre va sobre la orilla)
    K.box('Caliza_Sillares', -XT-0.15, XT+0.15, y0, y1, 0.0, 0.4, col=True)
    K.box('Pintura_Roja', -XT, XT, y0, y1, 0.4, 1.4, col=True); K.box('Estuco_Caliza', -XT, XT, y0, y1, 1.4, HT-0.8, col=True)
    K.box('Friso_Greca_Roja', -XT-0.02, XT+0.02, y0-0.02, y1+0.02, HT-0.8, HT-0.2); K.box('Caliza_Cornisa', -XT-0.15, XT+0.15, y0-0.15, y1+0.15, HT-0.2, HT, col=True)
    for xf, sg in ((-XT, -1), (XT, 1)):       # tableros labrados en las caras al canal
        K.box('Caliza_Cornisa', *sorted((xf, xf+sg*0.08)), y0+0.3, y1-0.3, 1.8, 5.2); K.box('Piedra_Relieve', *sorted((xf, xf+sg*0.1)), y0+0.42, y1-0.42, 1.92, 5.08)
    almenas(K, 'x', -XT, XT, (y0+y1)/2, HT); almenas(K, 'y', y0, y1, (y0+y1)/2 - 0.0 if False else 0, HT) if False else None
    # ranura de la compuerta en la cara del agua + guias de madera
    yi = sgn*YT0
    K.box('Madera_Oscura', -0.45, -0.25, *sorted((yi, yi - sgn*0.25)), BED, ZL0, col=True); K.box('Madera_Oscura', 0.25, 0.45, *sorted((yi, yi - sgn*0.25)), BED, ZL0, col=True)
    # muro del canal (contexto) bajo la torre
def viga(K):
    K.box('Caliza_Sillares', -1.2, 1.2, -YT0-0.2, YT0+0.2, ZL0, ZL0+0.35, col=True)
    K.box('Estuco_Caliza', -1.15, 1.15, -YT0, YT0, ZL0+0.35, ZL1-0.6, col=True)
    K.box('Friso_Greca_Roja', -1.17, 1.17, -YT0, YT0, ZL1-0.6, ZL1-0.1); K.box('Caliza_Cornisa', -1.3, 1.3, -YT0-0.1, YT0+0.1, ZL1-0.1, ZL1+0.05, col=True)
    almenas(K, 'x', -YT0, YT0, 0, ZL1+0.05) if False else None
    x = -YT0 + 0.35
    while x < YT0 - 0.3: K.box('Caliza_Cornisa', -0.12, 0.12, x-0.28, x+0.28, ZL1+0.05, ZL1+0.6); x += 1.15
    # escudos del Emperador en las dos caras (al centro) sobre la viga
    for sg in (1, -1): chimalli(K, 0, ZL1 + 1.25, sg*0.0, sg, R=1.15)
    K.box('Caliza_Sillares', -0.35, 0.35, -0.9, 0.9, ZL1+0.05, ZL1+0.35)
    # malacates (tambores con cuerda) sobre la viga y cuerdas al panel
    for yy in (-4.0, 4.0):
        K.cyl('Madera_Vigas', (0.0, yy, ZL1+0.55), 0.32, 1.3, axis='y', segs=10)
        K.cyl('Cuerda', (0.0, yy, ZL1+0.55), 0.36, 0.8, axis='y', segs=10)
        for yb in (yy-0.75, yy+0.75): K.box('Madera_Oscura', -0.4, 0.4, yb-0.1, yb+0.1, ZL1+0.05, ZL1+1.0)
def cuerdas(K):
    # cuerdas fijas de los malacates al canto de arriba del panel cerrado (al subir quedan dentro de los troncos)
    for yy in (-4.0, 4.0): K.box('Cuerda', -0.04, 0.04, yy-0.04, yy+0.04, 1.0, ZL1+0.2)
def panel(K, z0):
    """panel levadizo de troncos; z0 = canto inferior (cerrado -3.4, abierto +1.0)"""
    Hp = 4.4; z1 = z0 + Hp; y0, y1 = -YT0+0.05, YT0-0.05
    n = int((y1 - y0) / 0.5)
    for i in range(n):
        yc = y0 + (i+0.5)*(y1-y0)/n
        K.box('Madera_Oscura', -0.15, 0.15, yc-0.21, yc+0.21, z0+0.35, z1)
        K.prism('Madera_Oscura', [(yc-0.21, z0+0.35), (yc, z0), (yc+0.21, z0+0.35)], -0.15, 0.15, M=Matrix(((0,1,0,0),(1,0,0,0),(0,0,1,0),(0,0,0,1))))
    for zz in (z0+0.8, z0+2.3, z1-0.45):
        for sg in (-1, 1):
            K.box('Madera_Vigas', *sorted((sg*0.15, sg*0.4)), y0, y1, zz-0.22, zz+0.22)
            K.box('Cobre', *sorted((sg*0.4, sg*0.43)), y0, y1, zz-0.05, zz+0.05)
    for sg in (-1, 1):
        K.box('Pintura_Roja', *sorted((sg*0.4, sg*0.44)), y0+0.2, y1-0.2, z1-0.67, z1-0.23)
        for k in range(14):
            yy = y0 + 0.5 + k*(y1-y0-1.0)/13
            K.cyl('Oro', (sg*0.47, yy, z1-0.45), 0.06, 0.08, axis='x', segs=6, r2=0.0, cap=False)
    K.cols.append((-0.4, 0.4, y0, y1, z0, z1))
def contexto(K):
    K.box('Agua', -14, 16, -YW, YW, BED, WL)                 # agua (en Studio sera terreno)
    K.box('Lodo', -14, 16, -YW, YW, BED-0.3, BED)
    for sg in (1, -1):
        K.box('Caliza_Sillares', -14, 16, *sorted((sg*YW, sg*(YW+0.6))), BED, -0.2); K.box('Caliza_Cornisa', -14, 16, *sorted((sg*(YW-0.15), sg*(YW+0.6))), -0.2, 0.05)
        K.box('Plaza_Losas', -14, 16, *sorted((sg*(YW+0.6), sg*16)), -0.3, 0.05)
