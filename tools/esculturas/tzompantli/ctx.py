# Tzompantli en su lugar: entre el Mercado y el Juego de Pelota (cajas de colision del .rbxl del 8 dic como contexto)
import sys, os, json, math; sys.path.insert(0, '/home/claude/esc')
import bpy
from mathutils import Matrix, Vector
from ek import *
import importlib
MOD = importlib.import_module(os.environ.get('MOD', 't5')); CONS = os.environ.get('CONS', 'Tzompantli')
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
CX, CZ, Y0 = 846.0, float(os.environ.get('CZ', 700)), 57.0
bpy.ops.wm.read_factory_settings(use_empty=True)
sc, cam = escena(int(os.environ.get('SAMPLES', 24)))
bpy.data.objects['Piso'].scale = (3, 3, 1)
col = coleccion('Tz')
objs = MOD.CONSTRUCTORES[CONS](col)
for o in col.objects:
    o.matrix_world = Matrix.Rotation(math.pi, 4, 'Z') @ o.matrix_world   # frente hacia el Juego de Pelota (norte)
cm = bpy.data.materials.new('Contexto'); cm.use_nodes = True
cm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.60, 0.57, 0.52, 1)
cm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.9
M3 = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
ctx = coleccion('Contexto'); n = 0
for e in json.load(open('/home/claude/parts.json')):
    p = e['path']
    if not p.startswith('Workspace/') or e['cls'] != 'Part' or '/Colisiones/' not in p: continue
    X, Y, Z = e['p']
    if not (600 < X < 1100 and 420 < Z < 1040): continue
    if max(e['s']) > 600: continue
    R = Matrix(e['R'])
    me = bpy.data.meshes.get('_cubo')
    if me is None:
        bpy.ops.mesh.primitive_cube_add(size=1); c = bpy.context.object; me = c.data; me.name = '_cubo'; bpy.data.objects.remove(c)
        me.materials.append(cm)
    o = bpy.data.objects.new('ctx', me); ctx.objects.link(o)
    o.matrix_world = Matrix.Translation((X - CX, CZ - Z, Y - Y0)) @ (M3 @ R).to_4x4() @ Matrix.Diagonal((*e['s'], 1))
    n += 1
print('cajas', n)
sc.world.node_tree.nodes['Background'].inputs['Strength'].default_value = 1.0
W = int(os.environ.get('RES', 1600)); RES = (W, int(W*0.62))
PRE = os.environ.get('PRE', 'contexto')
if PRE == 'contexto':
    shot(sc, cam, f'{OUT}/{PRE}_aereo.png', (150, -60, 120), (0, 25, 0), 32, RES)
    shot(sc, cam, f'{OUT}/{PRE}_desde_pelota.png', (22, 58, 14), (-2, -2, 4), 30, RES)
    shot(sc, cam, f'{OUT}/{PRE}_desde_mercado.png', (-40, -48, 30), (0, 2, 3), 30, RES)
else:
    VS = os.environ.get('VS')
    for nm, loc, look, lens in [('frente', (55, 78, 20), (-5, 0, 9), 24), ('aereo', (190, -110, 150), (0, 10, 0), 30),
                                ('cerca', (-28, 36, 9), (-40, 4, 12), 24), ('torre', (78, 26, 13), (55, 0, 9), 28)]:
        if VS and nm not in VS.split(','): continue
        shot(sc, cam, f'{OUT}/{PRE}_{nm}.png', loc, look, lens, RES)
    if VS and 'lado' in VS:
        shot(sc, cam, f'{OUT}/{PRE}_lado.png', (-110, 40, 22), (-50, 0, 6), 28, RES)
