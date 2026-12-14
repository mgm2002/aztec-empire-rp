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
import zlib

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
    "maiz": (0.93, 0.72, 0.2), "hoja_maiz": (0.78, 0.72, 0.46), "carrizo": (0.72, 0.58, 0.32),
    "carrizo_osc": (0.5, 0.38, 0.18), "brasa": (0.95, 0.35, 0.06), "copal": (0.92, 0.88, 0.7), "manta": (0.85, 0.74, 0.55),
    "pintado": (1.0, 1.0, 1.0), "jaguar_osc": (0.6, 0.33, 0.06), "cordel_osc": (0.55, 0.42, 0.22),
}


def spec_color(name):
    """Color principal de un material (de la paleta o de una especificación de textura)."""
    if name in PAL:
        return PAL[name]
    kind, rest = name.split(":", 1)
    first = rest.split("|")[0].split(",")[0].split("~")[-1]
    return PAL.get(first, (0.5, 0.5, 0.5))


def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    c = spec_color(name)
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.75
    m.diffuse_color = (*c, 1)
    return m


# ------------------------------------------------------------------ primitivas (resolución baja: el detalle va en la textura)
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

    def sphere(self, loc, scale, material, seg=8, rings=5, rot=(0, 0, 0)):
        big = max(scale) > 0.2
        seg, rings = (min(seg, 10), min(rings, 6)) if big else (min(seg, 6), min(rings, 4))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc, rotation=rot)
        o = bpy.context.active_object
        o.scale = scale
        return self.add(o, material)

    def cyl(self, loc, r, depth, material, verts=8, rot=(0, 0, 0), scale=None, r2=None):
        verts = min(verts, 16 if r > 0.3 else 10)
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

    def torus(self, loc, R, r, material, rot=(0, 0, 0), scale=None, seg=16, mseg=4):
        seg, mseg = min(seg, 20 if R > 0.3 else 12), min(mseg, 4)
        bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=seg, minor_segments=mseg,
                                         location=loc, rotation=rot)
        o = bpy.context.active_object
        if scale:
            o.scale = scale
        return self.add(o, material)

    def mesh(self, verts, faces, material, thickness=0.0, uvs=None):
        """uvs: un (u, v) por vértice; si no se da, proyección plana sobre los dos ejes más largos."""
        me = bpy.data.meshes.new("m")
        me.from_pydata(verts, [], faces)
        o = bpy.data.objects.new("o", me)
        bpy.context.collection.objects.link(o)
        uvl = me.uv_layers.new(name="UVMap")
        if uvs is None:
            vs = [Vector(v) for v in verts]
            lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
            hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
            ext = hi - lo
            axes = sorted(range(3), key=lambda i: -ext[i])[:2]
            uvs = [tuple((v[a] - lo[a]) / (ext[a] or 1) for a in axes) for v in vs]
        for poly in me.polygons:
            for li in poly.loop_indices:
                uvl.data[li].uv = uvs[me.loops[li].vertex_index]
        if thickness:
            mod = o.modifiers.new("s", "SOLIDIFY")
            mod.thickness = thickness
            mod.offset = 0
        return self.add(o, material)


def shell(piece, material, front_cut, side_cut, back_cut, r=HEAD_R + 0.05, sz=1.0, thick=0.06, seg=20, rings=12, center=None):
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


def feather2(p, base, d, length, width, bands, side=None, bend=None, rib="negro", segs=3, thick=0.02):
    """Pluma ligera: una sola tira de 3 tramos; los colores, las barbas y la vena van pintados en la textura.
    bands = [(t_fin, color), ...] a lo largo de la pluma. bend = vector hacia donde se dobla la punta."""
    d = Vector(d).normalized()
    s = Vector(side).normalized() if side is not None else d.cross(Vector((0, 1, 0)))
    if s.length < 0.1:
        s = Vector((1, 0, 0))
    s.normalize()
    bend = Vector(bend) if bend is not None else Vector((0, 0, 0))
    b = Vector(base)
    n = 3
    verts, uvs, faces = [], [], []
    for k in range(n + 1):
        t = k / n
        c = b + d * length * t + bend * (t * t)
        w = width * 0.5 * (0.35 + 0.65 * math.sin(math.pi * min(1.0, t * 0.6 + 0.12)) ** 0.6) * (1 - 0.75 * t ** 4)
        verts += [tuple(c + s * w), tuple(c - s * w)]
        uvs += [(0.0, t), (1.0, t)]
    for k in range(n):
        a = 2 * k
        faces.append((a, a + 1, a + 3, a + 2))
    spec = "pl:" + "|".join(f"{t:.2f}~{m}" for t, m in bands) + ("|rib~" + rib if rib else "")
    p.mesh(verts, faces, spec, thick, uvs=uvs)


def band(p, z, R, h, material, n=24, a0=-math.pi, a1=math.pi, center=(0, 0)):
    """Banda cilíndrica (para mosaicos pintados): u alrededor, v de abajo arriba."""
    verts, uvs, faces = [], [], []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        x, y = center[0] + math.sin(a) * R, center[1] - math.cos(a) * R
        verts += [(x, y, z - h / 2), (x, y, z + h / 2)]
        uvs += [(i / n, 0.0), (i / n, 1.0)]
    for i in range(n):
        a = 2 * i
        faces.append((a, a + 2, a + 3, a + 1))
    return p.mesh(verts, faces, material, 0.02, uvs=uvs)


def ring_tiles(p, center, radius, z, n, size, mats, a0=-math.pi, a1=math.pi, depth=0.03, tilt=0.0):
    """Mosaico: antes eran piezas sueltas; ahora es una banda con el mosaico pintado (mucho más ligera)."""
    band(p, z, radius + depth * 0.5, size[1] * 1.15, f"mo:{n}|" + ",".join(mats), a0=a0, a1=a1,
         center=(center.x, center.y))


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
        (2.35, 0.26, 21, [(0.55, "quetzal_osc"), (0.85, "quetzal"), (0.97, "quetzal_claro"), (1.0, "azul")], "quetzal_osc"),
        (1.55, 0.24, 17, [(0.6, "oro_osc"), (0.92, "oro"), (1.0, "blanco")], "cafe_osc"),
        (1.05, 0.22, 15, [(0.5, "azul_osc"), (0.9, "azul"), (1.0, "turquesa")], "azul_osc"),
        (0.65, 0.2, 13, [(0.6, "rosa_osc"), (1.0, "rosa")], None),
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
    for i in range(9):
        a = math.radians(-75 + i * 150 / 8)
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
    p.mesh([(-0.27, y - 0.065, z - 0.1), (0.27, y - 0.065, z - 0.1), (0, y - 0.1, top - 0.1)], [(0, 1, 2)],
           "mo:7|turquesa,jade_claro,turquesa_claro", 0.01, uvs=[(0, 0), (1, 0), (0.5, 1)])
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
    n = 22
    for i in range(n):  # hilo corto de oro
        th = -math.pi + 2 * math.pi * (i + 0.5) / n
        q = neck_path(th, 0.18, -0.535)
        p.sphere(tuple(q), (0.045, 0.045, 0.045), "oro", seg=8, rings=5)
    n = 28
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


