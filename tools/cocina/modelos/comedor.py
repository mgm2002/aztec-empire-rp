# Comedor techado al frente de cada puesto (Max 14-dic 06:18 UTC: "más amplios, con asientos y mesas para comer
# como en los tianguis", "cada puesto diferente", letrero con texto aparte del de iconos).
# Blender: frente = -Y. La cocina (puesto2) ocupa y -5..5; el comedor y -16.5..-5, x -10..10, piso z = 0.
import math, random
from mathutils import Vector, Euler
import cocina, platos
from cocina import R, S, torno, disco, caja, viga, cajete, Malla

COLS = {}   # tipo -> [(nombre, cx, cy, cz, sx, sy, sz)]  cajas de colisión (Blender)
SEATS = {}  # tipo -> [(x, y, z, fx, fy, tipo)]  asiento: punto del asiento, hacia dónde mira, "silla" o "pose"
TABLA = {}  # tipo -> (cx, cy, cz, ancho, alto)  tabla del letrero con texto

def col(t, nombre, c, s):
    COLS.setdefault(t, []).append((nombre, round(c.x, 3), round(c.y, 3), round(c.z, 3), round(s[0], 3), round(s[1], 3), round(s[2], 3)))

def asiento(t, p, f, tipo='silla'):
    SEATS.setdefault(t, []).append((round(p.x, 3), round(p.y, 3), round(p.z, 3), round(f.x, 3), round(f.y, 3), tipo))

# ------------------------------------------------------------------ techo
def toldo_comedor(e, t, tela, forma, yb=-5.0, yf=-16.0, X=10.2, zb=7.9, zf=6.9, picos=True, cumbre=9.2):
    """Postes, largueros y toldo del comedor. forma: 'inclinado' (de atrás hacia el frente) o 'dos_aguas' (cumbrera en X)."""
    r = random.Random(len(t))
    ym = (yb + yf) / 2
    if forma == 'dos_aguas':
        alt = lambda y: zf + (cumbre - zf) * (1 - abs(y - ym) / ((yb - yf) / 2))
    else:
        alt = lambda y: zf + (zb - zf) * (y - yf) / (yb - yf)
    postes = [(sx * (X - 0.4), y) for sx in (-1, 1) for y in (yb - 0.2, yf + 0.3)]
    if forma == 'dos_aguas':
        postes += [(sx * (X - 0.4), ym) for sx in (-1, 1)]
    for x, y in postes:
        h = alt(y) - 0.1
        viga(e, Vector((x, y, 0)), Vector((x + r.uniform(-0.04, 0.04), y, h)), 0.22, lados=6)
        caja(e, Vector((x, y, 0.2)), (0.6, 0.6, 0.4), (0, 0, 0), 'piedra')
        col(t, 'Colision_Poste', Vector((x, y, h / 2)), (0.5, 0.5, h))
    for y in (yb - 0.2, yf + 0.3) + ((ym,) if forma == 'dos_aguas' else ()):
        viga(e, Vector((-X, y, alt(y) - 0.15)), Vector((X, y, alt(y) - 0.15)), 0.16)
    # tela por tiras (una raya por tira)
    n_y = 8; n_x = 14
    def franja(k, a, v): return R('toldo', k / 8 + 0.02 + a * (1 / 8 - 0.04), v)
    for i in range(n_y):
        for j in range(n_x):
            y0 = yb + (yf - yb) * i / n_y; y1 = yb + (yf - yb) * (i + 1) / n_y
            x0 = -X - 0.3 + (2 * X + 0.6) * j / n_x; x1 = -X - 0.3 + (2 * X + 0.6) * (j + 1) / n_x
            sag = lambda y, xx: (0.1 if 0 < abs(xx) < X else 0) * 0
            q = [Vector((x0, y0, alt(y0) + 0.08)), Vector((x1, y0, alt(y0) + 0.08)), Vector((x1, y1, alt(y1) + 0.08)), Vector((x0, y1, alt(y1) + 0.08))]
            if tela in ('manta', 'petate'):
                uv = [R(tela, j / n_x, i / n_y), R(tela, (j + 1) / n_x, i / n_y), R(tela, (j + 1) / n_x, (i + 1) / n_y), R(tela, j / n_x, (i + 1) / n_y)]
            elif tela == 'multi':
                uv = [R('toldo', (j % 8) / 8, 0.15 + 0.7 * i / n_y), R('toldo', (j % 8 + 1) / 8, 0.15 + 0.7 * i / n_y),
                      R('toldo', (j % 8 + 1) / 8, 0.15 + 0.7 * (i + 1) / n_y), R('toldo', (j % 8) / 8, 0.15 + 0.7 * (i + 1) / n_y)]
            else:
                k = tela[j % len(tela)]
                uv = [franja(k, 0, 0.2), franja(k, 1, 0.2), franja(k, 1, 0.8), franja(k, 0, 0.8)]
            e.cara(q, uv); e.cara(q[::-1], uv[::-1])
    # faldón del frente (y de los lados si es inclinado)
    if picos:
        zfr = alt(yf)
        for k in range(5):
            x0 = -X - 0.3 + (2 * X + 0.6) * k / 5; x1 = -X - 0.3 + (2 * X + 0.6) * (k + 1) / 5
            q = [Vector((x0, yf, zfr - 0.9)), Vector((x1, yf, zfr - 0.9)), Vector((x1, yf, zfr + 0.08)), Vector((x0, yf, zfr + 0.08))]
            uv = [R('toldo', 0, 0.0), R('toldo', 1, 0.0), R('toldo', 1, 0.11), R('toldo', 0, 0.11)]
            e.cara(q, uv); e.cara([q[1], q[0], q[3], q[2]], [uv[0], uv[1], uv[2], uv[3]])
    return alt

