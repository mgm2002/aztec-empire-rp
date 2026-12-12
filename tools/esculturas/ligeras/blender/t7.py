# Tanda 7: figuras humanas rehechas "en bloque" (canon mexica: volumen del bloque de piedra, frontalidad,
# simetria, cabeza grande, brazos y manos en relieve pegados al cuerpo, rasgos geometricos). Max 11-dic:
# "hazlas mas abstractas segun los estandares de arte mexica, asi humanas se ven algo bizarras".
import math
from ek import *
from t1 import base, mascara_tlaloc, chimalli

P = 'Estuco_Caliza'

def cuerpo_bloque(k, z0, H, W, D, brazos='atributos'):
    """figura de pie en bloque. k = kit de masa. Devuelve puntos utiles (coords locales)."""
    lh = 0.28*H
    for sx in (-1, 1):
        x0, x1 = sorted((sx*0.05*W, sx*0.46*W))
        k.bx('m', x0, x1, -0.42*D, 0.42*D, z0, z0 + lh, bev=0.06)                         # pierna
        k.bx('m', x0 - 0.03*W, x1 + 0.03*W, -0.66*D, 0.42*D, z0, z0 + 0.065*H, bev=0.05)  # pie con sandalia
        k.bx('m', x0 - 0.02*W, x1 + 0.02*W, -0.47*D, 0.47*D, z0 + 0.2*H, z0 + 0.235*H, bev=0.03)  # ajorca
    k.bx('m', -0.5*W, 0.5*W, -0.5*D, 0.5*D, z0 + lh, z0 + 0.64*H, bev=0.1, taper=(1.06, 1.0))      # torso
    k.bx('m', -0.53*W, 0.53*W, -0.54*D, 0.54*D, z0 + lh - 0.01*H, z0 + lh + 0.06*H, bev=0.04)      # faja
    k.bx('m', -0.16*W, 0.16*W, -0.6*D, -0.4*D, z0 + 0.1*H, z0 + lh + 0.05*H, bev=0.03)             # maxtlatl
    k.bx('m', -0.6*W, 0.6*W, -0.5*D, 0.5*D, z0 + 0.585*H, z0 + 0.65*H, bev=0.08)                   # hombros
    k.bx('m', -0.26*W, 0.26*W, -0.4*D, 0.4*D, z0 + 0.64*H, z0 + 0.69*H, bev=0.04)                  # cuello
    for sx in (-1, 1):
        x0, x1 = sorted((sx*0.48*W, sx*0.63*W))
        k.bx('m', x0, x1, -0.36*D, 0.36*D, z0 + 0.42*H, z0 + 0.64*H, bev=0.06)                     # brazo pegado
    pts = {}
    if brazos == 'pecho':   # manos juntas al frente del pecho (portaestandarte)
        for sx in (-1, 1):
            x0, x1 = sorted((sx*0.06*W, sx*0.6*W))
            k.bx('m', x0, x1, -0.68*D, -0.36*D, z0 + 0.44*H, z0 + 0.51*H, bev=0.05)                 # antebrazo
            x0, x1 = sorted((sx*0.02*W, sx*0.2*W))
            k.bx('m', x0, x1, -0.76*D, -0.42*D, z0 + 0.43*H, z0 + 0.55*H, bev=0.05)                 # puno
        pts['manos'] = (0, -0.6*D, z0 + 0.49*H)
    else:                   # antebrazos al frente, un atributo en cada puno
        for sx in (-1, 1):
            x0, x1 = sorted((sx*0.42*W, sx*0.62*W))
            k.bx('m', x0, x1, -0.95*D, -0.2*D, z0 + 0.42*H, z0 + 0.49*H, bev=0.05)                  # antebrazo
            k.bx('m', x0 - 0.01*W, x1 + 0.01*W, -1.12*D, -0.88*D, z0 + 0.4*H, z0 + 0.52*H, bev=0.05)  # puno
            pts['puno_' + ('der' if sx > 0 else 'izq')] = (sx*0.52*W, -1.0*D, z0 + 0.46*H)
    pts.update({'cabeza_z0': z0 + 0.69*H, 'cabeza_z1': z0 + H, 'pecho': (0, -0.5*D, z0 + 0.54*H), 'faja_z': z0 + lh + 0.025*H})
    return pts

