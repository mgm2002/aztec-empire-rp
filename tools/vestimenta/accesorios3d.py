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
    "LeftShoulderAttachment": Vector((1.0, 0, TORSO_TOP)),  # izquierda del personaje = +X (mira a -Y)
    "LeftGripAttachment": Vector((1.5, 0, 1.75)),
    "RightGripAttachment": Vector((-1.5, 0, 1.75)),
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
    "quetzal_osc": (0.02, 0.26, 0.15), "azul_osc": (0.04, 0.13, 0.4), "rosa": (0.93, 0.45, 0.52),
    "rosa_osc": (0.75, 0.25, 0.33), "turquesa_claro": (0.35, 0.78, 0.76), "obsidiana": (0.04, 0.04, 0.05),
    "obsidiana_brillo": (0.16, 0.17, 0.2), "concha": (0.95, 0.91, 0.82), "concha_osc": (0.78, 0.68, 0.55),
    "barro": (0.62, 0.36, 0.2), "barro_osc": (0.42, 0.23, 0.12), "algodon": (0.94, 0.91, 0.83),
    "ocre_rojo": (0.72, 0.3, 0.14), "madera_clara": (0.6, 0.42, 0.24), "madera_osc": (0.25, 0.15, 0.08),
    "pintado": (1.0, 1.0, 1.0),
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
        self.painter = None  # función (H, W) -> arreglo con la parte pintada de la textura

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


def feather2(p, base, d, length, width, bands, side=None, bend=None, rib="negro", segs=2, thick=0.022):
    """Pluma con detalle: varias bandas de color a lo largo, curva (bend) y raquis (vena) al centro.
    bands = [(t_fin, material), ...] con t_fin creciente hasta 1.0. bend = vector hacia donde se dobla la punta."""
    d = Vector(d).normalized()
    s = Vector(side).normalized() if side is not None else d.cross(Vector((0, 1, 0)))
    if s.length < 0.1:
        s = Vector((1, 0, 0))
    s.normalize()
    bend = Vector(bend) if bend is not None else Vector((0, 0, 0))
    b = Vector(base)

    def spine(t):
        return b + d * length * t + bend * (t * t)

    def half_w(t):
        # angosta en la base, ancha a 2/3, punta redondeada
        return width * 0.5 * (0.25 + 0.75 * math.sin(math.pi * min(1.0, t * 0.62 + 0.08)) ** 0.7) * (1 - t ** 6)

    t0 = 0.0
    for t1, material in bands:
        verts, faces = [], []
        n = max(1, segs)
        for k in range(n + 1):
            t = t0 + (t1 - t0) * k / n
            c = spine(t)
            w = half_w(t)
            verts += [tuple(c + s * w), tuple(c - s * w)]
        for k in range(n):
            a = 2 * k
            faces.append((a, a + 1, a + 3, a + 2))
        p.mesh(verts, faces, material, thick)
        t0 = t1
    if rib:
        nrm = d.cross(s).normalized()
        verts = []
        for k in range(4):
            t = 0.02 + 0.8 * k / 3
            c = spine(t) + nrm * (thick * 0.9)
            w = width * 0.035
            verts += [tuple(c + s * w), tuple(c - s * w)]
        p.mesh(verts, [(0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6)], rib, 0.01)


def ring_tiles(p, center, radius, z, n, size, mats, a0=-math.pi, a1=math.pi, depth=0.03, tilt=0.0):
    """Mosaico: piezas pequeñas alrededor de un anillo (frente = -Y)."""
    for i in range(n):
        a = a0 + (a1 - a0) * (i + 0.5) / n
        pos = Vector((center.x + math.sin(a) * radius, center.y - math.cos(a) * radius, z))
        p.box(tuple(pos), (size[0], depth, size[1]), mats[i % len(mats)], rot=(tilt, 0, -a))


