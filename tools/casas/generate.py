"""
Genera la casa de clase baja (CasaClaseBaja) para Aztec Empire RP.

La geometría vive aquí, en coordenadas locales de la casa, y este script
escribe tres cosas a partir de la misma lista de piezas:

  CasaClaseBaja.luau   ModuleScript que construye el Model en Studio
  CasaClaseBaja.rbxmx  el mismo ModuleScript, listo para arrastrar a Studio
  preview/casa.json    las piezas para las vistas previas (preview/render.js)

Uso:  python3 tools/casas/generate.py

Ejes locales (como Roblox): Y arriba, el frente de la casa mira a -Z (la
LookVector de la PrimaryPart sale por la puerta). El origen (0, 0, 0) es el
suelo bajo el centro de la plataforma de piedra. Un personaje mide ~5 studs.
"""
import json
import math
import os
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))

# ----------------------------------------------------------------------------
# Colores y materiales (los materiales se piden por nombre en Luau, con
# respaldo por si Studio no tiene alguno)
# ----------------------------------------------------------------------------
COLORS = {
    "Cal": (240, 236, 226),        # muros encalados
    "Zocalo": (178, 74, 46),       # rojo/terracota de abajo
    "Cenefa": (170, 70, 48),       # banda de grecas
    "Greca": (238, 226, 200),
    "Piedra": (176, 170, 158),     # plataforma
    "PiedraClara": (196, 190, 178),
    "PiedraOscura": (120, 114, 104),
    "Tierra": (178, 148, 106),     # patio de tierra apisonada
    "PisoCuarto": (214, 200, 172),
    "Madera": (112, 74, 44),
    "MaderaClara": (150, 108, 66),
    "Paja": (198, 166, 100),
    "Barro": (164, 84, 50),
    "BarroOscuro": (122, 62, 40),
    "Ceniza": (56, 50, 46),
    "Petate": (210, 180, 116),
    "TelaAmarilla": (226, 182, 46),
    "TelaVerde": (54, 132, 92),
    "TelaRoja": (178, 48, 52),
    "TelaRosa": (204, 92, 128),
    "TelaAzul": (52, 108, 160),
    "Maiz": (232, 196, 70),
}

# nombre -> (material preferido, respaldo)
MATERIALS = {
    "Plaster": ("Plaster", "Limestone"),
    "Brick": ("Brick", "Brick"),
    "Slate": ("Slate", "Slate"),
    "Cobblestone": ("Cobblestone", "Cobblestone"),
    "Ground": ("Ground", "Sand"),
    "Wood": ("Wood", "Wood"),
    "WoodPlanks": ("WoodPlanks", "WoodPlanks"),
    "Fabric": ("Fabric", "Fabric"),
    "Grass": ("Grass", "Fabric"),
    "Smooth": ("SmoothPlastic", "SmoothPlastic"),
    "Basalt": ("Basalt", "Slate"),
    "Invisible": ("SmoothPlastic", "SmoothPlastic"),
}

# ----------------------------------------------------------------------------
# Lista de piezas
# ----------------------------------------------------------------------------
PARTS = []

# flags: c = sin colisión, s = sin sombra, d = solo con Detalle "Alto",
#        i = invisible, p = PrimaryPart, f = lleva fuego y luz (fogón)


# La geometría de abajo se escribió con la entrada a la derecha; MIRROR_X la
# refleja para que quede como en la imagen de referencia (entrada al frente a
# la izquierda y granero a la derecha, vista desde el frente).
MIRROR_X = True


def add(group, name, cls, size, pos, rot, color, mat, flags="", shape=None):
    if MIRROR_X:
        pos = (-pos[0], pos[1], pos[2])
        rot = (rot[0], -rot[1], -rot[2])
    PARTS.append({
        "g": group, "n": name, "cls": cls,
        "size": [round(v, 3) for v in size],
        "pos": [round(v, 3) for v in pos],
        "rot": [round(v, 5) for v in rot],
        "color": color, "mat": mat, "flags": flags, "shape": shape,
    })


