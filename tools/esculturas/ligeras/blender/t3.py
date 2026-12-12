# Tanda 3: casas de Aguilas y de Jaguar
import math
from ek import *
from t1 import base

def mirar(n):
    """matriz de giro cuyo -Y local apunta a n"""
    n = Vector(n).normalized(); yax = -n
    up = Vector((0, 0, 1)) if abs(n.z) < 0.95 else Vector((1, 0, 0))
    xax = up.cross(yax).normalized(); zax = xax.cross(yax).normalized()
    m = Matrix((xax, yax, xax.cross(yax))).transposed()
    return m.to_4x4()

def puntos_ell(c, r, n, filtro=lambda d: True, salto=0.0):
    """n puntos repartidos (Fibonacci) sobre un elipsoide: devuelve (pos, normal)"""
    out = []; ga = math.pi*(3 - math.sqrt(5))
    for i in range(n):
        z = 1 - 2*(i + 0.5)/n; rr = math.sqrt(1 - z*z); a = ga*i + salto
        u = Vector((rr*math.cos(a), rr*math.sin(a), z))
        if not filtro(u): continue
        p = Vector((c[0] + r[0]*u.x, c[1] + r[1]*u.y, c[2] + r[2]*u.z))
        nn = Vector((u.x/r[0], u.y/r[1], u.z/r[2])).normalized()
        out.append((p, nn))
    return out

def roseta(d, p, n, s=0.35, col='Pintura_Negra'):
    M = T(*p) @ mirar(n)
    for i in range(4):
        a = i*math.pi/2 + 0.4
        d.ell(col, (s*0.75*math.cos(a), 0.0, s*0.75*math.sin(a)), (s*0.42, s*0.07, s*0.26), M @ RY(math.degrees(-a)), 10, 5)
    d.ell(col, (0, 0.0, 0), (s*0.2, s*0.07, s*0.2), M, 8, 5)

# ---------------- 15: cabeza de aguila de alfarda ----------------
def cabeza_aguila(coll, name='Cabeza_Aguila', G=None):
    G = G if G is not None else I4
    k = EKit(G)
    k.ell('m', (0, 0.6, 3.3), (2.6, 3.0, 2.5))
    k.bx('m', -2.4, 2.4, 0.5, 4.0, 0.0, 4.4, bev=0.8, seg=2)          # cuello que entra a la alfarda
    for sx in (-1, 1):
        k.ell('m', (sx*1.55, -1.3, 4.7), (1.0, 1.4, 0.55))            # ceja saliente
        k.ell('m', (sx*1.7, -0.8, 2.6), (1.0, 1.6, 1.2))              # carrillos
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Cafe', voxel=0.06, suave=4, desg=0.02)
    d = EKit(G)
    # pico ganchudo
    d.tubeR('Pintura_Amarilla', [(0, -1.8, 3.6), (0, -3.3, 3.7), (0, -4.6, 3.2), (0, -5.15, 2.3), (0, -4.95, 1.7)], [1.15, 0.95, 0.7, 0.4, 0.08], segs=14, sq=(0.8, 1.0))
    d.tubeR('Pintura_Amarilla', [(0, -1.8, 2.5), (0, -3.2, 2.35), (0, -4.1, 2.2)], [0.85, 0.6, 0.2], segs=12, sq=(0.75, 0.6))
    d.bx('Interior_Oscuro', -0.45, 0.45, -4.0, -1.8, 2.45, 2.85)
    d.tubeR('Pintura_Amarilla', [(-1.15, -1.75, 3.2), (0, -1.95, 4.2), (1.15, -1.75, 3.2)], [0.35, 0.35, 0.35], segs=8)  # cera
    for sx in (-1, 1):
        d.ell('Pintura_Negra', (sx*0.4, -3.0, 4.15), (0.16, 0.25, 0.1), u=8, v=5)             # narinas
        E = T(sx*1.95, -1.45, 3.95) @ RZ(sx*-50)
        d.ell('Pintura_Amarilla', (0, 0, 0), (0.62, 0.4, 0.62), E, 18, 10)
        d.ell('Pintura_Negra', (0, -0.33, 0), (0.3, 0.14, 0.3), E, 12, 8)
        d.anillo('Pintura_Negra', 0.66, 0.08, E, segs=24)
    # plumas en hileras cubriendo craneo y nuca
    for r, y in enumerate((-0.6, 0.3, 1.2, 2.1, 3.0, 3.8)):
        for j in range(11):
            ph = -115 + j*23 + (11 if r % 2 else 0)
            if ph > 120: continue
            a = math.radians(ph)
            rx, rz = 2.45 + 0.05*r, 2.4 + 0.05*r
            pos = (rx*math.sin(a), y, 3.2 + rz*math.cos(a))
            if pos[2] < 0.4: continue
            col = 'Pintura_Blanca' if (r + j) % 4 == 0 else ('Pintura_Cafe' if j % 2 else 'Pintura_Amarilla')
            d.pluma(col, 1.7, 1.0, 0.16, T(*pos) @ RY(ph) @ RY(180) @ RX(90))
    d.bx('Pintura_Roja', -2.5, 2.5, 4.0, 4.4, 0.0, 4.5, bev=0.08)
    return [masa] + detalles(d, name, coll)

