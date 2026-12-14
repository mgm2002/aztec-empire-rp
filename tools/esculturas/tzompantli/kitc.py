# Kit de modelado para columnas (bpy 5.3 en la nube). Unidades = studs. Z arriba, frente = -Y.
import bpy, bmesh, math
from mathutils import Vector, Matrix

def T(x, y, z): return Matrix.Translation((x, y, z))
def R(ax, deg): return Matrix.Rotation(math.radians(deg), 4, ax)
def S(x, y=None, z=None):
    if y is None: y = z = x
    m = Matrix.Identity(4); m[0][0], m[1][1], m[2][2] = x, y, z; return m

COL = {  # nombres de MaterialVariant de Max: (r,g,b,rough,metal)
 'Caliza_Sillares': (0.40, 0.35, 0.25, 0.9, 0), 'Estuco_Caliza': (0.47, 0.41, 0.29, 0.9, 0),
 'Piedra_Relieve': (0.42, 0.38, 0.33, 0.9, 0), 'Pintura_Roja': (0.42, 0.11, 0.07, 0.85, 0),
 'Pintura_Turquesa': (0.10, 0.36, 0.36, 0.7, 0), 'Plumas_Verde': (0.13, 0.30, 0.15, 0.75, 0),
 'Pintura_Blanca': (0.80, 0.77, 0.70, 0.9, 0), 'Pintura_Amarilla': (0.62, 0.47, 0.18, 0.85, 0),
 'Pintura_Negra': (0.05, 0.05, 0.05, 0.8, 0), 'Oro': (0.85, 0.58, 0.16, 0.3, 1),
 'Madera_Oscura': (0.20, 0.14, 0.09, 0.8, 0), 'Madera_Vigas': (0.33, 0.25, 0.17, 0.85, 0),
 'Cuerda': (0.55, 0.45, 0.30, 1, 0), 'Petate': (0.62, 0.50, 0.30, 1, 0),
 'Pintura_Azul': (0.07, 0.17, 0.45, 0.7, 0), 'Pintura_Verde_Jade': (0.07, 0.36, 0.28, 0.7, 0),
 'Pintura_Guinda': (0.22, 0.04, 0.04, 0.8, 0), 'Pintura_Cafe': (0.28, 0.17, 0.09, 0.8, 0),
}

