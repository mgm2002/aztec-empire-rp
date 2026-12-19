import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from lib import *
D = 16.0
import puestos
OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else '/home/claude/work/puestos'
SOLO = os.environ.get('SOLO'); SAMPLES = int(os.environ.get('SAMPLES', 24)); VISTAS = os.environ.get('VISTAS', 'frente,tres,det').split(',')
os.makedirs(OUT, exist_ok=True)
atl = atlas(OUT + '/atlas_puestos.png')
def mat_atlas():
    mt = bpy.data.materials.new('Atlas'); mt.use_nodes = True; nt = mt.node_tree; b = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = bpy.data.images.load(atl); tex.interpolation = 'Closest'
    nt.links.new(tex.outputs['Color'], b.inputs['Base Color']); nt.links.new(tex.outputs['Color'], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = .38; b.inputs['Roughness'].default_value = .9
    return mt
for nombre, fn in puestos.todo():
    if SOLO and SOLO != nombre: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; col = sc.collection
    m = Malla(nombre); fn(m)
    if os.environ.get('CORTE'):
        import bmesh as _bm
        dd_ = [f for f in m.bm.faces if min(v.co.z for v in f.verts) >= 13.5 and not (f.calc_center_median().y < -D - .1)]
        _bm.ops.delete(m.bm, geom=dd_, context='FACES')
    me = bpy.data.meshes.new(nombre); m.bm.to_mesh(me); o = bpy.data.objects.new(nombre, me); col.objects.link(o); me.materials.append(mat_atlas())
    for p in me.polygons: p.use_smooth = False
    TEXTO = {'Codices': 'CODEX & PAPER', 'Plumeria': 'FEATHER WORKS', 'Joyeria': 'JEWELRY', 'Copal': 'COPAL & OFFERINGS'}
    t = m.puntos.get('tabla')
    if t:
        from PIL import ImageFont
        W_, H_ = int(t['w'] * 64), int(t['h'] * 64); im = Image.new('RGBA', (W_, H_), (0, 0, 0, 0)); dd = ImageDraw.Draw(im); size = 200
        while True:
            f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', size); bb = dd.textbbox((0, 0), TEXTO[nombre], font=f)
            if bb[2] - bb[0] < W_ * .9 and bb[3] - bb[1] < H_ * .72: break
            size -= 4
        clr = (255, 245, 220, 255) if nombre in ('Joyeria', 'Plumeria') else (130, 30, 20, 255)
        dd.text(((W_ - (bb[2] - bb[0])) / 2 - bb[0], (H_ - (bb[3] - bb[1])) / 2 - bb[1]), TEXTO[nombre], font=f, fill=clr); ruta = f'{OUT}/texto_{nombre}.png'; im.save(ruta)
        tm = bpy.data.materials.new('T'); tm.use_nodes = True; nt = tm.node_tree; b = nt.nodes['Principled BSDF']; tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = bpy.data.images.load(ruta)
        nt.links.new(tx.outputs['Color'], b.inputs['Base Color']); nt.links.new(tx.outputs['Alpha'], b.inputs['Alpha']); nt.links.new(tx.outputs['Color'], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = .5
        bpy.ops.mesh.primitive_plane_add(size=1, location=(t['c'][0], t['c'][1] - .02, t['c'][2]), rotation=(math.pi / 2, 0, 0)); pn = bpy.context.object; pn.scale = (t['w'], t['h'], 1); pn.data.materials.append(tm)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print(nombre, 'tris', tris)
    # suelo y cielo
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, -.01)); pl = bpy.context.object
    pm = bpy.data.materials.new('Piso'); pm.use_nodes = True; pm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.55, .5, .42, 1); pl.data.materials.append(pm)
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs['Color'].default_value = (.7, .78, .92, 1); w.node_tree.nodes['Background'].inputs['Strength'].default_value = 1.4
    sun = bpy.data.objects.new('Sol', bpy.data.lights.new('Sol', 'SUN')); col.objects.link(sun)
    sun.data.energy = 3.2; sun.data.angle = math.radians(5); sun.rotation_euler = (math.radians(48), math.radians(8), math.radians(-30))
    # personaje de escala (5 studs)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -3.5, 1.2 + 2.5)); h = bpy.context.object; h.scale = (1.6, 1, 5); h.name = 'Escala'
    hm = bpy.data.materials.new('H'); hm.use_nodes = True; hm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.25, .4, .8, 1); h.data.materials.append(hm)
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); col.objects.link(cam); sc.camera = cam
    def shot(f, loc, look, lens=32, res=(1000, 720)):
        sc.render.resolution_x, sc.render.resolution_y = res; cam.location = loc; cam.data.lens = lens
        cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = f'{OUT}/{nombre}_{f}.png'; bpy.ops.render.render(write_still=True)
    if 'frente' in VISTAS: shot('frente', (0, -62, 12), (0, 0, 10), lens=34)
    if 'tres' in VISTAS: shot('tres', (-46, -50, 26), (0, 0, 9), lens=30)
    if 'det' in VISTAS: shot('det', (6, -24, 8), (0, 6, 5.5), lens=26)
    if 'planta' in VISTAS: shot('planta', (0, -34, 27), (0, 3, 2), lens=30, res=(1100, 760))
    if 'planta2' in VISTAS: shot('planta2', (-30, -22, 22), (2, 3, 2), lens=30, res=(1100, 760))
    if 'planta3' in VISTAS: shot('planta3', (30, -22, 22), (-2, 3, 2), lens=30, res=(1100, 760))
    if 'dentro' in VISTAS: shot('dentro', (0, -14.5, 7.2), (0, 6, 5.5), lens=22, res=(1000, 720))
    if 'izq' in VISTAS: shot('izq', (-5, -13, 6.5), (-14, 6, 4.5), lens=24)
    if 'der' in VISTAS: shot('der', (5, -13, 6.5), (14, 6, 4.5), lens=24)
    if 'atril' in VISTAS: shot('atril', (6, -30, 12), (11.6, -11.8, 8), lens=34)
    if 'atras' in VISTAS: shot('atras', (30, 52, 22), (0, 0, 8), lens=30)