def cabeza_bloque(k, p, W, D, ancho=1.08, fondo=0.95):
    z0, z1 = p['cabeza_z0'], p['cabeza_z1']
    k.bx('m', -0.5*W*ancho, 0.5*W*ancho, -0.5*D*fondo, 0.5*D*fondo, z0, z1, bev=0.12, seg=2)
    return (z0 + z1)/2

def orejeras(d, W, z, ancho=1.08, col='Pintura_Azul', r=0.2):
    for sx in (-1, 1):
        E = T(sx*(0.5*W*ancho + 0.04), 0, z) @ RY(90)
        d.disco(P, r*W, 0.08, E @ T(0, 0, 0)); d.anillo(col, r*W*0.85, 0.045, E @ T(0, 0, sx*0.04) , segs=24, tsegs=6)

def tocado_tablero(d, W, z, n=7, alto=2.0, col_a='Pintura_Azul', col_b=P, ancho=1.25):
    """tocado plano de plumas rectangulares en abanico (como en los relieves): tablillas lisas con punta"""
    for i in range(n):
        t = (i - (n - 1)/2)/((n - 1)/2)
        a = t*38
        M = T(t*0.42*W, 0.15, z) @ RY(a)
        w = ancho*W/n*1.25
        d.bx(col_a if i % 2 == 0 else col_b, -w/2, w/2, -0.08, 0.08, 0, alto*(1 - 0.12*abs(t)), bev=0.04, M=M)
        d.prism(col_b, [(-w/2, alto*(1 - 0.12*abs(t))), (w/2, alto*(1 - 0.12*abs(t))), (0, alto*(1 - 0.12*abs(t)) + w*0.7)], 0.16, M=M @ T(0, -0.08, 0))
    d.bx(P, -0.62*W, 0.62*W, -0.2, 0.25, z - 0.05, z + 0.35, bev=0.06)      # banda que amarra el tocado

def greca_faja(d, W, D, z, col):
    n = 6
    for i in range(n):
        x = -0.45*W + (i + 0.5)*0.9*W/n
        d.bx(col, x - 0.05*W, x + 0.05*W, -0.57*D, -0.53*D, z - 0.02, z + 0.06, bev=0.01)

# ---------------- Tlaloc ----------------
def tlaloc(coll, name='Idolo_Tlaloc'):
    H, W, D, z0 = 7.0, 2.3, 1.45, 0.4
    k = EKit(); p = cuerpo_bloque(k, z0, H, W, D); cz = cabeza_bloque(k, p, W, D)
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.07, suave=2, desg=0.02)
    d = EKit(); base(d, 3.4, 2.6, z0, acento='Pintura_Azul')
    yf = -0.5*D*0.95
    mascara_tlaloc(d, T(0, yf - 0.02, cz + 0.12), s=0.95, aro='Pintura_Azul', banda='Pintura_Azul', boca='Pintura_Roja')
    orejeras(d, W, cz)
    tocado_tablero(d, W, p['cabeza_z1'] - 0.05, n=7, alto=1.9)
    greca_faja(d, W, D, p['faja_z'], 'Pintura_Azul')
    # rayo en zigzag (mano derecha) y jarra de lluvia (mano izquierda)
    x, y, z = p['puno_der']
    pts = [(x, y, z - 1.1), (x, y, z + 0.3), (x + 0.35, y, z + 0.7), (x - 0.1, y, z + 1.2), (x + 0.3, y, z + 1.7), (x + 0.05, y, z + 2.3)]
    d.tubeR('Pintura_Azul', pts, [0.13]*len(pts), segs=6, sq=(1.0, 0.6))
    x, y, z = p['puno_izq']
    d.lathe(P, [(0.28, z - 1.15), (0.5, z - 0.85), (0.52, z - 0.5), (0.34, z - 0.3), (0.3, z - 0.12), (0.4, z - 0.05)], M=T(x, y - 0.1, 0), segs=20)
    d.anillo('Pintura_Azul', 0.5, 0.05, T(x, y - 0.1, z - 0.7) @ RX(90), segs=24, tsegs=6)
    # chalchihuites en el pectoral
    for sx in (-0.45, 0, 0.45):
        d.disco('Pintura_Azul', 0.17, 0.06, T(sx, -0.5*D - 0.05, z0 + 0.585*H - 0.25) @ RX(90))
    return [masa] + d.build(name, coll)

