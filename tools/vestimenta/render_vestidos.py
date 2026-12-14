"""Hoja de muestra 3D: maniquíes con la ropa 2D y los accesorios de accesorios3d.py.

Uso: python3.13 render_vestidos.py <carpeta_accesorios (con accesorios.blend)> <carpeta_ropa_2d> <salida.png>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

ACC, ROPA, OUTPNG = sys.argv[1], sys.argv[2], sys.argv[3]
bpy.ops.wm.open_mainfile(filepath=os.path.join(ACC, "accesorios.blend"))
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 32
sc.render.resolution_x, sc.render.resolution_y = 3200, 1150
sc.view_settings.view_transform = "Standard"

W, H = 585, 559
TORSO = {"front": (231, 74, 128, 128), "back": (427, 74, 128, 128), "r": (165, 74, 64, 128), "l": (361, 74, 64, 128),
         "up": (231, 8, 128, 64), "down": (231, 204, 128, 64)}
LIMB_R = {"front": (217, 355, 64, 128), "back": (85, 355, 64, 128), "r": (19, 355, 64, 128), "l": (151, 355, 64, 128),
          "up": (217, 289, 64, 64), "down": (217, 485, 64, 64)}
LIMB_L = {"front": (308, 355, 64, 128), "back": (440, 355, 64, 128), "r": (374, 355, 64, 128), "l": (506, 355, 64, 128),
          "up": (308, 289, 64, 64), "down": (308, 485, 64, 64)}
SKIN = (0.55, 0.34, 0.22, 1)


def load(path):
    img = bpy.data.images.load(path, check_existing=True)
    return img


def make_atlas(role, g):
    """Mezcla piel + pants + shirt en una imagen de Blender (585 x 1118)."""
    import numpy as np
    s = np.array(load(os.path.join(ROPA, f"shirt_{role}_{g}.png")).pixels[:]).reshape(H, W, 4)
    p = np.array(load(os.path.join(ROPA, f"pants_{role}_{g}.png")).pixels[:]).reshape(H, W, 4)
    skin = np.ones((H, W, 4)) * np.array([0.27, 0.11, 0.05, 1.0])  # piel en lineal
    def over(a, b):
        return a[..., :3] * a[..., 3:4] + b[..., :3] * (1 - a[..., 3:4])
    top = over(s, np.concatenate([over(p, skin), np.ones((H, W, 1))], 2))
    bottom = over(p, skin)
    # Blender guarda las filas de abajo hacia arriba: la mitad "de arriba" va al final
    full = np.concatenate([np.concatenate([bottom, np.ones((H, W, 1))], 2),
                           np.concatenate([top, np.ones((H, W, 1))], 2)], 0)
    img = bpy.data.images.new(f"atlas_{role}_{g}", W, H * 2, alpha=False)
    img.colorspace_settings.name = "Linear Rec.709"
    img.pixels = full.astype("float32").ravel()
    return img


def textured_box(name, loc, size, regions, half, img):
    """Caja con UV por cara según las regiones del molde. half = 0 (parte de arriba del atlas) o 1 (piernas)."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    me = o.data
    uv = me.uv_layers.active  # el cubo ya trae su UVMap
    sx, sy, sz = size
    for poly in me.polygons:
        n = poly.normal
        if n.y < -0.5:
            key = "front"
        elif n.y > 0.5:
            key = "back"
        elif n.x < -0.5:
            key = "r"
        elif n.x > 0.5:
            key = "l"
        elif n.z > 0.5:
            key = "up"
        else:
            key = "down"
        rx, ry, rw, rh = regions[key]
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if key == "front":
                u, v = co.x / sx + 0.5, co.z / sz + 0.5
            elif key == "back":
                u, v = 0.5 - co.x / sx, co.z / sz + 0.5
            elif key == "r":
                u, v = 0.5 - co.y / sy, co.z / sz + 0.5
            elif key == "l":
                u, v = co.y / sy + 0.5, co.z / sz + 0.5
            elif key == "up":
                u, v = co.x / sx + 0.5, 0.5 - co.y / sy
            else:
                u, v = co.x / sx + 0.5, co.y / sy + 0.5
            px = rx + u * rw
            py = ry + (1 - v) * rh  # fila desde arriba del molde
            # mitad de arriba del atlas (V 0.5-1) = camisa+pantalón; mitad de abajo (V 0-0.5) = piernas
            V = (1.0 if half == 0 else 0.5) - py / (2 * H)
            uv.data[li].uv = (px / W, V)
    m = bpy.data.materials.new(name + "_m")
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    t.interpolation = "Closest"
    b = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    me.materials.append(m)
    return o