@piece("Tocado_Penacho", "HatAttachment", "Penacho imperial: abanico de quetzal, cotinga azul y rosa, banda de oro y turquesa")
def penacho(p):
    z = HEAD_C.z + 0.42  # arriba de los ojos
    R = HEAD_R + 0.08
    c = Vector((0, 0, 0))
    # banda: base de oro con mosaico de turquesa en dos filas y orillas de oro
    p.cyl((0, 0, z), R, 0.32, "oro_osc", verts=32)
    p.torus((0, 0, z + 0.16), R + 0.02, 0.03, "oro", seg=32, mseg=5)
    p.torus((0, 0, z - 0.16), R + 0.02, 0.03, "oro", seg=32, mseg=5)
    ring_tiles(p, c, R + 0.012, z + 0.07, 30, (0.1, 0.1), ["turquesa", "turquesa_osc", "jade_claro"])
    ring_tiles(p, c, R + 0.012, z - 0.07, 30, (0.1, 0.1), ["turquesa_osc", "jade_claro", "turquesa"])
    # placas de oro que cuelgan en la frente (como en el penacho de la tradición)
    for i in range(16):  # solo a los lados y atrás, para no tapar los ojos
        a = math.radians(55 + i * (250 / 15))
        pos = Vector((math.sin(a) * (R + 0.03), -math.cos(a) * (R + 0.03), z - 0.24))
        p.box(tuple(pos), (0.07, 0.02, 0.12), "oro", rot=(0, 0, -a))
        p.sphere(tuple(pos + Vector((0, 0, -0.08))), (0.03, 0.03, 0.03), "oro", seg=6, rings=4)
    # frontal: placa de oro con disco de turquesa y centro rojo, y una "media luna" encima
    fy = -(R + 0.05)
    p.cyl((0, fy, z + 0.05), 0.2, 0.05, "oro", verts=20, rot=(math.radians(90), 0, 0))
    p.cyl((0, fy - 0.03, z + 0.05), 0.14, 0.04, "turquesa", verts=18, rot=(math.radians(90), 0, 0))
    p.cyl((0, fy - 0.05, z + 0.05), 0.06, 0.03, "rojo", verts=12, rot=(math.radians(90), 0, 0))
    p.torus((0, fy - 0.03, z + 0.05), 0.17, 0.018, "oro_osc", rot=(math.radians(90), 0, 0), seg=20, mseg=4)
    # abanico detrás de la cabeza, inclinado hacia atrás
    center = Vector((0, 0.28, z + 0.1))
    rows = [  # (largo, ancho, cantidad, bandas, vena)
        (2.35, 0.24, 25, [(0.55, "quetzal_osc"), (0.85, "quetzal"), (0.97, "quetzal_claro"), (1.0, "azul")], "quetzal_osc"),
        (1.55, 0.22, 21, [(0.6, "oro_osc"), (0.92, "oro"), (1.0, "blanco")], "cafe_osc"),
        (1.05, 0.2, 19, [(0.5, "azul_osc"), (0.9, "azul"), (1.0, "turquesa")], "azul_osc"),
        (0.65, 0.18, 17, [(0.6, "rosa_osc"), (1.0, "rosa")], None),
    ]
    rnd = random.Random(11)
    for k, (length, width, n, bands, rib) in enumerate(rows):
        for i in range(n):
            a = math.radians(-82 + 164 * i / (n - 1))
            d = Vector((math.sin(a) * 0.62, 0.42 - 0.06 * k, math.cos(a) + 0.2)).normalized()
            base = center + Vector((math.sin(a) * 0.5, -0.07 * k, math.cos(a) * 0.3 - 0.05 * k))
            side = Vector((math.cos(a), 0.0, -math.sin(a)))
            L = length * rnd.uniform(0.93, 1.04)
            bend = Vector((math.sin(a) * 0.12, 0.25, -0.1)) * L * 0.3
            feather2(p, base, d, L, width, bands, side=side, bend=bend, rib=rib)
    # botones de oro sobre las bases de la segunda fila
    for i in range(15):
        a = math.radians(-75 + i * 150 / 14)
        pos = center + Vector((math.sin(a) * 0.62, -0.12, math.cos(a) * 0.38 + 0.05))
        p.sphere(tuple(pos), (0.05, 0.03, 0.05), "oro", seg=8, rings=5)


