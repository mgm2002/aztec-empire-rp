# Kit de esculturas (bpy 5.3 en la nube). Unidades = studs, Z arriba, frente = -Y, piso z=0.
# Reusa materiales envejecidos de kitc (columnas aprobadas por Max) y agrega masas "fundidas"
# (union de volumenes -> remesh voxel -> suavizado) para formas organicas de piedra tallada.
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, noise
from kitc import *
import kitc
kitc.DESGASTE.update({'pos': (0.66, 0.74), 'mezcla': 0.33, 'manchas': 0.7, 'var': 0.72})  # tallado: pintura sobria con uso
kitc.PIEDRA = (0.56, 0.51, 0.41)  # pintura completa, en uso, apenas gastada (Max 11-dic)

I4 = Matrix.Identity(4)
def _lin(r, g, b): return tuple(round((c/255)**2.2, 3) for c in (r, g, b))
# Paleta REAL de MALLAS (colores de las MeshParts Pintura_* de Templo Mayor, Ehecatl, Calmecac, Aguilas, Jaguar)
MALLAS = {'Pintura_Roja': (196, 69, 56), 'Pintura_Azul': (69, 142, 203), 'Pintura_Amarilla': (237, 206, 97),
          'Pintura_Ocre': (231, 203, 111), 'Pintura_Blanca': (243, 241, 235), 'Pintura_Guinda': (144, 69, 56),
          'Pintura_Negra': (48, 48, 48), 'Pintura_Turquesa': (63, 173, 196), 'Pintura_Verde_Jade': (89, 173, 134),
          'Pintura_Teal': (63, 155, 160), 'Pintura_Naranja': (239, 166, 80)}
kitc.COL.update({
    'Piedra_Basalto': (0.20, 0.19, 0.17, 0.9, 0),
    'Pintura_Ocre': (0.55, 0.33, 0.12, 0.85, 0),
    'Interior_Oscuro': (0.04, 0.03, 0.03, 1, 0),
    'Pintura_Rosa': (0.62, 0.30, 0.30, 0.85, 0),
    'Barro_Cocido': (0.50, 0.28, 0.16, 0.85, 0),
    'Pintura_Azul_Maya': (0.16, 0.42, 0.55, 0.75, 0),
    'Fuego_Brasa': (0.9, 0.35, 0.05, 0.5, 0),
    'm': (0.5, 0.5, 0.5, 0.9, 0),
})
for _n, _c in MALLAS.items():
    _r = kitc.COL.get(_n, (0, 0, 0, 0.85, 0))
    kitc.COL[_n] = (*_lin(*_c), _r[3] if len(_r) > 3 else 0.85, 0)
kitc.COL.update({'Estuco_Caliza': (0.56, 0.51, 0.41, 0.95, 0),      # caliza del recinto (gris crema)       # estuco crema de los muros/alfardas
                 'Pintura_Cafe': (*_lin(120, 78, 46), 0.85, 0),          # plumas de aguila
                 'Pintura_Ocre_Piel': (*_lin(196, 140, 92), 0.85, 0),    # piel de figuras
                 'Plumas_Verde': (*_lin(70, 150, 90), 0.75, 0)})

def RX(d): return R('X', d)
def RY(d): return R('Y', d)
def RZ(d): return R('Z', d)

