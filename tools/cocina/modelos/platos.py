# Platillos nuevos (14-dic, 6 puestos): tacos, elote, agua de tuna, caldo de pescado, tuna, nopalera,
# y lo de cada puesto (letrero pintado + comida del mostrador). Mismo atlas que cocina.py.
import math, random
import bpy
from mathutils import Vector, Euler, Matrix
import cocina
from cocina import R, S, torno, disco, caja, viga, cajete, asa, tortillas, tamales, atole, guisado, comal, olla, Malla

TIPOS = ['Tamales', 'Atole', 'Caldo', 'Guisado', 'Tacos', 'Elotes']

def pegar(dest, fn, pos, giro=0.0, esc=1.0, mat=None):
    """Construye fn en una malla aparte y la copia a dest movida/girada/escalada (mat = Matrix 3x3 extra)."""
    sub = Malla('tmp'); fn(sub)
    M = Euler((0, 0, giro)).to_matrix() @ (mat if mat is not None else Matrix.Identity(3))
    for v in sub.bm.verts:
        v.co = M @ (v.co * esc) + pos
    me = bpy.data.meshes.new('tmp'); sub.bm.to_mesh(me); sub.bm.free()
    vmap = [dest.bm.verts.new(v.co) for v in me.vertices]
    uvd = me.uv_layers[0].data
    for p in me.polygons:
        fc = dest.bm.faces.new([vmap[i] for i in p.vertices])
        for l, li in zip(fc.loops, p.loop_indices): l[dest.uv].uv = uvd[li].uv
    bpy.data.meshes.remove(me)

def doble(m, P, U):
    m.rejilla(P, U); m.rejilla(P[::-1], U[::-1])

# ------------------------------------------------------------------ PIEZAS
def un_taco(m, c=Vector((0, 0, 0)), giro=0.0, R_=0.5, relleno='frijol'):
    """Tortilla doblada en U (abierta hacia arriba) con frijoles y salsa. Largo en X."""
    rr = 0.1; n_u, n_s = 7, 6
    P, U = [], []
    for i in range(n_u + 1):
        u = -0.95 + 1.9 * i / n_u; L = R_ * math.sqrt(max(0.0, 1 - u * u))
        fila, fu = [], []
        for j in range(n_s + 1):
            s = -1 + 2 * j / n_s; d = abs(s) * L; arc = rr * math.pi / 2
            a = min(d / rr, math.pi / 2); extra = max(0.0, d - arc)
            y = math.copysign(rr * math.sin(a) + extra * 0.3, s)
            z = rr * (1 - math.cos(a)) + extra * 0.95
            fila.append(Vector((u * R_, y, z))); fu.append(R('tortilla', 0.5 + u * 0.47, 0.5 + s * 0.47 * math.sqrt(max(0, 1 - u * u))))
        P.append(fila); U.append(fu)
    M = Euler((0, 0, giro)).to_matrix()
    P = [[c + M @ p for p in f] for f in P]
    doble(m, P, U)
    # relleno: frijoles y encima salsa verde/roja
    eje = [c + M @ Vector((x, 0, rr + 0.05)) for x in (-R_ * 0.75, -R_ * 0.3, R_ * 0.3, R_ * 0.75)]
    m.tubo(eje, [0.05, 0.1, 0.1, 0.05], 6, lambda u, v: S(relleno))
    r = random.Random(int(c.x * 100 + c.y * 10))
    for k in range(4):
        p = c + M @ Vector((r.uniform(-R_ * 0.55, R_ * 0.55), r.uniform(-0.04, 0.04), rr + 0.15))
        caja(m, p, (0.08, 0.06, 0.04), (0, 0, r.uniform(0, 3)), 'S:chile_verde' if k % 2 else 'S:chile_rojo')

def tacos(m):
    """Plato de barro con 3 tacos de frijol."""
    cajete(m, rad=0.8, alto=0.16, lados=14)
    for k, y in enumerate((-0.3, 0.0, 0.3)):
        un_taco(m, Vector((0.02 * k, y, 0.06)), 0.08 * (k - 1), R_=0.52)
    return m