# ---------------- Huitzilopochtli ----------------
def huitzilopochtli(coll, name='Idolo_Huitzilopochtli'):
    H, W, D, z0 = 7.0, 2.3, 1.45, 0.4
    k = EKit(); p = cuerpo_bloque(k, z0, H, W, D); cz = cabeza_bloque(k, p, W, D)
    # yelmo de colibri: pico que sale sobre la frente
    zt = p['cabeza_z1']
    k.prism('m', [(-0.35, zt - 0.35), (0.35, zt - 0.35), (0.0, zt + 0.15)], 1.4, M=T(0, -0.5*D - 1.0, 0))
    k.bx('m', -0.18, 0.18, -0.5*D - 1.9, -0.5*D - 0.9, zt - 0.32, zt - 0.08, bev=0.06)
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.07, suave=2, desg=0.02)
    d = EKit(); base(d, 3.4, 2.6, z0, acento='Pintura_Roja')
    yf = -0.5*D*0.95
    # rostro dentro del pico: ojos rectangulares, franjas horizontales (pintura facial), boca
    for sx in (-1, 1):
        d.bx('Pintura_Negra', sx*0.55 - 0.28, sx*0.55 + 0.28, yf - 0.06, yf + 0.02, cz + 0.12, cz + 0.32, bev=0.03)
        d.bx(P, sx*0.55 - 0.32, sx*0.55 + 0.32, yf - 0.04, yf + 0.02, cz + 0.36, cz + 0.46, bev=0.02)        # parpado
    for j in range(2):
        d.bx('Pintura_Azul', -0.95, 0.95, yf - 0.04, yf + 0.02, cz - 0.05 - j*0.32, cz + 0.07 - j*0.32)   # franjas azules
    d.bx('Pintura_Roja', -0.45, 0.45, yf - 0.07, yf + 0.02, cz - 0.82, cz - 0.62, bev=0.03)                # boca
    d.bx(P, -0.12, 0.12, yf - 0.18, yf, cz - 0.42, cz + 0.12, bev=0.04)                                     # nariz
    orejeras(d, W, cz, col='Pintura_Roja')
    tocado_tablero(d, W, zt - 0.05, n=7, alto=2.0, col_a='Pintura_Azul', col_b=P)
    greca_faja(d, W, D, p['faja_z'], 'Pintura_Roja')
    # escudo (izquierda) y xiuhcoatl (derecha)
    x, y, z = p['puno_izq']
    chimalli(d, T(x - 0.05, y - 0.12, z + 0.25), R=0.95, cara=P, aro='Pintura_Roja', fleco=P, dardos=True)
    x, y, z = p['puno_der']
    pts = [(x, y, z - 1.3), (x, y, z), (x + 0.3, y, z + 0.45), (x - 0.05, y, z + 0.9), (x + 0.3, y, z + 1.35), (x + 0.05, y, z + 1.8)]
    d.tubeR('Pintura_Azul', pts, [0.16]*len(pts), segs=8, sq=(1.0, 0.7))
    d.bx(P, x - 0.25, x + 0.35, y - 0.25, y + 0.25, z + 1.75, z + 2.25, bev=0.08)    # cabeza de la serpiente de fuego
    d.prism('Pintura_Roja', [(-0.2, 0), (0.2, 0), (0, 0.45)], 0.12, M=T(x + 0.05, y - 0.06, z + 2.25))
    return [masa] + d.build(name, coll)

