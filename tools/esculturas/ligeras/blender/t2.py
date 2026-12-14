# Tanda 2: templo de Ehecatl-Quetzalcoatl y calmecac
import math
from ek import *
from t1 import cabeza_serpiente, base, tocado_plumas

# ---------------- 11: cabeza de serpiente emplumada ----------------
def serpiente_emplumada(coll, name='Cabeza_Serpiente_Emplumada'):
    G = S(0.85)
    objs = cabeza_serpiente(coll, name, pint='Estuco_Caliza', acento='Pintura_Roja', ojo_aro='Pintura_Azul', G=G)
    d = EKit(G)
    # corola de plumas alrededor del cuello (estilo Teotihuacan/Xochicalco)
    cx, cz = 0.0, 2.9
    for anillo_i, (rr, L, n) in enumerate(((3.6, 2.6, 20), (4.4, 2.4, 24))):
        for i in range(n):
            a = 2*math.pi*(i + 0.5*anillo_i)/n
            x = cx + rr*math.cos(a); z = cz + rr*math.sin(a)
            if z < 0.2: continue
            col = ('Pintura_Azul', 'Pintura_Blanca', 'Pintura_Roja')[(i + anillo_i) % 3]
            d.pluma(col, L, 1.0, 0.25, T(x, 3.6 + 0.3*anillo_i, z) @ RY(-(math.degrees(a) + 90)) @ RX(15))
    for i in range(18):   # chalchihuites del borde interno
        a = 2*math.pi*i/18
        x = 3.2*math.cos(a); z = cz + 3.2*math.sin(a)
        if z < 0.3: continue
        d.ell('Pintura_Blanca', (x, 3.55, z), (0.3, 0.2, 0.3), u=10, v=6)
    return objs + detalles(d, name + '_Corola', coll)