def elote(m, base=Vector((0, 0, 0)), d=Vector((0, 0, 1)), largo=1.05, palo=True):
    """Elote asado en su palo, con las hojas abiertas hacia abajo; granos con chile (celda tamal, mitad de abajo)."""
    d = d.normalized(); lado = d.orthogonal().normalized(); otro = d.cross(lado)
    b = base + d * (0.45 if palo else 0.0)
    if palo:
        m.tubo([base, b + d * 0.25], [0.045, 0.04], 5, lambda u, v: R('madera', u, v))
    m.tubo([b + d * (largo * t) for t in (0, 0.08, 0.3, 0.75, 0.95, 1.0)], [0.08, 0.15, 0.17, 0.155, 0.1, 0.02], 8,
           lambda u, v: R('tamal', u, 0.04 + 0.42 * v))
    for k in range(4):  # hojas
        a = k * 1.57 + 0.4
        o = lado * math.cos(a) + otro * math.sin(a)
        m.tubo([b + d * 0.06 + o * 0.12, b - d * 0.18 + o * 0.28, b - d * 0.4 + o * 0.33], [0.07, 0.06, 0.01], 3, lambda u, v: R('totomoxtle', u, v))

def elote_asado(m):
    elote(m, Vector((0, 0, 0)))
    return m

def tuna(m, c=Vector((0, 0, 0)), s=1.0, lados=7, d=None):
    """Tuna (fruto del nopal): huevo color magenta con la corona verde arriba."""
    perfil = [(0.0, 0.0), (0.12, 0.03), (0.2, 0.16), (0.21, 0.32), (0.17, 0.44), (0.1, 0.5), (0.0, 0.5)]
    P = [(r * s, z * s) for r, z in perfil]
    if d is None:
        torno(m, P, lados, lambda u, v: S('tuna') if v < 0.85 else S('hoja_verde'), centro=c)
    else:
        d = d.normalized(); m.tubo([c + d * z for r, z in P], [max(r, 0.005) for r, z in P], lados,
                                   lambda u, v: S('tuna') if v < 0.85 else S('hoja_verde'))
    return m

def una_tuna(m):
    """Item: 2 tunas juntas (una acostada)."""
    tuna(m, Vector((0, 0, 0)), s=1.4)
    tuna(m, Vector((0.25, 0.18, 0.15)), s=1.3, d=Vector((1, 0.3, 0.15)))
    return m

def agua_tuna(m, lados=12):
    """Jarra alta de barro con agua de tuna (magenta) y media tuna en la orilla."""
    perfil = [(0.0, 0.0), (0.28, 0.0), (0.33, 0.1), (0.35, 0.5), (0.3, 0.85), (0.27, 0.98), (0.31, 1.08), (0.33, 1.1)]
    torno(m, perfil, lados, lambda u, v: R('barro', u, 0.1 + 0.88 * v))
    torno(m, [(0.33, 1.1), (0.28, 1.07), (0.25, 0.98)], lados, lambda u, v: R('barro', u, 0.3))
    disco(m, Vector((0, 0, 1.0)), 0.26, lados, lambda x, y: S('tuna'))
    # pico de la jarra
    m.cara([Vector((0.3, -0.08, 1.08)), Vector((0.44, 0, 1.13)), Vector((0.3, 0.08, 1.08))], [R('barro', 0, 0.5)] * 3)
    asa(m, Vector((-0.38, 0, 0.62)), math.pi, 0.5, radio=0.2, grosor=0.045)
    return m

