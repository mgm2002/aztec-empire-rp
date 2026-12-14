# Kit comun (bpy en la nube): materiales de vista previa con los NOMBRES de los MaterialVariant de Max
import bpy, bmesh, math
from mathutils import Vector, Matrix
COL = {
 'Madera_Oscura':(0.20,0.12,0.07,0.75,0),'Madera_Vigas':(0.36,0.24,0.14,0.8,0),'Pintura_Roja':(0.55,0.10,0.07,0.85,0),
 'Pintura_Turquesa':(0.06,0.42,0.50,0.6,0),'Pintura_Blanca':(0.86,0.83,0.77,0.9,0),'Oro':(0.85,0.58,0.16,0.3,1),
 'Caliza_Sillares':(0.76,0.70,0.60,0.9,0),'Caliza_Cornisa':(0.84,0.79,0.70,0.85,0),'Estuco_Caliza':(0.88,0.85,0.78,0.9,0),
 'Piedra_Relieve':(0.33,0.31,0.29,0.9,0),'Plumas_Verde':(0.07,0.38,0.16,0.6,0),'Cuerda':(0.55,0.45,0.30,1,0),
 'Cobre':(0.62,0.30,0.15,0.35,1),'Agua':(0.05,0.18,0.20,0.05,0),'Pasto':(0.22,0.33,0.12,1,0),'Plaza_Losas':(0.55,0.53,0.50,0.9,0),
 'Friso_Greca_Roja':(0.62,0.14,0.09,0.85,0),'Lodo':(0.20,0.16,0.11,1,0),
}
def mat(n):
    if n in bpy.data.materials: return bpy.data.materials[n]
    c = COL[n]; m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Roughness'].default_value = c[3]; b.inputs['Metallic'].default_value = c[4]
    if n == 'Agua':
        b.inputs['Transmission Weight'].default_value = 0.0; b.inputs['Roughness'].default_value = 0.05
    if n.startswith('Madera'):
        nt = m.node_tree; tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.5, 1.5, 12)
        nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 4; nz.inputs['Detail'].default_value = 6
        rp = nt.nodes.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].color = (c[0]*0.6, c[1]*0.6, c[2]*0.6, 1); rp.color_ramp.elements[1].color = (*c[:3], 1)
        nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], nz.inputs['Vector'])
        nt.links.new(nz.outputs['Fac'], rp.inputs['Fac']); nt.links.new(rp.outputs['Color'], b.inputs['Base Color'])
    return m
class Kit:
    """geometria por material; cajas de colision aparte"""
    def __init__(s): s.bm = {}; s.cols = []
    def g(s, k):
        if k not in s.bm: s.bm[k] = bmesh.new()
        return s.bm[k]
    def _fin(s, bm, vs, M=None, T=None):
        if M is not None: bmesh.ops.transform(bm, matrix=M, verts=vs)
        if T is not None: bmesh.ops.translate(bm, vec=T, verts=vs)
    def box(s, k, x0, x1, y0, y1, z0, z1, col=False, M=None):
        bm = s.g(k); r = bmesh.ops.create_cube(bm, size=1.0); vs = r['verts']
        bmesh.ops.scale(bm, vec=(x1-x0, y1-y0, z1-z0), verts=vs)
        bmesh.ops.translate(bm, vec=((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), verts=vs)
        s._fin(bm, vs, M)
        if col: s.cols.append((x0, x1, y0, y1, z0, z1))
    def cyl(s, k, c, r, d, axis='z', segs=12, r2=None, M=None, cap=True):
        bm = s.g(k); res = bmesh.ops.create_cone(bm, cap_ends=cap, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=d); vs = res['verts']
        if axis == 'y': bmesh.ops.rotate(bm, cent=(0,0,0), matrix=Matrix.Rotation(-math.pi/2, 3, 'X'), verts=vs)
        elif axis == 'x': bmesh.ops.rotate(bm, cent=(0,0,0), matrix=Matrix.Rotation(math.pi/2, 3, 'Y'), verts=vs)
        bmesh.ops.translate(bm, vec=c, verts=vs); s._fin(bm, vs, M)
    def sphere(s, k, c, r, M=None, segs=(8,5)):
        bm = s.g(k); res = bmesh.ops.create_uvsphere(bm, u_segments=segs[0], v_segments=segs[1], radius=r); vs = res['verts']
        bmesh.ops.translate(bm, vec=c, verts=vs); s._fin(bm, vs, M)
    def ring(s, k, c, R, r, y0, y1, segs=24, M=None):
        """anillo plano (disco con hueco) en el plano XZ, entre y0 y y1"""
        bm = s.g(k); vs = []
        o = [bm.verts.new((c[0]+R*math.cos(2*math.pi*i/segs), y0, c[1]+R*math.sin(2*math.pi*i/segs))) for i in range(segs)]
        i_ = [bm.verts.new((c[0]+r*math.cos(2*math.pi*i/segs), y0, c[1]+r*math.sin(2*math.pi*i/segs))) for i in range(segs)]
        o2 = [bm.verts.new((v.co.x, y1, v.co.z)) for v in o]; i2 = [bm.verts.new((v.co.x, y1, v.co.z)) for v in i_]
        for j in range(segs):
            a, b = j, (j+1) % segs
            bm.faces.new((o[a], o[b], i_[b], i_[a])); bm.faces.new((o2[a], i2[a], i2[b], o2[b]))
            bm.faces.new((o[a], o2[a], o2[b], o[b])); bm.faces.new((i_[a], i_[b], i2[b], i2[a]))
        s._fin(bm, o+i_+o2+i2, M)
    def prism(s, k, poly, y0, y1, M=None):
        """poligono (x,z) extruido en y"""
        bm = s.g(k)
        bot = [bm.verts.new((x, y0, z)) for x, z in poly]; top = [bm.verts.new((x, y1, z)) for x, z in poly]
        bm.faces.new(list(reversed(bot))); bm.faces.new(top); n = len(poly)
        for i in range(n): bm.faces.new((bot[i], bot[(i+1)%n], top[(i+1)%n], top[i]))
        s._fin(bm, bot+top, M)
    def build(s, name, coll, parent=None):
        objs = []
        for k, bm in s.bm.items():
            me = bpy.data.meshes.new(f'{name}_{k}'); bm.to_mesh(me); bm.free()
            me.materials.append(mat(k)); o = bpy.data.objects.new(f'{name}_{k}', me); coll.objects.link(o)
            if parent: o.parent = parent
            objs.append(o)
        s.bm = {}
        return objs
def coleccion(n):
    c = bpy.data.collections.new(n); bpy.context.scene.collection.children.link(c); return c