class EKit(Kit):
    def ell(s, k, c, r, M=I4, u=20, v=12):
        s.sph(k, 1.0, M @ T(*c) @ S(*r), u, v)
    def tubeR(s, k, pts, radii, M=I4, segs=10, sq=None):
        """tubo con radio variable por punto; sq=(fx,fy) aplana la seccion"""
        b = bmesh.new(); rings = []; n = len(pts); u_prev = None
        for i, p in enumerate(pts):
            p = Vector(p)
            t = (Vector(pts[min(i+1, n-1)]) - Vector(pts[max(i-1, 0)])).normalized()
            if u_prev is None:
                up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                u = t.cross(up).normalized()
            else:
                u = (u_prev - t*u_prev.dot(t)).normalized()
            u_prev = u; w = t.cross(u).normalized()
            rr = radii[i]; fx, fy = sq if sq else (1, 1)
            rings.append([b.verts.new(p + rr*(fx*math.cos(2*math.pi*j/segs)*u + fy*math.sin(2*math.pi*j/segs)*w)) for j in range(segs)])
        for i in range(n-1):
            for j in range(segs):
                a, c = rings[i], rings[i+1]; b.faces.new((a[j], a[(j+1) % segs], c[(j+1) % segs], c[j]))
        b.faces.new(list(reversed(rings[0]))); b.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        s._put(k, b, M)
    def cone(s, k, r, h, M=I4, segs=10, r2=0.0):
        """cono con base en el origen apuntando a +Z"""
        s.cyl(k, r, h, M @ T(0, 0, h/2), segs=segs, r2=r2)
    def colmillo(s, k, L, r, M=I4, curva=0.25, segs=8, n=7):
        """colmillo curvo: base en origen, punta hacia -Z, curva hacia -Y"""
        pts = []; rad = []
        for i in range(n):
            t = i/(n-1); pts.append((0, -curva*L*t*t, -L*t)); rad.append(r*(1-t)**0.8 + 0.01)
        s.tubeR(k, pts, rad, M, segs=segs)
    def voluta(s, k, R0, vueltas, r, M=I4, n=48, segs=6, r_end=None):
        """espiral en el plano XZ, mirando a -Y (relieve)"""
        pts = []; rad = []
        for i in range(n+1):
            t = i/n; a = 2*math.pi*vueltas*t; rr = R0*(1-t*0.82)
            pts.append((rr*math.cos(a), 0, rr*math.sin(a))); rad.append(r if r_end is None else r + (r_end-r)*t)
        s.tubeR(k, pts, rad, M, segs=segs)
    def anillo(s, k, R0, r, M=I4, segs=32, tsegs=6, arc=360, a0=0):
        n = segs; pts = []
        for i in range(n+1):
            a = math.radians(a0 + arc*i/n); pts.append((R0*math.cos(a), 0, R0*math.sin(a)))
        s.tubeR(k, pts, [r]*(n+1), M, segs=tsegs)
    def disco(s, k, R0, d, M=I4, segs=32):
        """disco en el plano XZ, espesor d hacia -Y desde y=0"""
        s.cyl(k, R0, d, M @ T(0, -d/2, 0) @ RX(90), segs=segs)
    def pluma(s, k, L, W, H, M=I4, n=6):
        s.feather(k, L, W, H, M, n)
    def plumon(s, k, r, M=I4):
        """bolita de plumon (ihuitl): esfera con penachito"""
        s.ell(k, (0, 0, 0), (r, r, r), M, 10, 7)
        for i in range(5):
            a = 2*math.pi*i/5
            s.cone(k, r*0.35, r*0.9, M @ T(0, 0, r*0.6) @ RY(25*math.cos(a)) @ RX(25*math.sin(a)), segs=5)

def unir(objs, name):
    if len(objs) == 1:
        o = objs[0]
    else:
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join(); o = bpy.context.view_layer.objects.active
    o.name = name; o.data.name = name
    return o

def aplicar(o, mod):
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)