@piece("Tocado_Guerrero", "HatAttachment", "Diadema austera de guerrero: banda de algodón con cordel, nudo atrás y una sola pluma de águila")
def tocado_guerrero(p):
    z = HEAD_C.z + 0.25
    R = HEAD_R + 0.035
    p.cyl((0, 0, z), R, 0.18, "manta", verts=24)
    p.torus((0, 0, z - 0.02), R + 0.012, 0.018, "cordel", seg=24, mseg=4)
    # nudo atrás con dos puntas cortas
    p.sphere((0, R + 0.05, z), (0.1, 0.07, 0.09), "manta", seg=8, rings=5)
    for sx in (-1, 1):
        p.mesh([(sx * 0.03, R + 0.07, z), (sx * 0.12, R + 0.07, z), (sx * 0.16, R + 0.12, z - 0.38),
                (sx * 0.07, R + 0.12, z - 0.42)], [(0, 1, 2, 3)], "manta", 0.02)
    # una sola pluma de águila parada atrás, un poco inclinada
    base = Vector((0.05, R + 0.03, z + 0.06))
    d = Vector((0.12, 0.28, 1.0))
    feather2(p, base, d, 0.95, 0.21, [(0.55, "blanco"), (0.85, "cafe"), (1.0, "cafe_osc")], side=Vector((1, 0, -0.12)),
             bend=Vector((0.03, 0.12, 0)), rib="cafe_osc")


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


def chain(p, pts, radii, material, squash=(1.0, 1.0, 1.0), seg=12, rings=8):
    for q, r in zip(pts, radii):
        p.sphere(tuple(q), (r * squash[0], r * squash[1], r * squash[2]), material, seg=seg, rings=rings)


def on_sphere(center, r, az, el):
    """Punto sobre la esfera: az 0 = frente (-Y), crece hacia +X; el = elevación en radianes."""
    return center + Vector((math.sin(az) * math.cos(el) * r, -math.cos(az) * math.cos(el) * r, math.sin(el) * r))


def helmet_base(p, main, cut_front):
    shell(p, main, cut_front, -0.35, -0.55, r=HEAD_R + 0.12, thick=0.08)


@piece("Casco_Aguila", "HatAttachment", "Casco de guerrero águila: plumas en escamas, pico ganchudo, ojos y cresta; la cara sale por el pico")
def casco_aguila(p):
    zc = HEAD_C.z
    R = HEAD_R + 0.12
    helmet_base(p, "sc:cafe_osc,cafe,blanco", 0.3)
    # borde liso alrededor de la cara
    for i in range(17):
        a = math.radians(-80 + i * 10)
        q = on_sphere(HEAD_C, R + 0.01, a, 0.3)
        p.box(tuple(q), (0.13, 0.06, 0.1), "cafe_osc", rot=(0, 0, -a))
    # pico de arriba: curvo y ganchudo, sobre la frente
    pts, radii = [], []
    for i in range(9):
        t = i / 8
        pts.append(Vector((0, -0.66 - 0.5 * t, zc + 0.64 + 0.06 * t - 0.42 * t ** 2.6)))
        radii.append(0.3 * (1 - t) ** 0.8 + 0.045)
    chain(p, pts[:-2], radii[:-2], "pico", squash=(0.95, 1.05, 0.6))
    chain(p, pts[-2:], radii[-2:], "oro_osc", squash=(0.9, 1.0, 0.8))
    p.sphere(tuple(Vector((0, -0.78, zc + 0.8))), (0.24, 0.16, 0.1), "oro", seg=12, rings=6)  # cera
    for sx in (-1, 1):
        p.sphere(tuple(Vector((sx * 0.08, -0.92, zc + 0.8))), (0.035, 0.03, 0.025), "negro", seg=6, rings=4)  # narinas
    # pico de abajo, bajo la barbilla
    pts = [Vector((0, -0.58 - 0.38 * t, zc - 0.62 + 0.1 * t)) for t in (0, 0.25, 0.5, 0.75, 1.0)]
    chain(p, pts, [0.25, 0.21, 0.17, 0.12, 0.07], "pico", squash=(1.0, 1.0, 0.42))
    # ojos con ceja
    for sx in (-1, 1):
        e = Vector((sx * 0.42, -0.58, zc + 0.6))
        p.sphere(tuple(e), (0.13, 0.07, 0.11), "blanco", seg=12, rings=6)
        p.sphere(tuple(e + Vector((sx * 0.01, -0.05, 0))), (0.08, 0.04, 0.08), "oro", seg=10, rings=6)
        p.sphere(tuple(e + Vector((sx * 0.01, -0.08, 0))), (0.04, 0.03, 0.045), "negro", seg=8, rings=5)
        p.box(tuple(e + Vector((0, -0.04, 0.13))), (0.28, 0.1, 0.06), "cafe_osc", rot=(0, sx * math.radians(-14), 0))
    # cresta de plumas largas hacia atrás
    for i in range(7):
        a = math.radians(-36 + i * 12)
        base = Vector((math.sin(a) * 0.25, 0.15, zc + R + 0.02))
        d = Vector((math.sin(a) * 0.5, 0.75, 0.75))
        feather2(p, base, d, 0.95 - abs(i - 3) * 0.08, 0.2, [(0.55, "blanco"), (0.85, "cafe"), (1.0, "negro")],
                 side=Vector((math.cos(a), 0, -math.sin(a))), bend=Vector((0, 0.15, -0.12)), rib="cafe_osc")


@piece("Casco_Jaguar", "HatAttachment", "Casco de guerrero jaguar: rosetas, orejas, bigotes, colmillos; la cara sale por las fauces")
def casco_jaguar(p):
    zc = HEAD_C.z
    R = HEAD_R + 0.12
    helmet_base(p, "pj:jaguar", 0.28)
    # orejas con interior rosado
    for sx in (-1, 1):
        e = on_sphere(HEAD_C, R, sx * 0.55, 1.05)
        p.sphere(tuple(e), (0.19, 0.09, 0.2), "jaguar", seg=12, rings=6, rot=(0, 0, sx * 0.4))
        p.sphere(tuple(e + Vector((0, -0.05, -0.01))), (0.12, 0.04, 0.13), "lengua", seg=10, rings=5, rot=(0, 0, sx * 0.4))
        p.sphere(tuple(e + Vector((0, 0.06, 0.02))), (0.12, 0.03, 0.12), "negro", seg=8, rings=5, rot=(0, 0, sx * 0.4))
    # hocico de arriba sobre la frente
    m = Vector((0, -0.86, zc + 0.48))
    p.sphere(tuple(m), (0.46, 0.34, 0.22), "jaguar", seg=16, rings=8)
    for sx in (-1, 1):
        p.sphere(tuple(m + Vector((sx * 0.15, -0.22, -0.06))), (0.15, 0.1, 0.1), "crema", seg=10, rings=6)  # cojinetes
        for k in range(3):  # bigotes
            p.cyl(tuple(m + Vector((sx * 0.42, -0.2, -0.02 - k * 0.05))), 0.008, 0.45, "negro", verts=4,
                  rot=(0, math.radians(90), sx * math.radians(12 - k * 8)))
        for k in range(3):  # puntos de los bigotes
            p.sphere(tuple(m + Vector((sx * (0.1 + k * 0.06), -0.3, -0.02))), (0.015, 0.01, 0.015), "negro", seg=4, rings=3)
    p.mesh([(-0.11, -1.22, zc + 0.55), (0.11, -1.22, zc + 0.55), (0, -1.2, zc + 0.43)], [(0, 1, 2)], "negro", 0.06)  # nariz
    for sx in (-1, 1):  # ojos con pupila rasgada y ceja oscura
        e = Vector((sx * 0.3, -0.72, zc + 0.68))
        p.sphere(tuple(e), (0.11, 0.05, 0.075), "oro", seg=10, rings=6)
        p.box(tuple(e + Vector((0, -0.045, 0))), (0.025, 0.02, 0.1), "negro")
        p.box(tuple(e + Vector((0, -0.01, 0.09))), (0.24, 0.06, 0.04), "jaguar_mancha", rot=(0, sx * math.radians(-16), 0))
    # dientes de arriba: fila pequeña y dos colmillos
    for i in range(6):
        x = -0.25 + i * 0.1
        p.cyl((x, -0.98, zc + 0.24), 0.03, 0.08, "colmillo", verts=5, r2=0.0, rot=(math.radians(180), 0, 0))
    for sx in (-1, 1):
        p.cyl((sx * 0.3, -0.95, zc + 0.16), 0.05, 0.25, "colmillo", verts=6, r2=0.0, rot=(math.radians(180), 0, 0))
    # quijada de abajo con lengua, dientes y colmillos
    j = Vector((0, -0.74, zc - 0.62))
    p.sphere(tuple(j), (0.42, 0.27, 0.12), "jaguar", seg=14, rings=6)
    p.sphere(tuple(j + Vector((0, -0.04, 0.06))), (0.3, 0.17, 0.05), "lengua", seg=12, rings=5)
    for i in range(5):
        p.cyl((-0.2 + i * 0.1, -0.92, zc - 0.5), 0.026, 0.07, "colmillo", verts=5, r2=0.0)
    for sx in (-1, 1):
        p.cyl((sx * 0.3, -0.9, zc - 0.44), 0.045, 0.2, "colmillo", verts=6, r2=0.0)
    # pelo claro que enmarca la cara
    for i in range(15):
        a = math.radians(-75 + i * (150 / 14))
        q = on_sphere(HEAD_C, R + 0.02, a, 0.3)
        p.box(tuple(q), (0.09, 0.05, 0.16), "crema", rot=(0, 0, -a))