def tabla_texto(e, t, c, ancho=8.0, alto=1.5):
    """Tabla del letrero con texto: va en su propia malla (Tabla_<Tipo>); el juego le pone el texto encima."""
    x0, x1 = c.x - ancho / 2, c.x + ancho / 2; z0, z1 = c.z - alto / 2, c.z + alto / 2; y = c.y - 0.1
    e.cara([Vector((x0, y, z0)), Vector((x1, y, z0)), Vector((x1, y, z1)), Vector((x0, y, z1))],
           [R('manta', 0, 0), R('manta', 1, 0), R('manta', 1, 0.3), R('manta', 0, 0.3)])
    caja(e, Vector((c.x, c.y + 0.05, c.z)), (ancho + 0.35, 0.2, alto + 0.35), (0, 0, 0), 'S:chile_rojo', sin_abajo=False)
    TABLA[t] = (c.x, c.y, c.z, ancho, alto)

# ------------------------------------------------------------------ muebles
def mesa(m, t, c, largo, ancho, alto=2.5, mantel=None, patas='madera'):
    caja(m, c + Vector((0, 0, alto - 0.12)), (largo, ancho, 0.24), (0, 0, 0), 'madera', sin_abajo=False)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p = c + Vector((sx * (largo / 2 - 0.35), sy * (ancho / 2 - 0.3), 0))
            caja(m, p + Vector((0, 0, (alto - 0.24) / 2)), (0.3, 0.3, alto - 0.24), (0, 0, 0), 'madera')
    if mantel is not None:  # tira de tela al centro de la mesa
        k = mantel
        uv = [R('toldo', k / 8 + 0.02, 0.3), R('toldo', (k + 1) / 8 - 0.02, 0.3), R('toldo', (k + 1) / 8 - 0.02, 0.7), R('toldo', k / 8 + 0.02, 0.7)]
        z = c.z + alto + 0.01
        if largo >= ancho:
            q = [Vector((c.x - largo / 2 + 0.1, c.y - 0.4, z)), Vector((c.x + largo / 2 - 0.1, c.y - 0.4, z)), Vector((c.x + largo / 2 - 0.1, c.y + 0.4, z)), Vector((c.x - largo / 2 + 0.1, c.y + 0.4, z))]
        else:
            q = [Vector((c.x - 0.4, c.y - ancho / 2 + 0.1, z)), Vector((c.x + 0.4, c.y - ancho / 2 + 0.1, z)), Vector((c.x + 0.4, c.y + ancho / 2 - 0.1, z)), Vector((c.x - 0.4, c.y + ancho / 2 - 0.1, z))]
        m.cara(q, uv)
    col(t, 'Colision_Mesa', c + Vector((0, 0, alto / 2)), (largo, ancho, alto))