def box(group, name, x0, y0, z0, x1, y1, z1, color, mat, flags=""):
    x0, x1 = min(x0, x1), max(x0, x1)
    y0, y1 = min(y0, y1), max(y0, y1)
    z0, z1 = min(z0, z1), max(z0, z1)
    if x1 - x0 < 0.01 or y1 - y0 < 0.01 or z1 - z0 < 0.01:
        return
    add(group, name, "Part", (x1 - x0, y1 - y0, z1 - z0),
        ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (0, 0, 0), color, mat, flags)


# Cuña que llena la caja y baja hacia "bajo" (N = -z, S = +z, O = -x, E = +x).
# Un WedgePart sin girar es bajo en -Z y alto en +Z.
WEDGE_ROT = {"N": 0, "S": math.pi, "O": math.pi / 2, "E": -math.pi / 2}


def wedge(group, name, x0, y0, z0, x1, y1, z1, bajo, color, mat, flags=""):
    x0, x1 = min(x0, x1), max(x0, x1)
    y0, y1 = min(y0, y1), max(y0, y1)
    z0, z1 = min(z0, z1), max(z0, z1)
    sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
    size = (sx, sy, sz) if bajo in ("N", "S") else (sz, sy, sx)
    add(group, name, "WedgePart", size,
        ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (0, WEDGE_ROT[bajo], 0), color, mat, flags)


def cyl(group, name, x, y0, z, r, h, color, mat, flags=""):
    """Cilindro vertical con la base en y0 (en Roblox el eje del cilindro es X)."""
    add(group, name, "Part", (h, 2 * r, 2 * r), (x, y0 + h / 2, z), (0, 0, math.pi / 2),
        color, mat, flags, shape="Cylinder")


def ball(group, name, x, y, z, r, color, mat, flags=""):
    add(group, name, "Part", (2 * r, 2 * r, 2 * r), (x, y, z), (0, 0, 0), color, mat, flags, shape="Ball")


# ----------------------------------------------------------------------------
# Medidas generales
# ----------------------------------------------------------------------------
PLAT_Y = 2.0      # altura de la plataforma = nivel del piso
F = PLAT_Y        # piso
ZOC = F + 2.4     # alto del zócalo rojo
TOP = F + 11.0    # alto de los muros (13)
T = 1.0           # grueso de muro
LOW_TOP = F + 4.0  # muro bajo del frente del patio
ROOF = 0.6        # grueso de la azotea
PARAPET = 0.8     # pretil sobre la azotea

PLAT = (-26, -22, 33, 22)   # x0, z0, x1, z1 de la plataforma


def wall_piece(group, x0, y0, z0, x1, y1, z1, zocalo=True):
    """Pieza de muro: abajo roja (zócalo) y arriba blanca."""
    if zocalo and y0 < ZOC < y1:
        box(group, "Zocalo", x0, y0, z0, x1, ZOC, z1, "Zocalo", "Plaster")
        box(group, "Muro", x0, ZOC, z0, x1, y1, z1, "Cal", "Plaster")
    elif zocalo and y1 <= ZOC:
        box(group, "Zocalo", x0, y0, z0, x1, y1, z1, "Zocalo", "Plaster")
    else:
        box(group, "Muro", x0, y0, z0, x1, y1, z1, "Cal", "Plaster")


def wall(group, axis, a0, a1, b0, b1, openings=(), top=TOP, bottom=F):
    """
    Muro recto. axis = "x" (corre a lo largo de X, grueso en Z de b0 a b1)
    o "z" (corre a lo largo de Z, grueso en X de b0 a b1).
    openings = [(centro, ancho, abajo, arriba), ...] en coordenadas absolutas.
    """
    def piece(s0, s1, y0, y1):
        if s1 - s0 < 0.05 or y1 - y0 < 0.05:
            return
        if axis == "x":
            wall_piece(group, s0, y0, b0, s1, y1, b1)
        else:
            wall_piece(group, b0, y0, s0, b1, y1, s1)

    cur = a0
    for c, w, ob, ot in sorted(openings):
        piece(cur, c - w / 2, bottom, top)
        piece(c - w / 2, c + w / 2, bottom, ob)
        piece(c - w / 2, c + w / 2, ot, top)
        cur = c + w / 2
    piece(cur, a1, bottom, top)