# ---------------- Ehecatl ----------------
def ehecatl(coll, name='Idolo_Ehecatl'):
    H, W, D, z0 = 6.6, 2.2, 1.4, 0.4
    k = EKit(); p = cuerpo_bloque(k, z0, H, W, D, brazos='pecho'); cz = cabeza_bloque(k, p, W, D, ancho=1.0)
    yf = -0.5*D*0.95
    # mascara bucal (pico de pato) en bloque
    k.bx('m', -0.42, 0.42, yf - 0.85, yf + 0.1, cz - 0.62, cz - 0.05, bev=0.12, seg=2, taper=(0.85, 1.0))
    # gorro conico (copilli) truncado
    zt = p['cabeza_z1']
    k.lathe('m', [(0.95, zt - 0.1), (0.85, zt + 0.6), (0.62, zt + 1.6), (0.4, zt + 1.95), (0.0, zt + 2.0)], segs=8, sq=0.5)
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.07, suave=2, desg=0.02)
    d = EKit(); base(d, 3.2, 2.5, z0, acento='Pintura_Roja')
    d.bx('Pintura_Roja', -0.44, 0.44, yf - 0.9, yf - 0.7, cz - 0.4, cz - 0.3)                     # boca del pico
    for sx in (-1, 1):
        d.bx('Pintura_Negra', sx*0.5 - 0.22, sx*0.5 + 0.22, yf - 0.04, yf + 0.02, cz + 0.18, cz + 0.36, bev=0.03)
        d.bx(P, sx*0.5 - 0.26, sx*0.5 + 0.26, yf - 0.03, yf + 0.02, cz + 0.4, cz + 0.5, bev=0.02)
    d.anillo('Pintura_Azul', 0.88, 0.07, T(0, 0, zt + 0.45) @ RX(90), segs=8, tsegs=6)                     # banda del gorro
    orejeras(d, W, cz, ancho=1.0, col='Pintura_Azul')
    # joya del viento (caracol cortado) en el pecho y caracol en las manos
    E = T(0, -0.5*D - 0.06, p['cabeza_z0'] - 0.75) @ RX(90)
    d.disco(P, 0.6, 0.1, E); d.espiral('Pintura_Roja', 0.5, 1.3, 0.05, T(0, -0.5*D - 0.13, p['cabeza_z0'] - 0.75), n=40, plano='XZ')
    x, y, z = p['manos']
    d.lathe(P, [(0.0, z - 0.25), (0.28, z - 0.1), (0.3, z + 0.2), (0.12, z + 0.55), (0.0, z + 0.6)], M=T(x, y - 0.35, 0), segs=12)
    greca_faja(d, W, D, p['faja_z'], 'Pintura_Roja')
    return [masa] + d.build(name, coll)

# ---------------- Portaestandarte ----------------
def portaestandarte(coll, name='Portaestandarte'):
    H, W, D, z0 = 4.3, 1.55, 1.05, 0.35
    k = EKit(); p = cuerpo_bloque(k, z0, H, W, D, brazos='pecho'); cz = cabeza_bloque(k, p, W, D, ancho=1.05)
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.05, suave=2, desg=0.015)
    d = EKit(); base(d, 2.2, 1.8, z0, acento='Pintura_Roja')
    yf = -0.5*D*0.95
    for sx in (-1, 1):
        d.bx('Pintura_Negra', sx*0.3 - 0.14, sx*0.3 + 0.14, yf - 0.03, yf + 0.02, cz + 0.08, cz + 0.18, bev=0.02)
    d.bx(P, -0.08, 0.08, yf - 0.1, yf, cz - 0.22, cz + 0.08, bev=0.02)
    d.bx(P, -0.22, 0.22, yf - 0.04, yf + 0.02, cz - 0.34, cz - 0.27, bev=0.01)
    d.bx(P, -0.6*W, 0.6*W, -0.35, 0.3, p['cabeza_z1'] - 0.05, p['cabeza_z1'] + 0.18, bev=0.05)   # banda de la frente
    orejeras(d, W, cz, ancho=1.05, col='Pintura_Roja', r=0.17)
    x, y, z = p['manos']
    d.cyl('Madera_Vigas', 0.08, 6.2, T(x, y - 0.15, z0 + 3.1), segs=8)                       # asta
    d.bx('Petate', 0.0, 1.5, y - 0.18, y - 0.12, z0 + 4.6, z0 + 6.0, M=T(x + 0.05, 0, 0))      # bandera de papel amate
    for j in range(3):
        d.bx('Pintura_Roja', 0.05, 1.45, y - 0.2, y - 0.17, z0 + 4.75 + j*0.45, z0 + 4.85 + j*0.45, M=T(x, 0, 0))
    greca_faja(d, W, D, p['faja_z'], 'Pintura_Roja')
    return [masa] + d.build(name, coll)