# ---------------- 16: guerrero aguila ----------------
def guerrero_aguila(coll, name='Guerrero_Aguila'):
    H = 6.0; z0 = 0.35
    k = EKit()
    p = cuerpo(k, H, {'codo_izq': (-0.3, -0.05, 0.63), 'codo_der': (0.3, -0.05, 0.63),
                      'mano_izq': (-0.24, -0.22, 0.6), 'mano_der': (0.24, -0.22, 0.6)}, M=T(0, 0, z0))
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Ocre_Piel', voxel=0.04, suave=4, desg=0.012)
    d = EKit(); base(d, 3.4, 2.2, z0)
    cx, cy, cz = p['cabeza']; cz += z0
    ojos(d, (cx, cy, cz), H)
    # traje de plumas (hileras que cuelgan) en torso y muslos
    for r, zf in enumerate((0.74, 0.68, 0.62, 0.56, 0.5, 0.44, 0.38, 0.32)):
        z = z0 + zf*H; n = 16
        for j in range(n):
            ph = 360*j/n + (11 if r % 2 else 0)
            a = math.radians(ph)
            if zf <= 0.44:   # piernas: dos cilindros
                for sx in (-1, 1):
                    if j % 2: continue
                    rr = 0.085*H
                    pos = (sx*0.09*H + rr*math.sin(a), -rr*math.cos(a), z)
                    d.pluma('Pintura_Cafe' if r % 2 else 'Pintura_Blanca', 0.75, 0.5, 0.12, T(*pos) @ RZ(ph))
                continue
            rr = 0.165*H
            pos = (rr*math.sin(a), -0.72*rr*math.cos(a), z)
            d.pluma('Pintura_Cafe' if r % 2 else 'Pintura_Blanca', 0.8, 0.55, 0.14, T(*pos) @ RZ(ph))
    # alas en los brazos
    for sx, lado in ((-1, 'izq'), (1, 'der')):
        hom = Vector((sx*0.17*H, 0, z0 + 0.755*H)); codo = Vector(p['codo_' + lado]) + Vector((0, 0, z0)); mano = Vector(p['mano_' + lado]) + Vector((0, 0, z0))
        for i in range(9):
            t = i/8; q = hom.lerp(codo, t*2) if t < 0.5 else codo.lerp(mano, (t - 0.5)*2)
            L = 2.2 - 1.2*t
            d.pluma('Pintura_Cafe' if i % 2 else 'Pintura_Amarilla', L, 0.55, 0.12, T(q.x + sx*0.25, q.y + 0.15, q.z) @ RZ(sx*90))
    # yelmo de aguila: el rostro sale del pico abierto
    hc = 0.1*H
    d.ell('Pintura_Cafe', (cx, cy + 0.38, cz + 0.3*hc), (1.3*hc, 1.05*hc, 1.05*hc), u=24, v=12)      # casco (atras)
    d.tubeR('Pintura_Amarilla', [(cx, cy - 0.2, cz + 0.85*hc), (cx, cy - 0.75, cz + 0.8*hc), (cx, cy - 1.05, cz + 0.45*hc), (cx, cy - 1.1, cz + 0.05)],
            [0.42, 0.34, 0.18, 0.04], segs=12, sq=(0.85, 1.0))                                                  # pico superior sobre la frente
    d.tubeR('Pintura_Amarilla', [(cx, cy - 0.25, cz - 0.95*hc), (cx, cy - 0.7, cz - 0.95*hc), (cx, cy - 0.95, cz - 0.8*hc)], [0.22, 0.16, 0.05], segs=10, sq=(0.9, 0.6))
    for sx in (-1, 1):
        d.ell('Pintura_Amarilla', (cx + sx*0.32, cy - 0.38, cz + 0.95*hc), (0.13, 0.1, 0.12), u=10, v=6)
        d.ell('Pintura_Negra', (cx + sx*0.32, cy - 0.46, cz + 0.95*hc), (0.06, 0.04, 0.06), u=8, v=5)
        d.tubeR('Pintura_Amarilla', [(cx + sx*0.5, cy - 0.2, cz + 0.6*hc), (cx + sx*0.55, cy - 0.3, cz - 0.9*hc)], [0.09, 0.09], segs=6)   # comisuras del pico
    for i in range(9):
        a = math.radians(-120 + i*30)
        d.pluma('Pintura_Cafe' if i % 2 else 'Pintura_Blanca', 0.9, 0.45, 0.1, T(cx + 1.25*hc*math.sin(a), cy + 0.38 + 1.0*hc*math.cos(a), cz + 0.6*hc) @ RZ(180 - i*30 + 120))
    # garras en los pies
    for sx in (-1, 1):
        for j in range(3):
            x = sx*0.09*H + (j - 1)*0.18
            d.colmillo('Pintura_Amarilla', 0.4, 0.07, T(x, -0.6, z0 + 0.15) @ RX(-90), curva=0.4, segs=6)
    return [masa] + detalles(d, name, coll)