@piece("Bandera_General", "BodyBackAttachment", "Estandarte del General: disco de oro con rayos, corona de plumas y banderín con greca")
def bandera(p):
    y = 0.62
    p.cyl((0, y, TORSO_C.z + 1.4), 0.065, 3.6, "madera", verts=10)
    for k in range(3):
        p.torus((0, y, TORSO_C.z - 0.2 + k * 0.4), 0.1, 0.03, "cordel", seg=12, mseg=4)
    top = Vector((0, y + 0.02, TORSO_C.z + 3.1))
    ax = (math.radians(90), 0, 0)
    # corona de plumas en dos capas (largas de quetzal atrás, cortas rojas adelante)
    for layer, (n, L, w, bands) in enumerate([(24, 1.05, 0.26, [(0.6, "quetzal_osc"), (0.92, "quetzal"), (1.0, "quetzal_claro")]),
                                              (20, 0.7, 0.22, [(0.65, "rojo"), (1.0, "oro")])]):
        for i in range(n):
            a = (i + 0.5 * layer) / n * math.tau
            d = Vector((math.sin(a), 0.04, math.cos(a)))
            feather2(p, top + d * 0.5 + Vector((0, 0.04 - layer * 0.04, 0)), d, L, w, bands,
                     side=Vector((math.cos(a), 0, -math.sin(a))), rib="quetzal_osc" if layer == 0 else None)
    # disco de oro: rayos, anillos, centro de turquesa
    p.cyl(tuple(top + Vector((0, -0.06, 0))), 0.58, 0.08, "oro", verts=28, rot=ax)
    p.torus(tuple(top + Vector((0, -0.1, 0))), 0.55, 0.025, "oro_osc", rot=ax, seg=28, mseg=4)
    for i in range(16):
        a = i / 16 * math.tau
        p.mesh([tuple(top + Vector((math.sin(a) * 0.28 - math.cos(a) * 0.06, -0.11, math.cos(a) * 0.28 + math.sin(a) * 0.06))),
                tuple(top + Vector((math.sin(a) * 0.28 + math.cos(a) * 0.06, -0.11, math.cos(a) * 0.28 - math.sin(a) * 0.06))),
                tuple(top + Vector((math.sin(a) * 0.5, -0.11, math.cos(a) * 0.5)))], [(0, 1, 2)], "rojo", 0.015)
    p.cyl(tuple(top + Vector((0, -0.12, 0))), 0.27, 0.04, "rojo", verts=20, rot=ax)
    p.cyl(tuple(top + Vector((0, -0.14, 0))), 0.18, 0.04, "turquesa", verts=18, rot=ax)
    p.cyl(tuple(top + Vector((0, -0.16, 0))), 0.07, 0.03, "oro", verts=10, rot=ax)
    p.sphere(tuple(top + Vector((0, 0, 1.05))), (0.08, 0.08, 0.12), "oro", seg=10, rings=6)
    # banderín con greca de mosaico y flecos
    bz = top.z - 0.65
    p.mesh([(-0.4, y + 0.06, bz), (0.4, y + 0.06, bz), (0.4, y + 0.06, bz - 0.8), (-0.4, y + 0.06, bz - 0.8)],
           [(0, 1, 2, 3)], "rojo", 0.03)
    for i in range(6):
        for j in range(2):
            p.box((-0.3 + i * 0.12, y + 0.03, bz - 0.22 - j * 0.3 - (0.1 if (i + j) % 2 else 0)), (0.08, 0.02, 0.08),
                  "oro" if (i + j) % 2 else "blanco")
    for i in range(9):
        p.cyl((-0.36 + i * 0.09, y + 0.06, bz - 0.92), 0.02, 0.22, "oro", verts=5, r2=0.006)


@piece("Tocado_Quetzal", "HatAttachment", "Tocado del General: manojo de plumas de quetzal en porta-plumas de oro con amarres rojos")
def tocado_quetzal(p):
    z = HEAD_C.z + 0.55
    base = Vector((0, 0.18, z))
    p.cyl(tuple(base), 0.13, 0.32, "oro", verts=14, rot=(math.radians(-20), 0, 0))
    for k in range(3):
        p.torus(tuple(base + Vector((0, 0.03 * k, -0.1 + k * 0.1))), 0.14, 0.025, "rojo", seg=14, mseg=4,
                rot=(math.radians(-20), 0, 0))
    for sx in (-1, 1):  # cuentas de jade colgando
        for k in range(3):
            p.sphere(tuple(base + Vector((sx * 0.15, 0.05, -0.16 - k * 0.08))), (0.04, 0.04, 0.04), "jade", seg=8, rings=5)
    rnd = random.Random(5)
    for i in range(11):
        a = math.radians(-50 + i * 10)
        d = Vector((math.sin(a) * 0.55, 0.55, 1.0))
        L = rnd.uniform(1.5, 2.1) * (1 - abs(i - 5) * 0.04)
        feather2(p, base + Vector((math.sin(a) * 0.06, 0, 0.12)), d, L, 0.22,
                 [(0.5, "quetzal_osc"), (0.88, "quetzal"), (0.97, "quetzal_claro"), (1.0, "azul")],
                 side=Vector((math.cos(a), 0, -math.sin(a))), bend=Vector((0, 0.35, -0.35)), rib="quetzal_osc", segs=3)
    for i in range(7):  # plumas rojas cortas al frente del manojo
        a = math.radians(-45 + i * 15)
        feather2(p, base + Vector((math.sin(a) * 0.08, -0.05, 0.12)), Vector((math.sin(a) * 0.6, 0.2, 1)), 0.55, 0.18,
                 [(0.7, "rojo"), (1.0, "oro")], side=Vector((math.cos(a), 0, -math.sin(a))), rib=None)