def skin_mat():
    m = bpy.data.materials.get("piel_m") or bpy.data.materials.new("piel_m")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = SKIN
    return m


def mannequin(role, g, x, accs, rotz=0.0):
    img = make_atlas(role, g)
    parts = []
    parts.append(textured_box("torso", (0, 0, 3.0), (2, 1, 2), TORSO, 0, img))
    parts.append(textured_box("brazo_d", (-1.5, 0, 3.0), (1, 1, 2), LIMB_R, 0, img))
    parts.append(textured_box("brazo_i", (1.5, 0, 3.0), (1, 1, 2), LIMB_L, 0, img))
    parts.append(textured_box("pierna_d", (-0.5, 0, 1.0), (1, 1, 2), LIMB_R, 1, img))
    parts.append(textured_box("pierna_i", (0.5, 0, 1.0), (1, 1, 2), LIMB_L, 1, img))
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.6, depth=1.2, location=(0, 0, 4.6))
    head = bpy.context.active_object
    bev = head.modifiers.new("b", "BEVEL")
    bev.width = 0.18
    bev.segments = 3
    head.data.materials.append(skin_mat())
    parts.append(head)
    for sxx in (-0.2, 0.2):  # ojos
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.06, location=(sxx, -0.58, 4.7))
        e = bpy.context.active_object
        e.scale = (1, 0.4, 1.3)
        m = bpy.data.materials.get("ojo") or bpy.data.materials.new("ojo")
        m.diffuse_color = (0.02, 0.02, 0.02, 1)
        e.data.materials.append(m)
        parts.append(e)
    for a in accs:
        src = bpy.data.objects[a]
        c = src.copy()
        bpy.context.collection.objects.link(c)
        c.hide_render = False
        parts.append(c)
    # agrupar con un empty para mover/rotar
    bpy.ops.object.empty_add(location=(0, 0, 0))
    root = bpy.context.active_object
    for o in parts:
        o.parent = root
    root.location = (x, 0, 0)
    root.rotation_euler = (0, 0, rotz)
    return root


# Ocultar los originales
for o in bpy.data.objects:
    o.hide_render = True