PIEDRA = (0.47, 0.41, 0.29)
DESGASTE = {'pos': (0.55, 0.61), 'mezcla': 0.2, 'manchas': 0.72, 'var': 0.8}  # alto (restos de pintura); bajo = {'pos': (0.80, 0.86), 'mezcla': 0.08}
def mat(n):
    """material envejecido: pintura gastada sobre piedra, mugre en las hendiduras (AO) y poros (bump)"""
    if n in bpy.data.materials: return bpy.data.materials[n]
    c = COL[n]; m = bpy.data.materials.new(n); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; L = nt.links; b = N['Principled BSDF']
    b.inputs['Roughness'].default_value = c[3]; b.inputs['Metallic'].default_value = c[4]
    tc = N.new('ShaderNodeTexCoord')
    madera = n.startswith('Madera') or n in ('Cuerda', 'Petate')
    # variacion de color
    nz = N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 1.6; nz.inputs['Detail'].default_value = 10
    if madera:
        mp = N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (3, 3, 0.2)
        L.new(tc.outputs['Object'], mp.inputs['Vector']); L.new(mp.outputs['Vector'], nz.inputs['Vector'])
        nz.inputs['Scale'].default_value = 3
    else:
        L.new(tc.outputs['Object'], nz.inputs['Vector'])
    rp = N.new('ShaderNodeValToRGB')
    pint = n.startswith('Pintura') or n in ('Plumas_Verde',)
    base = c[:3]
    if pint and n != 'Pintura_Negra': base = tuple((1-DESGASTE['mezcla'])*v + DESGASTE['mezcla']*p for v, p in zip(base, PIEDRA))
    k0 = 0.55 if madera else DESGASTE.get('var', 0.78)
    rp.color_ramp.elements[0].color = (base[0]*k0, base[1]*k0, base[2]*k0, 1); rp.color_ramp.elements[1].color = (*base, 1)
    L.new(nz.outputs['Fac'], rp.inputs['Fac']); col = rp.outputs['Color']
    if pint:  # pintura desgastada: deja ver la piedra
        wn = N.new('ShaderNodeTexNoise'); wn.inputs['Scale'].default_value = 2.2; wn.inputs['Detail'].default_value = 10; wn.inputs['Roughness'].default_value = 0.65
        L.new(tc.outputs['Object'], wn.inputs['Vector'])
        wr = N.new('ShaderNodeValToRGB'); wr.color_ramp.elements[0].position, wr.color_ramp.elements[1].position = DESGASTE['pos']
        L.new(wn.outputs['Fac'], wr.inputs['Fac'])
        mx = N.new('ShaderNodeMix'); mx.data_type = 'RGBA'
        L.new(wr.outputs['Color'], mx.inputs['Factor']); L.new(col, mx.inputs['A'])
        mx.inputs['B'].default_value = (*PIEDRA, 1); col = mx.outputs['Result']
    # mugre en hendiduras
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = 0.6; ao.samples = 8
    ar = N.new('ShaderNodeValToRGB'); ar.color_ramp.elements[0].color = (0.16, 0.18, 0.09, 1); ar.color_ramp.elements[0].position = 0.25
    ar.color_ramp.elements[1].color = (1, 1, 1, 1)
    L.new(ao.outputs['AO'], ar.inputs['Fac'])
    mu = N.new('ShaderNodeMix'); mu.data_type = 'RGBA'; mu.blend_type = 'MULTIPLY'; mu.inputs['Factor'].default_value = 1.0
    L.new(col, mu.inputs['A']); L.new(ar.outputs['Color'], mu.inputs['B'])
    # manchas oscuras de humedad
    mn = N.new('ShaderNodeTexNoise'); mn.inputs['Scale'].default_value = 0.6; mn.inputs['Detail'].default_value = 6
    L.new(tc.outputs['Object'], mn.inputs['Vector'])
    mr = N.new('ShaderNodeValToRGB'); mm = DESGASTE.get('manchas', 0.66); mr.color_ramp.elements[0].color = (mm, mm + 0.04*(1-mm)/0.34, mm - 0.16*(1-mm)/0.34, 1); mr.color_ramp.elements[1].color = (1, 1, 1, 1)
    mr.color_ramp.elements[0].position = 0.45; mr.color_ramp.elements[1].position = 0.6
    L.new(mn.outputs['Fac'], mr.inputs['Fac'])
    mu2 = N.new('ShaderNodeMix'); mu2.data_type = 'RGBA'; mu2.blend_type = 'MULTIPLY'; mu2.inputs['Factor'].default_value = 1.0
    L.new(mu.outputs['Result'], mu2.inputs['A']); L.new(mr.outputs['Color'], mu2.inputs['B'])
    L.new(mu2.outputs['Result'], b.inputs['Base Color'])
    # poros
    bn = N.new('ShaderNodeTexNoise'); bn.inputs['Scale'].default_value = 9 if not madera else 4; bn.inputs['Detail'].default_value = 14
    L.new(tc.outputs['Object'], bn.inputs['Vector'])
    bp = N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.25; bp.inputs['Distance'].default_value = 0.05
    L.new(bn.outputs['Fac'], bp.inputs['Height']); L.new(bp.outputs['Normal'], b.inputs['Normal'])
    return m

