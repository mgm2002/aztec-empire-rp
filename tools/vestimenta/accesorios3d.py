"""Accesorios 3D de la vestimenta (tanda 2), modelados con bpy por código.

Uso:  python3.13 (venv con bpy) accesorios3d.py <carpeta_salida> [render]
Unidades = studs. Maniquí R15 de referencia: pies en z=0, frente hacia -Y.
Cada pieza se une en UNA malla con UNA textura pequeña (paleta de colores, o pintada
con PIL en las capas) y se exporta a glb (1 stud = 0.28 m). Además se escribe
accesorios.json con el punto de unión de cada pieza para el script de Studio.
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh  # después de bpy
from mathutils import Euler, Matrix, Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/acc"
DO_RENDER = len(sys.argv) > 2 and sys.argv[2] == "render"
os.makedirs(OUT, exist_ok=True)

# ------------------------------------------------------------------ maniquí (R15 a escala 1, aprox.)
HEAD_C = Vector((0, 0, 4.6))  # centro de la cabeza (1.2 x 1.2 x 1.2)
HEAD_R = 0.6
TORSO_TOP = 4.0
TORSO_C = Vector((0, 0, 3.2))  # UpperTorso
ATTACH = {
    "HatAttachment": HEAD_C + Vector((0, 0, 0.6)),
    "HairAttachment": HEAD_C + Vector((0, 0, 0.6)),
    "FaceCenterAttachment": HEAD_C,
    "FaceFrontAttachment": HEAD_C + Vector((0, -0.6, 0)),
    "NeckAttachment": Vector((0, 0, TORSO_TOP)),
    "BodyBackAttachment": TORSO_C + Vector((0, 0.5, 0)),
    "BodyFrontAttachment": TORSO_C + Vector((0, -0.5, 0)),
    "LeftShoulderAttachment": Vector((-1.0, 0, TORSO_TOP)),
    "LeftGripAttachment": Vector((-1.5, 0, 1.75)),
    "RightGripAttachment": Vector((1.5, 0, 1.75)),
    "WaistBackAttachment": Vector((0, 0.5, 2.2)),
}

# ------------------------------------------------------------------ colores
PAL = {
    "pelo": (0.035, 0.028, 0.025), "pelo_brillo": (0.09, 0.075, 0.065),
    "turquesa": (0.05, 0.55, 0.6), "turquesa_osc": (0.02, 0.3, 0.36), "oro": (0.85, 0.6, 0.18),
    "oro_osc": (0.55, 0.36, 0.08), "rojo": (0.62, 0.1, 0.08), "jade": (0.12, 0.5, 0.32),
    "jade_claro": (0.35, 0.72, 0.5), "quetzal": (0.04, 0.42, 0.22), "quetzal_claro": (0.12, 0.62, 0.3),
    "azul": (0.08, 0.25, 0.62), "blanco": (0.92, 0.9, 0.84), "negro": (0.03, 0.025, 0.02),
    "cafe": (0.32, 0.2, 0.11), "cafe_osc": (0.18, 0.11, 0.06), "pico": (0.95, 0.72, 0.15),
    "crema": (0.93, 0.86, 0.68), "jaguar": (0.82, 0.55, 0.15), "jaguar_mancha": (0.25, 0.13, 0.04),
    "colmillo": (0.95, 0.93, 0.85), "lengua": (0.72, 0.25, 0.25), "madera": (0.42, 0.27, 0.14),
    "purpura": (0.36, 0.12, 0.42), "piel": (0.55, 0.34, 0.22), "cordel": (0.75, 0.62, 0.38),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    c = PAL[name]
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.75
    m.diffuse_color = (*c, 1)
    return m


# ------------------------------------------------------------------ primitivas
class Piece:
    def __init__(self, name, attach, desc):
        self.name, self.attach, self.desc = name, attach, desc
        self.objs = []

    def add(self, obj, material):
        obj.data.materials.clear()
        obj.data.materials.append(mat(material))
        self.objs.append(obj)
        return obj

    def sphere(self, loc, scale, material, seg=12, rings=8, rot=(0, 0, 0)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc, rotation=rot)
        o = bpy.context.active_object
        o.scale = scale
        return self.add(o, material)

    def cyl(self, loc, r, depth, material, verts=12, rot=(0, 0, 0), scale=None, r2=None):
        if r2 is None:
            bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
        else:
            bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
        o = bpy.context.active_object
        if scale:
            o.scale = scale
        return self.add(o, material)

    def box(self, loc, size, material, rot=(0, 0, 0)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
        o = bpy.context.active_object
        o.scale = size
        return self.add(o, material)

    def torus(self, loc, R, r, material, rot=(0, 0, 0), scale=None, seg=24, mseg=6):
        bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=seg, minor_segments=mseg,
                                         location=loc, rotation=rot)
        o = bpy.context.active_object
        if scale:
            o.scale = scale
        return self.add(o, material)

    def mesh(self, verts, faces, material, thickness=0.0):
        me = bpy.data.meshes.new("m")
        me.from_pydata(verts, [], faces)
        o = bpy.data.objects.new("o", me)
        bpy.context.collection.objects.link(o)
        if thickness:
            mod = o.modifiers.new("s", "SOLIDIFY")
            mod.thickness = thickness
            mod.offset = 0
        return self.add(o, material)

    def feather(self, base, direction, length, width, material, tip=None, tip_frac=0.3, thick=0.025, side=None):
        """Pluma: hoja alargada (plana con grosor) de base hacia direction. side = vector del ancho."""
        d = Vector(direction).normalized()
        s = Vector(side).normalized() if side else d.cross(Vector((0, 1, 0))).normalized()
        if s.length < 0.1:
            s = Vector((1, 0, 0))
        b = Vector(base)
        pts = [(0.0, 0.0), (0.18, 0.55), (0.5, 0.95), (0.85, 0.75), (1.0, 0.0)]
        left = [b + d * length * t + s * width * 0.5 * w for t, w in pts]
        right = [b + d * length * t - s * width * 0.5 * w for t, w in pts]
        verts = left + right[1:-1][::-1]
        # abanico: centro en la base
        n = len(verts)
        verts = [b + d * length * 0.5] + verts
        faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
        self.mesh([tuple(v) for v in verts], faces, material, thick)
        if tip:
            tb = b + d * length * (1 - tip_frac)
            self.feather(tb, d, length * tip_frac, width * 0.9, tip, None, thick=thick + 0.01, side=s)

    def strand_beads(self, pts, r, materials):
        for i, p in enumerate(pts):
            self.sphere(p, (r, r, r), materials[i % len(materials)], seg=8, rings=5)


def shell(piece, material, front_cut, side_cut, back_cut, r=HEAD_R + 0.05, sz=1.0, thick=0.06, seg=24, rings=14, center=None):
    """Casco/cabello: esfera recortada. Los cortes son alturas (z relativas al centro de la cabeza)
    por debajo de las cuales se quita la malla, según si el punto está al frente, al lado o atrás."""
    c = center or HEAD_C
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=r, location=c)
    o = bpy.context.active_object
    o.scale = (1.0, 1.0, sz)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = []
    for v in bm.verts:
        p = v.co  # local == mundo menos centro
        ang = math.atan2(p.x, -p.y)  # 0 = frente, +-pi = atrás
        a = abs(ang) / math.pi  # 0 frente, 1 atrás
        if a < 0.3:
            cut = front_cut
        elif a < 0.7:
            t = (a - 0.3) / 0.4
            cut = front_cut + (side_cut - front_cut) * min(1, t * 2) if t < 0.5 else side_cut + (back_cut - side_cut) * (t - 0.5) * 2
        else:
            cut = back_cut
        if p.z < cut:
            kill.append(v)
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    mod = o.modifiers.new("s", "SOLIDIFY")
    mod.thickness = thick
    mod.offset = 1
    return piece.add(o, material)


# ================================================================== piezas
PIECES = []


def piece(name, attach, desc):
    def deco(fn):
        PIECES.append((name, attach, desc, fn))
        return fn
    return deco


# El pelo es del catálogo de Roblox (decisión de Max, 13-dic): ver Config/Outfits.luau.


@piece("Tocado_Diadema", "HatAttachment", "Diadema real de turquesa con pico al frente")
def diadema(p):
    z = HEAD_C.z + 0.3
    p.torus((0, 0, z), HEAD_R + 0.07, 0.09, "turquesa", scale=(1, 1, 1.6), seg=28)
    p.torus((0, 0, z + 0.15), HEAD_R + 0.07, 0.025, "oro", seg=28)
    p.torus((0, 0, z - 0.15), HEAD_R + 0.07, 0.025, "oro", seg=28)
    # pico triangular (xiuhuitzolli)
    y = -(HEAD_R + 0.1)
    p.mesh([(-0.3, y, z - 0.12), (0.3, y, z - 0.12), (0, y - 0.05, z + 0.65)], [(0, 1, 2)], "turquesa", 0.07)
    p.mesh([(-0.18, y - 0.04, z - 0.02), (0.18, y - 0.04, z - 0.02), (0, y - 0.07, z + 0.42)], [(0, 1, 2)], "oro", 0.03)
    for i in range(7):  # mosaico de turquesa (piedras)
        ang = math.radians(-60 + i * 20)
        p.sphere((math.sin(ang) * (HEAD_R + 0.15), -math.cos(ang) * (HEAD_R + 0.15), z), (0.045, 0.03, 0.045),
                 "turquesa_osc", seg=6, rings=4)
    # cintas que cuelgan atrás
    for sx in (-1, 1):
        p.mesh([(sx * 0.08, HEAD_R + 0.1, z), (sx * 0.2, HEAD_R + 0.1, z), (sx * 0.26, HEAD_R + 0.2, z - 1.0),
                (sx * 0.12, HEAD_R + 0.2, z - 1.0)], [(0, 1, 2, 3)], "rojo", 0.02)


@piece("Tocado_Penacho", "HatAttachment", "Penacho grande de plumas de quetzal (ceremonias)")
def penacho(p):
    z = HEAD_C.z + 0.32
    p.torus((0, 0, z), HEAD_R + 0.07, 0.1, "oro", scale=(1, 1, 1.5), seg=28)
    for i in range(9):  # discos de oro y turquesa en la banda
        ang = math.radians(-64 + i * 16)
        c = Vector((math.sin(ang) * (HEAD_R + 0.17), -math.cos(ang) * (HEAD_R + 0.17), z))
        p.cyl(c, 0.075, 0.03, "turquesa" if i % 2 else "rojo", verts=10, rot=(math.radians(90), 0, ang))
    center = Vector((0, 0.25, z + 0.05))
    rnd = random.Random(4)
    # tres filas: plumas cortas azules/rojas, medianas doradas, largas de quetzal
    rows = [(0.9, 0.2, "azul", "rojo", 15), (1.4, 0.22, "oro", "rojo", 17), (2.3, 0.2, "quetzal", "quetzal_claro", 21)]
    for k, (length, width, m1, m2, n) in enumerate(rows[::-1]):
        for i in range(n):
            a = math.radians(-80 + 160 * i / (n - 1))
            d = Vector((math.sin(a) * 0.6, 0.25 + 0.1 * k, math.cos(a) * 1.0 + 0.25)).normalized()
            base = center + Vector((math.sin(a) * 0.55, 0.12 * k, math.cos(a) * 0.35))
            p.feather(base, d, length * rnd.uniform(0.92, 1.05), width, m1, tip=m2, tip_frac=0.25,
                      side=d.cross(Vector((0, 1, 0))))


def helmet_base(p, main, cut_front):
    shell(p, main, cut_front, -0.35, -0.55, r=HEAD_R + 0.12, thick=0.08)


@piece("Casco_Aguila", "HatAttachment", "Casco de cabeza de águila: la cara sale por el pico abierto")
def casco_aguila(p):
    helmet_base(p, "cafe", 0.32)
    zc = HEAD_C.z
    # pico de arriba (curvo, amarillo) sobre la frente
    pts = []
    for i in range(7):
        t = i / 6
        pts.append(Vector((0, -0.62 - 0.42 * t, zc + 0.66 - 0.3 * t * t)))
    for i, q in enumerate(pts):
        r = 0.26 * (1 - i / 7) + 0.05
        p.sphere(q, (r, r * 1.1, r * 0.55), "pico", seg=10, rings=6)
    # pico de abajo, bajo la barbilla
    for i in range(5):
        t = i / 4
        r = 0.26 * (1 - t) + 0.05
        p.sphere((0, -0.55 - 0.3 * t, zc - 0.62 + 0.08 * t), (r, r, r * 0.45), "pico", seg=10, rings=6)
    # ojos a los lados
    for sx in (-1, 1):
        p.sphere((sx * 0.45, -0.5, zc + 0.4), (0.12, 0.06, 0.1), "blanco", seg=10, rings=6)
        p.sphere((sx * 0.48, -0.53, zc + 0.41), (0.06, 0.04, 0.06), "negro", seg=8, rings=5)
    # plumas de la cabeza y la nuca
    for i in range(13):
        a = math.radians(-90 + i * 15)
        base = Vector((math.sin(a) * 0.55, math.cos(a) * 0.3 + 0.35, zc + 0.6))
        d = Vector((math.sin(a) * 0.5, 0.9, 0.35)).normalized()
        p.feather(base, d, 0.75, 0.26, "cafe_osc", tip="blanco", tip_frac=0.3)
    for i in range(9):  # cresta
        p.feather(Vector((0, -0.3 + i * 0.1, zc + 0.75)), Vector((0, 0.6, 1)), 0.5, 0.2, "cafe", tip="blanco",
                  side=Vector((1, 0, 0)))


@piece("Casco_Jaguar", "HatAttachment", "Casco de cabeza de jaguar: la cara sale por las fauces")
def casco_jaguar(p):
    helmet_base(p, "jaguar", 0.3)
    zc = HEAD_C.z
    # hocico de arriba con colmillos
    p.sphere((0, -0.82, zc + 0.42), (0.42, 0.32, 0.2), "jaguar", seg=14, rings=8)
    p.sphere((0, -1.08, zc + 0.48), (0.16, 0.1, 0.1), "negro", seg=8, rings=5)  # nariz
    for sx in (-1, 1):
        p.cyl((sx * 0.22, -0.95, zc + 0.24), 0.05, 0.22, "colmillo", verts=6, r2=0.0, rot=(math.radians(180), 0, 0))
        p.cyl((sx * 0.22, -0.88, zc - 0.48), 0.045, 0.18, "colmillo", verts=6, r2=0.0)
        # ojos y orejas
        p.sphere((sx * 0.3, -0.72, zc + 0.62), (0.1, 0.05, 0.07), "oro", seg=8, rings=5)
        p.sphere((sx * 0.31, -0.75, zc + 0.62), (0.035, 0.03, 0.06), "negro", seg=6, rings=4)
        p.sphere((sx * 0.42, -0.05, zc + 0.8), (0.17, 0.08, 0.2), "jaguar", seg=10, rings=6)
        p.sphere((sx * 0.42, -0.1, zc + 0.8), (0.1, 0.04, 0.12), "negro", seg=8, rings=5)
    # quijada de abajo
    p.sphere((0, -0.72, zc - 0.62), (0.4, 0.25, 0.12), "jaguar", seg=12, rings=6)
    p.sphere((0, -0.75, zc - 0.56), (0.3, 0.17, 0.06), "lengua", seg=10, rings=5)
    # manchas (rosetas) sobre el casco
    rnd = random.Random(7)
    for _ in range(28):
        a = rnd.uniform(-math.pi, math.pi)
        e = rnd.uniform(0.1, 1.2)
        r = HEAD_R + 0.2
        q = HEAD_C + Vector((math.sin(a) * math.cos(e) * r, -math.cos(a) * math.cos(e) * r, math.sin(e) * r))
        if q.z < zc - 0.3 or (abs(a) < 0.5 and q.z < zc + 0.5):
            continue
        n = (q - HEAD_C).normalized()
        p.cyl(q, 0.07, 0.02, "jaguar_mancha", verts=7, rot=Vector((0, 0, 1)).rotation_difference(n).to_euler())


@piece("Bandera_General", "BodyBackAttachment", "Bandera de plumas en la espalda del General")
def bandera(p):
    y = 0.62
    p.cyl((0, y, TORSO_C.z + 1.4), 0.06, 3.6, "madera", verts=8)
    for k in range(3):  # amarres a la espalda
        p.torus((0, y, TORSO_C.z - 0.2 + k * 0.4), 0.09, 0.025, "cordel", seg=10, mseg=4)
    top = Vector((0, y + 0.02, TORSO_C.z + 3.1))
    # disco de oro con turquesa
    p.cyl(top, 0.55, 0.08, "oro", verts=24, rot=(math.radians(90), 0, 0))
    p.cyl(top + Vector((0, -0.05, 0)), 0.32, 0.06, "rojo", verts=20, rot=(math.radians(90), 0, 0))
    p.cyl(top + Vector((0, -0.09, 0)), 0.16, 0.05, "turquesa", verts=16, rot=(math.radians(90), 0, 0))
    # corona de plumas alrededor
    for i in range(22):
        a = i / 22 * math.tau
        d = Vector((math.sin(a), 0.05, math.cos(a)))
        p.feather(top + d * 0.45, d, 0.9, 0.26, "quetzal" if i % 2 else "rojo", tip="oro", tip_frac=0.22,
                  side=Vector((math.cos(a), 0, -math.sin(a))))
    # banderín con greca bajo el disco
    p.mesh([(-0.35, y + 0.05, top.z - 0.65), (0.35, y + 0.05, top.z - 0.65), (0.35, y + 0.05, top.z - 1.35),
            (-0.35, y + 0.05, top.z - 1.35)], [(0, 1, 2, 3)], "rojo", 0.03)
    for i in range(4):
        p.box((-0.24 + i * 0.16, y + 0.02, top.z - 1.0), (0.09, 0.03, 0.09), "oro")


@piece("Orejeras_Jade", "FaceCenterAttachment", "Orejeras de jade con aro de oro")
def orejeras(p):
    for sx in (-1, 1):
        c = HEAD_C + Vector((sx * (HEAD_R + 0.03), 0.05, -0.05))
        p.cyl(c, 0.17, 0.06, "oro", verts=16, rot=(0, math.radians(90), 0))
        p.cyl(c + Vector((sx * 0.03, 0, 0)), 0.12, 0.06, "jade", verts=16, rot=(0, math.radians(90), 0))
        p.cyl(c + Vector((sx * 0.06, 0, 0)), 0.05, 0.04, "jade_claro", verts=10, rot=(0, math.radians(90), 0))
        p.cyl(c + Vector((0, 0, -0.26)), 0.04, 0.2, "oro", verts=6)
        p.sphere(c + Vector((0, 0, -0.42)), (0.06, 0.06, 0.08), "jade", seg=8, rings=5)


@piece("Escudo_Guerrero", "BodyBackAttachment", "Escudo redondo de guerrero (chimalli) con flecos de plumas, a la espalda")
def escudo(p):
    c = Vector((0.25, 0.66, TORSO_C.z - 0.1))
    rot = (math.radians(90), 0, 0)
    p.cyl(c, 0.85, 0.08, "crema", verts=28, rot=rot)
    p.torus(c + Vector((0, 0.05, 0)), 0.85, 0.05, "cafe", rot=rot, seg=28, mseg=4)
    for i in range(4):  # franjas escalonadas
        p.box(c + Vector((-0.45 + i * 0.3, 0.06, 0.15 - (i % 2) * 0.3)), (0.22, 0.02, 0.5), "rojo" if i % 2 else "azul")
    for i in range(18):  # flecos de plumas abajo
        a = math.radians(200 + i * 8)
        base = c + Vector((math.cos(a) * 0.82, 0.04, math.sin(a) * 0.82))
        p.feather(base, Vector((0, 0, -1)), 0.45, 0.16, "blanco", tip="rojo", tip_frac=0.3, side=Vector((1, 0, 0)))


@piece("Capa_Larga", "BodyBackAttachment", "Capa (tilma) a la rodilla anudada al hombro; la textura cambia por rol")
def capa_larga(p):
    capa(p, 2.4)


@piece("Capa_Corta", "BodyBackAttachment", "Capa corta a la cintura; la textura cambia por rol")
def capa_corta(p):
    capa(p, 1.35)


def capa(p, length):
    """Placa curva detrás de la espalda y sobre los hombros. UV plano (0..1) para pintarla con PIL."""
    cols, rows = 12, 10
    verts, uvs = [], []
    width = 2.3
    for j in range(rows + 1):
        v = j / rows
        z = TORSO_TOP + 0.08 - v * length
        spread = 1 + 0.12 * v
        for i in range(cols + 1):
            u = i / cols
            x = (u - 0.5) * width * spread
            # se curva alrededor de la espalda y por encima del hombro arriba
            y = 0.56 + 0.18 * (1 - (2 * u - 1) ** 2) + 0.05 * v + 0.03 * math.sin(u * 18) * v
            if j == 0:
                y -= 0.35  # pasa sobre los hombros
                z = TORSO_TOP + 0.08
            verts.append((x, y, z))
            uvs.append((u, 1 - v))
    faces = []
    for j in range(rows):
        for i in range(cols):
            a = j * (cols + 1) + i
            faces.append((a, a + 1, a + cols + 2, a + cols + 1))
    o = p.mesh(verts, faces, "blanco", 0.04)
    uvl = o.data.uv_layers.new(name="UVMap")
    for poly in o.data.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[o.data.loops[li].vertex_index]
    o["_painted_uv"] = True
    # nudo en el hombro derecho, al frente
    p.sphere((0.75, -0.35, TORSO_TOP - 0.05), (0.16, 0.12, 0.14), "blanco", seg=10, rings=6)["_knot"] = True


# ------------------------------------------------------------------ unir, texturizar y exportar
def palette_texture(obj, name):
    """Pone cada material en una casilla de una textura de 64x64 y deja una sola textura."""
    mats = [s.material for s in obj.material_slots]
    n = len(mats)
    cells = 8
    img = bpy.data.images.new(f"{name}_paleta", 64, 64, alpha=False)
    px = [0.0] * (64 * 64 * 4)
    for k, m in enumerate(mats):
        c = m.diffuse_color
        cx, cy = k % cells, k // cells
        for yy in range(cy * 8, cy * 8 + 8):
            for xx in range(cx * 8, cx * 8 + 8):
                i = (yy * 64 + xx) * 4
                px[i:i + 4] = [c[0], c[1], c[2], 1.0]
    img.pixels = px
    uvl = obj.data.uv_layers.get("UVMap") or obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        k = poly.material_index
        u = ((k % cells) * 8 + 4) / 64
        v = ((k // cells) * 8 + 4) / 64
        for li in poly.loop_indices:
            uvl.data[li].uv = (u, v)
    return img


def final_material(obj, img, name):
    m = bpy.data.materials.new(f"{name}_Mat")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    t.interpolation = "Closest"
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    obj.data.materials.clear()
    obj.data.materials.append(m)


def tris(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    me = obj.evaluated_get(dg).to_mesh()
    n = sum(len(p.vertices) - 2 for p in me.polygons)
    obj.evaluated_get(dg).to_mesh_clear()
    return n


def join(objs, name):
    for o in objs:
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        o.select_set(False)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    # origen = centro de la caja (así lo pone Studio al importar)
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    return o


def build_all():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    info = {}
    built = {}
    for name, attach, desc, fn in PIECES:
        p = Piece(name, attach, desc)
        fn(p)
        painted = any(o.get("_painted_uv") for o in p.objs)
        o = join(p.objs, name)
        if not painted:
            img = palette_texture(o, name)
            final_material(o, img, name)
        center = o.matrix_world.translation.copy()
        ap = ATTACH[attach]
        info[name] = {
            "attachment": attach,
            "desc": desc,
            "tris": tris(o),
            # posición del punto de unión respecto al centro de la malla, en studs (ejes de Blender)
            "offset_blender": [round(v, 4) for v in (ap - center)],
            "size": [round(v, 3) for v in o.dimensions],
        }
        built[name] = o
        print(f"{name}: {info[name]['tris']} triángulos, {info[name]['size']}")
    return built, info


if __name__ == "__main__":
    built, info = build_all()
    with open(os.path.join(OUT, "accesorios.json"), "w") as f:
        json.dump(info, f, indent=1, ensure_ascii=False)
    for img in bpy.data.images:  # las paletas son imágenes generadas: guardarlas dentro del .blend
        img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "accesorios.blend"))
