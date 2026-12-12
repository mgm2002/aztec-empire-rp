# Version ligera de cada escultura: malla baja (decimada) + color y normal horneados de la alta. Exporta glb (1 stud = 0.28 m)
# y fotos alta/ligera con la misma camara. Uso: python hornear_esc.py MOD:NOMBRE[,MOD:NOMBRE...] OUT
import sys, os, math, json, importlib
sys.path.insert(0, '/home/claude/esc')
import bpy
from mathutils import Vector
from ek import *
OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
OBJ = {'Cabeza_Serpiente_Emplumada': 2200, 'Cabeza_Aguila': 1800, 'Brasero_': 2000, 'Cabeza_': 1200, 'Medallon_': 1200, 'Vasija_': 1600, 'Portaestandarte': 1500,
       'Coyolxauhqui': 2500, 'Portada_': 3000, 'Quetzalcoatl_': 3000, 'Jaguar_Monumental': 3000}
def objetivo(n):
    for k, v in OBJ.items():
        if n.startswith(k): return v
    return 2000

import bmesh
def orientar_afuera(o):
    """voltea cada pieza cerrada cuyo volumen con signo sea negativo (normales hacia adentro)"""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    vistos = set(); volteadas = 0
    for f0 in bm.faces:
        if f0.index in vistos: continue
        comp = []; pila = [f0]; vistos.add(f0.index)
        while pila:
            f = pila.pop(); comp.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in vistos: vistos.add(g.index); pila.append(g)
        vol = 0.0
        for f in comp:
            vs = [v.co for v in f.verts]
            for i in range(1, len(vs) - 1): vol += vs[0].dot(vs[i].cross(vs[i + 1]))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=comp); volteadas += 1
    bm.to_mesh(o.data); bm.free(); o.data.update()
    return volteadas

def sel(objs, act):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = act