def lintel(group, axis, c, w, y, face, out, flags="s"):
    """Dintel de madera sobre una abertura, en la cara 'face' que sale hacia 'out' (+1/-1)."""
    if axis == "x":
        box(group, "Dintel", c - w / 2 - 0.4, y, face, c + w / 2 + 0.4, y + 0.5, face + out * 0.3, "Madera", "Wood", flags)
    else:
        box(group, "Dintel", face, y, c - w / 2 - 0.4, face + out * 0.3, y + 0.5, c + w / 2 + 0.4, "Madera", "Wood", flags)


def curtains(group, axis, c, w, y0, y1, face, out, colors):
    """Dos cortinas recogidas a los lados de un vano (no lo tapan: cuartos abiertos)."""
    pw = max(0.7, w * 0.22)
    for k, side in enumerate((-1, 1)):
        col = colors[k % len(colors)]
        s0 = c + side * (w / 2) - (pw if side > 0 else 0)
        s1 = s0 + pw
        if axis == "x":
            box(group, "Cortina", s0, y0, face + out * 0.05, s1, y1, face + out * 0.2, col, "Fabric", "cs")
        else:
            box(group, "Cortina", face + out * 0.05, y0, s0, face + out * 0.2, y1, s1, col, "Fabric", "cs")


def window_frame(group, axis, c, w, yb, yt, face, out):
    """Marco de madera de una ventana (repisa y dintel)."""
    lintel(group, axis, c, w, yt, face, out)
    if axis == "x":
        box(group, "Repisa", c - w / 2 - 0.2, yb - 0.3, face, c + w / 2 + 0.2, yb, face + out * 0.3, "Madera", "Wood", "s")
    else:
        box(group, "Repisa", face, yb - 0.3, c - w / 2 - 0.2, face + out * 0.3, yb, c + w / 2 + 0.2, "Madera", "Wood", "s")


# ----------------------------------------------------------------------------
# 1. Plataforma de piedra y escalinata
# ----------------------------------------------------------------------------
G = "Plataforma"
px0, pz0, px1, pz1 = PLAT
box(G, "Plataforma", px0, 0, pz0, px1, PLAT_Y - 0.3, pz1, "Piedra", "Brick", "p")
box(G, "Cornisa", px0 - 0.25, PLAT_Y - 0.3, pz0 - 0.25, px1 + 0.25, PLAT_Y, pz1 + 0.25, "PiedraClara", "Slate")

# Escalinata frente a la entrada (centro x = -7.5), baja hacia -Z
DOOR_C = -7.5
STEP_W = 6.0
n_steps, tread = 3, 1.2
for k in range(n_steps):
    top = PLAT_Y - k * (PLAT_Y / n_steps)
    z1 = pz0 - 0.25 - k * tread
    box(G, "Escalon", DOOR_C - STEP_W / 2, 0, z1 - tread, DOOR_C + STEP_W / 2, top, z1, "PiedraClara", "Slate")
stair_len = n_steps * tread
for sx in (DOOR_C - STEP_W / 2 - 0.8, DOOR_C + STEP_W / 2):
    wedge(G, "Alfarda", sx, 0, pz0 - 0.25 - stair_len - 0.3, sx + 0.8, PLAT_Y + 0.6, pz0 - 0.25, "N", "Piedra", "Brick")

# ----------------------------------------------------------------------------
# 2. Pisos: patio de tierra y cuartos un poco más altos
# ----------------------------------------------------------------------------
G = "Pisos"
box(G, "Patio", -11, F, -18, 22, F + 0.15, -8, "Tierra", "Ground")
box(G, "Patio", -11, F, -8, 11, F + 0.15, 6, "Tierra", "Ground")
ROOM_F = F + 0.4
box(G, "PisoCuarto", -22, F, -18, -12, ROOM_F, 6, "PisoCuarto", "Plaster")     # ala izquierda
box(G, "PisoCuarto", -22, F, 6, 22, ROOM_F, 18, "PisoCuarto", "Plaster")       # ala del fondo
box(G, "PisoCuarto", 12, F, -7, 22, ROOM_F, 6, "PisoCuarto", "Plaster")        # ala derecha
# banqueta frente a los cuartos del fondo (como en la imagen)
box(G, "Banqueta", -11, F, 4.6, 11, ROOM_F, 6, "PisoCuarto", "Plaster")