@piece("Tocado_Diadema", "HatAttachment", "Diadema de nobles (xiuhuitzolli): mosaico de turquesa, pico al frente y cintas rojas")
def diadema(p):
    z = HEAD_C.z + 0.3
    R = HEAD_R + 0.07
    c = Vector((0, 0, 0))
    p.cyl((0, 0, z), R, 0.34, "turquesa_osc", verts=32)
    p.torus((0, 0, z + 0.17), R + 0.015, 0.028, "oro", seg=32, mseg=5)
    p.torus((0, 0, z - 0.17), R + 0.015, 0.028, "oro", seg=32, mseg=5)
    ring_tiles(p, c, R + 0.01, z + 0.075, 34, (0.085, 0.09), ["turquesa", "jade_claro", "turquesa", "turquesa_claro"])
    ring_tiles(p, c, R + 0.01, z - 0.04, 34, (0.085, 0.09), ["turquesa_claro", "turquesa", "jade_claro", "turquesa"])
    ring_tiles(p, c, R + 0.012, z - 0.125, 22, (0.05, 0.035), ["oro"], depth=0.02)
    # pico triangular al frente, de mosaico con orilla de oro
    y = -(R + 0.03)
    top = z + 0.72
    p.mesh([(-0.32, y, z - 0.15), (0.32, y, z - 0.15), (0, y - 0.06, top)], [(0, 1, 2)], "turquesa_osc", 0.06)
    for row in range(6):  # mosaico dentro del pico
        zz = z - 0.08 + row * 0.12
        half = 0.3 * (1 - (zz - (z - 0.15)) / (top - (z - 0.15))) - 0.05
        k = max(1, int(half * 2 / 0.09))
        for j in range(k):
            x = -half + (j + 0.5) * (2 * half / k)
            p.box((x, y - 0.06 - row * 0.008, zz), (0.07, 0.02, 0.08), ["turquesa", "jade_claro", "turquesa_claro"][(j + row) % 3])
    for sx in (-1, 1):  # orillas de oro del pico
        a = Vector((sx * 0.32, y - 0.05, z - 0.15))
        b = Vector((0, y - 0.1, top))
        mid = (a + b) / 2
        dv = b - a
        p.box(tuple(mid), (0.04, 0.03, dv.length), "oro", rot=(0, math.atan2(dv.x, dv.z), 0))
    p.cyl((0, y - 0.11, z + 0.22), 0.09, 0.03, "oro", verts=14, rot=(math.radians(90), 0, 0))
    p.cyl((0, y - 0.13, z + 0.22), 0.045, 0.02, "rojo", verts=10, rot=(math.radians(90), 0, 0))
    # nudo atrás con cintas rojas que terminan en cascabeles de oro
    by = R + 0.05
    p.sphere((0, by + 0.02, z), (0.13, 0.08, 0.11), "rojo", seg=10, rings=6)
    for sx in (-1, 1):
        verts = []
        for k in range(5):
            t = k / 4
            x = sx * (0.06 + 0.1 * t)
            zz = z - 0.05 - 1.0 * t
            yy = by + 0.06 + 0.12 * t
            verts += [(x - 0.06, yy, zz), (x + 0.06, yy, zz)]
        faces = [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(4)]
        p.mesh(verts, faces, "rojo", 0.02)
        p.sphere((sx * 0.16, by + 0.18, z - 1.1), (0.05, 0.05, 0.06), "oro", seg=8, rings=5)


ORE = {  # tipo: (aro, disco, centro, colgante)
    "Jade": ("oro", "jade", "jade_claro", "jade"),
    "Oro": ("oro_osc", "oro", "turquesa", "rojo"),
    "Obsidiana": ("oro", "obsidiana", "obsidiana_brillo", None),
    "Simples": ("concha_osc", "concha", "concha_osc", None),
    "Barro": ("barro_osc", "barro", "barro_osc", None),
}


def orejera(p, kind):
    ring, disc, center, pend = ORE[kind]
    rich = kind in ("Jade", "Oro")
    for sx in (-1, 1):
        c = HEAD_C + Vector((sx * (HEAD_R + 0.02), 0.04, -0.06))
        ax = (0, math.radians(90), 0)
        p.cyl(tuple(c), 0.075, 0.08, disc, verts=12, rot=ax)  # tubo que entra al lóbulo
        p.cyl(tuple(c + Vector((sx * 0.05, 0, 0))), 0.16 if rich else 0.13, 0.04, disc, verts=20, rot=ax)
        p.torus(tuple(c + Vector((sx * 0.07, 0, 0))), 0.16 if rich else 0.13, 0.022, ring, rot=ax, seg=20, mseg=4)
        p.cyl(tuple(c + Vector((sx * 0.075, 0, 0))), 0.07, 0.03, center, verts=14, rot=ax)
        if kind == "Simples":
            p.torus(tuple(c + Vector((sx * 0.08, 0, 0))), 0.1, 0.008, "concha_osc", rot=ax, seg=16, mseg=3)
        if rich:
            # cadenita con cuentas y tres gotas
            p.cyl(tuple(c + Vector((sx * 0.07, 0, -0.24))), 0.015, 0.16, "oro", verts=5)
            p.sphere(tuple(c + Vector((sx * 0.07, 0, -0.35))), (0.055, 0.055, 0.065), pend, seg=10, rings=6)
            for k in (-1, 0, 1):
                p.cyl(tuple(c + Vector((sx * 0.07, k * 0.05, -0.45 - (0.03 if k == 0 else 0)))), 0.025, 0.1, "oro",
                      verts=6, r2=0.008)


@piece("Orejeras_Jade", "FaceCenterAttachment", "Orejeras de jade con aro de oro y colgantes (Emperador, Nobles)")
def orejeras_jade(p):
    orejera(p, "Jade")


@piece("Orejeras_Oro", "FaceCenterAttachment", "Orejeras de oro con centro de turquesa (Élite, General)")
def orejeras_oro(p):
    orejera(p, "Oro")