def caldo(m):
    """Cajete hondo con caldo de pescado: caldo rojizo, trozos de pescado, cola y chiles."""
    cajete(m, rad=0.66, alto=0.4, lados=14)
    disco(m, Vector((0, 0, 0.3)), 0.62, 14, lambda x, y: R('guisado', 0.5 + x * 0.3, 0.12 + y * 0.08), z_dome=0.02)
    r = random.Random(5)
    for k in range(3):
        a = k * 2.1 + 0.3; c = Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, 0.34))
        caja(m, c, (0.24, 0.17, 0.09), (0, 0.1, a), 'S:hueso')
    # cola de pescado que se asoma
    q = [Vector((-0.1, 0.0, 0.33)), Vector((-0.28, -0.1, 0.46)), Vector((-0.28, 0.1, 0.46))]
    m.cara(q, [S('madera_osc')] * 3); m.cara(q[::-1], [S('madera_osc')] * 3)
    for k in range(4):
        a = r.uniform(0, 6.28); rr = r.uniform(0.1, 0.45)
        caja(m, Vector((math.cos(a) * rr, math.sin(a) * rr, 0.33)), (0.1, 0.07, 0.04), (0, 0, r.uniform(0, 3)), 'S:chile_verde')
    return m

def pescado(m, c=Vector((0, 0, 0)), giro=0.0, largo=0.9):
    """Pescado entero acostado (para el puesto de caldo)."""
    M = Euler((0, 0, giro)).to_matrix()
    sub = Malla('pez')
    sub.tubo([Vector((x * largo, 0, 0)) for x in (-0.5, -0.35, -0.05, 0.25, 0.42)], [0.02, 0.1 * largo / 0.9, 0.14 * largo / 0.9, 0.1 * largo / 0.9, 0.03], 7, lambda u, v: S('ceniza'))
    me = bpy.data.meshes.new('tmp'); sub.bm.to_mesh(me); sub.bm.free()
    vmap = [m.bm.verts.new(c + M @ Vector((v.co.x, v.co.y, v.co.z * 0.55 + 0.08))) for v in me.vertices]
    for p in me.polygons:
        fc = m.bm.faces.new([vmap[i] for i in p.vertices])
        for l in fc.loops: l[m.uv].uv = S('ceniza')
    bpy.data.meshes.remove(me)
    t0 = c + M @ Vector((-0.5 * largo, 0, 0.08))
    q = [t0, c + M @ Vector((-0.72 * largo, 0, 0.2)), c + M @ Vector((-0.72 * largo, 0, -0.02))]
    m.cara(q, [S('ceniza')] * 3); m.cara(q[::-1], [S('ceniza')] * 3)
    ojo = c + M @ Vector((0.33 * largo, 0, 0.13))
    caja(m, ojo, (0.05, 0.05, 0.04), (0, 0, giro), 'S:negro')

def calabaza_entera(m, c=Vector((0, 0, 0)), s=1.0):
    """Calabaza de Castilla con gajos (anaranjada) y su pedúnculo."""
    perfil = [(0.0, 0.0), (0.25, 0.02), (0.42, 0.12), (0.47, 0.25), (0.42, 0.4), (0.22, 0.48), (0.08, 0.47), (0.0, 0.44)]
    torno(m, [(r * s, z * s) for r, z in perfil], 16, lambda u, v: S('carne_calab'), centro=c,
          arruga=lambda k, i, a, z: 1.0 - 0.09 * (k % 2))
    m.tubo([c + Vector((0, 0, 0.44 * s)), c + Vector((0.03, 0, 0.56 * s))], [0.04 * s, 0.03 * s], 4, lambda u, v: S('hoja_verde'))

def jicara(m, c, rad=0.4, reg_surf=None, lados=10):
    cajete(m, rad=rad, alto=rad * 0.5, lados=lados, reg='barro_negro')

# ------------------------------------------------------------------ NOPALERA
def penca(m, base, d, ancho=0.9, alto=1.3, grueso=0.12, nl=8, na=5, giro=0.0):
    """Penca de nopal: elipsoide aplanado; base = punto de unión abajo, d = dirección hacia arriba de la penca,
    giro = vuelta alrededor de d."""
    d = d.normalized(); n = Vector((0, 0, 1)).cross(d)
    if n.length < 1e-3: n = Vector((1, 0, 0))
    n.normalize(); n = (Matrix.Rotation(giro, 3, d) @ n).normalized(); w = d.cross(n).normalized()
    centro = base + d * (alto / 2)
    P, U = [], []
    for i in range(na + 1):
        lat = -math.pi / 2 + math.pi * i / na
        fila, fu = [], []
        for k in range(nl + 1):
            a = 2 * math.pi * k / nl
            p = centro + d * (math.sin(lat) * alto / 2) + n * (math.cos(lat) * math.cos(a) * ancho / 2) + w * (math.cos(lat) * math.sin(a) * grueso / 2)
            fila.append(p); fu.append(R('nopal', 0.5 + 0.45 * math.cos(lat) * math.cos(a), 0.5 + 0.45 * math.sin(lat)))
        P.append(fila); U.append(fu)
    m.rejilla(P, U)
    return centro, n, d

