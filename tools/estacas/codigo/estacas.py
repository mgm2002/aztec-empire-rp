# Estacas de chinampa en una sola malla por tramo (prototipo).
# Unidades: 1 unidad de Blender = 1 stud (Studio importa el glb sin convertir).
# Ejes del tramo: X a lo largo de la orilla (centrado en 0), +Y hacia el agua (Y=0 = orilla del terreno),
# Z arriba (Z=0 = nivel del agua; el pasto de la chinampa está en Z=+4).
# Uso: python estacas.py OUTDIR TEXDIR [VISTAS] [TEXDIR_TABLAS]
import sys, os, math, random, json
ARG = sys.argv[1:]
OUT, TEX = ARG[0], ARG[1]
VISTAS = ARG[2] if len(ARG) > 2 else 'canal,alto,cerca'
TEX_T = ARG[3] if len(ARG) > 3 else None
sys.argv = [sys.argv[0], OUT]
sys.path.insert(0, '/mnt/project-files/rendimiento/arboles/codigo')
import arbol  # resetea la escena y trae el ahuejote ligero (mismo que ya está en el juego)
import bpy, bmesh
from mathutils import Vector, Matrix

sc = bpy.context.scene
PASO = 7.0          # studs entre estacas
Z0 = -1.5           # base (bajo el agua), igual que el muro de hoy
Z_PASTO = 4.0
Z_BANDA = 4.5       # tope de las varas tejidas (un poco arriba del pasto)
Y_EST = 0.9         # eje de las estacas desde la orilla (igual que los palos de hoy)
LADOS = 6


def lin(r, g, b): return ((r / 255) ** 2.2, (g / 255) ** 2.2, (b / 255) ** 2.2, 1)