# ---------------- 12: Ehecatl ----------------
def ehecatl(coll, name='Idolo_Ehecatl'):
    H = 7.0; z0 = 0.4
    k = EKit()
    p = cuerpo(k, H, {'codo_der': (0.25, -0.05, 0.6), 'mano_der': (0.16, -0.18, 0.66),
                      'codo_izq': (-0.25, -0.02, 0.58), 'mano_izq': (-0.24, -0.12, 0.47)}, M=T(0, 0, z0), ancho=1.05)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Negra', voxel=0.05, suave=4, desg=0.015)
    d = EKit(); base(d, 3.2, 2.6, z0)
    cx, cy, cz = p['cabeza']; cz += z0; hc = 0.1*H
    ojos(d, (cx, cy, cz + 0.05), H)
    # mascara bucal de pico (roja) sobre boca y nariz
    d.tubeR('Pintura_Roja', [(0, cy - 0.5, cz - 0.12), (0, cy - 0.9, cz - 0.15), (0, cy - 1.35, cz - 0.25)], [0.32, 0.27, 0.12], segs=12, sq=(1.25, 0.8))
    d.tubeR('Pintura_Roja', [(0, cy - 0.5, cz - 0.33), (0, cy - 0.85, cz - 0.34), (0, cy - 1.2, cz - 0.36)], [0.22, 0.18, 0.08], segs=10, sq=(1.2, 0.6))
    d.bx('Interior_Oscuro', -0.15, 0.15, cy - 1.0, cy - 0.55, cz - 0.3, cz - 0.24)
    for i in range(5):   # colmillitos del pico
        d.cone('Pintura_Blanca', 0.04, 0.12, T(-0.16 + i*0.08, cy - 0.9, cz - 0.24) @ RX(180), segs=5)
    # gorro conico (copilli) con piel de ocelote y banda
    zc = cz + 0.75*hc
    d.cyl('Pintura_Amarilla', 0.85*hc, 1.9, T(0, cy + 0.05, zc + 0.95), segs=28, r2=0.45*hc)
    for i in range(16):
        a = i*2.4; zz = zc + 0.2 + (i % 5)*0.33
        rr = 0.85*hc - (zz - zc)/1.9*0.4*hc
        d.ell('Pintura_Negra', (rr*math.cos(a), cy + 0.05 + rr*math.sin(a), zz), (0.11, 0.11, 0.11), u=8, v=5)
    d.anillo('Pintura_Azul', 0.88*hc, 0.12, T(0, cy + 0.05, zc + 0.05) @ RX(90), segs=32)
    tocado_plumas(d, T(0, cy + 0.5, zc + 0.5), n=7, L=1.8, W=0.4, abre=80, cols=('Pintura_Negra', 'Pintura_Blanca'))
    # orejeras de concha curvas (epcololli)
    for sx in (-1, 1):
        d.disco('Pintura_Blanca', 0.2, 0.12, T(sx*0.72, cy, cz) @ RZ(sx*90))
        d.tubeR('Pintura_Blanca', [(sx*0.78, cy, cz - 0.1), (sx*0.85, cy - 0.15, cz - 0.45), (sx*0.78, cy - 0.35, cz - 0.6)], [0.08, 0.08, 0.04], segs=6)
    # joya del viento: caracol cortado en el pecho
    Pp = T(0, -0.82, z0 + 0.7*H)
    d.disco('Pintura_Blanca', 0.55, 0.12, Pp)
    d.voluta('Pintura_Rosa', 0.45, 1.6, 0.08, Pp @ T(0, -0.12, 0), n=40)
    for i in range(5):
        d.tubeR('Pintura_Blanca', [(-0.4 + i*0.2, -0.82, z0 + 0.7*H - 0.5), (-0.45 + i*0.22, -0.84, z0 + 0.7*H - 0.95)], [0.05, 0.03], segs=5)
    # maxtlatl rojo-blanco
    d.tubeR('Pintura_Roja', [(0, 0, z0 + 0.49*H), (0, 0, z0 + 0.56*H)], [0.165*H, 0.158*H], segs=24, sq=(1.05, 0.74))
    d.bx('Pintura_Blanca', -0.3, 0.3, -0.93, -0.78, z0 + 0.3*H, z0 + 0.53*H, bev=0.05)
    for sx in (-1, 1):
        d.bx('Pintura_Roja', sx*0.6 - 0.38, sx*0.6 + 0.38, -0.92, 0.55, z0, z0 + 0.12, bev=0.04)
        d.anillo('Pintura_Blanca', 0.34, 0.08, T(sx*0.64, -0.05, z0 + 0.26*H) @ RX(90), segs=20)
    # mano derecha sopla: sostiene un caracol (atecocolli)
    hx, hy, hz = p['mano_der']; hz += z0
    d.lathe('Pintura_Blanca', [(0, 0), (0.25, 0.1), (0.3, 0.4), (0.18, 0.8), (0, 0.95)], T(hx + 0.1, hy - 0.2, hz) @ RX(-60), segs=14)
    d.voluta('Pintura_Rosa', 0.25, 1.5, 0.05, T(hx + 0.12, hy - 0.48, hz + 0.25) @ RX(-60), n=24)
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 13: portada de fauces de serpiente ----------------
def portada_serpiente(coll, name='Portada_Serpiente'):
    W2 = 11.0; Hh = 20.0; vano = 3.6; vh = 12.0
    k = EKit()
    k.bx('m', -W2, -vano, 0, 3.0, 0, Hh - 6, bev=0.5, seg=2)          # quijada izquierda
    k.bx('m', vano, W2, 0, 3.0, 0, Hh - 6, bev=0.5, seg=2)
    k.bx('m', -W2, W2, -1.5, 3.0, vh, Hh, bev=0.6, seg=2)              # mandibula superior
    k.bx('m', -W2 + 0.8, W2 - 0.8, -4.2, 0.0, vh + 1.0, Hh - 1.6, bev=0.9, seg=3, taper=(0.92, 1))  # hocico saliente
    for sx in (-1, 1):
        k.ell('m', (sx*5.8, -2.6, Hh - 1.4), (2.6, 2.2, 1.6))           # cejas
        k.ell('m', (sx*7.5, -3.0, vh + 2.0), (2.2, 1.4, 1.4))           # carrillos
    masa = fundir(k, name + '_Masa', coll, 'Estuco_Caliza', voxel=0.11, suave=3, desg=0.05)
    d = EKit()
    d.bx('Interior_Oscuro', -vano + 0.05, vano - 0.05, 0.5, 3.0, 0, vh)     # vano de la puerta
    # labio superior rojo con dientes sobre el vano
    d.bx('Pintura_Roja', -W2 + 0.6, W2 - 0.6, -4.4, -0.2, vh + 0.6, vh + 1.3, bev=0.15)
    for sx in (-1, 1):
        d.colmillo('Pintura_Blanca', 4.0, 0.75, T(sx*(vano + 0.6), -3.6, vh + 0.8), curva=-0.25, segs=10)
        for i in range(4):
            d.cone('Pintura_Blanca', 0.35, 1.1, T(sx*(vano + 2.0 + i*1.5), -3.8, vh + 0.7) @ RX(180), segs=6)
        for i in range(2):
            d.cone('Pintura_Blanca', 0.3, 0.9, T(sx*(0.8 + i*1.4), -3.9, vh + 0.7) @ RX(180), segs=6)
        # ojos grandes con aro amarillo
        E = T(sx*5.8, -4.0, Hh - 3.4)
        d.ell('Pintura_Blanca', (0, 0, 0), (1.5, 0.7, 1.3), E, 24, 12)
        d.ell('Pintura_Negra', (0, -0.6, 0), (0.6, 0.25, 0.6), E, 16, 8)
        d.anillo('Pintura_Azul', 1.65, 0.3, E @ S(1, 1, 0.88), segs=36, tsegs=8)
        d.voluta('Pintura_Roja', 1.6, 1.6, 0.3, T(sx*8.6, -2.2, Hh - 1.6), n=50, segs=8)   # voluta de ceja
        d.voluta('Pintura_Roja', 0.9, 1.4, 0.22, T(sx*2.2, -4.35, vh + 4.6), n=40)          # narices
        # escamas en las quijadas
        for r in range(6):
            for c in range(2):
                x = sx*(vano + 1.6 + c*2.8 + (r % 2)*1.4); z = 1.4 + r*1.75
                if abs(x) > W2 - 0.8: continue
                d.bx('Pintura_Azul' if (r + c) % 2 else 'Pintura_Blanca', x - 1.1, x + 1.1, -0.25, 0.05, z - 0.65, z + 0.65, bev=0.2, seg=2)
    # cresta de plumas arriba
    for i in range(15):
        x = -W2 + 1 + i*(2*W2 - 2)/14
        col = ('Pintura_Azul', 'Pintura_Blanca', 'Pintura_Roja')[i % 3]
        d.pluma(col, 3.5 - 0.6*abs(x)/W2, 1.5, 0.35, T(x, 0.6, Hh - 0.4) @ RY(180) @ RX(-10))
    # mandibula inferior = umbral con dientes y lengua bifida que sale como escalon
    d.bx('Estuco_Caliza', -W2 + 0.5, W2 - 0.5, -3.0, 0.6, 0, 1.0, bev=0.3, seg=2)
    for i in range(8):
        x = -W2 + 2 + i*((2*W2 - 4)/7)
        if abs(x) < vano: continue
        d.cone('Pintura_Blanca', 0.3, 0.9, T(x, -2.6, 1.0), segs=6)
    d.tubeR('Pintura_Roja', [(0, 0.5, 0.95), (0, -3.0, 0.95), (0, -5.0, 0.55), (0, -6.5, 0.2)], [2.2, 2.2, 1.9, 1.6], segs=12, sq=(1.0, 0.22))
    for sx in (-1, 1):
        d.tubeR('Pintura_Roja', [(0, -6.3, 0.2), (sx*1.2, -7.6, 0.18), (sx*2.2, -8.6, 0.15)], [1.4, 0.9, 0.2], segs=8, sq=(1.0, 0.22))
    det = detalles(d, name, coll)
    return [masa] + det