def tuna_chica(m, base, d, s=1.0):
    d = d.normalized()
    pts = [base + d * (z * s) for z in (0.0, 0.12, 0.3, 0.44, 0.5)]
    m.tubo(pts, [0.06 * s, 0.17 * s, 0.19 * s, 0.13 * s, 0.03 * s], 5, lambda u, v: S('tuna') if v < 0.8 else S('hoja_verde'))

def nopalera(m_nopal, m_tunas, seed=4):
    """Nopal con tunas, ~7 studs de alto y ~6 de ancho: m_nopal = pencas, m_tunas = tunas (se esconden al cortarlas)."""
    r = random.Random(seed)
    tronco = [Vector((0, 0, 0)), Vector((0.06, 0, 0.6)), Vector((0.0, 0.04, 1.1))]
    m_nopal.tubo(tronco, [0.34, 0.28, 0.22], 7, lambda u, v: R('madera', u, v))
    puntas = []

    def crece(base, d, nivel, esc):
        ancho, alto = 1.7 * esc, 2.2 * esc
        centro, nv, dv = penca(m_nopal, base, d, ancho, alto, 0.2 * esc, giro=r.uniform(-0.9, 0.9))
        if nivel < 3:
            hijos = 2 if nivel == 1 else r.choice((1, 2, 2))
            for h in range(hijos):
                t = (h + 0.5) / hijos - 0.5 if hijos > 1 else r.uniform(-0.2, 0.2)
                ang = t * 1.6
                p = centro + dv * (math.cos(ang) * alto * 0.42) + nv * (math.sin(ang) * ancho * 0.42)
                nd = (dv * math.cos(ang) + nv * math.sin(ang)).normalized()
                hor = Vector((nd.x, nd.y, 0)) if Vector((nd.x, nd.y, 0)).length > 0.05 else Vector((1, 0, 0))
                nd = (nd + hor.normalized() * 0.35).normalized()
                crece(p, nd, nivel + 1, esc * 0.85)
        else:
            puntas.append((centro, nv, dv, ancho, alto))

    for k in range(3):
        a = k * 2.1 + 0.4
        d = Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 1))
        crece(tronco[-1] + Vector((math.cos(a) * 0.12, math.sin(a) * 0.12, -0.15)), d, 1, 1.0)
    # tunas en la orilla de arriba de las pencas de la punta
    for centro, nv, dv, ancho, alto in puntas:
        for t in (-0.45, -0.15, 0.15, 0.45):
            if r.random() < 0.3: continue
            ang = t * 1.5
            dirc = dv * math.cos(ang) + nv * math.sin(ang)
            p = centro + dv * (math.cos(ang) * alto / 2 * 0.9) + nv * (math.sin(ang) * ancho / 2 * 0.9)
            tuna_chica(m_tunas, p, dirc, s=1.0)

# ------------------------------------------------------------------ PUESTO v3: letrero y comida por tipo
LETRERO = dict(c=None, ancho=5.4, alto=2.6)

def letrero_quad(m, tipo, c, ancho, alto, orden=None):
    """Cara pintada del letrero (material propio: letreros.png, 2 columnas x 4 filas de 512x256)."""
    i = (orden or TIPOS).index(tipo); col, fila = i % 2, i // 2
    u0, u1 = col * 0.5 + 0.006, col * 0.5 + 0.494
    v1 = 1 - fila * 0.25 - 0.006; v0 = 1 - (fila + 1) * 0.25 + 0.006
    x0, x1 = c.x - ancho / 2, c.x + ancho / 2; z0, z1 = c.z - alto / 2, c.z + alto / 2; y = c.y - 0.08
    m.cara([Vector((x0, y, z0)), Vector((x1, y, z0)), Vector((x1, y, z1)), Vector((x0, y, z1))], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])