# ---------------- Chac Mool (bloque, de la etapa mexica del Templo Mayor) ----------------
def chac_mool(coll, name='Chac_Mool'):
    k = EKit(); zb = 0.4
    k.bx('m', -1.4, 1.4, -0.2, 3.0, zb, zb + 0.55, bev=0.08)                                  # losa donde se recuesta
    k.bx('m', -1.2, 1.2, 1.4, 3.0, zb + 0.4, zb + 1.6, bev=0.1, M=T(0, 0, 0))                 # espalda/cadera
    k.bx('m', -1.15, 1.15, 0.6, 2.2, zb + 0.5, zb + 2.6, bev=0.12, M=T(0, 1.4, zb + 0.5) @ RX(-28) @ T(0, -1.4, -zb - 0.5))  # torso inclinado
    for sx in (-1, 1):
        x0, x1 = sorted((sx*0.15, sx*1.05))
        k.bx('m', x0, x1, -0.9, 1.4, zb + 0.4, zb + 1.0, bev=0.08)                             # muslo
        k.bx('m', x0, x1, -1.3, -0.5, zb + 0.4, zb + 2.2, bev=0.08)                            # espinilla (rodilla arriba)
        k.bx('m', x0 - 0.05, x1 + 0.05, -1.75, -0.45, zb + 0.4, zb + 0.75, bev=0.06)           # pie
        x0, x1 = sorted((sx*1.0, sx*1.3))
        k.bx('m', x0, x1, 0.5, 2.0, zb + 1.0, zb + 2.6, bev=0.06)                              # brazo al costado
    # cabeza en bloque girada 90 grados (mira al lado, rasgo clasico)
    Mh = T(0, 2.05, zb + 3.25)
    k.bx('m', -0.85, 0.85, -0.8, 0.8, -0.8, 0.8, bev=0.14, seg=2, M=Mh)
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.07, suave=2, desg=0.02)
    d = EKit()
    d.bx(P, -1.55, 1.55, -0.35, 3.15, 0, zb, bev=0.06)
    d.bx('Pintura_Azul', -1.57, 1.57, -0.37, 3.17, zb*0.65, zb*0.8)
    # mascara de Tlaloc en la cara lateral (+X), mirando al costado
    mascara_tlaloc(d, Mh @ T(-0.87, 0, 0.12) @ RZ(-90), s=0.5, aro='Pintura_Azul', banda='Pintura_Azul', boca='Pintura_Roja')
    for sy in (-1, 1):
        d.disco(P, 0.34, 0.1, T(0, 2.05 + sy*0.85, zb + 3.25) @ RX(90))
        d.anillo('Pintura_Azul', 0.28, 0.05, T(0, 2.05 + sy*0.9, zb + 3.25), segs=24, tsegs=6)
    # vasija (cuauhxicalli) sobre el vientre, sostenida por manos planas
    zc = zb + 2.2; yc = 0.25
    d.lathe(P, [(0.55, zc - 0.05), (0.95, zc + 0.2), (1.05, zc + 0.55), (0.9, zc + 0.55), (0.85, zc + 0.3), (0.0, zc + 0.25)], M=T(0, yc, 0), segs=28)
    d.anillo('Pintura_Azul', 1.0, 0.05, T(0, yc, zc + 0.4) @ RX(90), segs=28, tsegs=6)
    for q in range(6):   # ofrenda de mazorcas y flores
        a = q*1.05
        d.ell('Pintura_Amarilla' if q % 2 else 'Pintura_Blanca', (0.45*math.cos(a), yc + 0.45*math.sin(a), zc + 0.5), (0.18, 0.18, 0.12), u=10, v=6)
    for sx in (-1, 1):
        x0, x1 = sorted((sx*0.7, sx*1.15))
        d.bx(P, x0, x1, yc - 0.5, yc + 0.5, zc + 0.05, zc + 0.35, bev=0.05)                    # manos planas
    for sx in (-1, 1):
        d.bx('Pintura_Azul', sx*0.6 - 0.3, sx*0.6 + 0.3, -1.33, -1.28, zb + 1.5, zb + 1.7)   # ajorcas
    return [masa] + d.build(name, coll)