# Igual que Config/Outfits.luau (los guerreros usan el mismo traje para H y M).
ROLES = [
    ("Emperor", False, ["Tocado_Penacho", "Capa_Emperador", "Orejeras_Jade", "Collar_Jade"]),
    ("Noble", False, ["Tocado_Diadema", "Capa_Noble", "Orejeras_Jade"]),
    ("HighPriest", False, ["Bolsa_Copal", "Orejeras_Obsidiana"]),
    ("General", True, ["Bandera_General", "Tocado_Quetzal", "Escudo_General", "Macuahuitl", "Orejeras_Oro"]),
    ("Eagle", True, ["Casco_Aguila", "Escudo_Guerrero", "Macuahuitl", "Orejeras_Simples"]),
    ("Jaguar", True, ["Casco_Jaguar", "Escudo_Guerrero", "Macuahuitl", "Orejeras_Simples"]),
    ("Sage", False, ["Capa_Sabio", "Codice", "Orejeras_Simples"]),
    ("Elite", False, ["Capa_Elite", "Collar_Oro", "Orejeras_Oro"]),
    ("Citizen", False, None),
    ("Peasant", False, ["Orejeras_Barro"]),
    ("Criminal", False, ["Cuerda_Izq", "Cuerda_Der"]),
]
GEN = sys.argv[4] if len(sys.argv) > 4 else "H"
LINEUP = []
if GEN == "NPC":  # NPC de ambiente (Config/Outfits.luau, NPCS): rol base + piezas extra
    LINEUP = [
        ("Peasant", "H", ["Orejeras_Barro", "Coa", "Canasta_Maiz"]),
        ("Peasant", "M", ["Orejeras_Barro", "Canasta_Maiz"]),
        ("Peasant", "H", ["Orejeras_Barro", "Cacaxtli_Mecapal"]),
        ("Elite", "H", ["Collar_Oro", "Orejeras_Oro", "Baston", "Abanico", "Bulto"]),
        ("Citizen", "M", ["Orejeras_Simples", "Abanico", "Bulto"]),
        ("Eagle", "H", ["Tocado_Guardia", "Escudo_Guerrero", "Orejeras_Simples", "Lanza"]),
        ("Jaguar", "H", ["Tocado_Guardia", "Escudo_Guerrero", "Orejeras_Simples", "Lanza"]),
        ("HighPriest", "H", ["Bolsa_Copal", "Orejeras_Obsidiana", "Sahumador"]),
    ]
if GEN == "GUERRERO":  # rol Guerrero (v1): traje del guardia Águila + diadema de una pluma; al lado, el guardia NPC
    LINEUP = [
        ("Eagle", "H", ["Tocado_Guerrero", "Orejeras_Simples"]),
        ("Eagle", "H", ["Tocado_Guardia", "Orejeras_Simples"]),
    ]
for role, warrior, accs in ([] if GEN in ("NPC", "GUERRERO") else ROLES):
    if accs is None:  # Ciudadanos: la tilma corta es solo de hombres
        accs = ["Capa_Corta_Blanca", "Orejeras_Simples"] if GEN == "H" else ["Orejeras_Simples"]
    LINEUP.append((role, "H" if warrior else GEN, accs))

world = bpy.data.worlds.new("w")
sc.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.7, 0.62, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
bpy.ops.object.light_add(type="SUN", rotation=(math.radians(50), math.radians(10), math.radians(-30)))
bpy.context.active_object.data.energy = 3.5
bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
floor = bpy.context.active_object
fm = bpy.data.materials.new("piso")
fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.48, 0.38, 1)
floor.data.materials.append(fm)

roots = []
spacing = 4.2
for i, (role, g, accs) in enumerate(LINEUP):
    x = (i - (len(LINEUP) - 1) / 2) * spacing
    roots.append(mannequin(role, g, x, accs))

bpy.ops.object.camera_add(location=(0, -48, 5.5), rotation=(math.radians(88), 0, 0))
cam = bpy.context.active_object
cam.data.type = "ORTHO"
cam.data.ortho_scale = 48
sc.camera = cam
if len(LINEUP) <= 3:  # pocas figuras: cámara más cerca
    cam.data.ortho_scale = 13
    sc.render.resolution_x, sc.render.resolution_y = 1500, 1100


def shot(path, rotz):
    for r in roots:
        r.rotation_euler = (0, 0, rotz)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


base, ext = os.path.splitext(OUTPNG)
shot(base + "_frente" + ext, math.radians(-25))
shot(base + "_espalda" + ext, math.radians(155))
# acercamiento a las cabezas de los primeros cuatro (Emperador, Emperatriz, Nobles)
x0 = (roots[0].location.x + roots[3].location.x) / 2
cam.location = (x0, -48, 5.4)
cam.data.ortho_scale = 19
sc.render.resolution_x, sc.render.resolution_y = 2400, 1000
shot(base + "_cerca" + ext, math.radians(-20))
print("listo")