# ---------------- 14: Quetzalcoatl enroscado ----------------
def quetzalcoatl_enroscado(coll, name='Quetzalcoatl_Enroscado'):
    k = EKit(); pts = []; rad = []
    n = 90; vueltas = 2.6
    for i in range(n + 1):
        t = i/n; a = 2*math.pi*vueltas*t - math.pi/2
        r = 1.9 - 0.25*t; z = 0.95 + 3.0*t
        pts.append((r*math.cos(a), r*math.sin(a), z)); rad.append(0.25 + 0.55*min(1, t*3))
    k.tubeR('m', pts, rad, segs=14)
    # cuello que sube al frente
    nk = [pts[-1], (0.6, -1.6, 4.4), (0.0, -1.7, 4.9)]
    k.tubeR('m', nk, [rad[-1], 0.75, 0.7], segs=14)
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Teal', voxel=0.05, suave=4, desg=0.01)
    d = EKit()
    d.cyl('Estuco_Caliza', 2.7, 0.5, T(0, 0, 0.25), segs=40)
    d.anillo('Pintura_Guinda', 2.7, 0.1, T(0, 0, 0.42) @ RX(90), segs=48)
    # plumas a lo largo del cuerpo (escamas de pluma)
    for i in range(6, n, 2):
        p0 = Vector(pts[i]); p1 = Vector(pts[min(i + 1, n)]); t = (p1 - p0).normalized()
        out = Vector((p0.x, p0.y, 0)).normalized()
        for j, ang in enumerate((-50, 0, 50)):
            up = Vector((0, 0, 1)); nrm = (out*math.cos(math.radians(ang)) + up*math.sin(math.radians(ang))).normalized()
            pos = p0 + nrm*rad[i]*0.85
            # orientar la pluma: largo a lo largo de -t, relieve hacia afuera (nrm)
            zax = t; yax = -nrm; xax = yax.cross(zax).normalized(); yax = zax.cross(xax)
            Mo = Matrix((xax, yax, zax)).transposed().to_4x4(); Mo.translation = pos
            col = ('Pintura_Teal', 'Pintura_Ocre', 'Pintura_Guinda')[(i//2 + j) % 3]
            d.pluma(col, rad[i]*1.4, rad[i]*0.9, rad[i]*0.25, Mo)
    # cascabel de la cola
    for i in range(4):
        d.ell('Pintura_Ocre', pts[0], (0.3 - i*0.05, 0.3 - i*0.05, 0.18), T(-0.25*i, 0, 0.0), 12, 6)
    # cabeza de serpiente al frente, arriba
    objs = cabeza_serpiente(coll, name + '_Cabeza', pint='Pintura_Teal', acento='Pintura_Guinda', ojo_aro='Pintura_Ocre',
                            G=T(0.0, -2.0, 3.85) @ S(0.3))
    for i in range(10):   # penacho sobre la cabeza
        a = math.radians(-60 + i*13)
        d.pluma(('Pintura_Teal', 'Pintura_Ocre')[i % 2], 1.2, 0.35, 0.1, T(0.95*math.sin(a), -1.0, 5.4) @ RZ(-math.degrees(a)*0.0) @ RY(180 + math.degrees(a)) @ RX(-35))
    det = detalles(d, name, coll)
    return [masa] + det + objs

CONSTRUCTORES = {'Cabeza_Serpiente_Emplumada': serpiente_emplumada, 'Idolo_Ehecatl': ehecatl,
                 'Portada_Serpiente': portada_serpiente, 'Quetzalcoatl_Enroscado': quetzalcoatl_enroscado}