# ---------------- Guerrero aguila (hincado, en bloque) ----------------
def guerrero_aguila(coll, name='Guerrero_Aguila'):
    zb = 0.4; W, D = 2.0, 1.5
    k = EKit()
    for sx in (-1, 1):
        x0, x1 = sorted((sx*0.1, sx*0.95))
        k.bx('m', x0, x1, -0.9, 1.0, zb, zb + 0.7, bev=0.08)                                   # piernas dobladas
        k.bx('m', x0, x1, -1.0, -0.3, zb + 0.6, zb + 1.5, bev=0.08)                            # rodillas
        k.bx('m', x0 - 0.04, x1 + 0.04, -1.25, -0.75, zb + 1.2, zb + 1.6, bev=0.06)            # garras sobre las rodillas
    k.bx('m', -0.95, 0.95, -0.55, 0.75, zb + 0.6, zb + 3.1, bev=0.1, taper=(1.08, 1.0))       # torso
    k.bx('m', -1.05, 1.05, -0.6, 0.7, zb + 2.85, zb + 3.25, bev=0.08)                          # hombros
    for sx in (-1, 1):                                                                         # alas pegadas a los brazos
        x0, x1 = sorted((sx*0.95, sx*1.35))
        k.bx('m', x0, x1, -0.5, 0.6, zb + 1.3, zb + 3.2, bev=0.06)
    # yelmo de aguila (bloque) con la cara dentro del pico
    k.bx('m', -0.95, 0.95, -0.75, 0.75, zb + 3.3, zb + 5.0, bev=0.15, seg=2)
    k.prism('m', [(-0.75, zb + 4.6), (0.75, zb + 4.6), (0.0, zb + 5.25)], 1.0, M=T(0, -1.55, 0))          # pico superior
    k.bx('m', -0.7, 0.7, -1.4, -0.7, zb + 3.25, zb + 3.55, bev=0.08)                                       # pico inferior
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.07, suave=2, desg=0.02)
    d = EKit(); base(d, 3.0, 2.8, zb, acento='Pintura_Amarilla')
    d.prism('Pintura_Amarilla', [(-0.4, zb + 4.6), (0.4, zb + 4.6), (0.0, zb + 4.95)], 0.12, M=T(0, -1.58, 0))  # punta del pico
    yf = -0.76
    for sx in (-1, 1):
        d.bx('Pintura_Negra', sx*0.35 - 0.16, sx*0.35 + 0.16, yf - 0.03, yf + 0.02, zb + 4.05, zb + 4.2, bev=0.02)
        d.bx(P, sx*0.35 - 0.2, sx*0.35 + 0.2, yf - 0.03, yf + 0.02, zb + 4.24, zb + 4.32, bev=0.01)
        d.ell('Pintura_Amarilla', (sx*0.75, -0.62, zb + 4.45), (0.2, 0.08, 0.2), u=12, v=8)               # ojos del aguila
        d.ell('Pintura_Negra', (sx*0.75, -0.69, zb + 4.45), (0.08, 0.04, 0.08), u=8, v=6)
    d.bx(P, -0.09, 0.09, yf - 0.12, yf, zb + 3.7, zb + 4.05, bev=0.03)
    d.bx(P, -0.25, 0.25, yf - 0.03, yf + 0.02, zb + 3.6, zb + 3.66)
    # plumas talladas en filas (rectangulos con punta) en alas, pecho y yelmo
    def pluma_rel(M, w=0.3, h=0.55, col=P):
        d.bx(col, -w/2, w/2, -0.06, 0.0, 0, h*0.75, bev=0.03, M=M)
        d.prism(col, [(-w/2, h*0.75), (w/2, h*0.75), (0, h)], 0.06, M=M @ T(0, -0.06, 0))
    for sx in (-1, 1):
        for r in range(4):
            for c in range(3):
                y = -0.35 + c*0.35
                pluma_rel(T(sx*1.37, y, zb + 1.35 + r*0.45) @ RZ(sx*90), col='Pintura_Cafe' if (r + c) % 2 else P)
        for c in range(4):
            pluma_rel(T(sx*(0.98 + 0.0), -0.4 + c*0.35, zb + 4.75) @ RZ(sx*90), w=0.32, h=0.5, col='Pintura_Cafe' if c % 2 else P)
    for r in range(3):
        for c in range(5):
            x = -0.7 + c*0.35 + (0.17 if r % 2 else 0)
            if abs(x) > 0.8: continue
            pluma_rel(T(x, -0.58, zb + 1.7 + r*0.42), w=0.3, h=0.5, col='Pintura_Cafe' if (r + c) % 2 else P)
    return [masa] + d.build(name, coll)

