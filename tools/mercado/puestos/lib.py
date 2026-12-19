# Biblioteca para los 4 puestos de plaza (Códices, Plumería, Joyería, Copal). Unidades = studs, Z arriba, frente = -Y.
import math, random, json, os, sys
import bpy, bmesh
from mathutils import Vector, Matrix, Euler
sys.path.append('/usr/local/lib/python3.13/site-packages')
from PIL import Image, ImageDraw

N = 16; CS = 64   # atlas 16x16 celdas de 64 px = 1024 px

COL = {  # colores lisos
 'madera': (140, 95, 55), 'madera_osc': (88, 56, 34), 'madera_cl': (192, 146, 92), 'paja': (206, 172, 92), 'paja_osc': (158, 122, 58),
 'estuco': (238, 228, 207), 'estuco_osc': (212, 196, 166), 'piedra': (176, 164, 146), 'piedra_osc': (122, 112, 99),
 'rojo': (172, 40, 30), 'rojo_osc': (118, 28, 24), 'turquesa': (36, 172, 172), 'turq_osc': (18, 112, 124),
 'jade': (40, 146, 92), 'verde': (66, 156, 62), 'verde_osc': (28, 96, 46), 'azul': (40, 84, 176), 'azul_osc': (24, 48, 120),
 'amarillo': (238, 196, 52), 'oro': (232, 178, 42), 'oro_osc': (170, 120, 26), 'naranja': (232, 118, 28), 'naranja_osc': (186, 82, 18),
 'negro': (32, 28, 26), 'blanco': (246, 243, 236), 'crema': (226, 206, 166), 'gris': (150, 150, 150), 'gris_osc': (96, 96, 96),
 'cobre': (190, 104, 62), 'tinta_azul': (36, 58, 130), 'rosa': (204, 72, 112), 'morado': (110, 52, 120), 'ocre': (200, 140, 40),
 'carbon': (60, 40, 36), 'brasa': (240, 90, 20), 'barro': (176, 98, 58), 'barro_osc': (120, 64, 38), 'cafe_ave': (110, 70, 50),
}
PAT = ['madera_veta', 'paja_hebra', 'estuco_mota', 'piedra_bloque', 'piedra_osc_bloque', 'petate', 'amate', 'amate_g1', 'amate_g2', 'amate_g3',
       'greca', 'rayas', 'carrizo', 'mosaico_turq', 'oro_brillo', 'jade_vetas', 'pluma_verde', 'pluma_turq', 'pluma_roja', 'pluma_azul',
       'pluma_amar', 'pluma_morada', 'flor_naranja', 'flor_amarilla', 'tejido', 'ladrillo', 'penacho_banda', 'mosaico_jade', 'rayas_ocre', 'greca_oro']
CELLS = list(COL.keys()) + PAT
assert len(CELLS) <= N * N

def _p(d, x, y, w, h, c): d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