def olla_con(m, c, s, surf, lados=12):
    olla(m, c, s=s, con_atole=False, lados=lados)
    disco(m, c + Vector((0, 0, 1.6 * s)), 0.56 * s, lados, surf)

def comida(m, tipo, my, mz):
    """Lo que hay en el mostrador de cada puesto (mostrador de 12.4 de largo, centro en y=my, arriba en z=mz)."""
    if tipo == 'Tamales':
        olla(m, Vector((-4.6, my + 0.2, mz)), s=0.62, con_atole=False, lados=12)
        disco(m, Vector((-4.6, my + 0.2, mz + 1.62 * 0.62)), 0.42, 10, lambda x, y: R('totomoxtle', 0.5 + x * 0.45, 0.5 + y * 0.45), z_dome=0.25)
        pegar(m, tamales, Vector((-2.2, my, mz)), -0.2)
        pegar(m, tamales, Vector((0.3, my - 0.1, mz)), 0.9)
        pegar(m, lambda mm: un_tamal_suelto(mm), Vector((2.2, my - 0.2, mz)), 0.0)
        pegar(m, tortillas, Vector((4.6, my, mz)), 0.3)
    elif tipo == 'Atole':
        olla_con(m, Vector((-4.6, my + 0.2, mz)), 0.6, lambda x, y: R('atole', 0.5 + x * 0.45, 0.75 + y * 0.22))
        olla_con(m, Vector((4.6, my + 0.2, mz)), 0.6, lambda x, y: S('tuna'))
        for k, x in enumerate((-2.8, -1.9)):
            pegar(m, lambda mm: atole(mm, 9), Vector((x, my - 0.3 + 0.3 * k, mz)), k * 0.8)
        for k, x in enumerate((1.9, 2.8)):
            pegar(m, lambda mm: agua_tuna(mm, 9), Vector((x, my - 0.3 + 0.3 * k, mz)), 2.5 + k * 0.6)
        pegar(m, lambda mm: canasta_tunas(mm), Vector((0.0, my, mz)), 0.2)
    elif tipo == 'Caldo':
        olla_con(m, Vector((-4.6, my + 0.2, mz)), 0.62, lambda x, y: R('guisado', 0.5 + x * 0.3, 0.12 + y * 0.08))
        for k, x in enumerate((-2.4, -1.2)):
            pegar(m, caldo, Vector((x, my - 0.2 + 0.3 * k, mz)), k * 1.3)
        pegar(m, lambda mm: (cajete(mm, rad=1.0, alto=0.14, lados=14), pescado(mm, Vector((0, -0.25, 0.05)), 0.2), pescado(mm, Vector((0.05, 0.25, 0.05)), -0.15)), Vector((1.6, my, mz)), 0.0)
        pegar(m, tortillas, Vector((4.6, my, mz)), 0.3)
    elif tipo == 'Guisado':
        for k, x in enumerate((-4.4, -3.0, -1.6)):
            pegar(m, guisado, Vector((x, my - 0.15 + 0.3 * (k % 2), mz)), k)
        calabaza_entera(m, Vector((0.8, my + 0.2, mz)), 1.6)
        calabaza_entera(m, Vector((2.2, my - 0.2, mz)), 1.3)
        pegar(m, lambda mm: (cajete(mm, rad=0.6, alto=0.16, lados=12), chiles_sueltos(mm)), Vector((4.4, my, mz)), 0.0)
    elif tipo == 'Tacos':
        comal(m, Vector((-4.2, my, mz + 0.02)), rad=1.0)
        for k, x in enumerate((-4.6, -3.8)):
            pegar(m, lambda mm: un_taco(mm, R_=0.5), Vector((x, my + 0.2 - 0.4 * k, mz + 0.15)), 1.57 + 0.2 * k)
        pegar(m, tacos, Vector((-1.6, my, mz)), -0.15)
        pegar(m, tacos, Vector((0.6, my - 0.1, mz)), 0.25)
        pegar(m, lambda mm: (cajete(mm, rad=0.55, alto=0.3, lados=12), disco(mm, Vector((0, 0, 0.24)), 0.5, 12, lambda x, y: S('frijol'), z_dome=0.05)), Vector((2.6, my, mz)), 0.0)
        pegar(m, tortillas, Vector((4.6, my, mz)), 0.3)
    elif tipo == 'Elotes':
        brasero(m, Vector((-3.6, my, mz)))
        for k in range(4):
            elote(m, Vector((-4.9 + k * 0.85, my - 0.2, mz + 0.62)), Vector((0.1, 1, 0)), largo=1.0, palo=False)
        pegar(m, lambda mm: (cajete(mm, rad=0.6, alto=0.5, lados=12, reg='cesteria'), [elote(mm, Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, 0.05)), Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, 1))) for a in (0.3, 2.4, 4.4)]), Vector((0.6, my, mz)), 0.0)
        pegar(m, lambda mm: (cajete(mm, rad=0.55, alto=0.22, lados=12), disco(mm, Vector((0, 0, 0.16)), 0.5, 12, lambda x, y: S('chile_rojo'), z_dome=0.1)), Vector((2.6, my, mz)), 0.0)
        for k in range(3):
            pegar(m, elote_asado, Vector((4.0 + k * 0.5, my - 0.2, mz + 0.08)), 0.3, 1.0, Euler((math.radians(88), 0, 0)).to_matrix())