@piece("Escudo_General", "LeftGripAttachment", "Escudo del General en la mano: mosaico de plumas azules, greca de oro y flecos de quetzal")
def escudo_general(p):
    c = Vector((1.78, -0.05, 2.05))
    ax = (0, math.radians(90), 0)  # mira hacia afuera (+X)
    p.cyl(tuple(c), 0.95, 0.08, "azul", verts=32, rot=ax)
    p.torus(tuple(c + Vector((0.05, 0, 0))), 0.95, 0.05, "oro", rot=ax, seg=32, mseg=4)
    p.torus(tuple(c + Vector((0.05, 0, 0))), 0.8, 0.025, "oro_osc", rot=ax, seg=32, mseg=4)
    for i in range(30):  # mosaico de plumas en el anillo
        a = i / 30 * math.tau
        q = c + Vector((0.05, math.cos(a) * 0.68, math.sin(a) * 0.68))
        p.box(tuple(q), (0.02, 0.12, 0.08), "turquesa" if i % 2 else "azul_osc", rot=(a, 0, 0))
    # espiral escalonada de oro (xicalcoliuhqui) al centro
    pts = [(0, 0), (0.12, 0), (0.12, 0.12), (-0.12, 0.12), (-0.12, -0.12), (0.24, -0.12), (0.24, 0.24), (-0.24, 0.24),
           (-0.24, -0.24), (0.36, -0.24)]
    for (y1, z1), (y2, z2) in zip(pts, pts[1:]):
        mid = c + Vector((0.07, (y1 + y2) / 2, (z1 + z2) / 2))
        p.box(tuple(mid), (0.02, abs(y2 - y1) + 0.05, abs(z2 - z1) + 0.05), "oro")
    # flecos de quetzal abajo y borlas
    for i in range(14):
        a = math.radians(210 + i * (120 / 13))
        base = c + Vector((0.03, math.cos(a) * 0.9, math.sin(a) * 0.9))
        feather2(p, base, Vector((0, math.cos(a) * 0.2, -1)), 0.6, 0.18,
                 [(0.6, "quetzal"), (0.9, "quetzal_claro"), (1.0, "oro")], side=Vector((0, 1, 0)), rib=None)
    for s in (-1, 1):
        q = c + Vector((0.03, s * 0.95, -0.1))
        p.cyl(tuple(q + Vector((0, 0, -0.2))), 0.015, 0.4, "rojo", verts=5)
        p.sphere(tuple(q + Vector((0, 0, -0.43))), (0.05, 0.05, 0.06), "oro", seg=8, rings=5)
    p.box(tuple(c + Vector((-0.1, 0, -0.1))), (0.12, 0.5, 0.08), "cordel")  # asa


@piece("Macuahuitl", "BodyBackAttachment", "Macuahuitl a la espalda en diagonal (mango sobre el hombro derecho): navajas de obsidiana, cordel y borla")
def macuahuitl(p):
    x, y, hz = 0.0, 0.0, 0.0
    # mango con cordel
    p.cyl((x, y, hz + 0.1), 0.075, 0.7, "madera_osc", verts=10)
    for k in range(6):
        p.torus((x, y, hz - 0.15 + k * 0.1), 0.08, 0.018, "cordel", seg=10, mseg=3)
    p.sphere((x, y, hz - 0.3), (0.1, 0.1, 0.08), "madera_osc", seg=10, rings=6)  # pomo
    # hoja de madera
    bz = hz + 0.45
    L = 2.4
    p.mesh([(x - 0.14, y, bz), (x + 0.14, y, bz), (x + 0.19, y, bz + L * 0.8), (x + 0.12, y, bz + L), (x - 0.12, y, bz + L),
            (x - 0.19, y, bz + L * 0.8)], [(0, 1, 2, 3, 4, 5)], "madera", 0.09)
    p.box((x, y - 0.05, bz + L * 0.5), (0.06, 0.01, L * 0.85), "rojo")  # franja pintada
    for sx in (-1, 1):  # navajas de obsidiana a los dos lados
        for k in range(10):
            t = (k + 0.5) / 10
            zz = bz + 0.1 + t * (L - 0.25)
            w = 0.14 + 0.05 * min(1, t / 0.8)
            p.mesh([(x + sx * w, y, zz - 0.08), (x + sx * w, y, zz + 0.08), (x + sx * (w + 0.13), y, zz + 0.02)],
                   [(0, 1, 2)], "obsidiana" if k % 2 else "obsidiana_brillo", 0.035)
    # borla al pie de la hoja
    p.torus((x, y, bz - 0.02), 0.09, 0.025, "oro", seg=10, mseg=4)
    for k in range(6):
        a = k / 6 * math.tau
        p.cyl((x + math.cos(a) * 0.08, y + math.sin(a) * 0.08, bz - 0.2), 0.018, 0.35, "rojo", verts=5, r2=0.006)
    # se gira entera: hoja hacia abajo a la izquierda, mango arriba sobre el hombro derecho (-X)
    pivot = Vector((0, 0, 1.6))
    M = Matrix.Translation(Vector((0.15, 0.58, TORSO_C.z - 0.1))) @ Matrix.Rotation(math.radians(150), 4, "Y") @ \
        Matrix.Translation(-pivot)
    for o in p.objs:
        o.matrix_world = M @ o.matrix_world


@piece("Codice", "LeftGripAttachment", "Códice doblado en biombo, con tapas de madera pintada, en la mano del sabio")
def codice(p):
    c = Vector((1.62, -0.15, 2.05))
    for k in range(6):  # hojas dobladas (se ven las orillas)
        p.box(tuple(c + Vector((0, 0, -0.17 + k * 0.06))), (0.42 - (k % 2) * 0.02, 0.55, 0.05), "crema" if k % 2 else "algodon")
    for zz in (-0.22, 0.2):  # tapas
        p.box(tuple(c + Vector((0, 0, zz))), (0.46, 0.6, 0.05), "rojo")
    top = c + Vector((0, 0, 0.23))
    # glifos pintados en la tapa
    p.box(tuple(top + Vector((0, 0, 0.005))), (0.4, 0.54, 0.01), "crema")
    for i, (dx, dy, m) in enumerate([(-0.1, -0.14, "turquesa"), (0.1, -0.14, "negro"), (-0.1, 0.12, "oro"), (0.1, 0.12, "rojo")]):
        p.box(tuple(top + Vector((dx, dy, 0.015))), (0.14, 0.18, 0.01), m)
    p.cyl(tuple(top + Vector((0, 0, 0.02))), 0.06, 0.01, "negro", verts=10)
    for k in range(2):  # cinta de amarre
        p.box(tuple(c + Vector((0, -0.15 + k * 0.3, 0))), (0.48, 0.04, 0.5), "cordel")


@piece("Collar_Oro", "NeckAttachment", "Collar de Élite: cuentas de oro y púrpura con medallón de oro y amatista")
def collar_oro(p):
    n = 26
    for i in range(n):
        th = -math.pi + 2 * math.pi * (i + 0.5) / n
        q = neck_path(th, 0.42, -0.54)
        if i % 3 == 0:
            p.sphere(tuple(q), (0.06, 0.05, 0.06), "purpura", seg=10, rings=6)
        else:
            p.sphere(tuple(q), (0.045, 0.045, 0.045), "oro", seg=8, rings=5)
    c = Vector((0, -0.59, TORSO_TOP - 0.62))
    ax = (math.radians(90), 0, 0)
    p.cyl(tuple(c), 0.15, 0.04, "oro", verts=18, rot=ax)
    p.torus(tuple(c + Vector((0, -0.03, 0))), 0.13, 0.016, "oro_osc", rot=ax, seg=18, mseg=4)
    p.sphere(tuple(c + Vector((0, -0.05, 0))), (0.07, 0.04, 0.09), "purpura", seg=10, rings=6)
    p.sphere(tuple(c + Vector((0, -0.02, -0.21))), (0.04, 0.04, 0.06), "oro", seg=8, rings=5)