@piece("Orejeras_Obsidiana", "FaceCenterAttachment", "Orejeras de obsidiana con aro de oro (Sumos Sacerdotes)")
def orejeras_obsidiana(p):
    orejera(p, "Obsidiana")


@piece("Orejeras_Simples", "FaceCenterAttachment", "Orejeras de concha (ciudadanos, sabios, guerreros)")
def orejeras_simples(p):
    orejera(p, "Simples")


@piece("Orejeras_Barro", "FaceCenterAttachment", "Orejeras de barro (campesinos)")
def orejeras_barro(p):
    orejera(p, "Barro")


def neck_path(theta, drop, front_y=-0.53):
    """Punto de un collar: theta 0 = al frente, +-pi = atrás. drop = cuánto baja al pecho."""
    x = math.sin(theta) * 0.72
    cf = math.cos(theta)
    if cf > 0.35:  # baja por el pecho
        f = (cf - 0.35) / 0.65
        return Vector((x * (1 - 0.35 * f), front_y, TORSO_TOP - 0.02 - drop * f ** 1.4))
    y = -0.5 * cf / 0.35 if cf > 0 else -cf * 0.42
    return Vector((x, y, TORSO_TOP + 0.04))


@piece("Collar_Jade", "NeckAttachment", "Collar imperial: dos hilos de cuentas de jade y oro con pectoral de oro y cascabeles")
def collar_jade(p):
    n = 34
    for i in range(n):  # hilo corto de oro
        th = -math.pi + 2 * math.pi * (i + 0.5) / n
        q = neck_path(th, 0.18, -0.535)
        p.sphere(tuple(q), (0.045, 0.045, 0.045), "oro", seg=8, rings=5)
    n = 40
    for i in range(n):  # hilo largo de jade con separadores de oro
        th = -math.pi + 2 * math.pi * (i + 0.5) / n
        q = neck_path(th, 0.55, -0.545)
        if i % 4 == 0:
            p.cyl(tuple(q), 0.045, 0.05, "oro", verts=8, rot=(math.radians(90), 0, 0))
        else:
            r = 0.065 if abs(th) < 1.0 else 0.055
            p.sphere(tuple(q), (r, r * 0.8, r), "jade" if i % 2 else "jade_claro", seg=10, rings=6)
    # pectoral: disco de oro con jade, y tres cascabeles
    c = Vector((0, -0.6, TORSO_TOP - 0.75))
    ax = (math.radians(90), 0, 0)
    p.cyl(tuple(c), 0.2, 0.05, "oro", verts=22, rot=ax)
    p.torus(tuple(c + Vector((0, -0.03, 0))), 0.18, 0.02, "oro_osc", rot=ax, seg=22, mseg=4)
    p.cyl(tuple(c + Vector((0, -0.04, 0))), 0.11, 0.04, "jade", verts=16, rot=ax)
    p.cyl(tuple(c + Vector((0, -0.06, 0))), 0.045, 0.03, "rojo", verts=10, rot=ax)
    for k in (-1, 0, 1):
        q = c + Vector((k * 0.11, 0, -0.27 - (0.04 if k == 0 else 0)))
        p.cyl(tuple(q + Vector((0, 0, 0.08))), 0.012, 0.1, "oro", verts=5)
        p.sphere(tuple(q), (0.055, 0.055, 0.06), "oro", seg=10, rings=6)
        p.box(tuple(q + Vector((0, -0.05, -0.02))), (0.07, 0.01, 0.012), "oro_osc")


@piece("Bolsa_Copal", "LeftGripAttachment", "Bolsa de copal del sacerdote, con flecos y asa, colgando de la mano")
def bolsa_copal(p):
    hx, hz = 1.5, 1.75
    c = Vector((hx, -0.05, hz - 0.55))
    # cuerpo de la bolsa (algodón pintado) y tapa
    p.box(tuple(c), (0.16, 0.5, 0.5), "algodon")
    p.box(tuple(c + Vector((0, 0, 0.27))), (0.18, 0.52, 0.06), "negro")
    for k in range(3):  # franjas pintadas
        p.box(tuple(c + Vector((0, 0, 0.12 - k * 0.15))), (0.17, 0.51, 0.04), ["rojo", "negro", "ocre_rojo"][k])
    for sx in (-1, 1):  # círculos (ojos estelares) a cada lado
        p.cyl(tuple(c + Vector((sx * 0.085, 0, -0.03))), 0.07, 0.01, "blanco", verts=12, rot=(0, math.radians(90), 0))
        p.cyl(tuple(c + Vector((sx * 0.09, 0, -0.03))), 0.03, 0.01, "rojo", verts=8, rot=(0, math.radians(90), 0))
    for i in range(9):  # flecos
        y = -0.22 + i * 0.055
        p.cyl(tuple(c + Vector((0, y, -0.38))), 0.018, 0.26, "negro" if i % 2 else "rojo", verts=5, r2=0.006)
    # asa de cordel hasta la mano
    p.torus(tuple(Vector((hx, -0.05, hz - 0.1))), 0.2, 0.025, "cordel", rot=(0, math.radians(90), 0), scale=(1, 0.6, 1.4),
            seg=14, mseg=4)