def banca(m, t, c, largo, giro=0.0, alto=1.45, mira=Vector((0, 1, 0)), n=None):
    """Banca de tablón; registra n asientos mirando hacia 'mira'."""
    M_ = Euler((0, 0, giro)).to_matrix()
    caja(m, c + Vector((0, 0, alto - 0.1)), (largo, 0.9, 0.2), (0, 0, giro), 'madera', sin_abajo=False)
    for s in (-1, 1):
        caja(m, c + M_ @ Vector((s * (largo / 2 - 0.4), 0, (alto - 0.2) / 2)), (0.3, 0.8, alto - 0.2), (0, 0, giro), 'madera')
    sx, sy = (largo, 0.9) if abs(math.sin(giro)) < 0.5 else (0.9, largo)
    col(t, 'Colision_Banca', c + Vector((0, 0, alto / 2)), (sx, sy, alto))
    n = n or max(1, int(largo // 2.2))
    for i in range(n):
        off = M_ @ Vector(((i + 0.5) / n * largo - largo / 2, 0, 0))
        asiento(t, c + off + Vector((0, 0, alto)), mira)

def banquito(m, t, c, alto=1.45, mira=Vector((0, 1, 0)), r_=0.45, tronco=False):
    if tronco:
        torno(m, [(0.0, 0.0), (r_ * 1.1, 0.0), (r_, alto * 0.95), (r_ * 0.97, alto), (0.0, alto)], 9,
              lambda u, v: R('madera', u, v) if v < 0.95 else S('madera_osc'), centro=c)
    else:
        cocina.banquito(m, c, r_, alto - 0.07)
    col(t, 'Colision_Banquito', c + Vector((0, 0, alto / 2)), (r_ * 1.6, r_ * 1.6, alto))
    asiento(t, c + Vector((0, 0, alto)), mira)

def mesa_redonda(m, t, c, rad=1.3, alto=2.5, tronco=False):
    if tronco:
        torno(m, [(0.0, 0.0), (rad * 0.55, 0.0), (rad * 0.45, alto * 0.5), (rad * 0.5, alto - 0.3), (rad, alto - 0.25), (rad, alto), (0.0, alto)], 12,
              lambda u, v: R('madera', u, v) if v < 0.9 else S('madera_osc'), centro=c)
    else:
        torno(m, [(0.0, 0.0), (0.5, 0.0), (0.18, 0.15), (0.16, alto - 0.3), (rad, alto - 0.22), (rad, alto), (0.0, alto)], 12,
              lambda u, v: R('madera', u, v), centro=c)
    col(t, 'Colision_Mesa', c + Vector((0, 0, alto / 2)), (rad * 1.6, rad * 1.6, alto))

def petate_suelo(m, c, sx, sy):
    z = c.z + 0.03
    m.cara([Vector((c.x - sx / 2, c.y - sy / 2, z)), Vector((c.x + sx / 2, c.y - sy / 2, z)), Vector((c.x + sx / 2, c.y + sy / 2, z)), Vector((c.x - sx / 2, c.y + sy / 2, z))],
           [R('petate', 0, 0), R('petate', 1, 0), R('petate', 1, 1), R('petate', 0, 1)])

def salsera(m, c, color='chile_rojo'):
    """Cajetito de salsa en la mesa."""
    platos.pegar(m, lambda mm: (cajete(mm, rad=0.28, alto=0.16, lados=8), disco(mm, Vector((0, 0, 0.12)), 0.24, 8, lambda x, y: S(color))), c)

def en_mesa(m, c, k, seed=0):
    """Cosas en la mesa: salsas, jarro y a veces tortillas."""
    r = random.Random(seed)
    salsera(m, c + Vector((-0.5, 0.1, 0)), 'chile_rojo')
    salsera(m, c + Vector((0.1, -0.15, 0)), 'chile_verde')
    if k % 2 == 0:
        platos.pegar(m, lambda mm: platos.atole(mm, 8), c + Vector((0.7, 0.15, 0)), r.uniform(0, 3), 0.8)
    else:
        platos.pegar(m, platos.tortillas, c + Vector((0.8, 0.1, 0)), r.uniform(0, 3), 0.7)

# ------------------------------------------------------------------ cada comedor
# Rayas del toldo: 0 rojo, 1 crudo, 2 ocre, 3 turquesa.
def comedor(e, m, t):
    """e = Estructura_<T> (techo), m = Mesas_<T> (muebles), t = tipo."""
    V = platos.VARIANTES[t]
    if t == 'Tamales':  # dos mesas largas con bancas, toldo de colores inclinado
        alt = toldo_comedor(e, t, 'multi', 'inclinado')
        for x in (-4.7, 4.7):
            mesa(m, t, Vector((x, -10.8, 0)), 7.6, 1.9, mantel=0)
            banca(m, t, Vector((x, -9.0, 0)), 7.2, mira=Vector((0, -1, 0)), n=3)
            banca(m, t, Vector((x, -12.6, 0)), 7.2, mira=Vector((0, 1, 0)), n=3)
            for k, dx in enumerate((-2.2, 1.6)):
                en_mesa(m, Vector((x + dx, -10.8, 2.5)), k, int(x))
    elif t == 'Atole':  # barra con banquitos altos y mesitas redondas, toldo turquesa a dos aguas
        alt = toldo_comedor(e, t, [3, 1], 'dos_aguas', cumbre=9.0, zf=6.8, zb=7.6)
        caja(m, Vector((0, -8.6, 1.55)), (9.4, 1.2, 3.1), (0, 0, 0), 'madera', sin_abajo=True)
        caja(m, Vector((0, -8.6, 3.18)), (10.0, 1.6, 0.18), (0, 0, 0), 'madera', sin_abajo=False)
        col(t, 'Colision_Barra', Vector((0, -8.6, 1.6)), (10.0, 1.6, 3.2))
        for i in range(4):
            banquito(m, t, Vector((-3.45 + i * 2.3, -10.0, 0)), alto=2.1, mira=Vector((0, 1, 0)), r_=0.4)
        for i, x in enumerate((-5.2, 5.2)):
            mesa_redonda(m, t, Vector((x, -13.6, 0)), rad=1.2)
            for a in (math.pi / 2 + 0.0, math.pi / 2 + 2.1, math.pi / 2 - 2.1):
                p = Vector((x + math.cos(a) * 2.0, -13.6 + math.sin(a) * 2.0, 0))
                banquito(m, t, p, mira=(Vector((x, -13.6, 0)) - p).normalized())
            platos.pegar(m, lambda mm: platos.agua_tuna(mm, 8), Vector((x - 0.3, -13.5, 2.5)), 0.5 * i, 0.8)
            salsera(m, Vector((x + 0.4, -13.8, 2.5)), 'tuna')
        for k, x in enumerate((-3.5, 0.0, 3.0)):
            platos.pegar(m, lambda mm: platos.atole(mm, 8), Vector((x, -8.6, 3.27)), k, 0.8)
    elif t == 'Caldo':  # mesa comunal larga hacia el frente, toldo de manta plano
        alt = toldo_comedor(e, t, 'manta', 'inclinado', zb=7.6, zf=7.0, picos=False)
        for k in range(14):  # cenefa roja lisa en lugar de picos
            x0 = -10.5 + 21 * k / 14; x1 = -10.5 + 21 * (k + 1) / 14; z = alt(-16.0)
            q = [Vector((x0, -16.0, z - 0.7)), Vector((x1, -16.0, z - 0.7)), Vector((x1, -16.0, z + 0.08)), Vector((x0, -16.0, z + 0.08))]
            uv = [S('chile_rojo')] * 4; e.cara(q, uv); e.cara(q[::-1], uv)
        mesa(m, t, Vector((0, -11.0, 0)), 2.0, 8.6, mantel=1)
        for sx in (-1, 1):
            banca(m, t, Vector((sx * 1.8, -11.0, 0)), 8.2, giro=math.pi / 2, mira=Vector((-sx, 0, 0)), n=4)
        for k, y in enumerate((-8.5, -11.0, -13.5)):
            platos.pegar(m, platos.caldo, Vector((0.3, y, 2.5)), k, 0.9)
            salsera(m, Vector((-0.4, y + 0.3, 2.5)), 'chile_verde')
        for x in (-7.0, 7.0):  # mesitas a los lados
            mesa(m, t, Vector((x, -11.0, 0)), 2.2, 2.2)
            banquito(m, t, Vector((x, -9.2, 0)), mira=Vector((0, -1, 0)))
            banquito(m, t, Vector((x, -12.8, 0)), mira=Vector((0, 1, 0)))
            en_mesa(m, Vector((x, -11.0, 2.5)), 1, int(x))
    elif t == 'Guisado':  # petates con mesitas bajas: se come sentado en el suelo; toldo rojo y blanco a dos aguas
        alt = toldo_comedor(e, t, [0, 1], 'dos_aguas', cumbre=9.4)
        for x, y in ((-5.0, -8.8), (5.0, -8.8), (-5.0, -13.4), (5.0, -13.4)):
            petate_suelo(m, Vector((x, y, 0)), 5.6, 3.8)
            caja(m, Vector((x, y, 0.45)), (2.6, 1.4, 0.9), (0, 0, 0), 'madera', sin_abajo=True)
            col(t, 'Colision_Mesa', Vector((x, y, 0.45)), (2.6, 1.4, 0.9))
            for sx in (-1, 1):
                for sy in (-1, 1):
                    asiento(t, Vector((x + sx * 0.8, y + sy * 1.4, 0.1)), Vector((0, -sy, 0)), 'pose')
            platos.pegar(m, platos.guisado, Vector((x - 0.5, y, 0.9)), x, 0.8)
            salsera(m, Vector((x + 0.6, y + 0.1, 0.9)), 'chile_rojo')
    elif t == 'Tacos':  # mesitas cuadradas con 4 banquitos, toldo ocre y rojo inclinado
        alt = toldo_comedor(e, t, [2, 0], 'inclinado', zb=8.0, zf=7.2)
        for x in (-5.4, 0.0, 5.4):
            for y in ((-9.3, -13.6) if x != 0.0 else (-11.4,)):
                mesa(m, t, Vector((x, y, 0)), 2.4, 2.4, mantel=2 if x == 0 else 0)
                for d in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), Vector((0, -1, 0))):
                    banquito(m, t, Vector((x, y, 0)) + d * 1.9, mira=-d)
                en_mesa(m, Vector((x, y, 2.5)), int(y), int(x * 10 + y))
    else:  # Elotes: mesas de tronco con tocones, toldo de petate inclinado
        alt = toldo_comedor(e, t, 'petate', 'inclinado', zb=7.8, zf=6.9, picos=False)
        for x, y in ((-5.6, -9.4), (5.6, -9.4), (0.0, -13.4)):
            mesa_redonda(m, t, Vector((x, y, 0)), rad=1.4, alto=2.4, tronco=True)
            for a in (0.3, 0.3 + 2.1, 0.3 + 4.2):
                p = Vector((x + math.cos(a) * 2.2, y + math.sin(a) * 2.2, 0))
                banquito(m, t, p, alto=1.4, mira=(Vector((x, y, 0)) - p).normalized(), r_=0.5, tronco=True)
            platos.pegar(m, platos.elote_asado, Vector((x - 0.2, y, 2.4)), x, 1.0, Euler((math.radians(85), 0, 0)).to_matrix())
            salsera(m, Vector((x + 0.5, y + 0.2, 2.4)), 'chile_rojo')
    # tabla del letrero con texto, parada sobre el larguero del frente
    zf = alt(-15.7)
    tabla_texto(cocina_tabla[t], t, Vector((0, -16.15, zf + 0.85)))
    for x in (-3.6, 3.6):
        viga(e, Vector((x, -15.95, zf - 0.3)), Vector((x, -15.95, zf + 1.6)), 0.1, lados=4)

cocina_tabla = {}

def puesto4(M):
    """M por tipo: Estructura_, Mostrador_, Mesas_, Tabla_, Letrero_, Comida_; comunes Fogon y Loza."""
    for t in platos.TIPOS:
        platos.VARIANTES[t]['asientos'] = 'ninguno'
        cocina_tabla[t] = M['Tabla_' + t]
    platos.puesto3(M)
    for t in platos.TIPOS:
        comedor(M['Estructura_' + t], M['Mesas_' + t], t)

def claves():
    return ['Fogon', 'Loza'] + [p + '_' + t for t in platos.TIPOS for p in ('Estructura', 'Mostrador', 'Mesas', 'Tabla', 'Letrero', 'Comida')]