# ----------------------------------------------------------------------------
# 3. Muros
# ----------------------------------------------------------------------------
G = "Muros"
DOOR_H = F + 7.5      # alto de puertas
WIN_B, WIN_T = F + 5.0, F + 7.5

# Exteriores
north_windows = [(-15, 2.5, WIN_B, WIN_T), (15, 2.5, WIN_B, WIN_T)]
wall(G, "x", -23, 23, 18, 19, north_windows)
wall(G, "z", -19, 18, -23, -22, [(-6, 2.5, WIN_B, WIN_T), (12, 2.5, WIN_B, WIN_T)])
wall(G, "z", -8, 18, 22, 23, [(0, 2.5, WIN_B, WIN_T), (12, 2.5, WIN_B, WIN_T)])
wall(G, "x", -22, -11, -19, -18, [(-17, 3.0, WIN_B, WIN_T)])          # frente del ala izquierda
for c in (-15, 15):
    window_frame(G, "x", c, 2.5, WIN_B, WIN_T, 19, 1)
for c in (-6, 12):
    window_frame(G, "z", c, 2.5, WIN_B, WIN_T, -23, -1)
for c in (0, 12):
    window_frame(G, "z", c, 2.5, WIN_B, WIN_T, 23, 1)
window_frame(G, "x", -17, 3.0, WIN_B, WIN_T, -19, -1)

# Hacia el patio
LEFT_DOOR = (-4, 4.0, F, DOOR_H)
wall(G, "z", -18, 6, -12, -11, [LEFT_DOOR])                               # ala izquierda, cara este
lintel(G, "z", -4, 4.0, DOOR_H, -11, 1)
curtains(G, "z", -4, 4.0, F + 0.4, DOOR_H, -11, 1, ["TelaVerde", "TelaVerde"])

BACK_DOOR = (-6, 4.0, F, DOOR_H)
PORTICO = (5.5, 9.0, F, F + 8.0)
wall(G, "x", -12, 12, 6, 7, [BACK_DOOR, PORTICO])                         # ala del fondo, cara sur
lintel(G, "x", -6, 4.0, DOOR_H, 6, -1)
curtains(G, "x", -6, 4.0, ROOM_F, DOOR_H, 6, -1, ["TelaAmarilla", "TelaVerde"])
box(G, "Viga", 1 - 0.4, F + 8.0 - 0.5, 5.7, 10 + 0.4, F + 8.0 + 0.3, 6.3, "Madera", "Wood")
for cx in (3.5, 7.5):
    box(G, "Basa", cx - 0.75, ROOM_F, 6.25 - 0.75, cx + 0.75, ROOM_F + 0.5, 6.25 + 0.75, "PiedraClara", "Slate")
    box(G, "Columna", cx - 0.5, ROOM_F + 0.5, 6.25 - 0.5, cx + 0.5, F + 7.5, 6.25 + 0.5, "Madera", "Wood")
curtains(G, "x", 5.5, 9.0, ROOM_F, F + 7.5, 6, -1, ["TelaRoja", "TelaRoja"])

wall(G, "z", -7, 6, 11, 12, [(-1, 2.5, WIN_B, WIN_T)])                    # ala derecha, cara oeste
window_frame(G, "z", -1, 2.5, WIN_B, WIN_T, 11, -1)
RIGHT_DOOR = (17, 4.0, F, DOOR_H)
wall(G, "x", 11, 23, -8, -7, [RIGHT_DOOR])                                # ala derecha, cara sur
lintel(G, "x", 17, 4.0, DOOR_H, -8, -1)
curtains(G, "x", 17, 4.0, F + 0.4, DOOR_H, -8, -1, ["TelaRosa", "TelaAzul"])

# Divisiones interiores (con vanos abiertos, sin puertas)
wall(G, "x", -22, -12, 6, 7, [(-17, 4.0, F, DOOR_H)])
wall(G, "x", 12, 22, 6, 7, [(17, 4.0, F, DOOR_H)])
wall(G, "z", 7, 18, -0.5, 0.5, [(12, 4.0, F, DOOR_H)])

