# Huei Tzompantli como la imagen de Max (reconstruccion INAH/National Geographic): plataforma 36x14 m,
# estante de postes y varas con calaveras limpias (sin carne ni sangre) y 2 torres de calaveras con mortero.
import math, random, bpy
from ek import *
import kitc
from t5 import calavera, mat_fino, _inst
kitc.COL['Hueso'] = (0.60, 0.55, 0.43, 0.8, 0)
kitc.COL['Mortero'] = (0.34, 0.32, 0.29, 0.95, 0)
LX, LY, H = 128.0, 50.0, 5.0
RACK_X = 42.0; FILAS_Y = (-18.5, 18.5); POSTE_PASO = 8.4   # Max 11-dic: solo 2 paredes de estacas, una por orilla
NIVELES = 10; Z0_BARRA = H + 2.2; PASO_Z = 1.45; SKS = 0.55; PASO_X = 0.82
TORRE_X = 51.0; TORRE_R = 6.0; TORRE_H = 7.0
ESC_W = 16.0   # Max 11-dic: escaleras en los lados cortos (junto a las torres), no en las paredes

def plataforma(coll, name):
    hx, hy = LX/2, LY/2; P = 'Estuco_Caliza'; k = EKit(); r = EKit()
    k.bx(P, -hx, hx, -hy, hy, 0, 2.6, bev=0.06, taper=((hx - 0.5)/hx, (hy - 0.5)/hy))
    r.bx('Pintura_Roja', -hx + 0.45, hx - 0.45, -hy + 0.45, hy - 0.45, 2.2, 2.55)
    k.bx(P, -hx + 2.2, hx - 2.2, -hy + 2.2, hy - 2.2, 2.6, H, bev=0.06, taper=((hx - 2.6)/(hx - 2.2), (hy - 2.6)/(hy - 2.2)))
    r.bx('Pintura_Roja', -hx + 2.55, hx - 2.55, -hy + 2.55, hy - 2.55, H - 0.4, H - 0.05)
    # escaleras en los lados cortos (+X y -X)
    n = 5; run = 1.35
    for M in (RZ(90), RZ(-90)):          # RZ(90): el frente local -Y queda en +X
        for i in range(n):
            k.bx(P, -ESC_W/2, ESC_W/2, -hx - (n - i)*run + 2.2*(i/n), -hx + 3, 0, (i + 1)*H/n, bev=0.05, M=M)
        for sx in (-1, 1):
            x0 = ESC_W/2 if sx > 0 else -ESC_W/2 - 1.6
            k.prism(P, [(0, 0), (n*run + 0.6, 0), (n*run + 0.6, 1.2), (0, H + 0.3)], 1.6, M=M @ T(x0, -hx + 2.2, 0) @ RZ(-90))
    out = k.build(name + '_Plataforma', coll) + r.build(name + '_Franjas', coll)
    for o in out:
        if o.data.materials[0].name == P: o.data.materials[0] = mat_fino(P, 4)
    # losas
    k = EKit(); tx = hx - 2.6; ty = hy - 2.6; nx, ny = 32, 12; wx = 2*tx/nx; wy = 2*ty/ny
    for j in range(ny):
        off = wx*0.5 if j % 2 else 0
        for i in range(nx + 1):
            x0 = max(-tx, -tx + i*wx - off); x1 = min(tx, -tx + (i + 1)*wx - off)
            if x1 - x0 < 0.3: continue
            k.bx(P, x0 + 0.04, x1 - 0.04, -ty + j*wy + 0.04, -ty + (j + 1)*wy - 0.04, H, H + 0.15, bev=0.04)
    los = k.build(name + '_Losas', coll)
    for o in los: o.data.materials[0] = mat_fino(P, 3)
    out += los
    # braseros pequenos: esquinas y a los lados de la escalera
    k = EKit()
    pts = [(sx*(hx - 4.2), sy*(hy - 4.2)) for sx in (-1, 1) for sy in (-1, 1)] + [(sx*(hx - 4.2), sy*(ESC_W/2 + 2.5)) for sx in (-1, 1) for sy in (-1, 1)]
    for (x, y) in pts:
        Mb = T(x, y, H + 0.15) @ S(0.55) @ T(0, 0, -7.15)
        k.lathe(P, [(1.6, 7.15), (1.7, 7.5), (1.1, 7.8), (0.95, 8.6), (1.3, 9.0), (1.8, 9.4), (1.85, 9.6), (1.55, 9.6), (1.4, 9.3)], M=Mb, segs=28)
        k.lathe('Piedra_Basalto', [(1.45, 9.3), (0.0, 9.45)], M=Mb, segs=20)
        for q in range(5):
            a = q*2.4; rr = 0.3 + 0.2*(q % 3)
            k.ell('Fuego_Brasa', (rr*math.cos(a), rr*math.sin(a), 9.42), (0.25, 0.2, 0.09), M=Mb, u=8, v=5)
    out += k.build(name + '_Braseros', coll)
    return out