def un_tamal_suelto(m):
    cajete(m, rad=0.7, alto=0.14, lados=12)
    cocina.un_tamal(m, Vector((0, 0.15, 0.06)), 0.2, abierto=True)
    cocina.un_tamal(m, Vector((0, -0.18, 0.06)), -0.1)

def canasta_tunas(m):
    cajete(m, rad=0.6, alto=0.35, lados=12, reg='cesteria')
    r = random.Random(9)
    for k in range(9):
        a = r.uniform(0, 6.28); rr = 0.35 * math.sqrt(r.uniform(0, 1))
        tuna(m, Vector((math.cos(a) * rr, math.sin(a) * rr, 0.2 + 0.06 * (k % 3))), s=0.85, lados=6,
             d=Vector((r.uniform(-1, 1), r.uniform(-1, 1), 0.4)))

def chiles_sueltos(m):
    r = random.Random(2)
    for k in range(6):
        a = r.uniform(0, 6.28); rr = r.uniform(0, 0.3)
        p = Vector((math.cos(a) * rr, math.sin(a) * rr, 0.12)); d = Vector((math.cos(a + 1.5), math.sin(a + 1.5), 0.1))
        col = 'chile_rojo' if k % 3 else 'chile_verde'
        m.tubo([p, p + d * 0.18, p + d * 0.34], [0.05, 0.055, 0.01], 5, lambda u, v, col=col: S(col))

def brasero(m, c):
    """Brasero de barro con brasas para asar elotes."""
    caja(m, c + Vector((0, 0, 0.28)), (2.6, 1.3, 0.56), (0, 0, 0), 'barro', sin_abajo=True)
    disco(m, c + Vector((-0.65, 0, 0.57)), 0.6, 8, lambda x, y: S('ceniza'))
    disco(m, c + Vector((0.65, 0, 0.57)), 0.6, 8, lambda x, y: S('ceniza'))
    r = random.Random(8)
    for k in range(8):
        caja(m, c + Vector((r.uniform(-1.1, 1.1), r.uniform(-0.45, 0.45), 0.6)), (0.25, 0.14, 0.08), (0, 0, r.uniform(0, 3)), 'S:brasa')

