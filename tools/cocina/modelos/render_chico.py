import sys, os, math
sys.path.insert(0, '/home/claude/cocina'); sys.path.insert(0, '/home/claude/plantas')
import bpy
from mathutils import Vector
import cocina, platos, comedor
from plantas import Malla, tris
sys.path.append('/usr/local/lib/python3.13/site-packages')
from PIL import Image, ImageDraw, ImageFont
OUT = '/home/claude/cocina/out'
SAMPLES = int(os.environ.get('SAMPLES', 16)); SOLO = os.environ.get('SOLO')
TEXTO = {'AguaChia': 'AGUA DE CHÍA', 'AguaTuna': 'AGUA DE TUNA', 'Tamales': 'TAMALES', 'Atole': 'ATOLE Y AGUA DE TUNA', 'Caldo': 'CALDO DE PESCADO', 'Guisado': 'CALABAZA GUISADA', 'Tacos': 'TACOS DE FRIJOL', 'Elotes': 'ELOTES ASADOS'}
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection
mat = cocina.material_cocina(OUT + '/atlas_cocina.png')
def mat_img(ruta, alfa=False):
    m = bpy.data.materials.new(os.path.basename(ruta)); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(ruta)
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.85
    if alfa: nt.links.new(tex.outputs['Alpha'], b.inputs['Alpha'])
    return m
matL = mat_img(OUT + '/letreros.png')
piso = bpy.data.materials.new('Piso'); piso.use_nodes = True
pb = piso.node_tree.nodes['Principled BSDF']; pb.inputs['Base Color'].default_value = (0.36, 0.3, 0.22, 1); pb.inputs['Roughness'].default_value = 0.95
bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 0, 0)); bpy.context.object.data.materials.append(piso)
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs['Color'].default_value = (0.55, 0.62, 0.75, 1)
w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.6
sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); col.objects.link(sun)
sun.data.energy = 3.0; sun.data.angle = math.radians(4); sun.rotation_euler = (math.radians(40), 0, math.radians(-35))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); col.objects.link(cam); sc.camera = cam
def shot(fname, loc, look, lens=35, res=(900, 700)):
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = loc; cam.data.lens = lens
    d = Vector(look) - Vector(loc); cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, fname); bpy.ops.render.render(write_still=True)
keys = comedor.chico_claves()
M = {k: Malla(k) for k in keys}
for t in comedor.CHICOS: comedor.puesto_chico(M, t)
O = {k: M[k].objeto(col, matL if k.startswith('Letrero') else mat) for k in keys}
TR = {k: tris(o) for k, o in O.items()}
fnt = None
for t, (cx, cy, cz, an, al) in comedor.TABLA.items():
    im = Image.new('RGBA', (int(an * 128), int(al * 128)), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    txt = TEXTO[t]; size = 120
    while True:
        f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', size)
        bb = d.textbbox((0, 0), txt, font=f)
        if bb[2] - bb[0] < im.width * 0.88 and bb[3] - bb[1] < im.height * 0.62: break
        size -= 4
    d.text(((im.width - (bb[2] - bb[0])) / 2 - bb[0], (im.height - (bb[3] - bb[1])) / 2 - bb[1]), txt, font=f, fill=(130, 30, 20, 255))
    ruta = f'{OUT}/texto_{t}.png'; im.save(ruta)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(cx, cy - 0.13, cz), rotation=(math.pi / 2, 0, 0))
    p = bpy.context.object; p.scale = (an, al, 1); p.name = 'Texto_' + t; p.data.materials.append(mat_img(ruta, True))
    O['Texto_' + t] = p
for t in comedor.CHICOS:
    for k, o in O.items():
        o.hide_render = not k.endswith('_' + t)
    shot('chico_' + t + '.png', Vector((7, -15, 7.5)), Vector((0, -0.5, 3.2)), lens=35, res=(800, 700))
m = Malla('Agua_Chia'); comedor.agua_chia(m); o = m.objeto(col, mat); TR['Agua_Chia'] = tris(o)
for k, oo in O.items(): oo.hide_render = True
o.location = (30, 0, 0)
shot('obj_Agua_Chia.png', Vector((31.6, -3.2, 2.4)), Vector((30, 0, 0.55)), lens=50, res=(600, 600))
print('TRIS', TR)
import json
if False: json.dump({'cols': comedor.COLS, 'seats': comedor.SEATS, 'tabla': comedor.TABLA}, open(OUT + '/comedor_datos.json', 'w'))