res = {}
for item in sys.argv[1].split(','):
    modn, n = item.split(':')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc, cam = escena(int(os.environ.get('SAMPLES', 16)))
    import ek; ek.GUARDAR_PROXY = os.environ.get('PROXY', '1') == '1'; ek.PROXIES.clear(); ek.FUNDIDOS.clear()
    mod = importlib.import_module(modn)
    coll = coleccion(n)
    objs = [o for o in mod.CONSTRUCTORES[n](coll) if o.type == 'MESH']
    # baja = formas base de las masas fundidas (proxies, limpias y con pocas caras) + detalles sueltos:
    # los diminutos se quitan (el horneado los pinta), los chicos solo pierden caras planas sobrantes
    import mathutils
    pts = [o.matrix_world @ mathutils.Vector(c) for o in objs for c in o.bound_box]
    tam = max(max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3))
    FR = float(os.environ.get('DESCARTAR', '0.035')); LIM = int(os.environ.get('CHICA', '300'))
    T = objetivo(n)
    proxies = []
    for px in ek.PROXIES:
        coll.objects.link(px); px.hide_render = True; proxies.append(px)
    det = []
    for o in objs:
        if o.name in ek.FUNDIDOS and proxies: continue
        l = o.copy(); l.data = o.data.copy(); coll.objects.link(l); det.append(l)
    chicas, grandes, quitadas, partes = [], [], 0, []
    if det:
        sel(det, det[0]); bpy.ops.object.join()
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.separate(type='LOOSE'); bpy.ops.object.mode_set(mode='OBJECT')
        partes = list(bpy.context.selected_objects)
    for o in partes:
        t = tris([o])
        if max(o.dimensions) < FR*tam and t <= 400:
            bpy.data.objects.remove(o, do_unlink=True); quitadas += 1
        elif t <= LIM: chicas.append(o)
        else: grandes.append(o)
    for o in chicas:
        m = o.modifiers.new('d', 'DECIMATE'); m.decimate_type = 'DISSOLVE'; m.angle_limit = math.radians(6)
        o.modifiers.new('t', 'TRIANGULATE')
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier='d'); bpy.ops.object.modifier_apply(modifier='t')
    tc = tris(chicas) if chicas else 0
    if tc > T*0.45:   # si los detalles se comen el presupuesto, se quitan los mas pequenos
        chicas.sort(key=lambda o: max(o.dimensions))
        while chicas and tc > T*0.45:
            o = chicas.pop(0); tc -= tris([o]); bpy.data.objects.remove(o, do_unlink=True); quitadas += 1
    lows = chicas[:]
    gr = grandes + proxies
    if gr:
        sel(gr, gr[0]); bpy.ops.object.join(); g = bpy.context.view_layer.objects.active
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.dissolve_limited(angle_limit=math.radians(4)); bpy.ops.mesh.quads_convert_to_tris()
        bpy.ops.object.mode_set(mode='OBJECT')
        tg = tris([g]); r = max(0.002, min(1.0, (T - tc)/max(1, tg)))
        if r < 0.999:
            m = g.modifiers.new('d', 'DECIMATE'); m.ratio = r; m.use_collapse_triangulate = True
            sel([g], g); bpy.ops.object.modifier_apply(modifier='d')
        lows.append(g)
    print('proxies', len(proxies), 'piezas', len(partes), 'quitadas', quitadas, 'chicas', len(chicas), tc, 'grandes', len(grandes), flush=True)
    sel(lows, lows[-1]); bpy.ops.object.join(); baja = bpy.context.view_layer.objects.active; baja.name = n; baja.hide_render = False
    sel(objs, objs[0]); bpy.ops.object.join(); alta = bpy.context.view_layer.objects.active; alta.name = n + '_Alta'
    t_alta = tris([alta])
    print('volteadas alta', orientar_afuera(alta)) if os.environ.get('ORIENTAR') else None
    sel([baja], baja)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
    bpy.ops.uv.pack_islands(margin=0.003, rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    baja.data.materials.clear(); tmp = bpy.data.materials.new('tmpbake'); tmp.use_nodes = True; baja.data.materials.append(tmp)
    dims = tuple(alta.dimensions); size = max(dims)
    imgs = {}
    for kind in ('color', 'normal'):
        im = bpy.data.images.new(f'{n}_{kind}', 1024, 1024, alpha=False)
        if kind == 'normal': im.colorspace_settings.name = 'Non-Color'
        imgs[kind] = im
    sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = float(os.environ.get('EXT0', '0.06')) + float(os.environ.get('EXT', '0.035'))*size; sc.render.bake.margin = 6
    sc.cycles.samples = 8
    nt = tmp.node_tree; nd = nt.nodes.new('ShaderNodeTexImage'); nt.nodes.active = nd
    sel([alta, baja], baja)
    nd.image = imgs['color']; bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
    nd.image = imgs['normal']; bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
    for kind, im in imgs.items():
        im.filepath_raw = os.path.join(OUT, f'{n}_{kind}.png'); im.file_format = 'PNG'; im.save()
    mf = bpy.data.materials.new(n + '_Mat'); mf.use_nodes = True; nt = mf.node_tree; b = nt.nodes['Principled BSDF']
    tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = imgs['color']; nt.links.new(tc.outputs['Color'], b.inputs['Base Color'])
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = imgs['normal']
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.88
    baja.data.materials.clear(); baja.data.materials.append(mf)
    t_baja = tris([baja])
    # fotos con la misma camara
    sc.cycles.samples = int(os.environ.get('SAMPLES', 16))
    lo = Vector((1e9,)*3); hi = Vector((-1e9,)*3)
    for c in alta.bound_box:
        w = alta.matrix_world @ Vector(c); lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    c = (lo + hi)/2; d = max(hi - lo)*2.0
    loc = (c.x - d*0.75, c.y - d*1.05, c.z + d*0.55); look = (c.x, c.y, c.z*0.85)
    R = (900, 612)
    baja.hide_render = True; alta.hide_render = False
    shot(sc, cam, os.path.join(OUT, f'{n}_alta.png'), loc, look, 50, R)
    baja.hide_render = False; alta.hide_render = True
    shot(sc, cam, os.path.join(OUT, f'{n}_ligera.png'), loc, look, 50, R)
    # exportar en metros (origen = centro del piso del modelo)
    bpy.data.objects.remove(alta, do_unlink=True)
    sel([baja], baja); baja.scale = (0.28,)*3; bpy.ops.object.transform_apply(scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f'{n}.glb'), use_selection=True, export_format='GLB',
                              export_apply=True, export_yup=True, export_normals=True, export_texcoords=True)
    res[n] = {'alta': t_alta, 'ligera': t_baja, 'medidas_studs': [round(v, 2) for v in dims]}
    print('LISTA', n, res[n], flush=True)
    json.dump(res, open(os.path.join(OUT, f'tris_{os.getpid()}.json'), 'w'))