def loza_comun(lo, D, z0, HF, HB, my, mz):
    """Lo que tienen todos los puestos (sin la comida del mostrador), más ligero que en v2."""
    olla(lo, Vector((6.6, 1.4, z0 + 2.7)), s=0.75, con_atole=False, lados=10)
    for k in range(3):
        pegar(lo, lambda mm: cajete(mm, rad=0.5, alto=0.22, lados=9), Vector((6.6, -0.6, z0 + 2.7 + k * 0.14)), k * 0.5)
    for k, x in enumerate((-6.3, -5.4)):
        pegar(lo, lambda mm: cajete(mm, rad=0.4, alto=0.2, lados=9), Vector((x, D / 2 - 0.95, z0 + 3.68)), k)
    olla(lo, Vector((-3.6, D / 2 - 0.95, z0 + 3.68)), s=0.42, con_atole=False, lados=8)
    olla(lo, Vector((-5.9, D / 2 - 0.95, z0 + 5.28)), s=0.45, con_atole=False, lados=8)
    olla(lo, Vector((-4.6, D / 2 - 0.95, z0 + 5.28)), s=0.5, con_atole=False, lados=8)
    olla(lo, Vector((-1.2, D / 2 - 2.0, z0 + 0.85)), s=1.0, con_atole=False, lados=11)
    olla(lo, Vector((-6.4, 1.6, z0)), s=0.8, con_atole=False, lados=10)

# Max (14-dic): cada puesto un poco distinto: toldo, faldones, frente del mostrador, cenefa, asientos y lo que cuelga.
# Rayas del toldo: 0 rojo, 1 crudo, 2 ocre, 3 turquesa.
VARIANTES = {
    'Tamales': dict(tela='multi', faldon='picos', frente='petate', cenefa='picos', asientos='banca'),
    'Atole': dict(tela=[3, 1], faldon=[3], frente='carrizo', cenefa=[3, 2], asientos='banquitos'),
    'Caldo': dict(tela='manta', faldon=[0], lados=False, frente='madera', cenefa=[0, 1], asientos='larga'),
    'Guisado': dict(tela=[0, 1], faldon='picos', frente='petate', cenefa=[0, 2], asientos='banca'),
    'Tacos': dict(tela=[2, 0], faldon=[2, 0], frente='madera', cenefa='picos', asientos='banquitos'),
    'Elotes': dict(tela='petate', faldon=[2], lados=False, frente='carrizo', cenefa=[2, 3], asientos='larga'),
}

def cordon(m, a, b):
    m.tubo([a, b], [0.03, 0.03], 4, lambda u, v: S('cordon'))

def guirnalda(m, a, b, color='carne_calab', n=14, caida=0.6):
    """Cordón que cuelga en curva con flores (bolitas) de un color."""
    pts = [a.lerp(b, t) - Vector((0, 0, caida * math.sin(math.pi * t))) for t in [i / 8 for i in range(9)]]
    m.tubo(pts, [0.025] * 9, 4, lambda u, v: S('cordon'))
    for k in range(n):
        t = (k + 0.5) / n; p = a.lerp(b, t) - Vector((0, 0, caida * math.sin(math.pi * t) + 0.05))
        caja(m, p, (0.2, 0.2, 0.18), (0.3 * k, 0.2, 0.7 * k), 'S:' + color, sin_abajo=False)