@piece("Tocado_Guardia", "HatAttachment", "Banda de guardia: tela roja anudada atrás, dos plumas de águila y disco de concha")
def tocado_guardia(p):
    z = HEAD_C.z + 0.25
    R = HEAD_R + 0.04
    p.cyl((0, 0, z), R, 0.22, "rojo", verts=28)
    p.torus((0, 0, z + 0.11), R + 0.005, 0.02, "blanco", seg=28, mseg=4)
    p.torus((0, 0, z - 0.11), R + 0.005, 0.02, "blanco", seg=28, mseg=4)
    ring_tiles(p, Vector((0, 0, 0)), R + 0.008, z, 16, (0.05, 0.05), ["blanco"], a0=-1.3, a1=1.3, depth=0.015)
    fy = -(R + 0.02)
    p.cyl((0, fy, z + 0.02), 0.11, 0.03, "concha", verts=16, rot=(math.radians(90), 0, 0))
    p.cyl((0, fy - 0.02, z + 0.02), 0.05, 0.02, "turquesa", verts=10, rot=(math.radians(90), 0, 0))
    # nudo y puntas atrás
    p.sphere((0, R + 0.06, z), (0.12, 0.08, 0.1), "rojo", seg=10, rings=6)
    for sx in (-1, 1):
        p.mesh([(sx * 0.03, R + 0.08, z), (sx * 0.15, R + 0.08, z), (sx * 0.22, R + 0.16, z - 0.55),
                (sx * 0.1, R + 0.16, z - 0.6)], [(0, 1, 2, 3)], "rojo", 0.02)
    # dos plumas de águila paradas atrás
    for sx in (-1, 1):
        base = Vector((sx * 0.12, R + 0.02, z + 0.08))
        d = Vector((sx * 0.25, 0.3, 1.0))
        feather2(p, base, d, 0.85, 0.2, [(0.55, "blanco"), (0.85, "cafe"), (1.0, "cafe_osc")], side=Vector((1, 0, -sx * 0.25)),
                 bend=Vector((sx * 0.05, 0.12, 0)), rib="cafe_osc")


@piece("Lanza", "RightGripAttachment", "Lanza de guardia: asta de madera, punta ancha con navajas de obsidiana y borla roja")
def lanza(p):
    x, y, hz = -1.5, -0.05, 1.75
    p.cyl((x, y, hz + 1.4), 0.06, 5.2, "madera", verts=10)
    for k in range(3):  # amarres
        p.cyl((x, y, hz + 0.25 + k * 0.12), 0.07, 0.05, "cordel", verts=10)
    top = hz + 4.0
    # hoja de madera ancha
    p.mesh([(x - 0.17, y, top), (x + 0.17, y, top), (x + 0.12, y, top + 1.0), (x, y, top + 1.25), (x - 0.12, y, top + 1.0)],
           [(0, 1, 2, 3, 4)], "madera_clara", 0.07)
    for sx in (-1, 1):  # navajas de obsidiana en las orillas
        for k in range(6):
            zz = top + 0.1 + k * 0.17
            w = 0.17 - 0.05 * (k / 5)
            p.mesh([(x + sx * w, y, zz - 0.06), (x + sx * w, y, zz + 0.08), (x + sx * (w + 0.12), y, zz + 0.04)],
                   [(0, 1, 2)], "obsidiana", 0.03)
    # borla roja bajo la hoja
    p.torus((x, y, top - 0.05), 0.08, 0.025, "oro", seg=10, mseg=4)
    for k in range(8):
        a = k / 8 * math.tau
        p.cyl((x + math.cos(a) * 0.06, y + math.sin(a) * 0.06, top - 0.3), 0.02, 0.45, "rojo", verts=5, r2=0.008)
    p.cyl((x, y, hz - 1.2), 0.07, 0.15, "madera_osc", verts=10, r2=0.03)  # regatón