def mat_atlas(nombre, texdir):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; nt = m.node_tree
    b = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(texdir, 'atlas_color.png'))
    n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(os.path.join(texdir, 'atlas_normal.png'))
    n.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 1.0
    nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    nt.links.new(n.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.92
    return m


def uv_madera(z):  # mitad de arriba del atlas
    y = (6.0 - z) / 7.5
    return 1.0 - 0.5 * min(max(y, 0.0), 1.0)


def uv_banda(z):  # mitad de abajo
    y = (Z_BANDA + 0.1 - z) / (Z_BANDA + 0.1 - Z0)
    return 0.5 - 0.5 * min(max(y, 0.0), 1.0)


def tramo(nombre, n, seed, mat, banda=True):
    """n estacas, largo n*PASO, centrado en X=0."""
    rnd = random.Random(seed)
    L = n * PASO
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap')

    def cara(vs, uvs):
        f = bm.faces.new(vs)
        for lp, uv in zip(f.loops, uvs):
            lp[uvl].uv = uv
        return f

    xs = []
    for k in range(n):
        x = -L / 2 + (k + 0.5) * PASO + rnd.uniform(-0.7, 0.7)
        xs.append(x)
        y = Y_EST + rnd.uniform(-0.15, 0.2)
        r0 = rnd.uniform(0.55, 0.72); r1 = r0 * rnd.uniform(0.8, 0.92)
        top = rnd.uniform(5.0, 6.1)
        lean = Vector((rnd.uniform(-0.05, 0.05), rnd.uniform(-0.02, 0.06), 1)).normalized()
        zm = rnd.uniform(1.5, 2.8); crook = Vector((rnd.uniform(-0.12, 0.12), rnd.uniform(-0.1, 0.1), 0))
        rot = rnd.uniform(0, 2 * math.pi); u0 = rnd.random()
        cut = Vector((math.cos(rnd.uniform(0, 6.28)), math.sin(rnd.uniform(0, 6.28)), 0)) * rnd.uniform(0.25, 0.5)
        anillos = []
        for (z, r, off) in ((Z0, r0, Vector()), (zm, (r0 + r1) / 2, crook), (top, r1, Vector())):
            c = Vector((x, y, 0)) + lean * (z - Z0) / lean.z + off
            c.z = z
            ring = []
            for s in range(LADOS):
                a = rot + 2 * math.pi * s / LADOS
                d = Vector((math.cos(a), math.sin(a), 0))
                p = c + d * r
                if z == top:
                    p.z += d.dot(cut)  # corte inclinado
                ring.append(bm.verts.new(p))
            anillos.append((ring, z))
        for (ra, za), (rb, zb) in zip(anillos[:-1], anillos[1:]):
            for s in range(LADOS):
                s2 = (s + 1) % LADOS
                ua = u0 + s / LADOS * 0.5; ub = u0 + (s + 1) / LADOS * 0.5
                cara([ra[s], ra[s2], rb[s2], rb[s]],
                     [(ua, uv_madera(za)), (ub, uv_madera(za)), (ub, uv_madera(zb)), (ua, uv_madera(zb))])
        tope = anillos[-1][0]
        cara(tope, [(u0 + 0.1 + 0.08 * math.cos(2 * math.pi * s / LADOS), 0.97 + 0.02 * math.sin(2 * math.pi * s / LADOS)) for s in range(LADOS)])

    if banda:
        # columnas: orillas, cada estaca (pegada) y entre estacas (panza hacia el agua)
        cols = [(-L / 2, 0.45)]
        for k, x in enumerate(xs):
            cols.append((x, 0.4))
            nxt = xs[k + 1] if k + 1 < n else L / 2
            if k + 1 < n:
                cols.append(((x + nxt) / 2, 0.62))
        cols.append((L / 2, 0.45))
        cols.sort()
        fr, tp, bk = [], [], []
        for (x, yy) in cols:
            zt = Z_BANDA + rnd.uniform(-0.15, 0.12)
            fr.append((bm.verts.new((x, yy, Z0)), bm.verts.new((x, yy, zt))))
            bk.append(bm.verts.new((x, 0.0, zt - 0.05)))
            tp.append(zt)
        for i in range(len(cols) - 1):
            xa, xb = cols[i][0], cols[i + 1][0]
            ua, ub = (xa + L / 2) / 14.0, (xb + L / 2) / 14.0
            # orden de vértices para que la cara mire al agua (+Y)
            cara([fr[i][0], fr[i][1], fr[i + 1][1], fr[i + 1][0]],
                 [(ua, uv_banda(Z0)), (ua, uv_banda(tp[i])), (ub, uv_banda(tp[i + 1])), (ub, uv_banda(Z0))])
            vt = 0.5 - 0.5 * (0.3 / 15)
            cara([fr[i][1], bk[i], bk[i + 1], fr[i + 1][1]], [(ua, vt), (ua, vt - 0.012), (ub, vt - 0.012), (ub, vt)])  # tapa hacia arriba
    me = bpy.data.meshes.new(nombre); bm.normal_update(); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(nombre, me); sc.collection.objects.link(ob)
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    return ob


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ---------------- módulos para exportar ----------------
MODULOS = [('Estacas10A', 10, 101), ('Estacas10B', 10, 202), ('Estacas6', 6, 303), ('Estacas4', 4, 404),
           ('Estacas3', 3, 505), ('Estacas2', 2, 606), ('Estacas1', 1, 707)]
os.makedirs(OUT, exist_ok=True)
if 'glb' in VISTAS:
    M = mat_atlas('EstacaChinampa', TEX)
    info = {}
    for (nom, n, seed) in MODULOS:
        ob = tramo(nom, n, seed, M)
        bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        mn = [min(v[i] for v in bb) for i in range(3)]; mx = [max(v[i] for v in bb) for i in range(3)]
        import mathutils
        ny = [p.normal.y for p in ob.data.polygons if abs(p.normal.y) > 0.7]
        nz_up = sum(1 for p in ob.data.polygons if p.normal.z > 0.7); nz_dn = sum(1 for p in ob.data.polygons if p.normal.z < -0.7)
        print('NORMALES', nom, 'tejido +Y', sum(1 for v in ny if v > 0), '-Y', sum(1 for v in ny if v < 0), 'arriba', nz_up, 'abajo', nz_dn)
        info[nom] = {'estacas': n, 'largo': n * PASO, 'tris': tris(ob), 'min': mn, 'max': mx}
    json.dump(info, open(os.path.join(OUT, 'modulos.json'), 'w'), indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'EstacasChinampa.glb'), export_format='GLB',
                              use_selection=False, export_apply=True)
    print('GLB', json.dumps({k: v['tris'] for k, v in info.items()}))
    sys.exit(0)