def cuerda(p, x):
    """Amarres de cuerda en la muñeca (presos)."""
    zw = 2.35
    for k in range(4):
        p.torus((x, 0, zw + k * 0.075), 0.54, 0.045, "cordel" if k % 2 else "cordel_osc", seg=20, mseg=5)
    p.sphere((x, -0.55, zw + 0.1), (0.1, 0.08, 0.1), "cordel", seg=10, rings=6)  # nudo
    pts = [Vector((x + 0.03 * math.sin(t * 6), -0.6 - 0.05 * t, zw + 0.05 - t * 0.6)) for t in (0.1, 0.3, 0.5, 0.7, 0.9)]
    chain(p, pts, [0.045] * 5, "cordel", seg=8, rings=5)


@piece("Cuerda_Izq", "LeftGripAttachment", "Cuerda amarrada en la muñeca izquierda (Criminales)")
def cuerda_izq(p):
    cuerda(p, 1.5)


@piece("Cuerda_Der", "RightGripAttachment", "Cuerda amarrada en la muñeca derecha (Criminales)")
def cuerda_der(p):
    cuerda(p, -1.5)



# ------------------------------------------------------------------ tanda 3: piezas de los NPC de ambiente
def strip(p, pts, w, material, normal=(0, 0, 1), thick=0.03):
    """Tira (correa, mecapal) que sigue una lista de puntos; ancho w perpendicular a 'normal'."""
    nv = Vector(normal)
    verts, uvs, faces = [], [], []
    L = len(pts)
    for i, q in enumerate(pts):
        q = Vector(q)
        d = (Vector(pts[min(i + 1, L - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        s = d.cross(nv).normalized() * (w / 2)
        verts += [tuple(q + s), tuple(q - s)]
        uvs += [(0.0, i / (L - 1)), (1.0, i / (L - 1))]
    for i in range(L - 1):
        a = 2 * i
        faces.append((a, a + 1, a + 3, a + 2))
    return p.mesh(verts, faces, material, thick, uvs=uvs)


@piece("Coa", "RightGripAttachment", "Coa de campesino: palo de sembrar de madera con pala plana y estribo para el pie")
def coa(p):
    x, y = -1.5, -0.05
    p.cyl((x, y, 2.05), 0.06, 3.7, "madera", verts=10)  # palo, de 0.2 a 3.9
    p.sphere((x, y, 3.92), (0.08, 0.08, 0.07), "madera_osc", seg=8, rings=5)
    # pala plana al pie (punta redondeada)
    p.mesh([(x - 0.14, y, 0.55), (x + 0.14, y, 0.55), (x + 0.17, y, 0.25), (x + 0.1, y, 0.08), (x, y, 0.03),
            (x - 0.1, y, 0.08), (x - 0.17, y, 0.25)], [(0, 1, 2, 3, 4, 5, 6)], "madera_clara", 0.05)
    p.cyl((x, y, 0.5), 0.075, 0.12, "cordel", verts=10)
    # estribo atravesado para empujar con el pie
    p.cyl((x, y, 0.75), 0.035, 0.42, "madera_osc", verts=8, rot=(0, math.radians(90), 0))
    p.cyl((x, y, 0.75), 0.07, 0.06, "cordel", verts=10)


@piece("Canasta_Maiz", "LeftGripAttachment", "Canasta de carrizo tejido llena de mazorcas, colgando de la mano")
def canasta_maiz(p):
    x, y, hz = 1.5, -0.05, 1.75
    zc = hz - 0.75
    p.cyl((x, y, zc), 0.42, 0.5, "carrizo", verts=16, r2=0.36)  # cuerpo (cono invertido: ancho arriba)
    p.torus((x, y, zc + 0.25), 0.42, 0.035, "carrizo_osc", seg=20, mseg=4)
    p.torus((x, y, zc - 0.05), 0.4, 0.02, "carrizo_osc", seg=20, mseg=4)
    # asa en arco hasta la mano
    p.torus((x, y, zc + 0.3), 0.4, 0.035, "carrizo_osc", rot=(math.radians(90), 0, 0), scale=(1, 1, 1.15), seg=16, mseg=4)
    # mazorcas asomando
    rnd = random.Random(7)
    for i in range(9):
        a = i / 9 * math.tau + rnd.uniform(-0.2, 0.2)
        r = 0.22 if i % 3 else 0.05
        cx, cy = x + math.cos(a) * r, y + math.sin(a) * r
        tilt = (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), 0)
        p.cyl((cx, cy, zc + 0.3), 0.08, 0.34, "maiz", verts=8, rot=tilt, r2=0.05)
        p.cyl((cx + 0.03, cy, zc + 0.26), 0.085, 0.22, "hoja_maiz", verts=6, rot=(tilt[0], tilt[1] + 0.3, 0), r2=0.02)


@piece("Cacaxtli_Mecapal", "BodyBackAttachment", "Cacaxtli de cargador: armazón de palos a la espalda con carga envuelta y cántaro, sostenido con mecapal en la frente")
def cacaxtli(p):
    yb = 0.78  # detrás del torso
    for sx in (-1, 1):  # postes
        p.cyl((sx * 0.6, yb, 2.9), 0.05, 3.3, "madera", verts=8)
    for z in (1.4, 2.1, 3.3, 4.3):  # travesaños
        p.cyl((0, yb, z), 0.04, 1.3, "madera_osc", verts=8, rot=(0, math.radians(90), 0))
        for sx in (-1, 1):
            p.cyl((sx * 0.6, yb, z), 0.065, 0.08, "cordel", verts=8)
    # carga: fardo de tela amarrado y un cántaro encima
    p.box((0, yb + 0.38, 2.75), (1.05, 0.6, 1.1), "algodon")
    for z in (2.45, 3.05):
        p.box((0, yb + 0.38, z), (1.08, 0.63, 0.06), "cordel")
    p.box((0, yb + 0.38, 2.75), (0.06, 0.63, 1.12), "cordel")
    p.sphere((0, yb + 0.38, 3.65), (0.36, 0.33, 0.34), "barro", seg=10, rings=6)
    p.cyl((0, yb + 0.38, 4.02), 0.14, 0.22, "barro_osc", verts=10, r2=0.18)
    # mecapal: banda en la frente que sigue la cabeza cuadrada y baja al armazón
    zf = HEAD_C.z + 0.3
    h = 0.66
    pts_l = [(0.0, -h, zf), (h * 0.7, -h, zf), (h, -h * 0.7, zf), (h, 0.0, zf - 0.05), (0.62, yb - 0.1, 4.45)]
    pts = [(-q[0], q[1], q[2]) for q in reversed(pts_l[1:])] + pts_l
    strip(p, pts, 0.16, "cordel_osc", normal=(0, 0, 1), thick=0.03)


@piece("Baston", "RightGripAttachment", "Bastón negro de mercader con remate de madera y borla de papel rojo")
def baston(p):
    x, y = -1.5, -0.05
    p.cyl((x, y, 2.25), 0.055, 4.4, "madera_osc", verts=10)  # de 0.05 a 4.45
    for k in range(3):
        p.cyl((x, y, 3.6 + k * 0.18), 0.065, 0.06, "rojo", verts=10)
    p.sphere((x, y, 4.55), (0.11, 0.11, 0.13), "madera_clara", seg=10, rings=6)
    p.cyl((x, y, 4.7), 0.05, 0.12, "oro", verts=8, r2=0.0)
    for k in range(6):  # borla de papel bajo el remate
        a = k / 6 * math.tau
        p.mesh([(x + math.cos(a) * 0.06, y + math.sin(a) * 0.06, 4.42), (x + math.cos(a) * 0.12, y + math.sin(a) * 0.12, 4.42),
                (x + math.cos(a) * 0.16, y + math.sin(a) * 0.16, 4.0), (x + math.cos(a) * 0.08, y + math.sin(a) * 0.08, 4.0)],
               [(0, 1, 2, 3)], "rojo", 0.01)


@piece("Abanico", "LeftGripAttachment", "Abanico de plumas de mercader: mango de oro y plumas verdes y azules en semicírculo")
def abanico(p):
    x, y, hz = 1.5, -0.05, 1.75
    p.cyl((x, y, hz + 0.25), 0.04, 0.6, "oro", verts=8)
    p.sphere((x, y, hz - 0.08), (0.06, 0.06, 0.06), "oro_osc", seg=8, rings=5)
    c = Vector((x, y, hz + 0.58))
    p.cyl(tuple(c), 0.1, 0.06, "turquesa", verts=12, rot=(math.radians(90), 0, 0))
    n = 11
    for i in range(n):
        a = math.radians(-75 + i * 150 / (n - 1))
        d = Vector((math.sin(a), -0.15, math.cos(a)))  # abanico de frente (plano XZ), un poco inclinado al frente
        col = ["quetzal", "azul", "quetzal_claro"][i % 3]
        feather2(p, c, d, 0.9, 0.24, [(0.7, col), (0.9, "oro"), (1.0, "azul_osc")], side=Vector((math.cos(a), 0, -math.sin(a))),
                 rib="quetzal_osc")


@piece("Bulto", "BodyBackAttachment", "Bulto de mercancía envuelto en manta pintada, amarrado a la espalda con correas por los hombros")
def bulto(p):
    c = Vector((0, 0.95, 3.05))
    p.sphere(tuple(c), (0.75, 0.42, 0.7), "manta", seg=10, rings=6)
    p.torus(tuple(c), 0.6, 0.035, "cordel", rot=(math.radians(90), 0, 0), scale=(1.15, 1.0, 1.05), seg=20, mseg=4)
    p.torus(tuple(c), 0.62, 0.035, "cordel", rot=(0, 0, 0), scale=(1.15, 0.7, 1), seg=20, mseg=4)
    p.sphere(tuple(c + Vector((0, 0, 0.7))), (0.16, 0.12, 0.12), "manta", seg=8, rings=5)  # nudo
    for sx in (-1, 1):  # correas por los hombros hasta el pecho
        pts = [(sx * 0.5, 0.7, 3.7), (sx * 0.5, 0.45, 4.05), (sx * 0.5, 0.0, 4.08), (sx * 0.5, -0.45, 4.0), (sx * 0.42, -0.56, 3.5)]
        strip(p, pts, 0.14, "cordel_osc", normal=(1, 0, 0), thick=0.03)


@piece("Sahumador", "RightGripAttachment", "Sahumador de barro de mango largo con brasas de copal, tomado con la mano derecha")
def sahumador(p):
    x, hz = -1.5, 1.75
    # mango hueco horizontal hacia el frente, con remate de serpiente atrás
    p.cyl((x, -0.35, hz), 0.06, 1.0, "barro", verts=10, rot=(math.radians(90), 0, 0))
    p.sphere((x, 0.2, hz), (0.09, 0.13, 0.09), "barro_osc", seg=8, rings=5)
    p.cyl((x, 0.32, hz), 0.05, 0.12, "barro_osc", verts=8, rot=(math.radians(90), 0, 0), r2=0.0)
    # cazoleta calada
    cz = hz + 0.05
    p.cyl((x, -0.95, cz), 0.26, 0.32, "barro", verts=14, r2=0.2)
    p.torus((x, -0.95, cz + 0.16), 0.26, 0.03, "barro_osc", seg=16, mseg=4)
    for k in range(8):
        a = k / 8 * math.tau
        p.box((x + math.cos(a) * 0.235, -0.95 + math.sin(a) * 0.235, cz), (0.04, 0.04, 0.12), "negro", rot=(0, 0, a))
    p.cyl((x, -0.95, cz - 0.2), 0.16, 0.1, "barro_osc", verts=12)  # pie
    # brasas y copal
    rnd = random.Random(3)
    for k in range(7):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 0.15)
        p.sphere((x + math.cos(a) * r, -0.95 + math.sin(a) * r, cz + 0.17), (0.06, 0.06, 0.04), "brasa" if k % 2 else "copal",
                 seg=6, rings=4)

# ------------------------------------------------------------------ unir, texturizar y exportar
TEX = 512  # una textura por pieza (color + normal + metal/rugosidad), 512 x 512
PAINT_H = 384  # alto de la parte pintada a mano (capas); el resto se reparte en casillas de 64 px

STYLE = {}
for _n in ("oro", "oro_osc"):
    STYLE[_n] = "metal"
for _n in ("jade", "jade_claro", "turquesa", "turquesa_osc", "turquesa_claro", "obsidiana", "obsidiana_brillo"):
    STYLE[_n] = "piedra"
for _n in ("concha", "concha_osc", "colmillo"):
    STYLE[_n] = "concha"
for _n in ("madera", "madera_clara", "madera_osc"):
    STYLE[_n] = "madera"
for _n in ("cordel", "cordel_osc", "carrizo", "carrizo_osc"):
    STYLE[_n] = "cuerda"
for _n in ("manta", "hoja_maiz", "rojo", "blanco", "crema", "algodon", "negro", "purpura", "azul", "azul_osc", "ocre_rojo", "quetzal",
           "quetzal_osc", "quetzal_claro", "rosa", "rosa_osc"):
    STYLE[_n] = "tela"
for _n in ("jaguar", "jaguar_osc", "jaguar_mancha", "cafe", "cafe_osc"):
    STYLE[_n] = "pelo_corto"
for _n in ("barro", "barro_osc", "maiz", "copal"):
    STYLE[_n] = "barro"


def _np():
    import numpy as np
    return np


def noise(h, w, cell, seed, octaves=3):
    """Ruido suave 0..1 (valor interpolado), repetible por semilla."""
    np = _np()
    from PIL import Image
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), dtype=np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = max(2, cell // (2 ** o))
        g = rng.random((h // c + 2, w // c + 2)).astype(np.float32)
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((w + 2 * c, h + 2 * c), Image.BILINEAR)
        out += amp * (np.asarray(im, dtype=np.float32)[c:c + h, c:c + w] / 255.0)
        tot += amp
        amp *= 0.5
    return out / tot


def shade(base, f):
    """Aclara (f > 0) u oscurece (f < 0) un color."""
    np = _np()
    b = np.array(base, dtype=np.float32)
    f = f[..., None]
    return np.where(f > 0, b + (1 - b) * f, b * (1 + f))


def paint_style(style, color, h, w, seed):
    """Devuelve (color HxWx3, altura HxW, metal HxW, rugosidad HxW)."""
    np = _np()
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    n1 = noise(h, w, 16, seed)
    n2 = noise(h, w, 4, seed + 1, 2)
    metal = np.zeros((h, w), np.float32)
    rough = np.full((h, w), 0.7, np.float32)
    if style == "metal":  # oro martillado con brillos
        dents = noise(h, w, 8, seed + 2, 1)
        col = shade(color, (n1 - 0.5) * 0.35 + (dents - 0.5) * 0.25)
        height = dents * 0.6 + n2 * 0.2
        metal[:] = 1.0
        rough = 0.28 + n2 * 0.15
    elif style == "piedra":  # piedra pulida con vetas
        veins = np.abs(np.sin((xx * 0.12 + yy * 0.05 + n1 * 9.0)))
        col = shade(color, (n1 - 0.5) * 0.3 + (veins < 0.12) * 0.22 - (n2 - 0.5) * 0.1)
        height = n2 * 0.15
        rough = 0.22 + n2 * 0.1
    elif style == "concha":  # nácar con líneas de crecimiento
        rings = np.sin(yy * 0.6 + n1 * 6.0)
        col = shade(color, rings * 0.06 + (n2 - 0.5) * 0.08)
        height = rings * 0.1
        rough = np.full((h, w), 0.35, np.float32)
    elif style == "madera":  # vetas a lo largo
        grain = np.sin(xx * 0.9 + n1 * 14.0) * 0.5 + 0.5
        col = shade(color, (grain - 0.5) * 0.3 + (n2 - 0.5) * 0.1)
        height = grain * 0.35
        rough = np.full((h, w), 0.75, np.float32)
    elif style == "cuerda":  # cordel torcido
        twist = np.sin((xx + yy) * 0.8) * 0.5 + 0.5
        col = shade(color, (twist - 0.5) * 0.4 + (n2 - 0.5) * 0.1)
        height = twist
        rough = np.full((h, w), 0.9, np.float32)
    elif style == "tela":  # tejido de algodón
        weave = ((np.floor(xx / 2) + np.floor(yy / 2)) % 2) * 0.5 + np.sin(xx * 1.6) * 0.25
        col = shade(color, (weave - 0.4) * 0.12 + (n1 - 0.5) * 0.12)
        height = weave * 0.3
        rough = np.full((h, w), 0.88, np.float32)
    elif style == "pelo_corto":  # piel con pelo
        strands = noise(h, w, 2, seed + 3, 1)
        col = shade(color, (strands - 0.5) * 0.3 + (n1 - 0.5) * 0.15)
        height = strands * 0.4
        rough = np.full((h, w), 0.85, np.float32)
    elif style == "barro":
        col = shade(color, (n1 - 0.5) * 0.25 + (n2 > 0.8) * 0.12)
        height = n2 * 0.3
        rough = np.full((h, w), 0.9, np.float32)
    else:
        col = shade(color, (n1 - 0.5) * 0.12)
        height = n2 * 0.08
        rough = np.full((h, w), 0.55, np.float32)
    return col, height, metal, rough


def paint_feather(spec, h, w, seed):
    """Pluma: u = a lo ancho, v = a lo largo (fila de abajo = base). Bandas de color con mezcla suave,
    barbas en diagonal, vena al centro y orillas oscuras."""
    np = _np()
    parts = spec[3:].split("|")
    bands, rib = [], None
    for prt in parts:
        t, m = prt.split("~")
        if t == "rib":
            rib = m
        else:
            bands.append((float(t), m))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    v = 1 - (yy + 0.5) / h  # 0 = base
    u = (xx + 0.5) / w
    col = np.zeros((h, w, 3), np.float32)
    t0 = 0.0
    prev = None
    for t1, m in bands:
        c = np.array(PAL[m], np.float32)
        sel = (v >= t0) & (v <= t1 + 1e-6)
        col[sel] = c
        if prev is not None:  # mezcla suave en la unión
            mix = np.clip((v - t0) / 0.06, 0, 1)[..., None]
            blend = prev * (1 - mix) + c * mix
            near = sel & (v < t0 + 0.06)
            col[near] = blend[near]
        prev = c
        t0 = t1
    side = np.abs(u - 0.5) * 2
    barbs = np.sin((v * 40 - side * 7) * math.pi) * 0.5 + 0.5
    n = noise(h, w, 4, seed, 2)
    col = col * (1 - 0.18 * barbs[..., None]) * (1 - 0.25 * side[..., None] ** 3) * (0.92 + 0.16 * n[..., None])
    if rib:
        rc = np.array(PAL[rib], np.float32)
        r = (side < 0.08) & (v < 0.9)
        col[r] = rc
    height = barbs * 0.5 + (side < 0.08) * 0.6
    rough = np.full((h, w), 0.6, np.float32)
    return col, height, np.zeros((h, w), np.float32), rough


def paint_mosaic(spec, h, w, seed):
    """Mosaico de turquesa: n piezas a lo largo, 2 filas, con junta oscura y piedras de tono variado."""
    np = _np()
    head, cols = spec[3:].split("|")
    n = max(4, int(head))
    names = cols.split(",")
    rng = np.random.default_rng(seed)
    col = np.zeros((h, w, 3), np.float32)
    height = np.zeros((h, w), np.float32)
    rows = 2
    tw, th = w / n, h / rows
    k = 0
    for r in range(rows):
        off = (tw / 2) * (r % 2)
        for i in range(-1, n + 1):
            x0, x1 = int(i * tw + off), int((i + 1) * tw + off)
            y0, y1 = int(r * th), int((r + 1) * th)
            c = np.array(PAL[names[(i + r) % len(names)]], np.float32) * rng.uniform(0.85, 1.12)
            xa, xb = max(0, x0 + 1), min(w, x1 - 1)
            ya, yb = max(0, y0 + 1), min(h, y1 - 1)
            if xa < xb and ya < yb:
                col[ya:yb, xa:xb] = np.clip(c, 0, 1)
                height[ya:yb, xa:xb] = 1.0
            k += 1
    n2 = noise(h, w, 4, seed + 5, 2)
    col = col * (0.9 + 0.2 * n2[..., None])
    col[height == 0] = (0.08, 0.06, 0.04)
    rough = np.where(height > 0, 0.25, 0.9).astype(np.float32)
    return col, height, np.zeros((h, w), np.float32), rough


def paint_scales(spec, h, w, seed):
    """Plumaje en escamas (casco de águila): filas de plumas redondeadas que se enciman, más claras abajo.
    u alrededor de la cabeza, v de abajo (0) a arriba (1)."""
    np = _np()
    names = spec[3:].split(",")
    cs = [np.array(PAL[m], np.float32) for m in names]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rows = 9
    rh = h / rows
    col = np.zeros((h, w, 3), np.float32)
    height = np.zeros((h, w), np.float32)
    for r in range(rows + 1):
        per = 26
        cw = w / per
        off = (cw / 2) * (r % 2)
        cy = r * rh  # borde de abajo de la fila (la pluma cuelga hacia abajo)
        lx = ((xx - off) % cw) / cw - 0.5
        ly = (yy - (cy - rh * 1.25)) / (rh * 1.25)
        inside = (ly >= 0) & (ly <= 1) & ((lx * 2) ** 2 + (ly - 0.55) ** 2 * 1.6 < 0.95)
        v = 1 - r / rows  # 0 abajo
        c = cs[0] if v > 0.6 else (cs[1] if v > 0.25 else cs[2])
        tip = np.clip((ly - 0.6) / 0.4, 0, 1)
        shade_ = (1 - 0.3 * np.abs(lx) * 2)[..., None] * (1 - 0.25 * tip[..., None])
        tipc = cs[min(2, len(cs) - 1)] if v > 0.25 else cs[0]
        cc = c * (1 - tip[..., None] * 0.6) + tipc * tip[..., None] * 0.6
        col = np.where(inside[..., None], cc * shade_, col)
        height = np.where(inside, 0.4 + 0.6 * (1 - np.abs(lx) * 2) * (1 - ly * 0.5), height)
    barbs = np.sin((xx * 0.7 + yy * 0.25)) * 0.5 + 0.5
    col = col * (0.9 + 0.12 * barbs[..., None])
    rough = np.full((h, w), 0.65, np.float32)
    return col, height, np.zeros((h, w), np.float32), rough


def paint_jaguar(spec, h, w, seed):
    """Piel de jaguar: fondo dorado con pelo, rosetas (anillo de manchas con centro más oscuro), vientre claro abajo."""
    np = _np()
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base = np.array(PAL["jaguar"], np.float32)
    col = shade(base, (noise(h, w, 2, seed, 1) - 0.5) * 0.25 + (noise(h, w, 24, seed + 1) - 0.5) * 0.2)
    v = 1 - yy / h
    belly = np.clip((0.18 - v) / 0.18, 0, 1)
    col = col * (1 - belly[..., None]) + np.array(PAL["crema"], np.float32) * belly[..., None]
    height = noise(h, w, 2, seed + 2, 1) * 0.3
    spot = np.array(PAL["jaguar_mancha"], np.float32)
    inner = np.array(PAL["jaguar_osc"], np.float32)
    pts = []
    for _ in range(600):
        if len(pts) >= 70:
            break
        x, y = rng.uniform(0, w), rng.uniform(0, h * 0.82)
        if all((x - a) ** 2 + (y - b) ** 2 > 34 ** 2 for a, b in pts):
            pts.append((x, y))
    for x, y in pts:
        R = rng.uniform(11, 16)
        for dx in (-w, 0, w):  # repetir en la costura
            d2 = (xx - x - dx) ** 2 + (yy - y) ** 2
            col = np.where((d2 < (R * 0.7) ** 2)[..., None], col * 0.6 + inner * 0.4, col)
            for k in range(5):
                a = k / 5 * math.tau + rng.uniform(0, 0.6)
                sx, sy = x + dx + math.cos(a) * R, y + math.sin(a) * R
                ds = (xx - sx) ** 2 + (yy - sy) ** 2
                col = np.where((ds < rng.uniform(16, 30))[..., None], spot, col)
    rough = np.full((h, w), 0.85, np.float32)
    return col, height, np.zeros((h, w), np.float32), rough


def region_painter(name, h, w, seed):
    if name.startswith("pl:"):
        return paint_feather(name, h, w, seed)
    if name.startswith("mo:"):
        return paint_mosaic(name, h, w, seed)
    if name.startswith("sc:"):
        return paint_scales(name, h, w, seed)
    if name.startswith("pj:"):
        return paint_jaguar(name, h, w, seed)
    return paint_style(STYLE.get(name, "liso"), PAL[name], h, w, seed)


def region_size(name):
    if name.startswith("mo:"):
        return TEX, 64
    if name.startswith("sc:") or name.startswith("pj:"):
        return TEX, 256
    return 64, 64


def make_texture(obj, name, painter):
    """Textura de la pieza: parte pintada (capas) + una casilla por material (franjas anchas para mosaico y
    cascos). Devuelve las imágenes de color, normal y metal/rugosidad."""
    import numpy as np
    mats = [s.material for s in obj.material_slots]
    col = np.zeros((TEX, TEX, 3), np.float32)
    hgt = np.zeros((TEX, TEX), np.float32)
    met = np.zeros((TEX, TEX), np.float32)
    rgh = np.full((TEX, TEX), 0.8, np.float32)
    y_free = 0
    if painter:
        col[:PAINT_H] = painter(PAINT_H, TEX)
        hgt[:PAINT_H] = noise(PAINT_H, TEX, 2, 9, 1) * 0.25  # tejido
        rgh[:PAINT_H] = 0.9
        y_free = PAINT_H
    names = []
    for m in mats:
        if m.name not in names and m.name != "pintado":
            names.append(m.name)
    names.sort(key=lambda n: -region_size(n)[1])
    regions = {}
    x, y, row_h = 0, y_free, 0
    for i, nm in enumerate(names):
        w, h = region_size(nm)
        if x + w > TEX:
            x, y, row_h = 0, y + row_h, 0
        if y + h > TEX:
            raise RuntimeError(f"{name}: no caben las texturas ({len(names)} materiales)")
        c, hh, mm, rr = region_painter(nm, h, w, seed=zlib.crc32(nm.encode()) % 10000 + i)
        col[y:y + h, x:x + w] = np.clip(c, 0, 1)
        hgt[y:y + h, x:x + w] = hh
        met[y:y + h, x:x + w] = mm
        rgh[y:y + h, x:x + w] = rr
        regions[nm] = (x, y, w, h)
        x += w
        row_h = max(row_h, h)
    uvl = obj.data.uv_layers.get("UVMap") or obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        mname = mats[poly.material_index].name
        for li in poly.loop_indices:
            u, v = uvl.data[li].uv
            if mname == "pintado":
                uvl.data[li].uv = (u, (TEX - PAINT_H) / TEX + v * PAINT_H / TEX)
                continue
            rx, ry, rw, rh = regions[mname]
            u = min(1.0, max(0.0, u))
            v = min(1.0, max(0.0, v))
            px = rx + 1 + u * (rw - 2)
            py = ry + 1 + (1 - v) * (rh - 2)
            uvl.data[li].uv = (px / TEX, 1 - py / TEX)
    # normal desde la altura (fuerza moderada)
    gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 1.5
    gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 1.5
    nrm = np.dstack([-gx, gy, np.ones_like(hgt)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    nrm = nrm * 0.5 + 0.5

    def to_img(arr, suffix, noncolor):
        img = bpy.data.images.new(f"{name}_{suffix}", TEX, TEX, alpha=False)
        if noncolor:
            img.colorspace_settings.name = "Non-Color"
        if arr.ndim == 2:
            arr = np.dstack([arr, arr, arr])
        rgba = np.concatenate([arr[::-1], np.ones((TEX, TEX, 1), np.float32)], 2)
        img.pixels = rgba.astype(np.float32).ravel()
        img.pack()
        return img

    return {"color": to_img(col, "color", False), "normal": to_img(nrm, "normal", True),
            "metal": to_img(met, "metal", True), "rough": to_img(rgh, "rough", True)}


def final_material(obj, imgs, name):
    m = bpy.data.materials.new(f"{name}_Mat")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]

    def tex(img):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        t.interpolation = "Linear"
        return t

    nt.links.new(tex(imgs["color"]).outputs["Color"], b.inputs["Base Color"])
    nt.links.new(tex(imgs["metal"]).outputs["Color"], b.inputs["Metallic"])
    nt.links.new(tex(imgs["rough"]).outputs["Color"], b.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(imgs["normal"]).outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    obj.data.materials.clear()
    obj.data.materials.append(m)


def save_maps(imgs, name, folder):
    """Copias en PNG por si Studio no toma los mapas del .glb (para armar el SurfaceAppearance a mano)."""
    os.makedirs(folder, exist_ok=True)
    for k, img in imgs.items():
        img.filepath_raw = os.path.join(folder, f"{name}_{k}.png")
        img.file_format = "PNG"
        img.save()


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
    solo = [n for n in os.environ.get("SOLO", "").split(",") if n]
    for name, attach, desc, fn in PIECES:
        if solo and name not in solo:
            continue
        p = Piece(name, attach, desc)
        fn(p)
        o = join(p.objs, name)
        imgs = make_texture(o, name, p.painter)
        final_material(o, imgs, name)
        save_maps(imgs, name, os.path.join(OUT, "mapas"))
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