GUARDAR_PROXY = False; PROXIES = []; FUNDIDOS = set()
ESTILO = 'tallado'   # Max 11-dic: "piedra tallada y no muy colorida", que combine con la caliza del recinto
def fundir(kit, name, coll, matk, voxel=0.08, suave=6, desg=0.0, dec=None):
    if ESTILO == 'tallado':
        voxel, suave, desg = voxel*0.8, 1, max(desg, 0.06)
    """construye la geometria de kit (todo en una masa), la funde por voxel y la suaviza.
    desg: desgaste (desplazamiento con ruido). dec: proporcion de decimado."""
    objs = kit.build(name + '_tmp', coll)
    o = unir(objs, name)
    if GUARDAR_PROXY:   # copia de las formas base (sin fundir) para la malla ligera
        px = o.copy(); px.data = o.data.copy(); px.name = name + '_Proxy'
        px.data.materials.clear(); PROXIES.append(px); FUNDIDOS.add(name)
    m = o.modifiers.new('rm', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = voxel; m.adaptivity = 0
    aplicar(o, m)
    if suave:
        m = o.modifiers.new('sm', 'LAPLACIANSMOOTH'); m.iterations = suave; m.lambda_factor = 0.6
        m.use_volume_preserve = True
        aplicar(o, m)
    if desg > 0:
        me = o.data
        for v in me.vertices:
            p = v.co
            nz = noise.noise(p * 1.7) * 0.6 + noise.noise(p * 6.0) * 0.25
            v.co = p + v.normal * desg * nz
    if dec:
        m = o.modifiers.new('dc', 'DECIMATE'); m.ratio = dec; aplicar(o, m)
    for p in o.data.polygons: p.use_smooth = True
    o.data.materials.clear(); o.data.materials.append(mat(matk))
    return o

def detalles(kit, name, coll, smooth=False):
    objs = kit.build(name, coll)
    if smooth:
        for o in objs:
            for p in o.data.polygons: p.use_smooth = True
    return objs

# ---------------- escena y fotos ----------------
def escena(samples=24):
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 0, 0)); pl = bpy.context.object; pl.name = 'Piso'
    m = bpy.data.materials.new('Piso'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    br = nt.nodes.new('ShaderNodeTexBrick'); br.inputs['Scale'].default_value = 0.12
    br.inputs['Color1'].default_value = (0.42, 0.40, 0.37, 1); br.inputs['Color2'].default_value = (0.36, 0.34, 0.31, 1)
    br.inputs['Mortar'].default_value = (0.25, 0.23, 0.21, 1)
    nt.links.new(br.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.95
    pl.data.materials.append(m)
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.50, 0.64, 0.80, 1); bg.inputs['Strength'].default_value = 0.9
    sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 4.2; sun.data.angle = math.radians(3); sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
    return sc, cam

def muneco(coll, x, y=0.0, h=5.5):
    """figura gris de escala (avatar de ~5.5 studs)"""
    k = EKit(T(x, y, 0) @ S(h/5.5))
    k.bx('Piedra_Basalto', -0.9, 0.9, -0.45, 0.45, 2.3, 4.2, bev=0.2, seg=2)  # torso
    k.bx('Piedra_Basalto', -0.85, -0.05, -0.4, 0.4, 0, 2.3, bev=0.15)  # piernas
    k.bx('Piedra_Basalto', 0.05, 0.85, -0.4, 0.4, 0, 2.3, bev=0.15)
    k.bx('Piedra_Basalto', -1.4, -0.95, -0.35, 0.35, 2.2, 4.1, bev=0.15)
    k.bx('Piedra_Basalto', 0.95, 1.4, -0.35, 0.35, 2.2, 4.1, bev=0.15)
    k.bx('Piedra_Basalto', -0.55, 0.55, -0.55, 0.55, 4.25, 5.5, bev=0.25, seg=2)
    objs = k.build('Escala', coll)
    for o in objs:
        o.data.materials.clear()
        m = bpy.data.materials.get('Escala_M') or bpy.data.materials.new('Escala_M')
        m.diffuse_color = (0.6, 0.6, 0.62, 1); m.use_nodes = True
        m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.55, 0.56, 0.6, 1)
        o.data.materials.append(m)
    return objs

def shot(sc, cam, path, loc, look, lens=50, res=(1400, 950)):
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = loc; cam.data.lens = lens
    d = Vector(look) - Vector(loc); cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = path; bpy.ops.render.render(write_still=True); print('foto', path)

def solo(grupos, nombre):
    for n, objs in grupos.items():
        for o in objs: o.hide_render = (n != nombre)