class Kit:
    """geometria acumulada por material"""
    def __init__(s, G=None): s.bm = {}; s.G = G if G is not None else Matrix.Identity(4)
    def g(s, k):
        if k not in s.bm: s.bm[k] = bmesh.new()
        return s.bm[k]
    def _put(s, k, src, M):
        """copia el bmesh src (en origen) al material k con matriz M"""
        me = bpy.data.meshes.new('_tmp'); src.to_mesh(me); src.free()
        me.transform(s.G @ M); s.g(k).from_mesh(me); bpy.data.meshes.remove(me)

    # ---------- primitivas ----------
    def box(s, k, sx, sy, sz, M=Matrix.Identity(4), bev=0.0, seg=1, taper=None):
        """caja centrada en el origen; taper=(fx,fy) escala la cara de arriba"""
        b = bmesh.new(); r = bmesh.ops.create_cube(b, size=1.0)
        bmesh.ops.scale(b, vec=(sx, sy, sz), verts=r['verts'])
        if taper:
            for v in b.verts:
                if v.co.z > 0: v.co.x *= taper[0]; v.co.y *= taper[1]
        if bev > 0:
            bmesh.ops.bevel(b, geom=list(b.edges), offset=bev, segments=seg, affect='EDGES', profile=0.5)
        s._put(k, b, M)
    def bx(s, k, x0, x1, y0, y1, z0, z1, bev=0.0, seg=1, taper=None, M=Matrix.Identity(4)):
        s.box(k, x1-x0, y1-y0, z1-z0, M @ T((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), bev, seg, taper)
    def cyl(s, k, r, d, M=Matrix.Identity(4), segs=16, r2=None, caps=True):
        b = bmesh.new()
        bmesh.ops.create_cone(b, cap_ends=caps, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=d)
        s._put(k, b, M)
    def sph(s, k, r, M=Matrix.Identity(4), u=10, v=6):
        b = bmesh.new(); bmesh.ops.create_uvsphere(b, u_segments=u, v_segments=v, radius=r); s._put(k, b, M)
    def lathe(s, k, prof, M=Matrix.Identity(4), segs=24, sq=0.0, caps=True):
        """perfil [(r,z)...] de abajo a arriba, girado en Z. sq>0 lo vuelve cuadrado redondeado (superelipse)"""
        b = bmesh.new(); rings = []
        for (r, z) in prof:
            ring = []
            for i in range(segs):
                a = 2*math.pi*i/segs; c, sn = math.cos(a), math.sin(a)
                if sq > 0:
                    p = 2 + sq*8; f = (abs(c)**p + abs(sn)**p) ** (-1/p); c, sn = c*f, sn*f
                ring.append(b.verts.new((r*c, r*sn, z)))
            rings.append(ring)
        for j in range(len(rings)-1):
            for i in range(segs):
                a, c2 = rings[j], rings[j+1]
                b.faces.new((a[i], a[(i+1) % segs], c2[(i+1) % segs], c2[i]))
        if caps and prof[0][0] > 0: b.faces.new(list(reversed(rings[0])))
        if caps and prof[-1][0] > 0: b.faces.new(rings[-1])
        s._put(k, b, M)
    def prism(s, k, poly, d, M=Matrix.Identity(4)):
        """poligono (x,z) en el plano XZ extruido de y=0 a y=d (hacia +y)"""
        b = bmesh.new()
        f = [b.verts.new((x, 0, z)) for x, z in poly]; bk = [b.verts.new((x, d, z)) for x, z in poly]
        n = len(poly)
        try:
            b.faces.new(f); b.faces.new(list(reversed(bk)))
        except ValueError: pass
        for i in range(n): b.faces.new((f[i], bk[i], bk[(i+1) % n], f[(i+1) % n]))
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        s._put(k, b, M)
    def tube(s, k, pts, r, M=Matrix.Identity(4), segs=8, r_end=None):
        """tubo a lo largo de una polilinea 3D"""
        b = bmesh.new(); rings = []; n = len(pts)
        u_prev = None
        for i, p in enumerate(pts):
            p = Vector(p)
            t = (Vector(pts[min(i+1, n-1)]) - Vector(pts[max(i-1, 0)])).normalized()
            if u_prev is None:
                up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                u = t.cross(up).normalized()
            else:
                u = (u_prev - t*u_prev.dot(t)).normalized()
            u_prev = u; w = t.cross(u).normalized()
            rr = r if r_end is None else r + (r_end - r) * i / (n-1)
            rings.append([b.verts.new(p + rr*(math.cos(2*math.pi*j/segs)*u + math.sin(2*math.pi*j/segs)*w)) for j in range(segs)])
        for i in range(n-1):
            for j in range(segs):
                a, c = rings[i], rings[i+1]; b.faces.new((a[j], a[(j+1) % segs], c[(j+1) % segs], c[j]))
        b.faces.new(list(reversed(rings[0]))); b.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        s._put(k, b, M)
    def feather(s, k, L, W, H, M=Matrix.Identity(4), n=6, notch=True):
        """pluma: largo L (hacia -Z), ancho W (X), relieve H (hacia -Y = afuera). Base en el origen"""
        b = bmesh.new(); L_, C_, R_, Bk = [], [], [], []
        for i in range(n+1):
            t = i/n; z = -L*t
            w = W/2 * (math.sin(math.pi*min(1, t*1.15))**0.7 if t < 0.999 else 0) + 0.0001
            if t < 0.15: w = max(w, W/2*0.55)
            h = H * (1 - 0.6*t)
            L_.append(b.verts.new((-w, 0, z))); R_.append(b.verts.new((w, 0, z)))
            C_.append(b.verts.new((0, -h, z)))
        for i in range(n):
            b.faces.new((L_[i], C_[i], C_[i+1], L_[i+1])); b.faces.new((C_[i], R_[i], R_[i+1], C_[i+1]))
            b.faces.new((R_[i], L_[i], L_[i+1], R_[i+1]))
        b.faces.new((L_[0], R_[0], C_[0])); b.faces.new((L_[n], C_[n], R_[n]))
        bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        s._put(k, b, M)

    # ---------- motivos ----------
    GRECA = ["....XXXXXXX",
             "....X.....X",
             "...XX.XXX.X",
             "..XXX.X...X",
             ".XXXX.X...X",
             "XXXXX.XXXXX",
             "XXXXX......",
             "XXXXXXXXXXX"]
    def greca(s, k, w, h, d, M=Matrix.Identity(4), steps=3):
        """xicalcoliuhqui (greca escalonada con espiral cuadrada) en relieve: ancho w (X), alto h (Z),
        espesor d hacia -Y; esquina inferior izquierda en el origen. Se arma por renglones sin traslapes."""
        G = s.GRECA; nr, nc = len(G), len(G[0]); cw, ch = w/nc, h/nr
        for r, row in enumerate(G):
            z1 = h - r*ch; z0 = z1 - ch; c = 0
            while c < nc:
                if row[c] == 'X':
                    e = c
                    while e < nc and row[e] == 'X': e += 1
                    s.bx(k, c*cw, e*cw, -d, 0, z0, z1, M=M); c = e
                else: c += 1

    def espiral(s, k, R0, vueltas, r, M=Matrix.Identity(4), n=40, plano='XZ', segs=6):
        """espiral plana como tubo (voluta, ojo, caracol)"""
        pts = []
        for i in range(n+1):
            t = i/n; a = 2*math.pi*vueltas*t; rr = R0*(1-t*0.85)
            pts.append((rr*math.cos(a), 0, rr*math.sin(a)) if plano == 'XZ' else (rr*math.cos(a), rr*math.sin(a), 0))
        s.tube(k, pts, r, M=M, segs=segs)

    def build(s, name, coll):
        objs = []
        for k, b in s.bm.items():
            bmesh.ops.recalc_face_normals(b, faces=b.faces)
            me = bpy.data.meshes.new(f'{name}_{k}'); b.to_mesh(me); b.free()
            for p in me.polygons: p.use_smooth = False
            me.materials.append(mat(k)); o = bpy.data.objects.new(f'{name}_{k}', me); coll.objects.link(o)
            objs.append(o)
        s.bm = {}
        return objs

def coleccion(n):
    if n in bpy.data.collections: return bpy.data.collections[n]
    c = bpy.data.collections.new(n); bpy.context.scene.collection.children.link(c); return c

def tris(objs):
    t = 0
    for o in objs:
        for p in o.data.polygons: t += len(p.vertices) - 2
    return t
