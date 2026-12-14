# Tanda 1: Templo Mayor. Cada constructor recibe la coleccion y devuelve la lista de objetos.
import math
from ek import *

PIEDRA = 'Estuco_Caliza'

def cabeza_serpiente(coll, name='Cabeza_Serpiente', pint='Estuco_Caliza', acento='Pintura_Roja', ojo_aro='Pintura_Turquesa', G=None, lengua='Pintura_Roja'):
    G = G if G is not None else I4
    """cabeza de serpiente de alfarda (Templo Mayor, etapa IV-b). Atras (y=+4.2) va pegada a la alfarda."""
    k = EKit(G)
    k.bx('m', -3.0, 3.0, -1.0, 4.2, 2.45, 5.5, bev=0.45, seg=2)               # craneo
    k.bx('m', -2.75, 2.75, -4.9, 0.5, 2.45, 4.75, bev=0.4, seg=2, taper=(0.9, 1))  # hocico
    k.bx('m', -3.15, 3.15, -5.05, 4.0, 2.4, 2.95, bev=0.15, seg=1)            # borde del labio
    for sx in (-1, 1):
        k.bx('m', -1.0, 1.0, -0.95, 0.95, -0.35, 0.35, bev=0.25, seg=2, M=T(sx*2.0, -0.4, 5.55) @ RY(sx*-12) @ S(1, 1.3, 1))  # placa de ceja
        k.ell('m', (sx*2.45, -4.3, 4.4), (0.75, 0.75, 0.55))                  # bulto de la nariz
    sup = fundir(k, name + '_Masa', coll, pint, voxel=0.06, suave=3, desg=0.03)
    k = EKit(G)
    k.bx('m', -2.85, 2.85, -4.6, 3.8, 0.0, 1.15, bev=0.3, seg=2, taper=(0.96, 1))
    k.bx('m', -3.0, 3.0, -4.75, 3.9, 0.9, 1.25, bev=0.12)
    inf = fundir(k, name + '_Mandibula', coll, pint, voxel=0.06, suave=2, desg=0.025)
    d = EKit(G)
    d.bx('Interior_Oscuro', -2.55, 2.55, -4.1, 3.2, 1.0, 2.6)                 # boca abierta
    d.bx('Pintura_Guinda', -2.4, 2.4, -4.2, 3.0, 1.1, 1.3)
    for sx in (-1, 1):
        d.colmillo('Pintura_Blanca', 2.0, 0.5, T(sx*2.1, -4.45, 2.5), curva=-0.3, segs=10)
        d.colmillo('Pintura_Blanca', 1.0, 0.33, T(sx*1.35, -4.3, 1.1) @ RX(180), curva=0.35)
        for i in range(6):
            y = -3.4 + i*1.0
            d.cone('Pintura_Blanca', 0.26, 0.75, T(sx*2.6, y, 2.5) @ RX(180), segs=6)
            d.cone('Pintura_Blanca', 0.2, 0.5, T(sx*2.55, y + 0.5, 1.15), segs=6)
        for i in range(2):
            d.cone('Pintura_Blanca', 0.28, 0.8, T(sx*(0.45 + i*0.75), -4.6, 2.5) @ RX(180), segs=6)
    # lengua bifida que cae al piso
    d.tubeR(lengua, [(0, -2.0, 1.3), (0, -4.4, 1.3), (0, -5.6, 0.9), (0, -6.3, 0.3), (0, -7.0, 0.14)], [0.6, 0.6, 0.55, 0.5, 0.45], segs=12, sq=(1.0, 0.33))
    for sx in (-1, 1):
        d.tubeR(lengua, [(0, -6.9, 0.14), (sx*0.55, -7.7, 0.13), (sx*1.15, -8.3, 0.12)], [0.42, 0.3, 0.06], segs=8, sq=(1.0, 0.4))
    for sx in (-1, 1):
        # ojo redondo mirando al costado y al frente
        E = T(sx*2.75, -1.6, 4.35) @ RZ(sx*-55)
        d.ell('Pintura_Blanca', (0, 0, 0), (0.95, 0.6, 0.95), E, 24, 14)
        d.ell('Pintura_Negra', (0, -0.48, 0), (0.45, 0.22, 0.45), E, 16, 10)
        d.anillo(ojo_aro, 1.08, 0.2, E, segs=30, tsegs=8)
        # voluta de la ceja en el costado de la placa
        d.voluta(acento, 1.05, 1.5, 0.2, T(sx*3.05, -0.4, 5.55) @ RZ(sx*90), n=52, segs=7)
        # voluta de la comisura y su aro
        d.voluta(acento, 0.85, 1.4, 0.17, T(sx*3.2, 2.3, 2.05) @ RZ(sx*90), n=44)
        d.anillo('Pintura_Blanca', 1.12, 0.13, T(sx*3.18, 2.3, 2.05) @ RZ(sx*90), segs=30)
        # nariz: voluta al frente del hocico
        d.voluta(acento, 0.62, 1.35, 0.15, T(sx*1.2, -5.0, 4.15), n=40)
        # escamas escalonadas a lo largo de la mejilla
        for i in range(4):
            y = -3.6 + i*1.25
            d.bx(acento if i % 2 else ojo_aro, sx*3.0 - 0.12, sx*3.0 + 0.12, y - 0.5, y + 0.5, 3.35, 4.35, bev=0.06)
    # escamas talladas sobre el craneo y la nuca
    for r in range(5):
        for c in range(7):
            x = -2.25 + c*0.75 + (0.37 if r % 2 else 0); y = 0.5 + r*0.6
            if abs(x) > 2.5: continue
            d.ell(acento if (r*7 + c) % 5 == 0 else pint, (x, y, 5.47 - 0.02*abs(x)**2), (0.36, 0.33, 0.13), u=12, v=6)
    # dientes de sierra en el borde del labio y pliegue de la encia
    for sx in (-1, 1):
        for i in range(9):
            y = -4.4 + i*0.95
            d.prism(acento, [(-0.32, 0), (0.32, 0), (0, -0.4)], 0.12, T(sx*3.17, y, 2.95) @ RZ(sx*90 - 90 if sx > 0 else 90 + 90))
    # banda del cuello
    d.bx(acento, -3.2, 3.2, 3.45, 3.85, 0.0, 5.6, bev=0.1)
    d.bx(ojo_aro, -3.25, 3.25, 3.9, 4.25, 0.0, 5.65, bev=0.1)
    for i in range(7):
        x = -2.4 + i*0.8
        d.ell('Pintura_Blanca', (x, 3.4, 5.6), (0.28, 0.28, 0.28), u=10, v=6)
    det = detalles(d, name, coll)
    return [sup, inf] + det