def estante(coll, name, sk):
    k = EKit(); out = []; rnd = random.Random(7)
    postes = [-RACK_X + i*POSTE_PASO for i in range(int(round(2*RACK_X/POSTE_PASO)) + 1)]
    ztop = Z0_BARRA + (NIVELES - 1)*PASO_Z + 1.1
    for y in FILAS_Y:
        for x in postes:
            k.cyl('Madera_Vigas', 0.34, ztop - H, T(x + rnd.uniform(-0.1, 0.1), y, (H + ztop)/2) @ RX(rnd.uniform(-1, 1)), segs=10, r2=0.28)
            k.cyl('Madera_Vigas', 0.5, 0.4, T(x, y, H + 0.35), segs=10)     # calzo
        for lv in range(NIVELES):
            z = Z0_BARRA + lv*PASO_Z
            k.cyl('Madera_Oscura', 0.1, 2*RACK_X + 1.0, T(0, y, z) @ RY(90), segs=6)
            for i in range(int(2*RACK_X/PASO_X)):
                x = -RACK_X + 0.4 + i*PASO_X
                if min(abs(x - p) for p in postes) < 0.6: continue
                M = T(x, y + rnd.uniform(-0.05, 0.05), z) @ RZ(rnd.uniform(-9, 9)) @ RX(rnd.uniform(-7, 7)) @ T(0, 0, -0.78*SKS)
                ob = _inst(sk, coll, M); ob.hide_render = False; out.append(ob)
        # amarres en la punta de cada poste
        for x in postes:
            k.cyl('Cuerda', 0.4, 0.25, T(x, y, ztop - 0.6), segs=10)
    # viga de remate a lo largo de cada pared
    for y in FILAS_Y:
        k.cyl('Madera_Oscura', 0.2, 2*RACK_X + 1.4, T(0, y, ztop - 0.35) @ RY(90), segs=8)
    out += k.build(name + '_Estante', coll)
    print('CALAVERAS_ESTANTE', len([o for o in out if o.data == sk.data]))
    return out

def torre(coll, name, sk_e, x0, y0):
    k = EKit(); out = []
    k.cyl('Mortero', TORRE_R, TORRE_H, T(x0, y0, H + TORRE_H/2), segs=48)
    k.cyl('Mortero', TORRE_R - 0.3, 0.5, T(x0, y0, H + TORRE_H + 0.1), segs=48, r2=TORRE_R - 1.2)
    out += k.build(name, coll)
    paso_z = 0.86; filas = int((TORRE_H - 0.3)/paso_z)
    for f in range(filas):
        n = int(2*math.pi*TORRE_R/0.74)
        for i in range(n):
            a = 2*math.pi*(i + (0.5 if f % 2 else 0))/n
            M = T(x0 + math.cos(a)*(TORRE_R + 0.05), y0 + math.sin(a)*(TORRE_R + 0.05), H + 0.1 + f*paso_z) @ RZ(math.degrees(a) + 90) @ S(1)
            ob = _inst(sk_e, coll, M); ob.hide_render = False; out.append(ob)
    for rr in (TORRE_R - 1.4, TORRE_R - 2.9, TORRE_R - 4.3):         # anillos de arriba, mirando hacia afuera
        n = max(6, int(2*math.pi*rr/0.8))
        for i in range(n):
            a = 2*math.pi*i/n
            M = T(x0 + math.cos(a)*rr, y0 + math.sin(a)*rr, H + TORRE_H + 0.1 - 0.35) @ RZ(math.degrees(a) + 90)
            ob = _inst(sk_e, coll, M); ob.hide_render = False; out.append(ob)
    return out

def huei_tzompantli(coll, name='Huei_Tzompantli'):
    out = plataforma(coll, name)
    sk = calavera(coll, name + '_Calavera', SKS, 'Hueso', tacon=False, voxel=0.035)
    ske = calavera(coll, name + '_Calavera_Torre', SKS, 'Hueso', tacon=True, voxel=0.035)
    for o in (sk, ske): o.hide_render = True; o.location = (0, 0, -300)
    out += estante(coll, name, sk)
    for sx in (-1, 1):
        out += torre(coll, f'{name}_Torre_{"E" if sx > 0 else "O"}', ske, sx*TORRE_X, 0)
    print('OBJETOS', len(out))
    return out

CONSTRUCTORES = {'Huei_Tzompantli': huei_tzompantli}