# ---------------- Coyolxauhqui (relieve de planos geometricos, figura completa) ----------------
def coyolxauhqui(coll, name='Coyolxauhqui'):
    R = 5.2; e = 0.9
    k = EKit(); k.cyl('m', R, e, T(0, 0, R) @ RX(90), segs=72)
    masa = fundir(k, name + '_Masa', coll, P, voxel=0.08, suave=1, desg=0.02)
    d = EKit()
    d.anillo('Pintura_Roja', R - 0.15, 0.12, T(0, -e/2, R), segs=72, tsegs=6)
    y0 = -e/2 - 0.02; h = 0.28
    dd = d; d = EKit(T(0, 0, R) @ S(1.15, 1, 1.15) @ T(0, 0, -R))
    def placa(x0, x1, z0, z1, ang=0, col='Pintura_Ocre', cx=0, cz=0):
        M = T(cx, 0, R + cz) @ RY(ang)
        d.bx(col, x0, x1, y0 - h, y0, z0, z1, bev=0.06, M=M)
    # torso y faldellin
    placa(-0.9, 0.9, -1.2, 0.9)
    placa(-1.1, 1.1, -1.45, -1.15, col=P)                                    # cinturon
    for i in range(4):                                                        # cuadricula del faldellin
        placa(-1.0 + i*0.52, -0.62 + i*0.52, -2.4, -1.5, col='Pintura_Ocre')
    # cabeza de perfil (bloque) con cascabeles en la mejilla y tocado de plumon
    placa(-0.7, 0.7, 0.0, 1.4, cz=1.1, col='Pintura_Ocre')
    for sx in (-0.3, 0.25):
        d.disco('Pintura_Roja', 0.2, 0.12, T(sx, y0 - h - 0.05, R + 1.6) @ RX(90))   # cascabeles
    d.bx('Pintura_Negra', -0.45, -0.1, y0 - h - 0.06, y0 - h, R + 1.85, R + 2.0)      # ojo
    for i in range(5):                                                         # plumones del tocado
        a = math.radians(30 + i*30)
        d.disco(P, 0.28, 0.14, T(1.25*math.cos(a), y0 - h - 0.04, R + 2.0 + 1.0*math.sin(a)) @ RX(90))
    # brazos y piernas: barras anguladas (pose dinamica), unidas al cuerpo
    def miembro(x, z, ang, L, w):
        placa(-w, w, -0.15, L, ang=ang, cx=x, cz=z)
        a = math.radians(ang); return x + L*math.sin(a), z + L*math.cos(a)
    for sx in (-1, 1):
        ex, ez = miembro(sx*0.8, 0.65, sx*70, 1.4, 0.34)          # brazo
        hx_, hz_ = miembro(ex, ez, sx*20, 1.2, 0.32)               # antebrazo hacia arriba
        d.disco('Pintura_Roja', 0.24, 0.12, T(hx_, y0 - h - 0.04, R + hz_) @ RX(90))
        kx, kz = miembro(sx*0.5, -2.2, sx*150, 1.15, 0.4)        # muslo
        fx, fz = miembro(kx, kz, sx*170, 0.85, 0.36)               # pierna
        d.disco('Pintura_Roja', 0.24, 0.12, T(kx, y0 - h - 0.04, R + kz) @ RX(90))
        placa(-0.45, 0.45, -0.2, 0.2, cx=fx + sx*0.15, cz=fz)        # pie
    fig_objs = d.build(name + '_Figura', coll); d = dd
    # estrellas del cielo nocturno alrededor
    for i in range(10):
        a = 2*math.pi*i/10 + 0.3
        d.disco('Pintura_Blanca', 0.16, 0.08, T((R - 0.65)*math.cos(a), y0 - 0.05, R + (R - 0.65)*math.sin(a)) @ RX(90), segs=10)
    return [masa] + fig_objs + d.build(name, coll)

CONSTRUCTORES = {'Idolo_Tlaloc': tlaloc, 'Idolo_Huitzilopochtli': huitzilopochtli, 'Idolo_Ehecatl': ehecatl,
                 'Portaestandarte': portaestandarte, 'Chac_Mool': chac_mool, 'Guerrero_Aguila': guerrero_aguila,
                 'Coyolxauhqui': coyolxauhqui}