# ---------------- motivos compartidos ----------------
def mascara_tlaloc(d, M, s=1.0, aro='Pintura_Turquesa', banda='Pintura_Turquesa', boca='Pintura_Roja', relieve=0.0):
    """rostro de Tlaloc en relieve sobre el plano XZ (mira a -Y). Centro entre los ojos."""
    for sx in (-1, 1):
        E = M @ T(sx*0.62*s, -relieve, 0.12*s)
        d.anillo(aro, 0.52*s, 0.17*s, E, segs=32, tsegs=8)
        d.disco('Pintura_Blanca', 0.4*s, 0.12*s, E @ T(0, 0.04*s, 0))
        d.ell('Pintura_Negra', (0, -0.1*s, 0), (0.17*s, 0.08*s, 0.17*s), E, 14, 8)
        # serpiente que forma la anteojera: remate que baja por la mejilla
        d.voluta(aro, 0.26*s, 1.2, 0.1*s, E @ T(sx*0.55*s, 0, -0.5*s), n=30)
    d.bx(aro, -0.18*s, 0.18*s, -0.16*s - relieve, 0.02*s - relieve, 0.0, 0.3*s, bev=0.04*s, M=M)   # puente
    # bigotera: banda curva con volutas en las puntas
    pts = []; rad = []
    for i in range(15):
        t = -1 + 2*i/14; x = t*1.0*s; z = -0.42*s - 0.12*s*(1 - t*t)
        pts.append((x, -relieve - 0.02*s, z)); rad.append(0.13*s)
    d.tubeR(banda, pts, rad, M, segs=8, sq=(1.0, 0.8))
    for sx in (-1, 1):
        d.voluta(banda, 0.24*s, 1.3, 0.09*s, M @ T(sx*1.12*s, -relieve, -0.3*s) @ RY(sx*90), n=30)
    d.bx(boca, -0.85*s, 0.85*s, -relieve + 0.02*s, 0.1*s - relieve, -0.95*s, -0.55*s, bev=0.05*s, M=M)
    for i, (x, L) in enumerate(((-0.62, 0.62), (-0.2, 0.32), (0.2, 0.32), (0.62, 0.62))):
        d.colmillo('Pintura_Blanca', L*s, 0.11*s, M @ T(x*s, -relieve - 0.08*s, -0.55*s), curva=0.15, segs=7)

def chimalli(d, M, R=1.0, cara='Pintura_Turquesa', aro='Pintura_Amarilla', fleco='Plumas_Verde', dardos=True):
    """escudo de cinco plumones (Huitzilopochtli) en el plano XZ mirando a -Y, centro en el origen"""
    d.disco(cara, R, 0.18*R, M, segs=40)
    d.anillo(aro, R, 0.09*R, M @ T(0, -0.12*R, 0), segs=48, tsegs=8)
    for (x, z) in ((0, 0), (0.48, 0.48), (-0.48, 0.48), (0.48, -0.48), (-0.48, -0.48)):
        d.plumon('Pintura_Blanca', 0.15*R, M @ T(x*R, -0.2*R, z*R) @ RX(-90))
    for i in range(9):
        a = math.radians(-145 + i*(110/8)); x = 0.93*R*math.cos(a); z = 0.93*R*math.sin(a)
        d.pluma(fleco if i % 2 else 'Pintura_Turquesa', 0.75*R, 0.22*R, 0.07*R, M @ T(x, -0.08*R, z) @ RY(-(math.degrees(a) + 90)*0.35))
    if dardos:
        for dz in (-0.25, 0.0, 0.25):
            d.tubeR('Madera_Vigas', [(-1.45*R, 0.12*R, dz*R), (1.45*R, 0.12*R, dz*R*0.6)], [0.035*R, 0.035*R], M, segs=6)
            d.cone('Pintura_Negra', 0.07*R, 0.3*R, M @ T(1.45*R, 0.12*R, dz*R*0.6) @ RY(90), segs=6)
            for j in range(3):
                d.pluma('Pintura_Blanca', 0.25*R, 0.08*R, 0.03*R, M @ T(-1.35*R + j*0.08*R, 0.12*R, dz*R) @ RY(-90))

def base(d, w, l, h=0.35, k_='Estuco_Caliza', acento='Pintura_Azul'):
    d.bx(k_, -w/2, w/2, -l/2, l/2, 0, h, bev=0.08)
    d.bx(k_, -w/2 - 0.12, w/2 + 0.12, -l/2 - 0.12, l/2 + 0.12, 0, 0.12, bev=0.04)          # zocalo
    d.bx(acento, -w/2 - 0.02, w/2 + 0.02, -l/2 - 0.02, l/2 + 0.02, h*0.72, h*0.82)          # franja de color
    n = max(3, int(w/0.55))
    for i in range(n):   # chalchihuites al frente
        x = -w/2 + (i + 0.5)*w/n
        d.disco('Pintura_Blanca', 0.08, 0.04, T(x, -l/2 - 0.02, h*0.42), segs=10)

