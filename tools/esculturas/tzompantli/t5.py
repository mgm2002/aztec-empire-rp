# Tzompantli de piedra tallada (altar de calaveras esculpidas, como el del Templo Mayor, etapa VI).
# Sin estacas ni craneos reales: solo relieve de piedra estucada (Mild 9+). Unidades studs, frente -Y, piso z=0.
import math, bpy
from ek import *

LX, LY, H = 44.0, 22.0, 7.0          # planta 12.3 x 6.2 m, alto 2 m
SK = 0.88                            # escala de cada calavera (~1.1 x 1.4 studs)
FILAS = (2.0, 3.38, 4.76)            # base de cada fila de calaveras
PASO = 1.28                          # separacion horizontal
ESC_W = 12.0                         # ancho de la escalera (frente)

def _boolean(o, cutter):
    m = o.modifiers.new('b', 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.object = cutter
    for sv in ('MANIFOLD', 'EXACT'):
        try:
            m.solver = sv; break
        except Exception:
            pass
    aplicar(o, m)
    bpy.data.objects.remove(cutter, do_unlink=True)

def calavera(coll, name='Calavera', s=1.0, matk='Estuco_Caliza', tacon=True, voxel=0.04):
    """calavera de frente (-Y), base en z=0, nuca en +Y (se empotra en el muro)."""
    k = EKit(S(s))
    k.ell('m', (0, 0.12, 0.98), (0.6, 0.62, 0.6), u=28, v=18)        # boveda
    k.ell('m', (0, -0.12, 0.72), (0.52, 0.48, 0.46), u=24, v=14)     # frente y orbitas
    for sx in (-1, 1):
        k.ell('m', (sx*0.37, -0.3, 0.5), (0.15, 0.17, 0.12))          # pomulos
        k.ell('m', (sx*0.5, 0.0, 0.62), (0.12, 0.3, 0.22))           # sienes
    k.bx('m', -0.3, 0.3, -0.5, 0.05, 0.2, 0.5, bev=0.1, seg=2, taper=(1.15, 1))   # maxilar
    k.bx('m', -0.33, 0.33, -0.44, 0.15, -0.02, 0.24, bev=0.1, seg=2, taper=(1.1, 1))  # mandibula
    if tacon: k.bx('m', -0.55, 0.55, 0.15, 0.62, 0.0, 1.45, bev=0.2, seg=2)    # tacon para empotrar
    else: k.ell('m', (0, 0.42, 0.95), (0.5, 0.42, 0.52))                       # nuca
    o = fundir(k, name, coll, matk, voxel=voxel, suave=2, desg=0.006)
    c = EKit(S(s))
    for sx in (-1, 1):
        c.ell('m', (sx*0.23, -0.6, 0.8), (0.17, 0.22, 0.15), u=18, v=12)   # orbitas
    c.ell('m', (0, -0.62, 0.53), (0.075, 0.2, 0.1), u=12, v=8)            # nariz
    c.bx('m', -0.27, 0.27, -0.75, -0.3, 0.215, 0.255)                   # linea de la boca
    for i in range(7):                                                  # dientes (ranuras)
        x = -0.24 + i*0.08
        c.bx('m', x - 0.012, x + 0.012, -0.72, -0.47, 0.08, 0.38)
    cut = unir(c.build(name + '_corte', coll), name + '_corte')
    _boolean(o, cut)
    for p in o.data.polygons: p.use_smooth = True
    return o

def mat_fino(base='Estuco_Caliza', f=3.0):
    """copia del material con el ruido f veces mas fino (para superficies grandes)"""
    n = base + '_Fino'
    if n in bpy.data.materials: return bpy.data.materials[n]
    m = mat(base).copy(); m.name = n; nt = m.node_tree
    tc = [x for x in nt.nodes if x.type == 'TEX_COORD'][0]
    mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (f, f, f)
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector'])
    for l in list(nt.links):
        if l.from_node == tc and l.from_socket.name == 'Object' and l.to_node != mp:
            to = l.to_socket; nt.links.remove(l); nt.links.new(mp.outputs['Vector'], to)
    for x in nt.nodes:   # manchas y variacion mas suaves en superficies grandes
        if x.type == 'VALTORGB':
            e0 = x.color_ramp.elements[0]; e1 = x.color_ramp.elements[1]
            if tuple(e1.color)[:3] == (1, 1, 1) and abs(e0.position - 0.45) < 0.01:
                e0.color = tuple(0.5*a + 0.5 for a in e0.color[:3]) + (1,)
            elif tuple(e1.color)[:3] != (1, 1, 1) and e0.position < 0.1:
                e0.color = tuple(0.4*a + 0.6*b for a, b in zip(e0.color[:3], e1.color[:3])) + (1,)
    return m

def _inst(src, coll, M):
    o = src.copy(); o.matrix_world = M; coll.objects.link(o); return o

def tzompantli(coll, name='Tzompantli'):
    hx, hy = LX/2, LY/2
    out = []
    k = EKit()
    P = 'Estuco_Caliza'
    k.bx(P, -hx - 0.5, hx + 0.5, -hy - 0.5, hy + 0.5, 0, 0.5, bev=0.08)                      # banqueta
    k.bx(P, -hx - 0.2, hx + 0.2, -hy - 0.2, hy + 0.2, 0.5, 1.6, bev=0.06, taper=((hx - 0.1)/(hx + 0.2), (hy - 0.1)/(hy + 0.2)))  # talud
    k.bx(P, -hx + 0.05, hx - 0.05, -hy + 0.05, hy - 0.05, 1.6, 6.3)                          # nucleo (fondo del tablero)
    k.bx(P, -hx - 0.45, hx + 0.45, -hy - 0.45, hy + 0.45, 1.6, 1.95, bev=0.08)              # moldura baja
    k.bx(P, -hx - 0.6, hx + 0.6, -hy - 0.6, hy + 0.6, 6.25, 7.0, bev=0.1, seg=2)            # cornisa
    k.bx('Pintura_Roja', -hx - 0.62, hx + 0.62, -hy - 0.62, hy + 0.62, 6.42, 6.58)         # filete rojo apagado
    k.bx(P, -hx - 0.3, hx + 0.3, -hy - 0.3, hy + 0.3, 6.9, 7.0, bev=0.05)                   # base del piso
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.bx(P, sx*hx - 0.75, sx*hx + 0.75, sy*hy - 0.75, sy*hy + 0.75, 1.6, 6.3, bev=0.08,
                 M=T(sx*0.2, sy*0.2, 0))                                                      # pilastras de esquina
    # escalera al frente
    n = 7; rise = 7.0/n; run = 1.1
    for i in range(n):
        y1 = -hy - (n - i)*run
        k.bx(P, -ESC_W/2, ESC_W/2, y1, -hy + 0.7, 0, (i + 1)*rise + (0.15 if i == n - 1 else 0), bev=0.05)
    for sx in (-1, 1):                                                                         # alfardas
        x0 = ESC_W/2 if sx > 0 else -ESC_W/2 - 1.7
        k.prism(P, [(0, 0), (n*run + 1.0, 0), (n*run + 1.0, 1.4), (1.0, 7.2), (0, 7.2)], 1.7, M=T(x0, -hy, 0) @ RZ(-90))
    # brasero de copal al centro de la azotea
    for (bx_, by_, bs) in ((0, 2.0, 1.5), (-ESC_W/2 - 1.0, -hy + 2.4, 0.9), (ESC_W/2 + 1.0, -hy + 2.4, 0.9)):
        Mb = T(bx_, by_, 7.15) @ S(bs) @ T(0, 0, -7.15)
        k.lathe(P, [(1.6, 7.15), (1.7, 7.5), (1.1, 7.8), (0.95, 8.6), (1.3, 9.0), (1.8, 9.4), (1.85, 9.6), (1.55, 9.6), (1.4, 9.3)], M=Mb, segs=32)
        k.lathe('Piedra_Basalto', [(1.45, 9.3), (0.0, 9.45)], M=Mb, segs=24)
        for q in range(7):
            a = q*2.4; r = 0.25 + 0.15*(q % 4)
            k.ell('Fuego_Brasa', (r*math.cos(a), r*math.sin(a), 9.42), (0.22, 0.18, 0.08), M=Mb, u=10, v=6)
    alt = k.build(name + '_Altar', coll)
    for o in alt:
        if o.data.materials[0].name == P: o.data.materials[0] = mat_fino(P)
    out += alt
    # losas de la azotea
    k = EKit()
    nx, ny = 12, 6; wx = (LX + 0.4)/nx; wy = (LY + 0.4)/ny
    for i in range(nx):
        for j in range(ny):
            x0 = -hx - 0.2 + i*wx + (wx*0.5 if j % 2 else 0); x1 = min(x0 + wx, hx + 0.2)
            if x0 >= hx + 0.2 - 0.3: continue
            k.bx(P, x0 + 0.04, x1 - 0.04, -hy - 0.2 + j*wy + 0.04, -hy - 0.2 + (j + 1)*wy - 0.04, 7.0, 7.18, bev=0.05)
    for j in range(1, ny, 2):
        k.bx(P, -hx - 0.2 + 0.04, -hx - 0.2 + wx*0.5 - 0.04, -hy - 0.2 + j*wy + 0.04, -hy - 0.2 + (j + 1)*wy - 0.04, 7.0, 7.18, bev=0.05)
    los = k.build(name + '_Losas', coll)
    for o in los: o.data.materials[0] = mat_fino(P)
    out += los

    sk = calavera(coll, name + '_Calavera', SK)
    big = calavera(coll, name + '_Calavera_Grande', 1.9)
    sk.hide_render = big.hide_render = True
    sk.location = big.location = (0, 0, -200)
    # caras: (matriz, largo, huecos)
    caras = [(T(0, -hy, 0), LX - 1.7, [(-ESC_W/2 - 1.9, ESC_W/2 + 1.9)]),
             (T(0, hy, 0) @ RZ(180), LX - 1.7, []),
             (T(-hx, 0, 0) @ RZ(-90), LY - 1.7, []),
             (T(hx, 0, 0) @ RZ(90), LY - 1.7, [])]
    cuenta = 0
    for M, L, huecos in caras:
        m = int(L // PASO); x0 = -(m - 1)*PASO/2
        for f, zb in enumerate(FILAS):
            for i in range(m):
                x = x0 + i*PASO + (PASO*0.5 if f == 1 else 0)
                if abs(x) > L/2 - 0.55: continue
                if any(a - 0.6 < x < b + 0.6 for a, b in huecos): continue
                ob = _inst(sk, coll, M @ T(x, -0.05, zb) @ RZ((i*37 + f*11) % 7 - 3))
                ob.hide_render = False; out.append(ob); cuenta += 1
    for sx in (-1, 1):                                       # calaveras grandes al pie de las alfardas
        xc = sx*(ESC_W/2 + 0.85)
        ob = _inst(big, coll, T(xc, -hy - 8.4, 0.0))
        ob.hide_render = False; out.append(ob)
    # almenas escalonadas (como las del recinto), sin calaveras arriba
    ka = EKit()
    for M, L, huecos in [(T(0, -hy - 0.1, 7.0), LX, [(-ESC_W/2 - 1.9, ESC_W/2 + 1.9)]), (T(0, hy + 0.1, 7.0) @ RZ(180), LX, []),
                         (T(-hx - 0.1, 0, 7.0) @ RZ(-90), LY, []), (T(hx + 0.1, 0, 7.0) @ RZ(90), LY, [])]:
        m = int(L // 2.6); x0 = -(m - 1)*2.6/2
        for i in range(m):
            x = x0 + i*2.6
            if any(a - 1.0 < x < b + 1.0 for a, b in huecos): continue
            for j, (w, z0, z1) in enumerate(((1.0, 0, 0.55), (0.72, 0.55, 1.05), (0.44, 1.05, 1.5))):
                ka.bx(P, -w, w, -0.42 + 0.04*j, 0.42 - 0.04*j, z0, z1, bev=0.05, M=M @ T(x, 0, 0))
            ka.bx('Pintura_Roja', -0.18, 0.18, -0.47, -0.4, 0.68, 0.92, M=M @ T(x, 0, 0))
    al = ka.build(name + '_Almenas', coll)
    for o in al:
        if o.data.materials[0].name == P: o.data.materials[0] = mat_fino(P)
    out += al
    print('CALAVERAS', cuenta)
    return out

CONSTRUCTORES = {'Tzompantli': tzompantli}