def pintar(nombre, d, S=CS):
    r = random.Random(hash(nombre) & 0xffff)
    def noise(base, amp=12):
        return tuple(max(0, min(255, b + r.randint(-amp, amp))) for b in base)
    if nombre == 'madera_veta':
        for y in range(S): _p(d, 0, y, S, 1, noise((140, 95, 55), 9) if y % 3 else (112, 74, 42))
    elif nombre == 'paja_hebra':
        for x in range(0, S, 4): _p(d, x, 0, 4, S, noise((206, 172, 92), 9)); _p(d, x + 3, 0, 1, S, (170, 134, 66))
    elif nombre == 'estuco_mota':
        _p(d, 0, 0, S, S, (238, 228, 207))
        for _ in range(90): _p(d, r.randint(0, S - 2), r.randint(0, S - 2), 2, 2, noise((220, 206, 180), 8))
    elif nombre in ('piedra_bloque', 'piedra_osc_bloque'):
        b = (176, 164, 146) if nombre == 'piedra_bloque' else (122, 112, 99)
        _p(d, 0, 0, S, S, noise(b, 6))
        for y in range(0, S, 16):
            _p(d, 0, y, S, 2, tuple(int(v * 0.7) for v in b))
            for x in range((y // 16 % 2) * 16, S, 32): _p(d, x, y, 2, 16, tuple(int(v * 0.7) for v in b))
    elif nombre == 'petate':
        for i in range(8):
            for j in range(8):
                _p(d, i * 8, j * 8, 8, 8, (196, 156, 88) if (i + j) % 2 == 0 else (176, 136, 74))
    elif nombre.startswith('amate'):
        _p(d, 0, 0, S, S, (236, 224, 196))
        for _ in range(40): _p(d, r.randint(0, S - 3), r.randint(0, S - 1), r.randint(2, 6), 1, (214, 198, 164))
        _p(d, 0, 0, S, 3, (172, 40, 30)); _p(d, 0, S - 3, S, 3, (172, 40, 30)); _p(d, 0, 0, 3, S, (172, 40, 30)); _p(d, S - 3, 0, 3, S, (172, 40, 30))
        if nombre != 'amate':
            k = int(nombre[-1])
            for gx in range(2):
                for gy in range(3):
                    x0, y0 = 8 + gx * 26, 8 + gy * 17
                    c = [(172, 40, 30), (30, 28, 26), (36, 58, 130)][(gx + gy + k) % 3]
                    if (gx * 3 + gy + k) % 3 == 0: d.ellipse([x0, y0, x0 + 14, y0 + 11], outline=c, width=2); _p(d, x0 + 5, y0 + 4, 4, 3, c)
                    elif (gx * 3 + gy + k) % 3 == 1: _p(d, x0, y0, 14, 3, c); _p(d, x0 + 5, y0, 3, 12, c); _p(d, x0 + 10, y0 + 6, 5, 3, c)
                    else: d.polygon([(x0, y0 + 11), (x0 + 7, y0), (x0 + 14, y0 + 11)], outline=c); _p(d, x0 + 6, y0 + 6, 3, 6, c)
    elif nombre in ('greca', 'greca_oro'):
        fondo = (172, 40, 30) if nombre == 'greca' else (118, 28, 24); fr = (238, 228, 207) if nombre == 'greca' else (232, 178, 42)
        _p(d, 0, 0, S, S, fondo)
        for i in range(2):
            x = i * 32
            for (a, b, w, h) in ((4, 8, 24, 4), (4, 8, 4, 40), (4, 44, 16, 4), (16, 20, 4, 28), (16, 20, 12, 4), (24, 20, 4, 16), (24, 32, 4, 4)):
                _p(d, x + a, b, w, h, fr)
    elif nombre == 'rayas':
        for i in range(8): _p(d, i * 8, 0, 8, S, [(172, 40, 30), (238, 228, 207), (36, 172, 172), (238, 196, 52)][i % 4])
    elif nombre == 'rayas_ocre':
        for i in range(8): _p(d, i * 8, 0, 8, S, [(232, 118, 28), (238, 196, 52)][i % 2])
    elif nombre == 'carrizo':
        for x in range(0, S, 6): _p(d, x, 0, 5, S, noise((176, 150, 80), 14)); _p(d, x + 5, 0, 1, S, (110, 86, 40))
        _p(d, 0, 14, S, 3, (120, 80, 40)); _p(d, 0, 46, S, 3, (120, 80, 40))
    elif nombre == 'mosaico_turq':
        for i in range(8):
            for j in range(8):
                _p(d, i * 8, j * 8, 8, 8, noise((36, 172, 172) if (i * 3 + j * 5) % 7 else (18, 112, 124), 18)); _p(d, i * 8, j * 8, 8, 1, (12, 70, 80)); _p(d, i * 8, j * 8, 1, 8, (12, 70, 80))
    elif nombre == 'mosaico_jade':
        for i in range(8):
            for j in range(8):
                _p(d, i * 8, j * 8, 8, 8, noise((40, 146, 92) if (i * 5 + j * 3) % 6 else (200, 178, 60), 16)); _p(d, i * 8, j * 8, 8, 1, (16, 70, 40)); _p(d, i * 8, j * 8, 1, 8, (16, 70, 40))
    elif nombre == 'oro_brillo':
        for y in range(S): _p(d, 0, y, S, 1, (min(255, 200 + y // 2), min(255, 150 + y // 3), 36))
    elif nombre == 'jade_vetas':
        _p(d, 0, 0, S, S, (40, 146, 92))
        for _ in range(14): d.line([(r.randint(0, S), r.randint(0, S)), (r.randint(0, S), r.randint(0, S))], fill=(90, 190, 130), width=2)
    elif nombre.startswith('pluma_'):  # u a lo ancho, v a lo largo; costilla al centro, barbas en diagonal
        base = {'pluma_verde': ((28, 110, 54), (70, 190, 90), (24, 160, 150)), 'pluma_turq': ((20, 120, 130), (50, 200, 190), (40, 90, 170)),
                'pluma_roja': ((150, 24, 24), (230, 60, 40), (240, 150, 40)), 'pluma_azul': ((24, 50, 140), (60, 120, 220), (40, 190, 190)),
                'pluma_amar': ((214, 150, 24), (250, 214, 70), (250, 244, 160)), 'pluma_morada': ((90, 40, 120), (160, 80, 170), (60, 140, 160))}[nombre]
        for y in range(S):
            t = y / S
            c = tuple(int(base[0][k] * (1 - t) + base[1][k] * t) if t < 0.8 else int(base[1][k] * (1 - (t - .8) * 5) + base[2][k] * (t - .8) * 5) for k in range(3))
            _p(d, 0, y, S, 1, c)
        for y in range(0, S, 4): d.line([(S // 2, y), (0, y - 10)], fill=tuple(max(0, v - 36) for v in base[0]), width=1); d.line([(S // 2, y), (S, y - 10)], fill=tuple(max(0, v - 36) for v in base[0]), width=1)
        _p(d, S // 2 - 1, 0, 3, S, (240, 236, 200))
    elif nombre in ('flor_naranja', 'flor_amarilla'):
        c1, c2 = ((232, 118, 28), (250, 170, 40)) if nombre == 'flor_naranja' else ((238, 196, 52), (252, 232, 120))
        _p(d, 0, 0, S, S, c1)
        for i in range(24): a = i / 24 * 6.283; d.line([(S / 2, S / 2), (S / 2 + math.cos(a) * 30, S / 2 + math.sin(a) * 30)], fill=c2 if i % 2 else c1, width=3)
        d.ellipse([24, 24, 40, 40], fill=(150, 70, 16))
    elif nombre == 'tejido':
        bandas = [(238, 228, 207), (172, 40, 30), (238, 228, 207), (36, 172, 172), (238, 196, 52), (36, 172, 172), (238, 228, 207), (172, 40, 30)]
        for i, c in enumerate(bandas): _p(d, 0, i * 8, S, 8, c)
        for i in range(8):  # rombos en las bandas 1 y 4
            for y0, c in ((9, (238, 228, 207)), (33, (172, 40, 30))):
                x = i * 8 + 4
                d.polygon([(x, y0), (x + 3, y0 + 3), (x, y0 + 6), (x - 3, y0 + 3)], fill=c)
    elif nombre == 'ladrillo':
        _p(d, 0, 0, S, S, (176, 98, 58))
        for y in range(0, S, 16):
            _p(d, 0, y, S, 2, (110, 56, 34))
            for x in range((y // 16 % 2) * 16, S, 32): _p(d, x, y, 2, 16, (110, 56, 34))
    elif nombre == 'penacho_banda':
        _p(d, 0, 0, S, S, (232, 178, 42))
        for i in range(8): d.ellipse([i * 8 + 1, 20, i * 8 + 7, 44], fill=(36, 172, 172)); _p(d, i * 8 + 3, 28, 2, 8, (172, 40, 30))
    else:
        raise KeyError(nombre)

def atlas(ruta):
    im = Image.new('RGB', (N * CS, N * CS), (255, 0, 255)); d = ImageDraw.Draw(im)
    for i, nm in enumerate(CELLS):
        x, y = (i % N) * CS, (i // N) * CS
        if nm in COL: _p(d, x, y, CS, CS, COL[nm])
        else:
            sub = Image.new('RGB', (CS, CS)); sd = ImageDraw.Draw(sub); pintar(nm, sd); im.paste(sub, (x, y))
    im.save(ruta); return ruta

def uvc(nombre, lu, lv, m=0.07):
    i = CELLS.index(nombre); c, r = i % N, i // N
    return ((c + m + (1 - 2 * m) * lu) / N, 1 - (r + m + (1 - 2 * m) * (1 - lv)) / N)

class Malla:
    def __init__(s, nombre):
        s.nombre = nombre; s.bm = bmesh.new(); s.uv = s.bm.loops.layers.uv.new('UV'); s.pila = [Matrix.Identity(4)]; s.col = []; s.puntos = {}
    def push(s, M): s.pila.append(s.pila[-1] @ M)
    def pop(s): s.pila.pop()
    def T(s, v): return s.pila[-1] @ Vector(v)
    def poly(s, pts, mat, uv=None, doble=False):
        vs = [s.bm.verts.new(s.T(p)) for p in pts]
        if uv is None: uv = [(0, 0), (1, 0), (1, 1), (0, 1)] if len(pts) == 4 else [(.5, .5)] * len(pts)
        try: f = s.bm.faces.new(vs)
        except ValueError: return
        for l, (a, b) in zip(f.loops, uv): l[s.uv].uv = uvc(mat, a, b)
        if doble:
            nn = f.normal.copy() if f.calc_area() > 1e-9 else Vector((0, 0, 0))
            f.normal_update(); nn = f.normal.copy()
            vs2 = [s.bm.verts.new(s.T(p) - nn * 0.03) for p in pts][::-1]; f2 = s.bm.faces.new(vs2)
            for l, (a, b) in zip(f2.loops, uv[::-1]): l[s.uv].uv = uvc(mat, a, b)
        return f
    def box(s, c, sz, mat, rot=(0, 0, 0), mats=None, col=False):
        c = Vector(c); hx, hy, hz = (sz[0] / 2, sz[1] / 2, sz[2] / 2); R = Euler(rot).to_matrix()
        s.push(Matrix.Translation(c) @ R.to_4x4())
        P = lambda x, y, z: (x * hx, y * hy, z * hz)
        mm = mats or {}
        for nm, pts in (('bot', [(-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)]), ('top', [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]),
                        ('front', [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)]), ('back', [(1, 1, -1), (-1, 1, -1), (-1, 1, 1), (1, 1, 1)]),
                        ('left', [(-1, 1, -1), (-1, -1, -1), (-1, -1, 1), (-1, 1, 1)]), ('right', [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)])):
            s.poly([P(*p) for p in pts], mm.get(nm, mat))
        s.pop()
        if col: s.col.append({'c': [round(v, 2) for v in s.T(c)], 's': [abs(sz[0]), abs(sz[1]), abs(sz[2])], 'rz': round(math.degrees(rot[2]), 1)})
    def viga(s, a, b, w, mat, w2=None):
        a, b = Vector(a), Vector(b); d = b - a; L = d.length
        if L < 1e-6: return
        z = d.normalized(); x = z.orthogonal().normalized(); y = z.cross(x)
        M = Matrix(((x.x, y.x, z.x, 0), (x.y, y.y, z.y, 0), (x.z, y.z, z.z, 0), (0, 0, 0, 1)))
        s.push(Matrix.Translation(a) @ M)
        s.cuerpo4(L, w, w2 if w2 is not None else w, mat)
        s.pop()
    def cuerpo4(s, L, w, w2, mat):
        h, h2 = w / 2, w2 / 2
        b = [(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)]; t = [(-h2, -h2, L), (h2, -h2, L), (h2, h2, L), (-h2, h2, L)]
        for i in range(4):
            j = (i + 1) % 4; s.poly([b[i], b[j], t[j], t[i]], mat)
        s.poly(b[::-1], mat); s.poly(t, mat)
    def cil(s, base, r, h, n, mat, r2=None, rot=(0, 0, 0), tapa=True, abierto=False, col=False):
        r2 = r if r2 is None else r2
        s.push(Matrix.Translation(Vector(base)) @ Euler(rot).to_matrix().to_4x4())
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            s.poly([(r * math.cos(a0), r * math.sin(a0), 0), (r * math.cos(a1), r * math.sin(a1), 0), (r2 * math.cos(a1), r2 * math.sin(a1), h), (r2 * math.cos(a0), r2 * math.sin(a0), h)], mat, [(i / n, 0), ((i + 1) / n, 0), ((i + 1) / n, 1), (i / n, 1)])
            if tapa and r2 > 0.001: pass
        if tapa:
            circ = [(.5 + .5 * math.cos(2 * math.pi * i / n), .5 + .5 * math.sin(2 * math.pi * i / n)) for i in range(n)]
            if r2 > 0.001: s.poly([(r2 * math.cos(2 * math.pi * i / n), r2 * math.sin(2 * math.pi * i / n), h) for i in range(n)], mat, circ)
            if r > 0.001: s.poly([(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), 0) for i in range(n)][::-1], mat, circ[::-1])
        if abierto:  # cara interior
            for i in range(n):
                a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
                s.poly([(r2 * math.cos(a0), r2 * math.sin(a0), h), (r2 * math.cos(a1), r2 * math.sin(a1), h), (r * math.cos(a1), r * math.sin(a1), 0), (r * math.cos(a0), r * math.sin(a0), 0)], mat)
        s.pop()
        if col: s.col.append({'c': [round(v, 2) for v in s.T(Vector(base) + Vector((0, 0, h / 2)))], 's': [2 * max(r, r2), 2 * max(r, r2), h], 'rz': 0})
    def esfera(s, c, r, mat, n=8, esc=(1, 1, 1), mats=None):
        s.push(Matrix.Translation(Vector(c)) @ Matrix.Diagonal((*esc, 1)))
        rings = max(3, n // 2)
        def pt(i, j):
            th = math.pi * j / rings; ph = 2 * math.pi * i / n
            return (r * math.sin(th) * math.cos(ph), r * math.sin(th) * math.sin(ph), r * math.cos(th))
        for j in range(rings):
            for i in range(n):
                i2 = (i + 1) % n
                if j == 0: s.poly([pt(i, 0), pt(i, 1), pt(i2, 1)], mat)
                elif j == rings - 1: s.poly([pt(i, j), pt(i, j + 1), pt(i2, j)], mat)
                else: s.poly([pt(i, j), pt(i, j + 1), pt(i2, j + 1), pt(i2, j)], mat)
        s.pop()
    def losa(s, p0, p1, p2, p3, esp, mat, mat_borde=None, mat_bajo=None):
        """Prisma: cara superior p0..p3 (en orden contra reloj visto desde arriba), espesor hacia abajo (normal)."""
        p0, p1, p2, p3 = map(Vector, (p0, p1, p2, p3)); n = (p1 - p0).cross(p3 - p0).normalized(); dn = n * -esp
        top = [p0, p1, p2, p3]; bot = [p + dn for p in top]
        s.poly(top, mat); s.poly(bot[::-1], mat_bajo or mat)
        for i in range(4):
            j = (i + 1) % 4; s.poly([top[i], bot[i], bot[j], top[j]][::-1] if False else [bot[i], bot[j], top[j], top[i]], mat_borde or mat)
    def tri_prisma(s, a, b, c, d, mat):
        a, b, c, d = Vector(a), Vector(b), Vector(c), Vector(d)
        A = [a, b, c]; B = [p + d for p in A]
        s.poly(A, mat); s.poly(B[::-1], mat)
        for i in range(3):
            j = (i + 1) % 3; s.poly([A[i], A[j], B[j], B[i]], mat)
    def pluma(s, base, dirv, largo, ancho, mat, curva=0.0, seg=4, lado=None):
        """Pluma: tira en forma de hoja puntiaguda desde base en dirección dirv; curva = desvío lateral en ángulo (rad).
        lado = vector del plano de la pluma (si None, se usa el plano que contiene a dirv y la normal Z... ver abajo)."""
        base, dirv = Vector(base), Vector(dirv).normalized()
        w = Vector(lado).normalized() if lado is not None else dirv.cross(Vector((0, 1, 0)) if abs(dirv.y) < .9 else Vector((1, 0, 0))).normalized()
        pts = []
        p = base.copy(); d = dirv.copy()
        for i in range(seg + 1):
            t = i / seg; ww = ancho * math.sin(math.pi * (0.12 + 0.88 * t)) ** 0.8 * (1 - 0.15 * t)
            pts.append((p.copy(), ww, t))
            if i < seg:
                d = (d + w * curva / seg).normalized(); p = p + d * (largo / seg)
        for i in range(seg):
            (a, wa, ta), (b, wb, tb) = pts[i], pts[i + 1]
            s.poly([a - w * wa / 2, a + w * wa / 2, b + w * wb / 2, b - w * wb / 2], mat, [(0, ta), (1, ta), (1, tb), (0, tb)], doble=True)