# ---------------- 17: cabeza de jaguar de alfarda ----------------
def cabeza_jaguar(coll, name='Cabeza_Jaguar', G=None):
    G = G if G is not None else I4
    k = EKit(G)
    hc, hr = (0, 0.7, 3.1), (2.7, 2.9, 2.35)
    k.ell('m', hc, hr)
    k.bx('m', -2.4, 2.4, 0.8, 4.0, 0.0, 4.3, bev=0.8, seg=2)
    k.ell('m', (0, -1.9, 3.3), (1.9, 1.7, 1.3))                            # hocico superior
    for sx in (-1, 1):
        k.ell('m', (sx*0.9, -2.7, 3.05), (0.95, 0.9, 0.85))                 # bigoteras
        k.ell('m', (sx*1.85, 1.4, 5.0), (0.6, 0.32, 0.62))                # orejas
        k.ell('m', (sx*1.15, -0.95, 4.35), (0.95, 0.9, 0.5))                # cejas
    sup = fundir(k, name + '_Masa', coll, 'Pintura_Amarilla', voxel=0.06, suave=4, desg=0.02)
    k = EKit(G)
    k.ell('m', (0, -1.4, 1.35), (1.7, 1.9, 0.75))                            # mandibula abierta
    inf = fundir(k, name + '_Mandibula', coll, 'Pintura_Amarilla', voxel=0.06, suave=3, desg=0.02)
    d = EKit(G)
    d.ell('Interior_Oscuro', (0, -1.6, 2.1), (1.45, 1.4, 0.65))
    d.ell('Pintura_Roja', (0, -1.8, 1.75), (1.0, 1.2, 0.3))                  # lengua
    d.ell('Pintura_Blanca', (0, -2.1, 1.0), (1.2, 1.0, 0.45))                # barba blanca
    for sx in (-1, 1):
        d.colmillo('Pintura_Blanca', 1.25, 0.28, T(sx*0.75, -3.05, 2.45), curva=0.2, segs=8)
        d.colmillo('Pintura_Blanca', 0.8, 0.22, T(sx*0.7, -2.8, 1.5) @ RX(180), curva=0.2, segs=8)
        for i in range(3):
            d.cone('Pintura_Blanca', 0.1, 0.3, T(sx*0.25*(i + 0.2), -3.2, 2.4) @ RX(180), segs=5)
        E = T(sx*1.3, -1.45, 4.05) @ RZ(sx*-35)
        d.ell('Pintura_Amarilla', (0, 0, 0), (0.55, 0.32, 0.38), E, 16, 10)
        d.ell('Pintura_Verde_Jade', (0, -0.18, 0), (0.42, 0.2, 0.3), E, 14, 8)
        d.ell('Pintura_Negra', (0, -0.3, 0), (0.09, 0.1, 0.25), E, 8, 6)
        d.ell('Pintura_Negra', (sx*1.85, 1.25, 5.0), (0.38, 0.14, 0.4), u=12, v=8)
        for i in range(3):   # bigotes
            d.tubeR('Pintura_Negra', [(sx*1.4, -2.95, 3.1 - i*0.25), (sx*2.6, -2.9, 3.2 - i*0.4)], [0.04, 0.02], segs=4)
    d.ell('Pintura_Negra', (0, -3.35, 3.6), (0.5, 0.35, 0.32))               # nariz
    for p_, n_ in puntos_ell(hc, hr, 55, lambda u: u.z > -0.1 and u.y > -0.5, salto=0.7):
        roseta(d, p_, n_, s=0.5)
    return [sup, inf] + detalles(d, name, coll)

