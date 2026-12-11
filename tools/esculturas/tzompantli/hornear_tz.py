# Hornea las piezas del tzompantli para Roblox: calavera baja (300 tris) con textura de la alta, Tramo (9 calaveras),
# Torre_Sector (1/8 de torre), Brasero_Copal. Exporta glb (1 stud = 0.28 m) y escribe los datos de colocacion.
import sys, os, math, random, json
sys.path.insert(0, '/home/claude/esc')
import bpy
from mathutils import Matrix, Vector
from ek import *
import t6
from t5 import calavera
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 16
coll = coleccion('H')
SKS = t6.SKS

def sel(objs, act):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = act

def imagen(n, res, normal=False):
    im = bpy.data.images.new(n, res, res, alpha=False)
    if normal: im.colorspace_settings.name = 'Non-Color'
    return im

def nodo_bake(o, im):
    for slot in o.material_slots:
        nt = slot.material.node_tree
        n = nt.nodes.get('_bake') or nt.nodes.new('ShaderNodeTexImage'); n.name = '_bake'; n.image = im; nt.nodes.active = n

def mat_final(name, col, nor):
    m = bpy.data.materials.new(name + '_Mat'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = col; nt.links.new(tc.outputs['Color'], b.inputs['Base Color'])
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nor
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.85
    return m

def guardar(im, n):
    im.filepath_raw = os.path.join(OUT, n + '.png'); im.file_format = 'PNG'; im.save()

# ---------- calavera alta -> baja ----------
alta = calavera(coll, 'Calavera_Alta', SKS, 'Hueso', tacon=False, voxel=0.03)
baja = alta.copy(); baja.data = alta.data.copy(); baja.name = 'Calavera_Baja'; coll.objects.link(baja)
m = baja.modifiers.new('d', 'DECIMATE'); m.ratio = 340/ max(1, tris([alta])); sel([baja], baja); bpy.ops.object.modifier_apply(modifier='d')
print('calavera alta', tris([alta]), 'baja', tris([baja]))
sel([baja], baja); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01); bpy.ops.object.mode_set(mode='OBJECT')
for p in baja.data.polygons: p.use_smooth = True
cc, cn = imagen('Calavera_color', 512), imagen('Calavera_normal', 512, True)
sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = 0.04; sc.render.bake.margin = 4
baja.data.materials.clear(); tmp = bpy.data.materials.new('tmpbake'); tmp.use_nodes = True; baja.data.materials.append(tmp)
sel([alta, baja], baja)
nodo_bake(baja, cc); bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
nodo_bake(baja, cn); bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
guardar(cc, 'Calavera_color'); guardar(cn, 'Calavera_normal')
MC = mat_final('Calavera', cc, cn)
baja.data.materials.clear(); baja.data.materials.append(MC)
sc.render.bake.use_selected_to_active = False

def juntar(nombre, mats):
    """mats: lista de matrices (en el espacio de la pieza) para copias de la calavera baja"""
    objs = []
    for M in mats:
        o = baja.copy(); o.data = baja.data; o.matrix_world = M; coll.objects.link(o); objs.append(o)
    sel(objs, objs[0]); bpy.ops.object.make_single_user(object=True, obdata=True); bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = nombre; o.data.name = nombre
    return o

def centrar(o):
    """origen al centro de la caja; devuelve el centro (coords de pieza) para la colocacion"""
    lo = Vector((1e9,)*3); hi = Vector((-1e9,)*3)
    for v in o.data.vertices:
        w = o.matrix_world @ v.co; lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    c = (lo + hi)/2
    sel([o], o); bpy.context.scene.cursor.location = c; bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    return c, hi - lo

# ---------- Tramo: 9 calaveras entre dos postes (poste en x=0 y x=PASO), vara en z=0 y=0 ----------
rnd = random.Random(11); PASO = t6.POSTE_PASO
mats = []
for i in range(1, 30):
    x = 0.4 + i*t6.PASO_X
    if x > PASO - 0.6: break
    if x < 0.6: continue
    mats.append(T(x, rnd.uniform(-0.05, 0.05), 0) @ RZ(rnd.uniform(-9, 9)) @ RX(rnd.uniform(-7, 7)) @ T(0, 0, -0.78*SKS))