# ---------------- figura humana (masa) ----------------
def cuerpo(k, H, pose=None, M=I4, k_='m', ancho=1.0):
    """agrega a k el cuerpo de una figura de pie (estilo mexica, robusto) de alto H (sin tocado).
    pose: dict con 'manos': {'izq':(x,y,z),'der':(x,y,z)} en fracciones de H, codos opcionales.
    Devuelve dict de puntos utiles (cabeza, manos, cintura...) en coords locales."""
    p = {'codo_izq': (-0.22, -0.02, 0.56), 'codo_der': (0.22, -0.02, 0.56),
         'mano_izq': (-0.20, -0.06, 0.42), 'mano_der': (0.20, -0.06, 0.42)}
    if pose: p.update(pose)
    h = H; a = ancho
    def v(x, y, z): return (x*h*a, y*h, z*h)
    # piernas
    for sx in (-1, 1):
        k.tubeR(k_, [v(sx*0.085, 0.0, 0.47), v(sx*0.09, -0.01, 0.27), v(sx*0.085, 0.01, 0.06)], [0.075*h*a, 0.06*h*a, 0.048*h*a], M, segs=12)
        k.ell(k_, v(sx*0.085, -0.03, 0.03), (0.055*h*a, 0.09*h, 0.035*h), M)   # pie
        k.ell(k_, v(sx*0.09, -0.01, 0.20), (0.06*h*a, 0.06*h, 0.075*h), M)     # pantorrilla
    # cadera y torso
    k.ell(k_, v(0, 0.0, 0.50), (0.17*h*a, 0.11*h, 0.08*h), M)
    k.tubeR(k_, [v(0, 0.0, 0.50), v(0, 0.0, 0.60), v(0, -0.005, 0.70), v(0, 0.0, 0.76)], [0.14*h*a, 0.135*h*a, 0.15*h*a, 0.13*h*a], M, segs=14, sq=(1.0, 0.72))
    k.ell(k_, v(0, -0.02, 0.69), (0.16*h*a, 0.1*h, 0.08*h), M)   # pecho
    # hombros y brazos
    for sx, lado in ((-1, 'izq'), (1, 'der')):
        hom = v(sx*0.17, 0.0, 0.755)
        k.ell(k_, hom, (0.07*h*a, 0.07*h, 0.065*h), M)
        c = v(*p['codo_' + lado]); m_ = v(*p['mano_' + lado])
        k.tubeR(k_, [hom, c], [0.055*h*a, 0.045*h*a], M, segs=10)
        k.tubeR(k_, [c, m_], [0.045*h*a, 0.038*h*a], M, segs=10)
        k.ell(k_, m_, (0.045*h*a, 0.05*h, 0.05*h), M)
    # cuello y cabeza
    k.tubeR(k_, [v(0, 0, 0.76), v(0, -0.01, 0.83)], [0.06*h*a, 0.058*h*a], M, segs=10)
    k.ell(k_, v(0, -0.015, 0.89), (0.095*h*a, 0.1*h, 0.105*h), M)
    # rasgos de la cara (se funden con la cabeza)
    k.ell(k_, v(0, -0.108, 0.885), (0.02*h, 0.03*h, 0.035*h), M)                 # nariz
    k.ell(k_, v(0, -0.098, 0.918), (0.07*h*a, 0.022*h, 0.016*h), M)             # ceja
    for sx in (-1, 1):
        k.ell(k_, v(sx*0.045, -0.085, 0.872), (0.03*h*a, 0.025*h, 0.022*h), M)  # pomulos
        k.ell(k_, v(sx*0.097, -0.005, 0.885), (0.015*h*a, 0.03*h, 0.04*h), M)   # orejas
    k.ell(k_, v(0, -0.1, 0.852), (0.035*h*a, 0.022*h, 0.012*h), M)              # labios
    k.ell(k_, v(0, -0.085, 0.82), (0.04*h*a, 0.03*h, 0.025*h), M)               # barbilla
    for sx in (-1, 1):
        k.ell(k_, v(sx*0.09, -0.035, 0.27), (0.04*h*a, 0.045*h, 0.04*h), M)    # rodillas
        k.ell(k_, v(sx*0.068, -0.085, 0.705), (0.068*h*a, 0.03*h, 0.045*h), M)  # pectorales
        for j in range(3):
            k.ell(k_, v(sx*0.03, -0.1, 0.635 - j*0.032), (0.026*h*a, 0.018*h, 0.014*h), M)  # abdomen
    for sx, lado in ((-1, 'izq'), (1, 'der')):
        hom = Vector(v(sx*0.17, 0.0, 0.755)); c = Vector(v(*p['codo_' + lado])); m_ = Vector(v(*p['mano_' + lado]))
        k.ell(k_, tuple(hom.lerp(c, 0.5)), (0.05*h*a, 0.05*h, 0.05*h), M)                  # biceps
        f = (m_ - c).normalized()
        lat = Vector((0, 0, 1)).cross(f).normalized() if abs(f.z) < 0.95 else Vector((1, 0, 0))
        for j in range(4):   # dedos
            b0 = m_ + f*0.03*h + lat*((j - 1.5)*0.017*h)
            b1 = b0 + f*0.035*h + Vector((0, -0.01*h, -0.025*h))
            k.tubeR(k_, [tuple(b0), tuple(b1)], [0.011*h, 0.009*h], M, segs=6)
        t0 = m_ + lat*(-sx*0.035*h); t1 = t0 + f*0.03*h + Vector((0, -0.02*h, 0))
        k.tubeR(k_, [tuple(t0), tuple(t1)], [0.012*h, 0.01*h], M, segs=6)       # pulgar
    return {n: v(*xyz) for n, xyz in p.items()} | {'cabeza': v(0, -0.015, 0.89), 'cara': v(0, -0.11, 0.89),
            'cintura': v(0, 0, 0.53), 'pecho': v(0, -0.12, 0.69), 'tope': v(0, 0, 0.99)}

def ojos(d, cab, h, M=I4, blanco='Pintura_Blanca', pupila='Pintura_Negra'):
    """ojos pintados (almendra blanca + pupila) sobre la cara; cab = centro de la cabeza"""
    x0, y0, z0 = cab
    for sx in (-1, 1):
        d.ell(blanco, (x0 + sx*0.04*h, y0 - 0.088*h, z0 + 0.012*h), (0.026*h, 0.012*h, 0.013*h), M, 12, 8)
        d.ell(pupila, (x0 + sx*0.04*h, y0 - 0.098*h, z0 + 0.012*h), (0.009*h, 0.006*h, 0.009*h), M, 8, 6)