# ---------------- 2 y 3: medallones de las alfardas ----------------
def medallon_tlaloc(coll, name='Medallon_Tlaloc'):
    Z = 4.2; R0 = 3.9
    k = EKit(); k.cyl('m', R0, 1.2, T(0, 0, Z) @ RX(90), segs=48)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Azul', voxel=0.05, suave=2, desg=0.02)
    d = EKit()
    M = T(0, -0.6, Z)
    d.anillo('Pintura_Blanca', R0 - 0.15, 0.3, M, segs=64, tsegs=8)
    for i in range(20):
        a = 2*math.pi*i/20
        d.ell('Pintura_Turquesa', (R0*0.86*math.cos(a), -0.1, R0*0.86*math.sin(a)), (0.25, 0.14, 0.25), M, 12, 6)
    d.anillo('Pintura_Blanca', R0*0.74, 0.1, M, segs=64)
    mascara_tlaloc(d, M @ T(0, -0.05, 0.4), s=1.75, aro='Pintura_Turquesa', banda='Pintura_Turquesa')
    # tocado: banda con tres plumas de garza arriba
    d.bx('Pintura_Blanca', -1.8, 1.8, -0.25, 0.0, 1.55, 2.0, bev=0.05, M=M)
    for x in (-1.0, 0.0, 1.0):
        d.plumon('Pintura_Blanca', 0.28, M @ T(x, -0.2, 2.35) @ RX(-90))
    det = detalles(d, name, coll)
    return [masa] + det

def medallon_solar(coll, name='Medallon_Solar'):
    Z = 4.2; R0 = 3.9
    k = EKit(); k.cyl('m', R0, 1.2, T(0, 0, Z) @ RX(90), segs=48)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Roja', voxel=0.05, suave=2, desg=0.02)
    d = EKit(); M = T(0, -0.6, Z)
    # rayos solares entre el borde
    for i in range(16):
        a = 2*math.pi*i/16 + math.pi/16
        r = R0*0.82
        d.prism('Pintura_Amarilla', [(-0.38, 0), (0.38, 0), (0, 0.8)], 0.25,
                M @ T(r*math.cos(a), -0.25, r*math.sin(a)) @ RY(-(math.degrees(a) - 90)))
    d.anillo('Pintura_Amarilla', R0 - 0.12, 0.22, M, segs=64)
    chimalli(d, M @ T(0, -0.25, 0.1), R=2.35, dardos=True)
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 4: vasija de Tlaloc ----------------
def vasija_tlaloc(coll, name='Vasija_Tlaloc'):
    k = EKit()
    prof = [(0.0, 0.0), (1.1, 0.0), (1.35, 0.25), (1.9, 1.2), (2.05, 2.1), (1.85, 3.0), (1.35, 3.55), (1.25, 3.75), (1.45, 4.1), (1.55, 4.35), (1.3, 4.42), (1.12, 4.3), (0.95, 3.9), (0.0, 3.82)]
    k.lathe('m', prof, segs=40)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Azul', voxel=0.045, suave=2, desg=0.015)
    d = EKit()
    d.lathe('Interior_Oscuro', [(1.0, 4.05), (0.85, 3.93), (0.0, 3.9)], segs=40)
    d.anillo('Pintura_Roja', 1.53, 0.12, T(0, 0, 4.3) @ RX(90), segs=48)
    d.anillo('Pintura_Roja', 1.3, 0.09, T(0, 0, 3.6) @ RX(90), segs=48)
    d.anillo('Pintura_Negra', 1.95, 0.07, T(0, 0, 1.25) @ RX(90), segs=48)
    mascara_tlaloc(d, T(0, -1.95, 2.45), s=0.82, aro='Pintura_Turquesa', banda='Pintura_Turquesa', relieve=0.0)
    for sx in (-1, 1):   # orejeras
        d.disco('Pintura_Blanca', 0.35, 0.15, T(sx*1.95, -0.2, 2.3) @ RZ(sx*90))
        d.disco('Pintura_Roja', 0.2, 0.2, T(sx*1.97, -0.2, 2.3) @ RZ(sx*90))
    # tocado de la olla: banda roja con plumones en el cuello
    for i in range(7):
        a = math.radians(-150 + i*20)
        d.plumon('Pintura_Blanca', 0.2, T(1.38*math.cos(a), 1.38*math.sin(a), 3.62) @ RZ(math.degrees(a) + 90) @ RX(-90))
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 5: portaestandarte ----------------
def portaestandarte(coll, name='Portaestandarte'):
    H = 4.3
    k = EKit()
    p = cuerpo(k, H, {'codo_izq': (-0.2, -0.1, 0.58), 'codo_der': (0.2, -0.1, 0.58),
                      'mano_izq': (-0.05, -0.2, 0.55), 'mano_der': (0.05, -0.2, 0.55)}, M=T(0, 0, 0.35))
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Ocre_Piel', voxel=0.04, suave=4, desg=0.015)
    d = EKit()
    base(d, 2.2, 1.8, acento='Pintura_Roja')
    z0 = 0.35
    # maxtlatl (taparrabo) y cinturon
    d.tubeR('Pintura_Blanca', [(0, 0, z0 + 0.5*H), (0, 0, z0 + 0.56*H)], [0.155*H, 0.15*H], segs=20, sq=(1.0, 0.75))
    d.bx('Pintura_Blanca', -0.22, 0.22, -0.55, -0.4, z0 + 0.3*H, z0 + 0.53*H, bev=0.04)
    d.bx('Pintura_Roja', -0.22, 0.22, -0.57, -0.52, z0 + 0.3*H, z0 + 0.36*H)
    # banda en la cabeza y orejeras
    cz = z0 + 0.89*H
    d.tubeR('Pintura_Roja', [(math.cos(a)*0.42, math.sin(a)*0.45 - 0.06, cz + 0.2) for a in [i*2*math.pi/20 for i in range(21)]], [0.08]*21, segs=6)
    for sx in (-1, 1):
        d.disco('Pintura_Turquesa', 0.16, 0.12, T(sx*0.41, -0.05, cz) @ RZ(sx*90))
    # ojos y boca pintados
    cx, cy, czz = p['cabeza']; ojos(d, (cx, cy, czz + z0), H)
    # collar de cuentas
    for i in range(11):
        a = math.radians(200 + i*14)
        d.ell('Pintura_Turquesa', (0.32*math.cos(a), 0.3*math.sin(a) - 0.05, z0 + 0.79*H), (0.06, 0.06, 0.06), u=8, v=5)
    # asta y bandera de papel (pantli)
    hx, hy, hz = 0, -0.86, z0 + 0.55*H
    d.cyl('Madera_Vigas', 0.08, 6.3, T(hx, hy, 3.15), segs=10)
    d.bx('Pintura_Blanca', 0.08, 1.3, hy - 0.03, hy + 0.03, 4.9, 6.2)
    for i in range(3):
        d.bx('Pintura_Roja', 0.08, 1.3, hy - 0.05, hy - 0.03, 5.05 + i*0.42, 5.2 + i*0.42)
    for i in range(4):
        d.plumon('Pintura_Blanca', 0.12, T(0.2 + i*0.33, hy, 4.85))
    det = detalles(d, name, coll)
    return [masa] + det