@piece("Escudo_Guerrero", "BodyBackAttachment", "Chimalli: mosaico de plumas, greca escalonada, centro de oro y flecos de plumas")
def escudo(p):
    c = Vector((0.25, 0.66, TORSO_C.z - 0.1))
    ax = (math.radians(90), 0, 0)
    p.cyl(tuple(c), 0.85, 0.08, "crema", verts=32, rot=ax)
    p.torus(tuple(c + Vector((0, 0.05, 0))), 0.85, 0.05, "rojo", rot=ax, seg=32, mseg=4)
    p.torus(tuple(c + Vector((0, 0.05, 0))), 0.74, 0.025, "oro", rot=ax, seg=32, mseg=4)
    # anillo de mosaico de plumas azules y blancas
    for i in range(28):
        a = i / 28 * math.tau
        q = c + Vector((math.cos(a) * 0.62, 0.05, math.sin(a) * 0.62))
        p.box(tuple(q), (0.11, 0.02, 0.07), "azul" if i % 2 else "turquesa", rot=(0, -a, 0))
    # greca escalonada en banda horizontal
    for i in range(8):
        x = -0.42 + i * 0.12
        h = 0.08 + 0.08 * (i % 4 if i % 8 < 4 else 3 - i % 4)
        p.box(tuple(c + Vector((x, 0.055, -0.1 + h / 2))), (0.1, 0.02, h), "negro")
    p.box(tuple(c + Vector((0, 0.055, -0.13))), (1.0, 0.02, 0.05), "negro")
    # centro de oro con turquesa
    p.cyl(tuple(c + Vector((0, 0.06, 0.25))), 0.16, 0.03, "oro", verts=18, rot=ax)
    p.cyl(tuple(c + Vector((0, 0.07, 0.25))), 0.08, 0.03, "turquesa", verts=12, rot=ax)
    # flecos de plumas abajo, en dos capas
    for layer in range(2):
        n = 16 - layer * 3
        for i in range(n):
            a = math.radians(205 + i * (130 / (n - 1)))
            base = c + Vector((math.cos(a) * (0.8 - layer * 0.06), 0.03 + layer * 0.02, math.sin(a) * (0.8 - layer * 0.06)))
            feather2(p, base, Vector((math.cos(a) * 0.25, 0, -1)), 0.5 - layer * 0.1, 0.16,
                     [(0.6, "blanco"), (1.0, "rojo" if layer == 0 else "azul")], side=Vector((1, 0, 0)), rib=None, segs=1)
    # borlas con cascabeles a los lados
    for sx in (-1, 1):
        q = c + Vector((sx * 0.86, 0.04, -0.1))
        p.cyl(tuple(q + Vector((0, 0, -0.2))), 0.015, 0.4, "cordel", verts=5)
        p.sphere(tuple(q + Vector((0, 0, -0.43))), (0.05, 0.05, 0.06), "oro", seg=8, rings=5)


# ------------------------------------------------------------------ capas (tilmas) pintadas por rol
def capa_mesh(p, length, width=2.3):
    """Tilma: cae por la espalda con pliegues y pasa sobre los hombros; UV 0..1 para la textura pintada."""
    cols, rows = 16, 12
    verts, uvs = [], []
    for j in range(rows + 1):
        v = j / rows
        z = TORSO_TOP + 0.08 - v * length
        spread = 1 + 0.14 * v
        for i in range(cols + 1):
            u = i / cols
            x = (u - 0.5) * width * spread
            fold = 0.045 * math.sin(u * math.pi * 7) * (0.3 + v)
            y = 0.56 + 0.16 * (1 - (2 * u - 1) ** 2) + 0.06 * v + fold
            if j == 0:
                y -= 0.38
                z = TORSO_TOP + 0.08
            verts.append((x, y, z))
            uvs.append((u, 1 - v))
    faces = []
    for j in range(rows):
        for i in range(cols):
            a = j * (cols + 1) + i
            faces.append((a, a + 1, a + cols + 2, a + cols + 1))
    o = p.mesh(verts, faces, "pintado", 0.04)
    uvl = o.data.uv_layers.new(name="UVMap")
    for poly in o.data.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[o.data.loops[li].vertex_index]
    return o


def capa(p, length, knot, tassel, fringe):
    capa_mesh(p, length)
    # nudo en el hombro derecho (-X), al frente, con dos puntas
    k = Vector((-0.72, -0.4, TORSO_TOP - 0.02))
    p.sphere(tuple(k), (0.17, 0.12, 0.15), knot, seg=12, rings=8)
    for s in (-1, 1):
        p.mesh([tuple(k + Vector((s * 0.05, -0.05, -0.05))), tuple(k + Vector((s * 0.15, -0.05, -0.05))),
                tuple(k + Vector((s * 0.2 + 0.03, -0.09, -0.48))), tuple(k + Vector((s * 0.08, -0.09, -0.45)))],
               [(0, 1, 2, 3)], knot, 0.025)
        p.sphere(tuple(k + Vector((s * 0.15, -0.09, -0.53))), (0.045, 0.045, 0.05), tassel, seg=8, rings=5)
    if fringe:  # flecos en la orilla de abajo
        n = 22
        for i in range(n):
            u = (i + 0.5) / n
            spread = 1.14
            x = (u - 0.5) * 2.3 * spread
            fold = 0.045 * math.sin(u * math.pi * 7) * 1.3
            y = 0.56 + 0.16 * (1 - (2 * u - 1) ** 2) + 0.06 + fold
            p.cyl((x, y, TORSO_TOP + 0.08 - length - 0.1), 0.022, 0.2, fringe, verts=5, r2=0.008)