# ---------------- escena de prueba: canal entre dos chinampas ----------------
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
VERSION = os.environ.get('VERSION', 'varas')  # actual | varas | tablas


def mat(nombre, col, rough=1.0, ruido=None, esc=0.5):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value = rough
    if ruido:
        n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = esc; n.inputs['Detail'].default_value = 8
        r = nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color = lin(*col); r.color_ramp.elements[1].color = lin(*ruido)
        nt.links.new(n.outputs['Fac'], r.inputs['Fac']); nt.links.new(r.outputs['Color'], b.inputs['Base Color'])
    else:
        b.inputs['Base Color'].default_value = lin(*col)
    return m


MP = mat('Pasto', (46, 62, 30), 1, (72, 86, 42), 0.15)
ML = mat('Lodo', (66, 56, 42), 1, (88, 76, 58))
MA = mat('Agua', (44, 64, 56), 0.12)
MA.node_tree.nodes['Principled BSDF'].inputs['Transmission Weight'].default_value = 0.0

bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0)); a = bpy.context.object; a.scale = (4000, 4000, 1); a.data.materials.append(MA)
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, -6)); a = bpy.context.object; a.scale = (4000, 4000, 1); a.data.materials.append(ML)
CANAL = 28; LARGO = 210
# chinampa A: y en [-CANAL/2 - 210, -CANAL/2], su orilla mira a +y ; chinampa B: y en [CANAL/2, CANAL/2+210], orilla mira a -y
bancos = []
for lado in (-1, 1):
    yo = lado * CANAL / 2  # línea de orilla
    yc = yo + lado * 105
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, yc, (Z_PASTO - 6) / 2)); c = bpy.context.object
    c.scale = (LARGO, 210, Z_PASTO + 6); c.data.materials.append(MP)
    bancos.append((yo, -lado))  # dirección hacia el agua
# chinampa C cruzando al fondo (esquina): orilla a x = LARGO/2 + CANAL
xo = LARGO / 2 + CANAL
bpy.ops.mesh.primitive_cube_add(size=1, location=(xo + 105, 0, (Z_PASTO - 6) / 2)); c = bpy.context.object
c.scale = (210, 450, Z_PASTO + 6); c.data.materials.append(MP)


def colocar(ob, x, yo, haciaagua, escx=1.0):
    # local +Y = hacia el agua
    if haciaagua > 0:
        ob.matrix_world = Matrix.Translation((x, yo, 0)) @ Matrix.Diagonal((escx, 1, 1, 1))
    else:
        ob.matrix_world = Matrix.Translation((x, yo, 0)) @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Diagonal((escx, 1, 1, 1))


tot_tris = 0; n_obj = 0
if VERSION == 'actual':
    # lo de hoy: muro de tablas (Part WoodPlanks) + palos cilíndricos cada 8 studs
    MW = mat('Tablas', (110, 82, 52), 0.9, (96, 70, 44), 6)
    MPo = mat('Palos', (128, 96, 62), 0.9)
    def actual(yo, hacia, x0, x1):
        global tot_tris, n_obj
        L = x1 - x0
        bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, yo + hacia * 0.5, (Z0 + Z_PASTO + 0.4) / 2))
        w = bpy.context.object; w.scale = (L + 1, 1, Z_PASTO + 0.4 - Z0); w.data.materials.append(MW); tot_tris += 12; n_obj += 1
        n = max(1, int(L // 8))
        for k in range(n + 1):
            x = x0 + k * L / n
            bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.65, depth=6.7, location=(x, yo + hacia * 0.9, Z0 + 3.35))
            bpy.context.object.data.materials.append(MPo); tot_tris += 60; n_obj += 1
    for (yo, hacia) in bancos:
        actual(yo, hacia, -LARGO / 2, LARGO / 2)
    actual_x = xo
    # orilla de la chinampa C (eje y)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(xo - 0.5, 0, (Z0 + Z_PASTO + 0.4) / 2))
    w = bpy.context.object; w.scale = (1, 450, Z_PASTO + 0.4 - Z0); w.data.materials.append(MW)
    for k in range(57):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.65, depth=6.7, location=(xo - 0.9, -225 + k * 8, Z0 + 3.35))
        bpy.context.object.data.materials.append(MPo)