# Muros bajos del frente del patio
wall(G, "x", -3.5, 23, -19, -18, top=LOW_TOP)
wall(G, "z", -18, -8, 22, 23, top=LOW_TOP)
box(G, "Remate", -3.5, LOW_TOP, -19.1, 23.1, LOW_TOP + 0.3, -17.9, "Cal", "Plaster")
box(G, "Remate", 21.9, LOW_TOP, -17.9, 23.1, LOW_TOP + 0.3, -8, "Cal", "Plaster")

# ----------------------------------------------------------------------------
# 4. Pórtico de la entrada
# ----------------------------------------------------------------------------
G = "Entrada"
PZ0, PZ1 = -20.0, -17.0
P_TOP = F + 9.0
for x0, x1 in ((-11.5, -9.5), (-5.5, -3.5)):
    wall_piece(G, x0, F, PZ0, x1, F + 7.5, PZ1)
box(G, "Muro", -11.5, F + 7.5, PZ0, -3.5, P_TOP, PZ1, "Cal", "Plaster")
box(G, "Dintel", -9.9, F + 7.0, PZ0 - 0.3, -5.1, F + 7.5, PZ0, "Madera", "Wood", "s")
box(G, "Cenefa", -11.6, F + 7.7, PZ0 - 0.15, -3.4, F + 8.6, PZ1 + 0.15, "Cenefa", "Plaster")
box(G, "Remate", -11.8, P_TOP, PZ0 - 0.3, -3.2, P_TOP + 0.5, PZ1 + 0.3, "Cal", "Plaster")
curtains(G, "x", DOOR_C, 4.0, F, F + 7.0, PZ0, -1, ["TelaRoja", "TelaAmarilla"])
for k in range(3):
    x = -10.9 + k * 3.4
    add(G, "Greca", "Part", (0.6, 0.6, 0.12), (x + 0.6, F + 8.15, PZ0 - 0.2), (0, 0, math.pi / 4),
        "Greca", "Smooth", "csd")
# Marca invisible de la entrada (para los sistemas de casas del juego)
box(G, "Entrada", DOOR_C - 2, F, -21.5, DOOR_C + 2, F + 6, -20.2, "Cal", "Invisible", "ci")

# ----------------------------------------------------------------------------
# 5. Azoteas, pretil con almenas escalonadas y cenefa de grecas
# ----------------------------------------------------------------------------
G = "Azotea"
box(G, "Azotea", -23, TOP, 6, 23, TOP + ROOF, 19, "Cal", "Plaster")
box(G, "Azotea", -23, TOP, -19, -11, TOP + ROOF, 6, "Cal", "Plaster")
box(G, "Azotea", 11, TOP, -8, 23, TOP + ROOF, 6, "Cal", "Plaster")

# Contorno de la U (sentido horario visto desde arriba). Cada lado: inicio, fin.
OUTLINE = [(-23, -19), (-11, -19), (-11, 6), (11, 6), (11, -8), (23, -8), (23, 19), (-23, 19)]
R0 = TOP + ROOF
CEN0, CEN1 = TOP - 1.6, TOP - 0.3      # banda de la cenefa sobre el muro
MERLON_GAP = 3.0


def edges():
    for i in range(len(OUTLINE)):
        a, b = OUTLINE[i], OUTLINE[(i + 1) % len(OUTLINE)]
        yield a, b


