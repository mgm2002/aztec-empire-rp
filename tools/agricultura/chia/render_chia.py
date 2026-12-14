# Render de la chia junto a las 4 plantas de plantas_v3 (misma luz y escala) y de su parcela.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
import plantas
from plantas import Malla, tris, CONSTRUCTORES, parcela
import chia as C

ATLAS_V3 = os.environ['ATLAS_V3']; ATLAS_CHIA = os.environ['ATLAS_CHIA']; OUT = os.environ['OUT']
SAMPLES = int(os.environ.get('SAMPLES', 32))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection
mat = plantas.material_atlas(ATLAS_V3); matc = C.material_chia(ATLAS_CHIA)
for mm in (mat, matc):
    try: mm.blend_method = 'HASHED'
    except Exception: pass

def mat_proc(nombre, c1, c2, escala, rough=0.95, bump=0.3):
    m = bpy.data.materials.new(nombre); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = escala; n.inputs['Detail'].default_value = 8
    ramp = nt.nodes.new('ShaderNodeValToRGB'); ramp.color_ramp.elements[0].color = c1; ramp.color_ramp.elements[1].color = c2
    nt.links.new(n.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump
    nt.links.new(n.outputs['Fac'], bp.inputs['Height']); nt.links.new(bp.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = rough
    return m
pasto = mat_proc('Pasto', (0.05, 0.10, 0.02, 1), (0.12, 0.19, 0.04, 1), 0.6, bump=0.15)
tierra = mat_proc('Tierra', (0.03, 0.019, 0.012, 1), (0.075, 0.047, 0.03, 1), 3.0, bump=0.6)
gris = bpy.data.materials.new('Avatar'); gris.use_nodes = True; gris.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.55, 0.55, 0.55, 1)
bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 0, -0.02)); bpy.context.object.data.materials.append(pasto)
def suelo(x, y, w=17, d=16):
    bpy.ops.mesh.primitive_cube_add(location=(x, y, -0.05)); o = bpy.context.object
    o.scale = (w / 2, d / 2, 0.1); o.data.materials.append(tierra)
    for i in range(7):
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.35, depth=w - 1, location=(x, y - d / 2 + d * (i + 0.5) / 7, 0.0), rotation=(0, math.pi / 2, 0))
        bpy.context.object.data.materials.append(tierra)
def avatar(p):
    bpy.ops.mesh.primitive_cube_add(location=(p[0], p[1], 2.5)); o = bpy.context.object; o.scale = (1, 0.5, 2.5); o.data.materials.append(gris)
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
sky = w.node_tree.nodes.new('ShaderNodeTexSky')
try: sky.sky_type = 'NISHITA'
except Exception: pass
try: sky.sun_elevation = math.radians(38); sky.sun_rotation = math.radians(140)
except Exception: pass
w.node_tree.links.new(sky.outputs['Color'], w.node_tree.nodes['Background'].inputs['Color'])
w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.12
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); col.objects.link(sun)
sun.data.energy = 3.2; sun.data.angle = math.radians(2); sun.rotation_euler = (math.radians(50), 0, math.radians(40))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True
sc.cycles.transparent_max_bounces = 32; sc.cycles.max_bounces = 6
sc.view_settings.view_transform = 'AgX'
try: sc.view_settings.look = 'AgX - Medium High Contrast'
except Exception: pass
sc.view_settings.exposure = -0.3
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); col.objects.link(cam); sc.camera = cam
def shot(fname, loc, look, lens=50, res=(1600, 1000)):
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = loc; cam.data.lens = lens
    d = Vector(look) - Vector(loc); cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, fname); bpy.ops.render.render(write_still=True); print('ok', fname)

VIS = os.environ.get('VIS', 'fila,cerca,parcelas').split(',')
objs = []
if 'fila' in VIS or 'cerca' in VIS:
    X = {'Planta_Maiz': -12, 'Planta_Frijol': -6, 'Planta_Calabaza': 0.5, 'Planta_Chile': 7, 'Planta_Chia': 13}
    TR = {}
    for nombre, x in X.items():
        if nombre == 'Planta_Chia':
            m = Malla(nombre); C.chia(m, Vector((0, 0, 0)), seed=3); o = m.objeto(col, matc)
        else:
            m = Malla(nombre); CONSTRUCTORES[nombre](m, Vector((0, 0, 0)), seed=3); o = m.objeto(col, mat)
        o.location.x = x; TR[nombre] = tris(o); objs.append(o); suelo(x, 0, 4.5, 4.5)
    avatar((-17, 0))
    print('TRIS', TR)
    if 'fila' in VIS:
        shot('fila_con_chia.png', (0.5, -36, 7.5), (0.5, 0, 3.6), lens=36, res=(2000, 1000))
    if 'cerca' in VIS:
        shot('cerca_Planta_Chia.png', (13 + 4.0, -8.5, 4.6), (13, 0, 2.7), lens=45, res=(1000, 1200))
    for o in objs: o.hide_render = True
if 'parcelas' in VIS:
    P = {'Planta_Maiz': (-20, 11), 'Planta_Chile': (0, 11), 'Planta_Chia': (20, 11)}
    TP = {}
    for nombre, (x, y) in P.items():
        if nombre == 'Planta_Chia':
            m = Malla('Parcela_Chia'); C.parcela_chia(m); o = m.objeto(col, matc)
        else:
            m = Malla('Parcela_' + nombre.split('_')[1]); parcela(nombre, m); o = m.objeto(col, mat)
        o.location = (x, y, 0); TP[nombre] = tris(o); suelo(x, y)
    print('TRIS_PARCELA', TP)
    shot('parcelas_con_chia.png', (14, -40, 26), (4, 11, 1.5), lens=36, res=(2000, 1100))
if 'objetos' in VIS:
    import objetos as O
    mato = O.material_obj('/mnt/project-files/agricultura/objetos_v1/atlas_objetos.png')
    for o in list(col.objects):
        if o.type == 'MESH' and o.name not in ('Plane',): o.hide_render = True
    for o in col.objects:
        if o.name == 'Plane': o.hide_render = False
    fila = [('Semillas_Chile', -4.2, 0), ('Semillas_Chia', -3.0, 0), ('Costal_Frijol', -1.2, 0), ('Costal_Chia', 1.2, 0),
            ('Chile_Molido', 3.0, 0), ('Chia_Remojada', 4.4, 0)]
    TO = {}
    for nombre, x, y in fila:
        m = Malla(nombre)
        if nombre in C.OBJETOS: C.OBJETOS[nombre](m); o = m.objeto(col, matc)
        else: O.CONSTRUCTORES[nombre](m); o = m.objeto(col, mato)
        o.location = (x, y, 0); TO[nombre] = tris(o)
    print('TRIS_OBJ', TO)
    shot('objetos_chia.png', (0.2, -8.5, 4.2), (0.2, 0, 0.8), lens=40, res=(1600, 900))