def paint_capa(style):
    """Devuelve una función que pinta la tilma (arreglo H x W x 3, 0..1, fila 0 = arriba = hombros)."""
    def hexc(h):
        return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]

    def painter(H, W):
        from PIL import Image, ImageDraw
        im = Image.new("RGB", (W, H), tuple(int(c * 255) for c in hexc(style["base"])))
        dr = ImageDraw.Draw(im)
        col = lambda h: tuple(int(c * 255) for c in hexc(h))
        pat = style.get("pattern")
        if pat == "red":  # red/diamantes (tilma de turquesa del Emperador)
            step = 22
            for k in range(-H, W + H, step):
                dr.line([(k, 0), (k + H, H)], fill=col(style["accent"]), width=2)
                dr.line([(k, 0), (k - H, H)], fill=col(style["accent"]), width=2)
            for yy in range(step // 2, H, step):
                for xx in range((yy // step % 2) * step // 2, W, step):
                    dr.ellipse([xx - 3, yy - 3, xx + 3, yy + 3], fill=col(style["dot"]))
        elif pat == "flores":
            for yy in range(20, H - 40, 34):
                for xx in range(18 + (yy // 34 % 2) * 17, W, 34):
                    for a in range(4):
                        ang = a * math.pi / 2
                        cx, cy = xx + math.cos(ang) * 5, yy + math.sin(ang) * 5
                        dr.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=col(style["accent"]))
                    dr.ellipse([xx - 3, yy - 3, xx + 3, yy + 3], fill=col(style["dot"]))
        # orilla ancha abajo con greca, y orillas a los lados
        bh = style.get("border_h", 34)
        dr.rectangle([0, H - bh, W, H], fill=col(style["border"]))
        if style.get("greca"):
            g = col(style["greca"])
            for xx in range(0, W, 24):
                y0 = H - bh + 6
                dr.line([(xx, y0 + 18), (xx, y0), (xx + 16, y0), (xx + 16, y0 + 12), (xx + 8, y0 + 12), (xx + 8, y0 + 6)],
                        fill=g, width=3)
        dr.rectangle([0, H - bh - 5, W, H - bh - 2], fill=col(style.get("line", style["border"])))
        sw = style.get("side_w", 10)
        dr.rectangle([0, 0, sw, H], fill=col(style["border"]))
        dr.rectangle([W - sw, 0, W, H], fill=col(style["border"]))
        if style.get("emblem"):  # disco en medio de la espalda
            cx, cy = W // 2, int(H * 0.42)
            dr.ellipse([cx - 30, cy - 30, cx + 30, cy + 30], fill=col(style["border"]), outline=col(style["dot"]), width=4)
            dr.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=col(style["accent"]))
        import numpy as np
        return np.asarray(im, dtype=np.float32) / 255.0
    return painter


CAPAS = {
    # nombre: (largo, estilo, nudo, borla, flecos, descripción)
    "Capa_Emperador": (2.5, {"base": "#1f8f96", "accent": "#0d5d66", "dot": "#e3b341", "border": "#c9922a",
                             "greca": "#7a1f17", "line": "#7a1f17", "pattern": "red", "emblem": True, "border_h": 40},
                       "oro", "jade", "rojo", "Tilma imperial turquesa con red, disco de oro y orilla de greca"),
    "Capa_Noble": (2.3, {"base": "#a8322a", "accent": "#d9a441", "dot": "#f1e6c8", "border": "#f1e6c8",
                         "greca": "#1d1b1c", "line": "#d9a441", "pattern": "flores", "border_h": 36},
                   "rojo", "oro", "blanco", "Tilma de noble roja con flores de oro y orilla blanca con greca negra"),
    "Capa_Corta_Blanca": (1.35, {"base": "#efe8d8", "border": "#c84a32", "line": "#c84a32", "border_h": 18,
                                 "side_w": 6}, "blanco", "rojo", None, "Tilma corta de algodón con orilla roja (Ciudadanos)"),
    "Capa_Sabio": (2.3, {"base": "#efe8d8", "accent": "#2c2a29", "dot": "#c84a32", "border": "#2c2a29",
                         "greca": "#efe8d8", "pattern": "flores", "border_h": 30}, "blanco", "negro", "negro",
                   "Tilma de sabio blanca con flores negras y orilla negra"),
    "Capa_Elite": (2.0, {"base": "#e6ad4c", "accent": "#6b2d7a", "dot": "#f1e6c8", "border": "#6b2d7a",
                         "greca": "#e6ad4c", "line": "#a8322a", "pattern": "flores", "border_h": 30}, "purpura", "oro", "purpura",
                   "Tilma de élite azafrán con flores púrpura"),
}


def _capa_piece(name, length, style, knot, tassel, fringe, desc):
    @piece(name, "BodyBackAttachment", desc)
    def _f(p):
        capa(p, length, knot, tassel, fringe)
        p.painter = paint_capa(style)
    return _f


for _n, (_l, _s, _k, _t, _fr, _d) in CAPAS.items():
    _capa_piece(_n, _l, _s, _k, _t, _fr, _d)


# ------------------------------------------------------------------ unir, texturizar y exportar
TEX = 256  # textura por pieza: arriba la parte pintada (224 px), abajo la paleta (32 px)
PAINT_H = 224


def make_texture(obj, name, painter):
    """Una sola textura por pieza: colores lisos en casillas de 8 px y, si hay, la parte pintada (capas)."""
    import numpy as np
    mats = [s.material for s in obj.material_slots]
    im = np.zeros((TEX, TEX, 3), dtype=np.float32)  # fila 0 = arriba
    if painter:
        im[:PAINT_H] = painter(PAINT_H, TEX)
    else:
        im[:PAINT_H] = PAL["crema"]
    cells = {}
    k = 0
    for m in mats:
        if m.name in cells or m.name == "pintado":
            continue
        cx, cy = k % 32, k // 32
        im[PAINT_H + cy * 8:PAINT_H + cy * 8 + 8, cx * 8:cx * 8 + 8] = PAL[m.name]
        cells[m.name] = ((cx * 8 + 4) / TEX, 1 - (PAINT_H + cy * 8 + 4) / TEX)
        k += 1
    uvl = obj.data.uv_layers.get("UVMap") or obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        mname = mats[poly.material_index].name
        for li in poly.loop_indices:
            if mname == "pintado":
                u, v = uvl.data[li].uv
                uvl.data[li].uv = (u, (TEX - PAINT_H) / TEX + v * PAINT_H / TEX)
            else:
                uvl.data[li].uv = cells[mname]
    img = bpy.data.images.new(f"{name}_tex", TEX, TEX, alpha=False)
    rgba = np.concatenate([im[::-1], np.ones((TEX, TEX, 1), dtype=np.float32)], 2)
    img.pixels = rgba.ravel()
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
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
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
        o = join(p.objs, name)
        img = make_texture(o, name, p.painter)
        final_material(o, img, name)
        center = o.matrix_world.translation.copy()
        ap = ATTACH[attach]
        info[name] = {
            "attachment": attach,
            "desc": desc,
            "tris": tris(o),
            # posición del punto de unión respecto al centro de la malla, en studs (ejes de Blender)
            "offset_blender": [round(v, 4) for v in (ap - center)],
            # lo mismo en ejes de Roblox, ya girada 180° para que el frente quede hacia -Z (frente del personaje)
            "offset_roblox": [round(v, 4) for v in (-(ap - center).x, (ap - center).z, (ap - center).y)],
            "size": [round(v, 3) for v in o.dimensions],
        }
        built[name] = o
        print(f"{name}: {info[name]['tris']} triángulos, {info[name]['size']}")
    return built, info


def export_glb(built):
    """Un .glb por pieza: centrada en su origen, girada 180° (frente a +Y de Blender = -Z de Roblox)
    y en metros con 1 stud = 0.28 m. Studio la importa como MeshPart con su textura."""
    gdir = os.path.join(OUT, "glb")
    os.makedirs(gdir, exist_ok=True)
    for name, o in built.items():
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        o.location = (0, 0, 0)
        o.rotation_euler = (0, 0, math.pi)
        o.scale = (0.28, 0.28, 0.28)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(gdir, name + ".glb"), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True)
        print("glb", name)


if __name__ == "__main__":
    built, info = build_all()
    with open(os.path.join(OUT, "accesorios.json"), "w") as f:
        json.dump(info, f, indent=1, ensure_ascii=False)
    for img in bpy.data.images:  # las paletas son imágenes generadas: guardarlas dentro del .blend
        img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "accesorios.blend"))
    if "glb" in sys.argv[2:]:
        export_glb(built)