else:
    M = mat_atlas('EstacaChinampa', TEX if VERSION == 'varas' else TEX_T)
    mods = {}
    for (nom, n, seed) in MODULOS:
        mods[nom] = tramo(nom, n, seed, M)
        mods[nom].hide_render = True
    def llenar(yo, hacia, x0, x1, eje='x'):
        global tot_tris, n_obj
        L = (x1 - x0) + 1.2
        n = max(1, round(L / PASO))
        partes = []
        r = n; alt = 0
        while r >= 10:
            partes.append('Estacas10A' if alt % 2 == 0 else 'Estacas10B'); alt += 1; r -= 10
        for q in (6, 4, 3, 2, 1):
            while r >= q:
                partes.append(f'Estacas{q}'); r -= q
        esc = L / (n * PASO)
        x = x0 - 0.6
        for p in partes:
            m = mods[p]; Lm = int(p[7:].rstrip('AB')) * PASO * esc
            c = m.copy(); sc.collection.objects.link(c); c.hide_render = False
            if eje == 'x':
                colocar(c, x + Lm / 2, yo, hacia, esc)
            else:
                c.matrix_world = Matrix.Translation((yo, x + Lm / 2, 0)) @ Matrix.Rotation(math.pi / 2 if hacia < 0 else -math.pi / 2, 4, 'Z') @ Matrix.Diagonal((esc, 1, 1, 1))
            tot_tris += tris(m); n_obj += 1
            x += Lm
    for (yo, hacia) in bancos:
        llenar(yo, hacia, -LARGO / 2, LARGO / 2)
    llenar(xo, -1, -225, 225, eje='y')
print('VERSION', VERSION, 'objetos', n_obj, 'tris', tot_tris)

# árboles (ahuejote ligero, como los del juego), hilera a 3 studs de la orilla
rnd = random.Random(5); k = 0
for (yo, hacia) in bancos:
    x = -LARGO / 2 + 10
    while x < LARGO / 2 - 5:
        objs = arbol.ahuejote(f'T{k}', 300 + k, (x + rnd.uniform(-2, 2), yo - hacia * 4, Z_PASTO - 0.3), rnd.uniform(0.75, 1.2)); k += 1
        x += rnd.uniform(28, 36)
for y in range(-200, 220, 32):
    arbol.ahuejote(f'T{k}', 300 + k, (xo + 4, y + rnd.uniform(-2, 2), Z_PASTO - 0.3), rnd.uniform(0.75, 1.2)); k += 1
# cielo y sol
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True; wn = w.node_tree; bg = wn.nodes['Background']
sky = wn.nodes.new('ShaderNodeTexSky')
for t in ('MULTIPLE_SCATTERING', 'NISHITA', 'SINGLE_SCATTERING'):
    try:
        sky.sky_type = t; break
    except Exception:
        pass
sky.sun_elevation = math.radians(40); sky.sun_rotation = math.radians(-30)
wn.links.new(sky.outputs['Color'], bg.inputs['Color']); bg.inputs['Strength'].default_value = 0.32
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 2.6; sun.data.color = (1.0, 0.9, 0.74); sun.data.angle = math.radians(2)
sun.rotation_euler = (math.radians(50), 0, math.radians(-120))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = int(os.environ.get('SAM', '48')); sc.cycles.use_denoising = True
sc.cycles.transparent_max_bounces = 64; sc.cycles.max_bounces = 8
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = -0.8
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam


def shot(path, loc, look, lens, res):
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = loc; cam.data.lens = lens
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = path; sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 90
    bpy.ops.render.render(write_still=True); print('RENDER', path)


RES = (1200, 700)
if 'canal' in VISTAS: shot(f'{OUT}/{VERSION}_canal.jpg', (-95, 0, 6), (60, 0, 2), 28, RES)
if 'cerca' in VISTAS: shot(f'{OUT}/{VERSION}_cerca.jpg', (-20, 4, 5.5), (10, -16, 2), 30, RES)
if 'alto' in VISTAS: shot(f'{OUT}/{VERSION}_alto.jpg', (-70, 48, 34), (30, -14, 0), 30, RES)