def adornos(m, tipo, D, z0, HF, HB):
    yb = -D / 2 + 0.4; zb = z0 + HF - 0.35
    def zt(y): return z0 + HF + (HB - HF) * ((y + D / 2) / D) - 0.4
    if tipo in ('Tamales', 'Guisado'):
        for x in (-6.0, 6.0):
            cocina.ristra_chiles(m, Vector((x, yb, zb)), largo=2.0, seed=int(x) + len(tipo))
        for x, y in ((-3.0, 0.5), (3.0, 1.5)):
            cocina.manojo_mazorcas(m, Vector((x, y, zt(y))), seed=int(x * 10))
    if tipo == 'Guisado':
        calabaza_entera(m, Vector((-7.2, -D / 2 - 0.9, 0)), 1.7)
        calabaza_entera(m, Vector((-6.3, -D / 2 - 1.3, 0)), 1.3)
        calabaza_entera(m, Vector((7.0, -D / 2 - 1.0, 0)), 1.5)
    if tipo == 'Atole':
        for k, x in enumerate((-5.5, -4.6, 4.6, 5.5)):
            top = Vector((x, yb, zb)); bot = top - Vector((0, 0, 1.2 + 0.4 * (k % 2)))
            cordon(m, top, bot + Vector((0, 0, 0.6)))
            olla(m, bot - Vector((0, 0, 0.3)), s=0.38, con_atole=False, lados=8)
        # nopal en maceta en la esquina
        olla(m, Vector((-7.3, -D / 2 - 1.0, 0)), s=0.55, con_atole=False, lados=9)
        for k in range(3):
            a = k * 2.1
            penca(m, Vector((-7.3, -D / 2 - 1.0, 0.85)), Vector((math.cos(a) * 0.4, math.sin(a) * 0.4, 1)), 0.9, 1.2, 0.12, giro=a)
    if tipo == 'Caldo':
        for k, x in enumerate((-5.8, -4.9, -4.0, 4.0, 4.9, 5.8)):
            top = Vector((x, yb, zb)); cordon(m, top, top - Vector((0, 0, 0.7)))
            pegar(m, lambda mm: pescado(mm, Vector((0, 0, -0.08)), 0.0, 0.8), top - Vector((0, 0, 1.05)), 0.3 * k, 1.0, Euler((0, math.radians(90), 0)).to_matrix())
    if tipo == 'Tacos':
        zg = z0 + HF - 1.15; yg = -D / 2 - 0.85
        guirnalda(m, Vector((-7.6, yg, zg)), Vector((0, yg, zg)), 'carne_calab', caida=0.5)
        guirnalda(m, Vector((0, yg, zg)), Vector((7.6, yg, zg)), 'tuna', caida=0.5)
        for x in (-6.0, 6.0):
            cocina.ristra_chiles(m, Vector((x, yb, zb - 0.6)), largo=1.4, seed=int(x) + 3)
    if tipo == 'Elotes':
        for x, y in ((-6.0, yb), (-4.5, yb), (4.5, yb), (6.0, yb), (-3.0, 0.5), (0.0, 1.0), (3.0, 1.5)):
            cocina.manojo_mazorcas(m, Vector((x, y, zt(y) if y > yb else zb)), seed=int(x * 7 + y))
        for k, x in enumerate((-7.0, -6.1, 6.6)):  # costales de maíz al frente
            caja(m, Vector((x, -D / 2 - 1.0 - 0.2 * k, 0.55)), (0.9, 0.8, 1.1), (0, 0, 0.3 * k), 'manta', sin_abajo=True)
            disco(m, Vector((x, -D / 2 - 1.0 - 0.2 * k, 1.1)), 0.38, 8, lambda xx, yy: R('tamal', 0.5 + xx * 0.4, 0.25 + yy * 0.2), z_dome=0.1)

def puesto3(M):
    """M: Fogon, Loza (comunes) y por tipo Estructura_<T>, Mostrador_<T>, Letrero_<T> (material letreros), Comida_<T>."""
    W, D = 16.0, 10.0; z0 = 0.55; HF, HB = 8.6, 10.2
    cocina.SIN_PINTURA = True
    for n, t in enumerate(TIPOS):
        cocina.VAR = VARIANTES[t]
        basura = Malla('basura'); fog = M['Fogon'] if n == 0 else Malla('basura2')
        cocina.puesto2(None, {'Estructura': M['Estructura_' + t], 'Mostrador': M['Mostrador_' + t], 'Fogon': fog, 'Loza': basura})
        basura.bm.free()
        if n: fog.bm.free()
        adornos(M['Estructura_' + t], t, D, z0, HF, HB)
    cocina.VAR = None; cocina.SIN_PINTURA = False
    my = -D / 2 + 2.1; mz = z0 + 3.0
    loza_comun(M['Loza'], D, z0, HF, HB, my, mz)
    for t in TIPOS:
        letrero_quad(M['Letrero_' + t], t, Vector((0, -D / 2 - 0.5, z0 + HF + 1.55)), 5.4, 2.6)
        comida(M['Comida_' + t], t, my, mz)

def claves():
    return ['Fogon', 'Loza'] + [p + '_' + t for t in TIPOS for p in ('Estructura', 'Mostrador', 'Letrero', 'Comida')]
