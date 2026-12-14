import sys, os, math, importlib
sys.path.insert(0, '/home/claude/cocina'); sys.path.insert(0, '/home/claude/plantas')
import bpy
from mathutils import Vector
import cocina, platos
from plantas import Malla, tris
OUT = '/home/claude/cocina/out'
SAMPLES = int(os.environ.get('SAMPLES', 24)); QUE = os.environ.get('QUE', 'items,nopal,puestos').split(',')
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection
mat = cocina.material_cocina(OUT + '/atlas_cocina.png')
def mat_letreros():
    m = bpy.data.materials.new('Letreros'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(OUT + '/letreros.png')
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.85
    return m
matL = mat_letreros()
piso = bpy.data.materials.new('Piso'); piso.use_nodes = True
pb = piso.node_tree.nodes['Principled BSDF']; pb.inputs['Base Color'].default_value = (0.32, 0.27, 0.2, 1); pb.inputs['Roughness'].default_value = 0.9
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0)); bpy.context.object.data.materials.append(piso)
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs['Color'].default_value = (0.55, 0.62, 0.75, 1)
w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.6
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); col.objects.link(sun)
sun.data.energy = 3.0; sun.data.angle = math.radians(4); sun.rotation_euler = (math.radians(45), 0, math.radians(30))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); col.objects.link(cam); sc.camera = cam
def shot(fname, loc, look, lens=50, res=(700, 700)):
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = loc; cam.data.lens = lens
    d = Vector(look) - Vector(loc); cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, fname); bpy.ops.render.render(write_still=True)
def encuadre(objs, fname, dirv=(0.45, -1, 0.6), res=(700, 700), k=1.05):
    bb = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb))); hi = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
    c = (lo + hi) / 2; R_ = (hi - lo).length / 2
    shot(fname, c + Vector(dirv).normalized() * (R_ / math.tan(math.radians(18)) * k), c, res=res)
TR = {}
ITEMS = {'Tacos_Frijol': platos.tacos, 'Elote_Asado': platos.elote_asado, 'Agua_Tuna': platos.agua_tuna,
         'Caldo_Pescado': platos.caldo, 'Tuna': platos.una_tuna}
if 'items' in QUE:
    for nombre, fn in ITEMS.items():
        m = Malla(nombre); fn(m); o = m.objeto(col, mat); TR[nombre] = tris(o)
        encuadre([o], 'obj_' + nombre + '.png'); o.hide_render = True
if 'nopal' in QUE:
    a, b = Malla('Nopal'), Malla('Tunas'); platos.nopalera(a, b)
    oa, ob = a.objeto(col, mat), b.objeto(col, mat); TR['Nopal'] = tris(oa); TR['Tunas'] = tris(ob)
    encuadre([oa, ob], 'obj_Nopalera.png', dirv=(0.6, -1, 0.35))
    ob.hide_render = True; encuadre([oa, ob], 'obj_Nopalera_sin.png', dirv=(0.6, -1, 0.35))
    oa.hide_render = True
if 'puestos' in QUE:
    keys = ['Estructura', 'Mostrador', 'Fogon', 'Loza'] + ['Letrero_' + t for t in platos.TIPOS] + ['Comida_' + t for t in platos.TIPOS]
    M = {k: Malla('Puesto_' + k) for k in keys}
    platos.puesto3(M)
    O = {k: M[k].objeto(col, matL if k.startswith('Letrero') else mat) for k in keys}
    for k, o in O.items(): TR[k] = tris(o)
    base = [O[k] for k in ('Estructura', 'Mostrador', 'Fogon', 'Loza')]
    for t in platos.TIPOS:
        for k, o in O.items():
            o.hide_render = not (o in base or k.endswith('_' + t))
        shot('p3_' + t + '.png', Vector((5.5, -25, 9.0)), Vector((0, -2, 6.0)), lens=40, res=(800, 700))
        shot('p3c_' + t + '.png', Vector((1.5, -8.5, 6.2)), Vector((0, -2.9, 3.6)), lens=35, res=(800, 500))
print('TRIS', TR)