tramo = juntar('Tramo_Calaveras', mats)
c_tramo, d_tramo = centrar(tramo)
print('tramo', len(mats), 'tris', tris([tramo]), 'centro', tuple(c_tramo), 'medidas', tuple(d_tramo))

# ---------- Torre_Sector: 1/8 de la torre, centro de la torre en el origen, piso de la plataforma z=0 ----------
R = t6.TORRE_R; Ht = t6.TORRE_H; N = 48; mats = []
filas = int((Ht - 0.3)/0.86)
for f in range(filas):
    for i in range(N//8):
        a = 2*math.pi*(i + (0.5 if f % 2 else 0))/N
        mats.append(T(math.cos(a)*(R + 0.05), math.sin(a)*(R + 0.05), 0.1 + f*0.86) @ RZ(math.degrees(a) + 90))
for rr, n in ((R - 1.4, 32), (R - 2.9, 24), (R - 4.3, 16)):
    for i in range(n//8):
        a = 2*math.pi*(i + 0.5)/n
        mats.append(T(math.cos(a)*rr, math.sin(a)*rr, Ht + 0.1 - 0.35) @ RZ(math.degrees(a) + 90))
sector = juntar('Torre_Sector', mats)
c_sec, d_sec = centrar(sector)
print('sector', len(mats), 'tris', tris([sector]), 'centro', tuple(c_sec))

# ---------- Brasero de copal (una malla, color horneado) ----------
k = EKit(); P = 'Estuco_Caliza'
Mb = S(0.55) @ T(0, 0, -7.15)
k.lathe(P, [(1.6, 7.15), (1.7, 7.5), (1.1, 7.8), (0.95, 8.6), (1.3, 9.0), (1.8, 9.4), (1.85, 9.6), (1.55, 9.6), (1.4, 9.3)], M=Mb, segs=20)
k.lathe('Piedra_Basalto', [(1.45, 9.3), (0.0, 9.45)], M=Mb, segs=16)
for q in range(5):
    a = q*2.4; rr = 0.3 + 0.2*(q % 3)
    k.ell('Fuego_Brasa', (rr*math.cos(a), rr*math.sin(a), 9.42), (0.25, 0.2, 0.09), M=Mb, u=8, v=5)
bo = k.build('Brasero_Copal', coll); sel(bo, bo[0]); bpy.ops.object.join(); bra = bpy.context.view_layer.objects.active; bra.name = 'Brasero_Copal'
sel([bra], bra); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.01); bpy.ops.object.mode_set(mode='OBJECT')
bc, bn = imagen('Brasero_color', 256), imagen('Brasero_normal', 256, True)
nodo_bake(bra, bc); bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
nodo_bake(bra, bn); bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
guardar(bc, 'Brasero_color'); guardar(bn, 'Brasero_normal')
bra.data.materials.clear(); bra.data.materials.append(mat_final('Brasero', bc, bn))
c_bra, d_bra = centrar(bra)
print('brasero tris', tris([bra]))

# ---------- exportar ----------
piezas = [tramo, sector, bra]
for i, o in enumerate(piezas): o.location = (i*20, 0, 0)
for o in piezas:
    o.scale = (0.28,)*3
sel(piezas, piezas[0]); bpy.ops.object.transform_apply(scale=True)
alta.hide_set(True); baja.hide_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'Tzompantli_Piezas.glb'), use_selection=True, export_format='GLB',
                          export_apply=True, export_yup=True, export_normals=True, export_texcoords=True)
json.dump({'tramo': [list(c_tramo), list(d_tramo)], 'sector': [list(c_sec), list(d_sec)], 'brasero': [list(c_bra), list(d_bra)]},
          open(os.path.join(OUT, 'centros.json'), 'w'))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'tzompantli_horneado.blend'))
print('OK')