def outward(a, b):
    """Normal hacia afuera de la U para el lado a->b (contorno en sentido horario visto desde arriba)."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dz)
    # con +X a la derecha y +Z hacia abajo en planta, recorrer en sentido horario deja el exterior a la izquierda
    return (dz / L, -dx / L)


for a, b in edges():
    nx, nz = outward(a, b)
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    x0, x1 = min(a[0], b[0]), max(a[0], b[0])
    z0, z1 = min(a[1], b[1]), max(a[1], b[1])
    # pretil: 0.8 de grueso, por dentro de la orilla
    if nz != 0:
        zi = a[1] - nz * PARAPET
        box(G, "Pretil", x0, R0, a[1], x1, R0 + PARAPET, zi, "Cal", "Plaster")
        box(G, "Cenefa", x0 - 0.15, CEN0, a[1], x1 + 0.15, CEN1, a[1] + nz * 0.15, "Cenefa", "Plaster", "s")
    else:
        xi = a[0] - nx * PARAPET
        box(G, "Pretil", a[0], R0, z0, xi, R0 + PARAPET, z1, "Cal", "Plaster")
        box(G, "Cenefa", a[0], CEN0, z0 - 0.15, a[0] + nx * 0.15, CEN1, z1 + 0.15, "Cenefa", "Plaster", "s")
    # almenas escalonadas (2 piezas en Detalle Alto, 1 en Bajo) y grecas en rombo
    n = max(1, int(L // MERLON_GAP))
    step = L / n
    for k in range(n):
        t = (k + 0.5) * step
        cx, cz = a[0] + ux * t, a[1] + uz * t
        mx, mz = cx - nx * PARAPET / 2, cz - nz * PARAPET / 2
        wide, thin = 1.5, PARAPET
        sx, sz = (wide, thin) if nz != 0 else (thin, wide)
        box(G, "Almena", mx - sx / 2, R0 + PARAPET, mz - sz / 2, mx + sx / 2, R0 + PARAPET + 0.8, mz + sz / 2, "Cal", "Plaster", "s")
        sx2, sz2 = (0.75, thin) if nz != 0 else (thin, 0.75)
        box(G, "Almena", mx - sx2 / 2, R0 + PARAPET + 0.8, mz - sz2 / 2, mx + sx2 / 2, R0 + PARAPET + 1.4, mz + sz2 / 2, "Cal", "Plaster", "sd")
    ng = max(1, int(L // 2.5))
    gstep = L / ng
    for k in range(ng):
        t = (k + 0.5) * gstep
        cx, cz = a[0] + ux * t, a[1] + uz * t
        gx, gz = cx + nx * 0.2, cz + nz * 0.2
        if nz != 0:
            add(G, "Greca", "Part", (0.75, 0.75, 0.1), (gx, (CEN0 + CEN1) / 2, gz), (0, 0, math.pi / 4),
                "Greca", "Smooth", "csd")
        else:
            add(G, "Greca", "Part", (0.1, 0.75, 0.75), (gx, (CEN0 + CEN1) / 2, gz), (math.pi / 4, 0, 0),
                "Greca", "Smooth", "csd")
    # línea clara bajo la cenefa
    if nz != 0:
        box(G, "Filete", x0, CEN0 - 0.25, a[1], x1, CEN0, a[1] + nz * 0.2, "Greca", "Plaster", "csd")
    else:
        box(G, "Filete", a[0], CEN0 - 0.25, z0, a[0] + nx * 0.2, CEN0, z1, "Greca", "Plaster", "csd")

# ----------------------------------------------------------------------------
# 6. Patio: fogón, vasijas y petates (aquí duerme la familia)
# ----------------------------------------------------------------------------
G = "Patio"
FX, FZ = 0.0, -6.0
box(G, "BaseFogon", FX - 1.6, F + 0.15, FZ - 1.6, FX + 1.6, F + 0.9, FZ + 1.6, "PiedraClara", "Slate")
box(G, "Ceniza", FX - 1.1, F + 0.9, FZ - 1.1, FX + 1.1, F + 1.0, FZ + 1.1, "Ceniza", "Basalt", "f")
for ang in (0, 2.094, 4.189):
    sx, sz = FX + math.cos(ang) * 0.75, FZ + math.sin(ang) * 0.75
    box(G, "Tenamaztli", sx - 0.25, F + 1.0, sz - 0.25, sx + 0.25, F + 1.6, sz + 0.25, "PiedraOscura", "Basalt", "s")
cyl(G, "Comal", FX, F + 1.6, FZ, 1.0, 0.12, "BarroOscuro", "Smooth", "s")

# petates: el lugar para dormir es el patio abierto
box(G, "Petate", -9.6, F + 0.15, -4.0, -6.4, F + 0.27, 2.5, "Petate", "Fabric")
box(G, "Petate", -5.6, F + 0.15, -4.0, -2.4, F + 0.27, 2.5, "Petate", "Fabric", "d")
cyl(G, "PetateEnrollado", -10.2, F + 0.15, -15.5, 0.45, 3.0, "Petate", "Fabric", "sd")


def pot(group, x, z, r, h, color="Barro", y=F + 0.15, flags="s"):
    cyl(group, "Vasija", x, y, z, r, h * 0.75, color, "Smooth", flags)
    cyl(group, "Vasija", x, y + h * 0.75, z, r * 0.65, h * 0.25, color, "Smooth", flags + ("d" if "d" not in flags else ""))


pot(G, -3.0, 4.0, 0.7, 1.6)
pot(G, -1.4, 4.1, 0.55, 1.2, "BarroOscuro")
pot(G, 9.6, 3.8, 0.8, 1.8)
pot(G, 8.0, 4.0, 0.55, 1.3, "BarroOscuro", flags="sd")
pot(G, 20.6, -16.6, 0.8, 1.8)
pot(G, 19.0, -16.8, 0.6, 1.3, "BarroOscuro", flags="sd")
pot(G, 2.2, -5.0, 0.5, 1.0, "BarroOscuro", flags="sd")
# metate junto al fogón
wedge(G, "Metate", 3.0, F + 0.15, -8.5, 4.2, F + 0.75, -6.5, "N", "PiedraOscura", "Basalt", "s")

# ----------------------------------------------------------------------------
# 7. Cuartos (abiertos): pocas cosas adentro
# ----------------------------------------------------------------------------
G = "Cuartos"
box(G, "Banca", -21.8, ROOM_F, 15.6, -2, ROOM_F + 1.2, 17.8, "PiedraClara", "Plaster")      # fondo izq.
box(G, "Banca", 2, ROOM_F, 15.6, 21.8, ROOM_F + 1.2, 17.8, "PiedraClara", "Plaster")        # fondo der.
box(G, "Repisa", -21.8, ROOM_F, -16, -19.8, ROOM_F + 2.5, -8, "Madera", "WoodPlanks", "s")  # ala izq.
pot(G, -20.8, -6.0, 0.6, 1.4, y=ROOM_F, flags="sd")
pot(G, 20.6, 4.2, 0.7, 1.6, y=ROOM_F, flags="s")
pot(G, 20.8, 2.4, 0.5, 1.1, "BarroOscuro", y=ROOM_F, flags="sd")
box(G, "Canasta", 13, ROOM_F, 3.5, 14.6, ROOM_F + 1.0, 5.2, "Paja", "Fabric", "sd")

# ----------------------------------------------------------------------------
# 8. Granero (cuexcomate) de techo de paja, a un lado de la casa
# ----------------------------------------------------------------------------
G = "Granero"
GX0, GX1, GZ0, GZ1 = 25.5, 31.5, -16.0, -10.0
GW_T = 0.5
box(G, "Base", GX0 - 0.3, F, GZ0 - 0.3, GX1 + 0.3, F + 0.6, GZ1 + 0.3, "PiedraOscura", "Cobblestone")
GY0, GY1 = F + 0.6, F + 5.2
box(G, "Tablas", GX0, GY0, GZ1 - GW_T, GX1, GY1, GZ1, "MaderaClara", "WoodPlanks")             # fondo
box(G, "Tablas", GX0, GY0, GZ0, GX0 + GW_T, GY1, GZ1 - GW_T, "MaderaClara", "WoodPlanks")      # oeste
box(G, "Tablas", GX1 - GW_T, GY0, GZ0, GX1, GY1, GZ1 - GW_T, "MaderaClara", "WoodPlanks")      # este
# frente con vano abierto
box(G, "Tablas", GX0 + GW_T, GY0, GZ0, 27.4, GY1, GZ0 + GW_T, "MaderaClara", "WoodPlanks")
box(G, "Tablas", 29.6, GY0, GZ0, GX1 - GW_T, GY1, GZ0 + GW_T, "MaderaClara", "WoodPlanks")
box(G, "Tablas", 27.4, GY0 + 3.6, GZ0, 29.6, GY1, GZ0 + GW_T, "MaderaClara", "WoodPlanks")
for x in (GX0, GX1 - 0.4):
    for z in (GZ0 - 0.1, GZ1 - 0.3):
        box(G, "Poste", x - 0.05, GY0, z, x + 0.45, GY1 + 0.2, z + 0.4, "Madera", "Wood", "s")
# techo a dos aguas, cumbrera a lo largo de X
RY0, RY1 = GY1, GY1 + 2.6
OV = 0.9
GZM = (GZ0 + GZ1) / 2
wedge(G, "Techo", GX0 - OV, RY0, GZ0 - OV, GX1 + OV, RY1, GZM, "N", "Paja", "Grass")
wedge(G, "Techo", GX0 - OV, RY0, GZM, GX1 + OV, RY1, GZ1 + OV, "S", "Paja", "Grass")
# hastiales (triángulos de tabla bajo el techo)
for xa in (GX0, GX1 - GW_T):
    wedge(G, "Hastial", xa, RY0, GZ0, xa + GW_T, RY1 - 0.3, GZM, "N", "MaderaClara", "WoodPlanks", "s")
    wedge(G, "Hastial", xa, RY0, GZM, xa + GW_T, RY1 - 0.3, GZ1, "S", "MaderaClara", "WoodPlanks", "s")
box(G, "Maiz", GX0 + 0.6, GY0, GZ0 + 1.6, GX1 - 0.6, GY0 + 1.6, GZ1 - 0.6, "Maiz", "Cobblestone", "s")
pot(G, 25.0, -7.5, 0.7, 1.6)
pot(G, 26.6, -7.0, 0.55, 1.2, "BarroOscuro", flags="sd")
box(G, "Canasta", 29.0, F, -8.4, 30.6, F + 1.0, -6.8, "Paja", "Fabric", "sd")


# ----------------------------------------------------------------------------
# Salida
# ----------------------------------------------------------------------------
def luau_num(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def emit_luau():
    lines = []
    for p in PARTS:
        sx, sy, sz = p["size"]
        x, y, z = p["pos"]
        rx, ry, rz = p["rot"]
        rot = ""
        if any(abs(r) > 1e-9 for r in (rx, ry, rz)):
            rot = ", rot = {%s, %s, %s}" % (f"{rx:.5f}", f"{ry:.5f}", f"{rz:.5f}")
        extra = ""
        if p["cls"] != "Part":
            extra += f', cls = "{p["cls"]}"'
        if p["shape"]:
            extra += f', shape = "{p["shape"]}"'
        if p["flags"]:
            extra += f', f = "{p["flags"]}"'
        lines.append('\t{ "%s", "%s", %s, %s, %s, %s, %s, %s, "%s", "%s"%s%s },' % (
            p["g"], p["n"], luau_num(sx), luau_num(sy), luau_num(sz),
            luau_num(x), luau_num(y), luau_num(z), p["color"], p["mat"], rot, extra))
    template = open(os.path.join(HERE, "builder_template.luau"), encoding="utf-8").read()
    colors = "\n".join(f"\t{k} = Color3.fromRGB({r}, {g}, {b})," for k, (r, g, b) in COLORS.items())
    mats = "\n".join(f'\t{k} = mat("{a}", "{b}"),' for k, (a, b) in MATERIALS.items())
    n_alto = len(PARTS)
    n_bajo = sum(1 for p in PARTS if "d" not in p["flags"])
    out = (template
           .replace("--@@COLORS@@", colors)
           .replace("--@@MATERIALS@@", mats)
           .replace("--@@PARTS@@", "\n".join(lines))
           .replace("@@N_ALTO@@", str(n_alto))
           .replace("@@N_BAJO@@", str(n_bajo)))
    return out, n_alto, n_bajo


def main():
    src, n_alto, n_bajo = emit_luau()
    with open(os.path.join(HERE, "CasaClaseBaja.luau"), "w", encoding="utf-8") as f:
        f.write(src)
    rbxmx = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
        '<Item class="ModuleScript" referent="RBX0">\n<Properties>\n'
        '<string name="Name">CasaClaseBaja</string>\n'
        f'<ProtectedString name="Source">{escape(src)}</ProtectedString>\n'
        '</Properties>\n</Item>\n</roblox>\n'
    )
    with open(os.path.join(HERE, "CasaClaseBaja.rbxmx"), "w", encoding="utf-8") as f:
        f.write(rbxmx)
    os.makedirs(os.path.join(HERE, "preview"), exist_ok=True)
    with open(os.path.join(HERE, "preview", "casa.json"), "w", encoding="utf-8") as f:
        json.dump({"colors": COLORS, "parts": PARTS}, f)
    print(f"CasaClaseBaja: {n_alto} partes (Detalle Alto), {n_bajo} (Detalle Bajo)")


if __name__ == "__main__":
    main()