# ---------------- 18: jaguar monumental recostado ----------------
def jaguar(coll, name='Jaguar_Monumental'):
    k = EKit(); zb = 0.5
    bc, br = (0, 1.0, zb + 1.8), (1.75, 3.4, 1.45)
    k.ell('m', bc, br)
    k.ell('m', (0, -1.3, zb + 2.3), (1.6, 1.4, 1.5))                         # pecho
    for sx in (-1, 1):
        k.tubeR('m', [(sx*1.05, -1.4, zb + 2.1), (sx*1.0, -2.2, zb + 0.9), (sx*0.95, -2.7, zb + 0.35)], [0.62, 0.48, 0.42], segs=12)
        k.ell('m', (sx*0.95, -3.1, zb + 0.3), (0.55, 0.7, 0.32))             # manos
        k.ell('m', (sx*1.35, 3.0, zb + 1.4), (0.8, 1.5, 1.25))               # ancas
        k.ell('m', (sx*1.25, 1.5, zb + 0.32), (0.5, 1.1, 0.3))               # patas traseras recogidas
    masa = fundir(k, name + '_Masa', coll, 'Pintura_Amarilla', voxel=0.06, suave=4, desg=0.02)
    d = EKit()
    d.bx('Estuco_Caliza', -2.6, 2.6, -4.2, 5.0, 0, zb, bev=0.08)
    d.bx('Pintura_Roja', -2.65, 2.65, -4.25, 5.05, 0.15, 0.28)
    d.tubeR('Pintura_Amarilla', [(1.3, 4.3, zb + 0.6), (2.1, 3.5, zb + 0.35), (2.2, 1.6, zb + 0.3), (1.9, 0.2, zb + 0.35), (2.2, -0.5, zb + 0.55)], [0.38, 0.35, 0.3, 0.26, 0.2], segs=10)
    for i in range(5):
        d.anillo('Pintura_Negra', 0.32 - i*0.02, 0.06, T(2.2, 1.6 - i*0.55, zb + 0.3) @ RZ(90), segs=12)
    for sx in (-1, 1):
        for j in range(4):
            d.colmillo('Pintura_Blanca', 0.25, 0.06, T(sx*0.95 + (j - 1.5)*0.2, -3.75, zb + 0.3) @ RX(-90), curva=0.3, segs=5)
    for p_, n_ in puntos_ell(bc, br, 85, lambda u: u.z > -0.3, salto=0.7):
        roseta(d, p_, n_, s=0.6)
    objs = cabeza_jaguar(coll, name + '_Cabeza', G=T(0, -2.6, zb + 2.05) @ S(0.62))
    return [masa] + detalles(d, name, coll) + objs

CONSTRUCTORES = {'Cabeza_Aguila': cabeza_aguila, 'Guerrero_Aguila': guerrero_aguila,
                 'Cabeza_Jaguar': cabeza_jaguar, 'Jaguar_Monumental': jaguar}