# ---------------- 6: Tlaloc ----------------
def tocado_plumas(d, M, n=7, L=2.2, W=0.5, abre=70, cols=('Plumas_Verde', 'Pintura_Turquesa')):
    """abanico de plumas de quetzal hacia arriba, detras de la cabeza (M en la base del abanico)"""
    for i in range(n):
        a = -abre/2 + abre*i/(n-1)
        d.pluma(cols[i % 2], L*(1 - 0.12*abs(a)/abre*2), W, 0.12, M @ RY(a) @ RY(180) @ RX(8))

def tlaloc(coll, name='Idolo_Tlaloc'):
    H = 7.2; z0 = 0.4
    k = EKit()
    p = cuerpo(k, H, {'codo_der': (0.27, -0.02, 0.6), 'mano_der': (0.27, -0.14, 0.53),
                      'codo_izq': (-0.25, -0.05, 0.58), 'mano_izq': (-0.11, -0.19, 0.55)}, M=T(0, 0, z0), ancho=1.08)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Azul', voxel=0.05, suave=4, desg=0.015)
    d = EKit(); base(d, 3.4, 2.6, z0)
    cx, cy, cz = p['cabeza']; cz += z0
    hc = 0.1*H
    mascara_tlaloc(d, T(0, cy - 0.1*H - 0.05, cz + 0.02), s=0.48, aro='Pintura_Turquesa', banda='Pintura_Turquesa', boca='Pintura_Roja')
    # tocado: banda roja, garzas (plumones blancos) y abanico de quetzal
    d.tubeR('Pintura_Roja', [(1.05*hc*math.cos(a), 1.05*hc*math.sin(a) + cy, cz + 0.55*hc) for a in [i*2*math.pi/24 for i in range(25)]], [0.14]*25, segs=6)
    for i in range(7):
        a = math.radians(200 + i*23)
        d.plumon('Pintura_Blanca', 0.2, T(1.0*hc*math.cos(a), 1.0*hc*math.sin(a) + cy, cz + 0.8*hc))
    tocado_plumas(d, T(0, cy + 0.45, cz + 0.6*hc), n=9, L=2.4, W=0.5, abre=100)
    for sx in (-1, 1):  # orejeras de jade con colgante
        d.disco('Pintura_Turquesa', 0.24, 0.14, T(sx*0.75, cy, cz - 0.05) @ RZ(sx*90))
        d.bx('Pintura_Blanca', -0.05, 0.05, -0.05, 0.05, -0.5, 0, M=T(sx*0.8, cy, cz - 0.2))
    # collar de jade y pectoral
    for i in range(13):
        a = math.radians(195 + i*12.5)
        d.ell('Pintura_Turquesa', (0.62*math.cos(a), 0.55*math.sin(a) - 0.02, z0 + 0.78*H), (0.11, 0.11, 0.11), u=8, v=5)
    d.disco('Pintura_Amarilla', 0.35, 0.1, T(0, -0.72, z0 + 0.7*H))
    # maxtlatl azul con borde blanco y faldellin
    d.tubeR('Pintura_Turquesa', [(0, 0, z0 + 0.49*H), (0, 0, z0 + 0.56*H)], [0.17*H, 0.162*H], segs=24, sq=(1.08, 0.74))
    d.bx('Pintura_Turquesa', -0.32, 0.32, -0.95, -0.8, z0 + 0.3*H, z0 + 0.53*H, bev=0.05)
    d.bx('Pintura_Blanca', -0.32, 0.32, -0.98, -0.93, z0 + 0.3*H, z0 + 0.34*H)
    for sx in (-1, 1):  # sandalias y brazaletes
        d.bx('Pintura_Blanca', sx*0.62 - 0.4, sx*0.62 + 0.4, -0.95, 0.55, z0, z0 + 0.12, bev=0.04)
        d.anillo('Pintura_Turquesa', 0.36, 0.09, T(sx*0.68, -0.05, z0 + 0.26*H) @ RX(90), segs=20)
    # baston de rayo (serpiente en zigzag dorada) en la mano derecha
    hx, hy, hz = p['mano_der']; hz += z0
    pts = [(hx, hy, hz - 2.4), (hx, hy - 0.4, hz - 1.6), (hx, hy + 0.2, hz - 0.8), (hx, hy, hz), (hx, hy - 0.45, hz + 0.9), (hx, hy + 0.25, hz + 1.7), (hx, hy - 0.2, hz + 2.4)]
    d.tubeR('Pintura_Amarilla', pts, [0.16, 0.17, 0.17, 0.17, 0.16, 0.14, 0.18], segs=8)
    d.ell('Pintura_Amarilla', (hx, hy - 0.3, hz + 2.55), (0.22, 0.4, 0.22))
    d.cone('Pintura_Roja', 0.1, 0.5, T(hx, hy - 0.65, hz + 2.55) @ RX(90), segs=6)
    # vasija en la mano izquierda
    hx, hy, hz = p['mano_izq']; hz += z0
    d.lathe('Pintura_Turquesa', [(0, -0.55), (0.35, -0.5), (0.5, -0.2), (0.45, 0.15), (0.32, 0.3), (0.38, 0.45), (0.0, 0.42)], T(hx + 0.1, hy - 0.35, hz), segs=20)
    d.anillo('Pintura_Roja', 0.38, 0.05, T(hx + 0.1, hy - 0.35, hz + 0.44) @ RX(90), segs=20)
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 7: Huitzilopochtli ----------------
def huitzilopochtli(coll, name='Idolo_Huitzilopochtli'):
    H = 7.2; z0 = 0.4
    k = EKit()
    p = cuerpo(k, H, {'codo_der': (0.27, -0.02, 0.6), 'mano_der': (0.27, -0.14, 0.53),
                      'codo_izq': (-0.26, -0.08, 0.6), 'mano_izq': (-0.25, -0.2, 0.62)}, M=T(0, 0, z0), ancho=1.08)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Azul', voxel=0.05, suave=4, desg=0.015)
    d = EKit(); base(d, 3.4, 2.6, z0, acento='Pintura_Roja')
    cx, cy, cz = p['cabeza']; cz += z0; hc = 0.1*H
    ojos(d, (cx, cy, cz), H)
    # franjas amarillas y azules en la cara
    for i, col in enumerate(('Pintura_Amarilla', 'Pintura_Azul', 'Pintura_Amarilla', 'Pintura_Azul', 'Pintura_Amarilla')):
        z = cz + 0.06*H - i*0.032*H
        d.bx(col, -0.5, 0.5, cy - 0.66, cy - 0.56, z - 0.07, z + 0.07, bev=0.02, taper=None)
    ojos(d, (cx, cy - 0.03, cz), H)
    # yelmo de colibri: cabeza del ave sobre la del dios, pico largo al frente
    d.ell('Plumas_Verde', (cx, cy + 0.05, cz + 0.55*hc), (1.12*hc, 1.12*hc, 0.75*hc), u=24, v=12)
    d.tubeR('Pintura_Negra', [(cx, cy - 0.95*hc, cz + 0.75*hc), (cx, cy - 1.8*hc, cz + 0.85*hc), (cx, cy - 2.6*hc, cz + 0.7*hc)], [0.12, 0.08, 0.02], segs=8)
    for sx in (-1, 1):
        d.ell('Pintura_Blanca', (cx + sx*0.45*hc, cy - 0.7*hc, cz + 0.95*hc), (0.12, 0.1, 0.12))
        d.ell('Pintura_Negra', (cx + sx*0.46*hc, cy - 0.78*hc, cz + 0.95*hc), (0.06, 0.05, 0.06))
    for i in range(10):   # plumas del yelmo
        a = math.radians(i*36)
        d.pluma('Pintura_Turquesa' if i % 2 else 'Plumas_Verde', 0.6, 0.3, 0.08, T(cx + 1.0*hc*math.cos(a), cy + 1.0*hc*math.sin(a) + 0.05, cz + 0.4*hc) @ RZ(math.degrees(a) + 90))
    tocado_plumas(d, T(0, cy + 0.55, cz + 0.8*hc), n=9, L=2.6, W=0.5, abre=100)
    # orejeras y collar
    for sx in (-1, 1):
        d.disco('Pintura_Amarilla', 0.22, 0.14, T(sx*0.75, cy, cz - 0.05) @ RZ(sx*90))
    for i in range(13):
        a = math.radians(195 + i*12.5)
        d.ell('Pintura_Amarilla', (0.62*math.cos(a), 0.55*math.sin(a) - 0.02, z0 + 0.78*H), (0.1, 0.1, 0.1), u=8, v=5)
    # maxtlatl y capa corta
    d.tubeR('Pintura_Roja', [(0, 0, z0 + 0.49*H), (0, 0, z0 + 0.56*H)], [0.17*H, 0.162*H], segs=24, sq=(1.08, 0.74))
    d.bx('Pintura_Roja', -0.32, 0.32, -0.95, -0.8, z0 + 0.3*H, z0 + 0.53*H, bev=0.05)
    d.bx('Pintura_Amarilla', -0.32, 0.32, -0.98, -0.93, z0 + 0.3*H, z0 + 0.34*H)
    d.bx('Pintura_Amarilla', -1.1, 1.1, 0.35, 0.6, z0 + 0.42*H, z0 + 0.77*H, bev=0.1, taper=(0.85, 1))
    for sx in (-1, 1):
        d.bx('Pintura_Blanca', sx*0.62 - 0.4, sx*0.62 + 0.4, -0.95, 0.55, z0, z0 + 0.12, bev=0.04)
    # plumas de colibri en la pierna izquierda
    for i in range(6):
        a = math.radians(i*60)
        d.pluma('Plumas_Verde', 0.6, 0.28, 0.07, T(-0.62 + 0.42*math.cos(a), 0.42*math.sin(a), z0 + 0.12*H + 0.55) @ RZ(math.degrees(a) + 90) @ RX(180))
    # chimalli en el brazo izquierdo
    hx, hy, hz = p['mano_izq']; hz += z0
    chimalli(d, T(hx - 0.15, hy - 0.35, hz + 0.1) @ RZ(-15), R=1.3, dardos=True)
    # xiuhcoatl (serpiente de fuego) en la mano derecha
    hx, hy, hz = p['mano_der']; hz += z0
    pts = []; rad = []
    for i in range(16):
        t = i/15; z = hz - 2.3 + 4.6*t
        pts.append((hx + 0.18*math.sin(t*12), hy + 0.18*math.cos(t*12), z)); rad.append(0.17 - 0.06*t)
    d.tubeR('Pintura_Turquesa', pts, rad, segs=8)
    for i in range(8):
        z = hz - 2.0 + i*0.55
        d.anillo('Pintura_Roja', 0.2, 0.05, T(hx, hy, z) @ RX(90), segs=12)
    tz = hz + 2.4
    d.bx('Pintura_Turquesa', hx - 0.25, hx + 0.25, hy - 0.75, hy + 0.2, tz - 0.22, tz + 0.25, bev=0.08)  # cabeza
    d.voluta('Pintura_Turquesa', 0.3, 1.2, 0.08, T(hx, hy - 0.8, tz + 0.45) @ RZ(90))                 # hocico enroscado
    d.ell('Pintura_Amarilla', (hx, hy - 0.8, tz + 0.5), (0.12, 0.12, 0.12))
    for sx in (-1, 1):
        d.ell('Pintura_Blanca', (hx + sx*0.25, hy - 0.4, tz + 0.12), (0.06, 0.09, 0.09))
    d.cone('Pintura_Amarilla', 0.15, 0.7, T(hx, hy + 0.1, tz + 0.2) @ RX(-30), segs=6)
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 8: Chac Mool ----------------
def chac_mool(coll, name='Chac_Mool'):
    k = EKit(); zb = 0.7
    k.tubeR('m', [(1.4, 0, zb + 0.95), (0.3, 0, zb + 1.5), (-1.0, 0, zb + 2.15), (-1.9, 0, zb + 2.6)], [1.0, 1.05, 1.1, 0.95], segs=16, sq=(1.0, 1.25))
    k.ell('m', (-2.75, -0.15, zb + 3.25), (0.85, 0.85, 0.92))                     # cabeza
    k.tubeR('m', [(-2.1, 0, zb + 2.55), (-2.6, -0.05, zb + 3.0)], [0.42, 0.4], segs=10)   # cuello
    k.ell('m', (-2.8, -0.95, zb + 3.15), (0.2, 0.25, 0.3))                        # nariz (cara al frente -Y)
    k.ell('m', (-2.75, -0.85, zb + 2.75), (0.4, 0.2, 0.2))                        # barbilla/labios
    for sy in (-1, 1):
        sh = (-1.85, sy*1.05, zb + 2.75)
        k.ell('m', sh, (0.5, 0.45, 0.45))
        k.tubeR('m', [sh, (-2.35, sy*1.35, zb + 0.6)], [0.38, 0.33], segs=10)       # brazo al codo en el piso
        k.ell('m', (-2.35, sy*1.35, zb + 0.5), (0.4, 0.35, 0.3))
        k.tubeR('m', [(-2.35, sy*1.35, zb + 0.55), (-0.75, sy*0.95, zb + 2.95)], [0.32, 0.28], segs=10)  # antebrazo al cuenco
        k.tubeR('m', [(1.2, sy*0.62, zb + 0.95), (2.6, sy*0.72, zb + 3.0)], [0.62, 0.45], segs=12)       # muslo
        k.ell('m', (2.65, sy*0.72, zb + 3.0), (0.5, 0.5, 0.5))
        k.tubeR('m', [(2.65, sy*0.72, zb + 3.0), (3.65, sy*0.7, zb + 0.55)], [0.45, 0.33], segs=12)       # pantorrilla
        k.ell('m', (3.95, sy*0.7, zb + 0.35), (0.65, 0.38, 0.3))                                          # pie
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Ocre_Piel', voxel=0.05, suave=4, desg=0.02)
    d = EKit()
    d.bx('Estuco_Caliza', -3.9, 4.8, -2.0, 2.0, 0, zb, bev=0.1)
    d.bx('Pintura_Azul', -3.95, 4.85, -2.05, -1.95, 0.15, 0.3)
    # cuenco sobre el vientre con ofrendas (mazorcas, flores y copal)
    B = T(-0.55, 0, zb + 2.95) @ RY(-28)
    d.lathe('Estuco_Caliza', [(0, 0), (0.75, 0.02), (0.95, 0.35), (0.98, 0.45), (0.8, 0.42), (0, 0.3)], B, segs=28)
    d.anillo('Pintura_Azul', 0.96, 0.06, B @ T(0, 0, 0.42) @ RX(90), segs=28)
    for i in range(3):
        a = i*2.1
        d.ell('Pintura_Amarilla', (0.4*math.cos(a), 0.4*math.sin(a), 0.55), (0.42, 0.14, 0.14), B @ RZ(math.degrees(a)), 12, 8)
    for (x, y, c) in ((0.0, 0.0, 'Pintura_Blanca'), (-0.45, 0.35, 'Pintura_Rosa'), (0.4, -0.4, 'Pintura_Azul')):
        for j in range(5):
            a = j*2*math.pi/5
            d.ell(c, (x + 0.14*math.cos(a), y + 0.14*math.sin(a), 0.62), (0.11, 0.11, 0.05), B, 8, 5)
        d.ell('Pintura_Amarilla', (x, y, 0.65), (0.06, 0.06, 0.05), B, 8, 5)
    # cara: ojos, orejeras, tocado
    for sx in (-1, 1):
        d.ell('Pintura_Blanca', (-2.75 + sx*0.32, -0.78, zb + 3.38), (0.18, 0.08, 0.1), u=10, v=6)
        d.ell('Pintura_Negra', (-2.75 + sx*0.32, -0.84, zb + 3.38), (0.07, 0.04, 0.07), u=8, v=5)
        d.disco('Pintura_Turquesa', 0.32, 0.12, T(-2.75, -0.15 + sx*0.86, zb + 3.15) @ RZ(90 + 90*sx) @ RZ(90))
    d.tubeR('Pintura_Azul', [(-2.75 + 0.9*math.cos(a), -0.15 + 0.9*math.sin(a), zb + 3.75) for a in [i*2*math.pi/20 for i in range(21)]], [0.13]*21, segs=6)
    d.ell('Pintura_Negra', (-2.78, -0.1, zb + 3.85), (0.8, 0.8, 0.35))   # cabello
    # pectoral, brazaletes, ajorcas y sandalias
    d.disco('Pintura_Turquesa', 0.38, 0.1, T(-1.75, -0.95, zb + 2.6) @ RX(-35))
    for sy in (-1, 1):
        d.anillo('Pintura_Azul', 0.36, 0.08, T(-1.3, sy*1.05, zb + 1.45) @ RZ(55), segs=16)
        d.anillo('Pintura_Azul', 0.4, 0.08, T(3.55, sy*0.7, zb + 0.85) @ RZ(90) @ RX(15), segs=16)
        d.bx('Pintura_Blanca', 3.35, 4.65, sy*0.7 - 0.42, sy*0.7 + 0.42, zb, zb + 0.12, bev=0.04)
    d.tubeR('Pintura_Blanca', [(1.5, 0, zb + 0.9), (0.6, 0, zb + 1.35)], [1.02, 1.07], segs=16, sq=(1.02, 1.27))   # maxtlatl
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 9: brasero monumental del mono ----------------
def brasero_mono(coll, name='Brasero_Mono'):
    k = EKit()
    prof = [(0, 0), (1.7, 0), (1.75, 0.5), (1.35, 0.7), (1.2, 1.6), (1.45, 2.4), (2.1, 3.6), (2.5, 4.6), (2.55, 5.1), (2.35, 5.25), (2.1, 5.15), (1.95, 4.75), (1.0, 4.45), (0.0, 4.4)]
    k.lathe('m', prof, segs=40)
    masa = fundir(k, name + '_Masa', coll, 'Estuco_Caliza', voxel=0.05, suave=2, desg=0.02)
    d = EKit()
    d.lathe('Interior_Oscuro', [(1.9, 4.72), (1.0, 4.47), (0, 4.43)], segs=40)
    for z, r in ((0.55, 1.78), (4.95, 2.6), (1.65, 1.24)):
        d.anillo('Pintura_Roja', r, 0.12, T(0, 0, z) @ RX(90), segs=48)
    for i in range(16):   # picos del borde (como los braseros reales)
        a = 2*math.pi*i/16
        d.cone('Pintura_Roja', 0.2, 0.6, T(2.3*math.cos(a), 2.3*math.sin(a), 4.3) @ R(Vector((-math.sin(a), math.cos(a), 0)), 90), segs=6)
    # el mono (nudo) al frente
    F = T(0, -2.1, 3.0) @ RX(-22)
    d.ell('Pintura_Roja', (0, -0.15, 0), (0.5, 0.35, 0.45), F)
    for sx in (-1, 1):
        d.anillo('Pintura_Roja', 0.62, 0.2, F @ T(sx*0.95, 0, 0.1) @ S(1.2, 1, 0.8), segs=24, tsegs=8)
        d.anillo('Pintura_Blanca', 0.62, 0.06, F @ T(sx*0.95, -0.18, 0.1) @ S(1.2, 1, 0.8), segs=24)
        d.tubeR('Pintura_Roja', [(sx*0.25, -0.1, -0.2), (sx*0.5, -0.12, -0.9), (sx*0.55, -0.1, -1.5)], [0.22, 0.24, 0.3], F, segs=8, sq=(1.0, 0.45))
        d.bx('Pintura_Blanca', sx*0.55 - 0.3, sx*0.55 + 0.3, -0.2, 0.0, -1.75, -1.55, M=F)
    for sx in (-1, 1):   # asas
        d.anillo('Estuco_Caliza', 0.45, 0.16, T(sx*2.15, 0, 3.4) @ RZ(90), segs=16, tsegs=8)
    # brasas
    for i in range(14):
        a = i*2.4; r = 0.4 + (i % 4)*0.4
        d.ell('Fuego_Brasa' if i % 3 else 'Pintura_Negra', (r*math.cos(a), r*math.sin(a), 4.6), (0.38, 0.32, 0.26), u=8, v=5)
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 10: Coyolxauhqui (version Mild, figura completa) ----------------
def coyolxauhqui(coll, name='Coyolxauhqui'):
    Rd = 7.5; zt = 1.0
    k = EKit(); k.cyl('m', Rd, zt, T(0, 0, zt/2), segs=64)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Roja', voxel=0.07, suave=2, desg=0.03)
    d = EKit(); Y = 'Pintura_Amarilla'
    d0 = EKit(); d0.tubeR(Y, [(Rd*0.96*math.cos(a), Rd*0.96*math.sin(a), zt) for a in [i*2*math.pi/72 for i in range(73)]], [0.22]*73, segs=6)
    aro = detalles(d0, name + '_Aro', coll)
    d.bm = {}; d.G = S(1.12, 1.12, 1.0)
    def rel(c, pts, r, h=0.7):
        rr = [r]*len(pts) if isinstance(r, float) else r
        d.tubeR(c, [(x, y, zt + 0.15) for x, y in pts], [v*1.3 for v in rr], segs=10, sq=(1.0, h))
    def blob(c, x, y, rx, ry, h=0.28, rot=0):
        d.ell(c, (0, 0, 0), (rx*1.2, ry*1.2, h*1.5), T(x, y, zt + 0.05) @ RZ(rot), 20, 8)
    # torso, cadera y falda
    blob(Y, 0.2, -0.2, 1.45, 1.05, 0.32, 25)
    blob('Pintura_Blanca', 0.9, -0.9, 1.2, 0.85, 0.26, 25)
    # cinturon de serpiente
    rel('Pintura_Turquesa', [(-0.6, -1.4), (0.3, -0.85), (1.2, -0.25), (1.85, 0.25)], 0.22)
    d.ell('Pintura_Turquesa', (2.05, 0.35, zt + 0.22), (0.35, 0.28, 0.2))
    # cabeza de perfil arriba a la izquierda
    blob(Y, -2.3, 2.1, 1.2, 1.15, 0.35)
    rel('Pintura_Negra', [(-3.2, 2.9), (-2.4, 3.35), (-1.5, 3.0)], 0.3)               # cabello
    for i in range(5):
        a = math.radians(110 + i*30)
        d.plumon('Pintura_Blanca', 0.32, T(-2.3 + 1.5*math.cos(a), 2.1 + 1.5*math.sin(a), zt + 0.2))
    d.disco('Pintura_Turquesa', 0.45, 0.2, T(-2.0, 2.0, zt + 0.42) @ RX(-90))       # orejera
    d.disco('Pintura_Blanca', 0.28, 0.2, T(-2.7, 1.55, zt + 0.42) @ RX(-90))         # cascabel en la mejilla
    d.bx('Pintura_Negra', -2.9, -2.5, 1.52, 1.58, zt + 0.35, zt + 0.5)
    d.ell('Pintura_Blanca', (-2.75, 2.35, zt + 0.42), (0.22, 0.12, 0.06))            # ojo
    d.ell('Pintura_Negra', (-2.8, 2.35, zt + 0.46), (0.09, 0.08, 0.04))
    rel(Y, [(-1.2, 1.1), (-0.6, 0.5)], 0.45)                                          # cuello
    # brazos (uno arriba, otro abajo) con brazaletes
    rel(Y, [(-0.6, 0.6), (-1.4, -0.4), (-2.6, -0.1), (-3.6, 0.8)], [0.5, 0.48, 0.44, 0.42])
    blob(Y, -3.9, 1.1, 0.55, 0.45, 0.25)
    rel(Y, [(1.0, 0.7), (1.6, 2.0), (2.9, 2.6), (3.7, 3.6)], [0.5, 0.48, 0.44, 0.42])
    blob(Y, 3.95, 3.95, 0.55, 0.45, 0.25)
    for (x, y) in ((-2.6, -0.1), (2.9, 2.6)):
        d.tubeR('Pintura_Turquesa', [(x - 0.1, y - 0.5, zt + 0.35), (x + 0.1, y + 0.5, zt + 0.35)], [0.22, 0.22], segs=8)
    # piernas en carrera, rodillas dobladas, sandalias
    rel(Y, [(1.2, -1.0), (2.6, -2.1), (2.0, -3.7), (3.2, -4.9)], [0.62, 0.55, 0.48, 0.42])
    rel(Y, [(0.0, -1.5), (-1.2, -3.0), (0.3, -4.1), (-0.2, -5.6)], [0.62, 0.55, 0.48, 0.42])
    for (x, y, r) in ((3.4, -5.15, -40), (-0.25, -5.95, 0)):
        blob('Pintura_Blanca', x, y, 0.6, 0.4, 0.22, r)
    for (x, y) in ((2.6, -2.1), (-1.2, -3.0)):   # rodilleras con cascabel
        d.ell('Pintura_Turquesa', (x, y, zt + 0.42), (0.4, 0.4, 0.18))
    # adornos del fondo: cuentas de luna (plumones) en el campo
    for (x, y) in ((4.6, 0.2), (-4.8, -2.6), (3.6, -1.6), (-4.4, 3.3), (1.0, 5.2), (-3.0, -4.8), (5.2, -3.2)):
        d.plumon('Pintura_Blanca', 0.3, T(x, y, zt + 0.15))
    det = detalles(d, name, coll)
    return [masa] + aro + det

def cabeza_tlaloc(coll):
    return cabeza_serpiente(coll, 'Cabeza_Serpiente_Tlaloc', acento='Pintura_Azul', ojo_aro='Pintura_Azul')
def cabeza_huitz(coll):
    return cabeza_serpiente(coll, 'Cabeza_Serpiente_Huitzilopochtli', acento='Pintura_Roja', ojo_aro='Pintura_Amarilla')

CONSTRUCTORES = {'Cabeza_Serpiente_Tlaloc': cabeza_tlaloc, 'Cabeza_Serpiente_Huitzilopochtli': cabeza_huitz, 'Medallon_Tlaloc': medallon_tlaloc, 'Medallon_Solar': medallon_solar,
                 'Vasija_Tlaloc': vasija_tlaloc, 'Portaestandarte': portaestandarte,
                 'Idolo_Tlaloc': tlaloc, 'Idolo_Huitzilopochtli': huitzilopochtli, 'Chac_Mool': chac_mool,
                 'Brasero_Mono': brasero_mono, 'Coyolxauhqui': coyolxauhqui}
