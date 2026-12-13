"""Bases 2D (Shirt/Pants clásicos de Roblox, 585x559) para los 11 roles, v2 (más elaborada).

Decisiones de Max (13-dic): nadie enseña el torso; los hombres llevan faldellín cerrado
hasta abajo de la rodilla (no taparrabo suelto); las mujeres, escote discreto.
Lo transparente deja ver el cuerpo (mismo tono de piel para todos).
Uso: python3 -I texturas2d.py <carpeta_salida>
Genera shirt_<rol>_<H|M>.png, pants_<rol>_<H|M>.png (guerreros solo _H: mismo traje) y hoja_muestra.png.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

W, H = 585, 559

TORSO = {
    "up": (231, 8, 128, 64), "front": (231, 74, 128, 128), "down": (231, 204, 128, 64),
    "r": (165, 74, 64, 128), "l": (361, 74, 64, 128), "back": (427, 74, 128, 128),
}
LIMB_R = {  # brazo derecho / pierna derecha
    "up": (217, 289, 64, 64), "down": (217, 485, 64, 64), "front": (217, 355, 64, 128),
    "l": (151, 355, 64, 128), "back": (85, 355, 64, 128), "r": (19, 355, 64, 128),
}
LIMB_L = {  # brazo izquierdo / pierna izquierda
    "up": (308, 289, 64, 64), "down": (308, 485, 64, 64), "front": (308, 355, 64, 128),
    "r": (374, 355, 64, 128), "back": (440, 355, 64, 128), "l": (506, 355, 64, 128),
}
SIDES = ("front", "r", "l", "back")
LIMBS = (LIMB_R, LIMB_L)
FACE_LIGHT = {"front": 1.0, "r": 0.9, "l": 0.9, "back": 0.94, "up": 1.04, "down": 0.8}

SKIN = (150, 98, 66, 255)
INK = (34, 26, 22, 255)
CLEAR = (0, 0, 0, 0)


def C(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def shade_color(c, k):
    return (max(0, min(255, int(c[0] * k))), max(0, min(255, int(c[1] * k))), max(0, min(255, int(c[2] * k))), c[3])


class Canvas:
    def __init__(self, seed):
        self.img = Image.new("RGBA", (W, H), CLEAR)
        self.d = ImageDraw.Draw(self.img)
        self.rnd = random.Random(seed)
        self.seed = seed

    def finish(self, regions, rough=0, weave=True, folds=True):
        """Tela: tejido, pliegues verticales y luz por cara (solo donde hay pintura)."""
        a = np.array(self.img).astype(np.float32)
        rng = np.random.default_rng(self.seed)
        for key, r in regions:
            x, y, w, h = r
            sub = a[y:y + h, x:x + w]
            mask = sub[..., 3] > 0
            if not mask.any():
                continue
            k = np.ones((h, w), np.float32) * FACE_LIGHT.get(key, 1.0)
            k *= np.linspace(1.04, 0.92, h)[:, None]
            if folds and key in SIDES:
                xs = np.arange(w)
                phase = rng.uniform(0, 6.28)
                k *= 1 + 0.05 * np.sin(xs / w * 6.28 * (2 if w <= 64 else 3) + phase)[None, :]
            if weave:
                yy, xx = np.mgrid[0:h, 0:w]
                k *= 1 - 0.035 * (((xx + yy) % 2) == 0)
                k *= 1 - 0.03 * ((yy % 4) == 0)
            if rough:
                k *= 1 + rng.normal(0, rough / 255.0, (h, w)).astype(np.float32)
                for _ in range(w // 3):
                    fx, fy = rng.integers(0, w), rng.integers(0, h)
                    k[fy:fy + rng.integers(4, 14), fx] *= 0.9
            for ch in range(3):
                sub[..., ch] = np.where(mask, np.clip(sub[..., ch] * k, 0, 255), sub[..., ch])
        self.img = Image.fromarray(a.astype(np.uint8))
        self.d = ImageDraw.Draw(self.img)

    def fill(self, r, color, y0=0, y1=None, x0=0, x1=None):
        x, y, w, h = r
        y1 = h if y1 is None else y1
        x1 = w if x1 is None else x1
        self.d.rectangle([x + x0, y + y0, x + x1 - 1, y + y1 - 1], fill=color)

    def clear(self, r, y0, y1):
        self.fill(r, CLEAR, y0, y1)

    def hline(self, r, yy, color, t=1):
        x, y, w, h = r
        self.d.rectangle([x, y + yy, x + w - 1, y + yy + t - 1], fill=color)

    def stitch(self, r, yy, color):
        x, y, w, h = r
        for xx in range(x + 1, x + w, 4):
            self.d.line([xx, y + yy, xx + 1, y + yy], fill=color)

    def fringe(self, r, yy, length, color, spacing=3):
        x, y, w, h = r
        for xx in range(x, x + w, spacing):
            ln = length + self.rnd.randint(-2, 1)
            end = y + min(h - 1, yy + ln)
            self.d.line([xx, y + yy, xx, end], fill=color)
            self.d.point((xx, end), fill=shade_color(color, 0.7))

    def greca(self, r, yy, hh, fg, bg, edge=INK):
        x, y, w, h = r
        y0 = y + yy
        self.d.rectangle([x, y0, x + w - 1, y0 + hh - 1], fill=bg)
        s = max(2, hh // 5)
        step = s * 5
        for gx in range(x - step, x + w, step):
            pts = [(gx, y0 + hh - s), (gx, y0 + s), (gx + s * 4, y0 + s), (gx + s * 4, y0 + hh - s * 2),
                   (gx + s * 2, y0 + hh - s * 2), (gx + s * 2, y0 + s * 2), (gx + s * 3, y0 + s * 2),
                   (gx + s * 3, y0 + hh - s * 2 + s - s), (gx + s, y0 + hh - s * 2), (gx + s, y0 + hh - s)]
            self.d.polygon([(min(max(px, x), x + w - 1), py) for px, py in pts], fill=fg)
        self.d.line([x, y0, x + w - 1, y0], fill=edge)
        self.d.line([x, y0 + hh - 1, x + w - 1, y0 + hh - 1], fill=edge)

    def diamonds(self, r, yy, hh, fg, bg, dot=None):
        x, y, w, h = r
        y0 = y + yy
        self.d.rectangle([x, y0, x + w - 1, y0 + hh - 1], fill=bg)
        half = hh // 2
        for gx in range(x - hh, x + w + hh, hh):
            pts = [(max(x, gx), y0 + half), (gx + half, y0 + 1), (min(x + w - 1, gx + hh), y0 + half), (gx + half, y0 + hh - 2)]
            self.d.polygon(pts, fill=fg, outline=INK)
            if dot and x <= gx + half < x + w:
                self.d.rectangle([gx + half - 1, y0 + half - 1, gx + half, y0 + half], fill=dot)
        self.d.line([x, y0, x + w - 1, y0], fill=INK)
        self.d.line([x, y0 + hh - 1, x + w - 1, y0 + hh - 1], fill=INK)

    def dots(self, r, yy, hh, fg, bg):
        x, y, w, h = r
        y0 = y + yy
        self.d.rectangle([x, y0, x + w - 1, y0 + hh - 1], fill=bg)
        rr = max(2, hh // 3)
        for gx in range(x + rr + 1, x + w - rr, rr * 3):
            cy = y0 + hh // 2
            self.d.ellipse([gx - rr, cy - rr, gx + rr, cy + rr], fill=fg, outline=INK)
        self.d.line([x, y0, x + w - 1, y0], fill=INK)
        self.d.line([x, y0 + hh - 1, x + w - 1, y0 + hh - 1], fill=INK)

    def stripe(self, r, yy, hh, color, edge=True):
        x, y, w, h = r
        self.d.rectangle([x, y + yy, x + w - 1, y + yy + hh - 1], fill=color)
        if edge and hh > 2:
            self.d.line([x, y + yy, x + w - 1, y + yy], fill=shade_color(color, 0.6))
            self.d.line([x, y + yy + hh - 1, x + w - 1, y + yy + hh - 1], fill=shade_color(color, 0.6))

    def scatter(self, r, y0, y1, kind, colors, count):
        x, y, w, h = r
        if y1 - y0 < 10:
            return
        cols = max(1, int(round(math.sqrt(count * w / max(1, (y1 - y0))))))
        rows = max(1, math.ceil(count / cols))
        for i in range(cols * rows):
            gx = x + 4 + ((i % cols) + 0.5) * (w - 8) / cols + self.rnd.uniform(-2, 2) + (4 if (i // cols) % 2 else -4)
            gy = y + y0 + 4 + ((i // cols) + 0.5) * (y1 - y0 - 8) / rows + self.rnd.uniform(-2, 2)
            gx = min(max(gx, x + 5), x + w - 6)
            c = colors[i % len(colors)]
            if kind == "flor":
                for a in range(4):
                    ang = a * math.pi / 2 + math.pi / 4
                    px, py = gx + 3 * math.cos(ang), gy + 3 * math.sin(ang)
                    self.d.ellipse([px - 2, py - 2, px + 2, py + 2], fill=c)
                self.d.ellipse([gx - 1.5, gy - 1.5, gx + 1.5, gy + 1.5], fill=C("#f2d35a"))
            elif kind == "espiral":
                self.d.arc([gx - 4, gy - 4, gx + 4, gy + 4], 0, 300, fill=c, width=2)
                self.d.arc([gx - 2, gy - 2, gx + 2, gy + 2], 120, 400, fill=c, width=1)

    def net(self, r, y0, y1, color, step=12):
        x, y, w, h = r
        span = y1 - y0
        for k in range(-span, w + span, step):
            self.d.line([x + k, y + y0, x + k + span, y + y1], fill=color)
            self.d.line([x + k, y + y1, x + k + span, y + y0], fill=color)
        self.d.rectangle([x - 20, y, x - 1, y + h], fill=CLEAR)  # nada fuera de la cara
        for gx in range(x + step // 2, x + w, step):
            for gy in range(y + y0 + step // 2, y + y1, step):
                self.d.rectangle([gx - 1, gy - 1, gx + 1, gy + 1], fill=color)

    def patch(self, r, color):
        x, y, w, h = r
        pw, ph = self.rnd.randint(12, 18), self.rnd.randint(12, 20)
        px = x + self.rnd.randint(4, max(5, w - pw - 4))
        py = y + self.rnd.randint(14, max(15, h - ph - 40))
        self.d.rectangle([px, py, px + pw, py + ph], fill=color)
        for xx in range(px, px + pw + 1, 3):
            self.d.point((xx, py), fill=INK)
            self.d.point((xx, py + ph), fill=INK)
        for yy in range(py, py + ph + 1, 3):
            self.d.point((px, yy), fill=INK)
            self.d.point((px + pw, yy), fill=INK)


def all_regions(torso_keys, limb_keys):
    regs = [(k, TORSO[k]) for k in torso_keys]
    for limb in LIMBS:
        regs += [(k, limb[k]) for k in limb_keys]
    return regs


STYLES = {
    "Emperor": dict(
        cloth="#f4f0e4", trim=[("stripe", 2, "#d8a632"), ("greca", 12, "#1f9bb0", "#f4f0e4"), ("stripe", 3, "#b8322a"),
                               ("diamonds", 10, "#2fb3c6", "#d8a632"), ("stripe", 2, "#d8a632")],
        fringe="#f4f0e4", pattern=("net", "#8fcdd6"), arm_band="#d8a632", wrist="#d8a632", wrist_gem="#2fb3c6",
        sash="#1f9bb0", knot="#d8a632", sandal="#d8a632", strap="#b07a1e", ankle_ties=True, yoke="#1f9bb0",
        apron="#1f9bb0"),
    "Noble": dict(
        cloth="#efe5cb", trim=[("stripe", 2, "#1d1b1c"), ("greca", 12, "#b8322a", "#e2b23a"), ("stripe", 3, "#1d1b1c"),
                               ("dots", 8, "#2f8c6e", "#efe5cb")],
        fringe="#e2b23a", pattern=("flor", ["#b8322a", "#2f8c6e", "#d0702a"]), arm_band="#b8322a", wrist="#e2b23a",
        sash="#b8322a", knot="#e2b23a", sandal="#8a5a2b", strap="#b8322a", ankle_ties=True, yoke="#b8322a",
        apron="#b8322a"),
    "HighPriest": dict(
        cloth="#1e1c1d", trim=[("stripe", 3, "#8e2520"), ("espiral", 12, "#d9d2bd", "#3a1412"), ("stripe", 2, "#d9d2bd"),
                               ("dots", 8, "#d9d2bd", "#1e1c1d")],
        fringe="#5b1d19", pattern=("espiral", ["#3d3839"]), sash="#8e2520", knot="#d9d2bd", sandal="#4a3020",
        strap="#2a1c14", long=True, yoke="#8e2520", apron="#8e2520"),
    "Sage": dict(
        cloth="#f3f0e7", trim=[("stripe", 3, "#1d1b1c"), ("greca", 10, "#1d1b1c", "#f3f0e7"), ("stripe", 4, "#b8322a"),
                               ("stripe", 2, "#1d1b1c")],
        fringe="#f3f0e7", pattern=("glifos", None), arm_band="#1d1b1c", sash="#b8322a", knot="#1d1b1c",
        sandal="#8a5a2b", strap="#1d1b1c", yoke="#1d1b1c", apron="#1d1b1c"),
    # Comerciantes ricos: tela azafrán con rombos y púrpura de caracol (Max), orillas anchas y adornos de oro (debajo de los Nobles).
    "Elite": dict(
        cloth="#e6ad4c", trim=[("stripe", 2, "#3b1f0e"), ("greca", 12, "#6b2d7a", "#f4efe4"), ("stripe", 3, "#b8322a"),
                               ("diamonds", 10, "#f4efe4", "#6b2d7a"), ("dots", 8, "#e07a5f", "#3b1f0e")],
        fringe="#6b2d7a", pattern=("rombos", ["#6b2d7a", "#b8322a"]), arm_band="#c9a24a", wrist="#c9a24a",
        wrist_gem="#e07a5f", sash="#6b2d7a", knot="#c9a24a", sandal="#8a5a2b", strap="#6b2d7a", ankle_ties=True,
        yoke="#6b2d7a", apron="#6b2d7a"),
    "Citizen": dict(
        cloth="#f2eee3", trim=[("stripe", 2, "#1d1b1c"), ("stripe", 5, "#b8322a"), ("stripe", 2, "#1d1b1c")],
        fringe="#f2eee3", pattern=None, sash="#b8322a", knot="#f2eee3", sandal="#a88456", strap="#7a5c34",
        yoke="#b8322a", apron="#b8322a"),
    "Peasant": dict(
        cloth="#c8b48b", trim=[("stripe", 4, "#8c7650")], fringe="#b39d73", pattern=None, rough=22,
        sash="#8c7650", knot="#8c7650", seams=True, yoke="#8c7650", apron="#a38c63"),
    "Criminal": dict(
        cloth="#8e8983", trim=[("stripe", 3, "#5e5a55")], fringe="#6e6a64", pattern=None, rough=26,
        sash="#5e5a55", knot="#5e5a55", seams=True, patches="#76716b", rope=True, yoke="#5e5a55", apron="#6e6a64"),
}


def trim(cv, r, bottom, spec):
    yy = bottom
    for item in spec:
        kind, hh = item[0], item[1]
        yy -= hh
        if kind == "stripe":
            cv.stripe(r, yy, hh, C(item[2]))
        elif kind == "greca":
            cv.greca(r, yy, hh, C(item[2]), C(item[3]))
        elif kind == "diamonds":
            cv.diamonds(r, yy, hh, C(item[2]), C(item[3]), dot=C("#f4f0e4"))
        elif kind == "dots":
            cv.dots(r, yy, hh, C(item[2]), C(item[3]))
        elif kind == "espiral":
            cv.fill(r, C(item[3]), yy, yy + hh)
            x, y, w, h = r
            for gx in range(x + 6, x + w - 4, 12):
                cy = y + yy + hh // 2
                cv.d.arc([gx - 4, cy - 4, gx + 4, cy + 4], 0, 300, fill=C(item[2]), width=2)
            cv.hline(r, yy, INK)
            cv.hline(r, yy + hh - 1, INK)
    return yy


def trim_height(spec):
    return sum(i[1] for i in spec)


def pattern(cv, r, y0, y1, st):
    p = st.get("pattern")
    if not p or y1 - y0 < 8:
        return
    kind, col = p
    x, y, w, h = r
    if kind == "net":
        tmp = Canvas(0)
        tmp.net((x, y, w, h), y0, y1, C(col), 12)
        piece = tmp.img.crop((x, y, x + w, y + h))
        base = cv.img.crop((x, y, x + w, y + h))
        mask = Image.fromarray((np.array(base)[..., 3] > 0).astype(np.uint8) * 255)
        cv.img.paste(Image.alpha_composite(base, piece), (x, y), mask)
        cv.d = ImageDraw.Draw(cv.img)
    elif kind in ("flor", "espiral"):
        n = max(2, (w * (y1 - y0)) // 300)
        cv.scatter(r, y0, y1, kind, [C(c) for c in col], n)
    elif kind == "rombos":
        for i, gy in enumerate(range(y + y0 + 7, y + y1 - 4, 14)):
            for j, gx in enumerate(range(x + 7 + (i % 2) * 7, x + w - 4, 14)):
                c = C(col[(i + j) % len(col)])
                cv.d.polygon([(gx, gy - 5), (gx + 5, gy), (gx, gy + 5), (gx - 5, gy)], fill=c, outline=INK)
                cv.d.point((gx, gy), fill=C("#f4efe4"))
    elif kind == "rayas":
        for xx in range(x + 4, x + w, 10):
            cv.d.line([xx, y + y0, xx, y + y1 - 1], fill=C(col), width=2)
    elif kind == "glifos":
        for i, gy in enumerate(range(y + y0 + 8, y + y1 - 6, 22)):
            for j, gx in enumerate(range(x + 8 + (i % 2) * 10, x + w - 6, 22)):
                c = C("#1d1b1c") if (i + j) % 2 else C("#b8322a")
                cv.d.rectangle([gx - 4, gy - 4, gx + 4, gy + 4], outline=c, width=2)
                cv.d.point((gx, gy), fill=c)


def garment(cv, r, y0, y1, st, fringe_len=5):
    """Tela con dibujo, orilla bordada y flecos entre las filas y0 y y1 de una cara."""
    cv.fill(r, C(st["cloth"]), y0, y1)
    pattern(cv, r, y0 + 4, y1 - trim_height(st["trim"]) - 6, st)
    trim(cv, r, y1 - fringe_len, st["trim"])
    if fringe_len:
        cv.fringe(r, y1 - fringe_len, fringe_len, C(st["fringe"]))


# ------------------------------------------------------------------------ camisas
# Escote de las mujeres (Max: un poco más marcado, en V o redondo).
NECK = {"Emperor": "V", "Noble": "V", "Elite": "V", "HighPriest": "O", "Sage": "O",
        "Citizen": "O", "Peasant": "O", "Criminal": "O"}


# Joyería pintada de las mujeres (Max: "un poco más de joyería"). Cuentas por clase.
JEWELS = {
    "Emperor": dict(beads=["#d8a632", "#2fb3c6"], strands=3, pendant="#2fb3c6", metal="#d8a632", armband=True, anklet=True),
    "Noble": dict(beads=["#2f8c6e", "#d8a632"], strands=3, pendant="#2f8c6e", metal="#d8a632", armband=True, anklet=True),
    "Elite": dict(beads=["#8a3d9c", "#c9a24a", "#e07a5f"], strands=3, pendant="#e07a5f", metal="#c9a24a", armband=True, anklet=True),
    "HighPriest": dict(beads=["#e9e2cf"], strands=2, pendant="#8e2520", metal=None, armband=False, anklet=False),
    "Sage": dict(beads=["#1d1b1c", "#b8322a"], strands=2, pendant="#1d1b1c", metal=None, armband=False, anklet=True),
    "Citizen": dict(beads=["#b8322a", "#f4efe4"], strands=2, pendant="#2f8c6e", metal=None, armband=False, anklet=True),
    "Peasant": dict(beads=["#8a5a2b", "#d9c49a"], strands=1, pendant=None, metal=None, armband=False, anklet=True),
}


def bead_row(cv, r, yy, colors, size=4):
    x, y, w, h = r
    for i, bx in enumerate(range(x + 1, x + w - size, size + 1)):
        c = C(colors[i % len(colors)])
        cv.d.ellipse([bx, y + yy, bx + size, y + yy + size], fill=c, outline=shade_color(c, 0.55))


def necklace(cv, role):
    j = JEWELS.get(role)
    if not j:
        return
    x, y, w, h = TORSO["front"]
    cx = x + w // 2
    for s_i in range(j["strands"]):
        depth = 34 + s_i * 7
        half = 22 + s_i * 4
        steps = 11 + s_i * 2
        for t in range(steps + 1):
            u = t / steps
            px = cx - half + 2 * half * u
            py = y + depth * math.sin(math.pi * u) ** 0.8
            c = C(j["beads"][(t + s_i) % len(j["beads"])])
            cv.d.ellipse([px - 2.5, py - 2.5, px + 2.5, py + 2.5], fill=c, outline=shade_color(c, 0.55))
    if j["pendant"]:
        py = y + 34 + (j["strands"] - 1) * 7
        pc = C(j["pendant"])
        cv.d.ellipse([cx - 6, py, cx + 6, py + 12], fill=pc, outline=INK)
        cv.d.ellipse([cx - 2, py + 4, cx + 2, py + 8], fill=C(j["metal"] or "#f4efe4"))
    # vuelta de cuentas que se ve por la espalda
    bx, by, bw, bh = TORSO["back"]
    bead_row(cv, (bx + 34, by, 60, bh), 2, j["beads"], 3)


def bracelets(cv, role):
    j = JEWELS.get(role)
    if not j:
        return
    for limb in LIMBS:
        for k in SIDES:
            r = limb[k]
            for i in range(2 if j["strands"] < 3 else 3):
                bead_row(cv, r, 92 + i * 5, j["beads"][i % len(j["beads"]):] + j["beads"][:i % len(j["beads"])])
            if j["armband"]:
                cv.stripe(r, 50, 6, C(j["metal"]))
                x, y, w, h = r
                if k == "front":
                    cv.d.ellipse([x + w // 2 - 4, y + 49, x + w // 2 + 4, y + 57], fill=C(j["pendant"]), outline=INK)


def anklets(cv, role):
    j = JEWELS.get(role)
    if not j or not j["anklet"]:
        return
    for limb in LIMBS:
        for k in SIDES:
            bead_row(cv, limb[k], 110, j["beads"])
            if j["metal"]:
                cv.stripe(limb[k], 116, 3, C(j["metal"]))


def shirt_civil(role, gender, seed):
    st = STYLES[role]
    cv = Canvas(seed)
    cloth = C(st["cloth"])
    if gender == "H":
        # Xicolli: chaqueta cerrada hasta la cadera, con lazos al frente y cuello redondo.
        bottom = 110
        for k in SIDES:
            garment(cv, TORSO[k], 0, bottom, st, 6)
        cv.fill(TORSO["up"], cloth)
        for k in ("front", "back"):
            x, y, w, h = TORSO[k]
            cv.d.arc([x + 40, y - 18, x + 88, y + 12], 0, 180, fill=C(st["yoke"]), width=4)  # cuello
        for limb in LIMBS:
            cv.fill(limb["up"], cloth)
            for k in SIDES:
                cv.fill(limb[k], cloth, 0, 16)
                cv.stripe(limb[k], 13, 4, C(st["yoke"]))
        fx, fy, fw, fh = TORSO["front"]
        mid = fx + fw // 2
        th = trim_height(st["trim"])
        cv.d.rectangle([mid - 5, fy + 10, mid + 4, fy + bottom - th - 7], fill=C(st["yoke"]))
        cv.d.line([mid - 6, fy + 10, mid - 6, fy + bottom - th - 7], fill=INK)
        cv.d.line([mid + 5, fy + 10, mid + 5, fy + bottom - th - 7], fill=INK)
        for ty in (fy + 26, fy + 48, fy + 70):
            cv.d.line([mid - 12, ty - 4, mid, ty], fill=C(st["knot"]), width=2)
            cv.d.line([mid + 12, ty - 4, mid, ty], fill=C(st["knot"]), width=2)
            cv.d.ellipse([mid - 2, ty - 2, mid + 2, ty + 2], fill=C(st["knot"]), outline=INK)
        for k in ("r", "l"):
            x, y, w, h = TORSO[k]
            cv.d.line([x + w // 2, y, x + w // 2, y + bottom - th - 7], fill=shade_color(cloth, 0.75))
    else:
        # Huipil: túnica ancha a la cadera, pechera bordada, escote en V discreto y medias mangas.
        for k in SIDES:
            garment(cv, TORSO[k], 0, 128, st, 6)
        cv.fill(TORSO["up"], cloth)
        cv.fill(TORSO["down"], cloth)
        for k in ("front", "back"):
            x, y, w, h = TORSO[k]
            cv.d.rectangle([x + 26, y, x + 101, y + 36], fill=C(st["yoke"]), outline=INK)
            cv.greca((x + 28, y + 2, 72, 32), 22, 10, C(st["fringe"]) if st["fringe"] != st["cloth"] else C("#d8a632"),
                     C(st["yoke"]))
            cv.d.rectangle([x + 32, y + 4, x + 95, y + 22], fill=cloth)
            cv.scatter((x + 32, y + 4, 64, 18), 0, 18, "flor", [C(st["yoke"])], 5)
            if k == "front":
                # escote con ribete bordado: en V o redondo según el rol (discreto)
                rib, gold = C(st["yoke"]), C("#d8a632") if st["fringe"] == st["cloth"] else C(st["fringe"])
                if NECK.get(role) == "V":
                    cv.d.polygon([(x + 48, y), (x + 80, y), (x + 64, y + 22)], fill=CLEAR)
                    cv.d.line([(x + 46, y), (x + 64, y + 25), (x + 82, y)], fill=rib, width=4)
                    cv.d.line([(x + 44, y), (x + 64, y + 28), (x + 84, y)], fill=INK, width=1)
                    cv.d.ellipse([x + 61, y + 24, x + 67, y + 30], fill=gold, outline=INK)
                else:
                    cv.d.chord([x + 44, y - 20, x + 84, y + 20], 0, 180, fill=CLEAR)
                    cv.d.arc([x + 42, y - 22, x + 86, y + 23], 0, 180, fill=rib, width=4)
                    cv.d.arc([x + 40, y - 24, x + 88, y + 25], 0, 180, fill=INK, width=1)
                    for a in range(20, 170, 25):
                        px = x + 64 + 23 * math.cos(math.radians(a))
                        py = y + 23 * math.sin(math.radians(a))
                        cv.d.ellipse([px - 1.5, py - 1.5, px + 1.5, py + 1.5], fill=gold)
        for limb in LIMBS:
            cv.fill(limb["up"], cloth)
            for k in SIDES:
                garment(cv, limb[k], 0, 46, dict(st, pattern=None, trim=[("stripe", 4, st["yoke"])]), 4)
    for limb in LIMBS:
        for k in SIDES:
            r = limb[k]
            x, y, w, h = r
            if st.get("arm_band"):
                cv.stripe(r, 52 if gender == "M" else 26, 5, C(st["arm_band"]))
            if st.get("wrist"):
                cv.stripe(r, 98, 6, C(st["wrist"]))
                if st.get("wrist_gem") and k == "front":
                    cv.d.ellipse([x + w // 2 - 3, y + 98, x + w // 2 + 3, y + 104], fill=C(st["wrist_gem"]), outline=INK)
            if st.get("rope"):
                for i in range(3):
                    yy = 90 + i * 5
                    cv.stripe(r, yy, 4, C("#b59a62"))
                    for xx in range(x + (i % 2) * 2, x + w, 4):
                        cv.d.point((xx, y + yy + 1), fill=C("#7a6438"))
    if gender == "M":
        necklace(cv, role)
        bracelets(cv, role)
    if st.get("seams"):
        for k in SIDES:
            cv.stitch(TORSO[k], 40, shade_color(cloth, 0.7))
    if st.get("patches"):
        for k in ("front", "back"):
            cv.patch(TORSO[k], C(st["patches"]))
    cv.finish(all_regions(list(SIDES) + ["up", "down"], list(SIDES) + ["up"]), rough=st.get("rough", 0))
    return cv.img


# ------------------------------------------------------------------------ pantalones
def sandals(cv, st):
    if not st.get("sandal"):
        return
    sc, strap = C(st["sandal"]), C(st.get("strap", st["sandal"]))
    for limb in LIMBS:
        for k in SIDES:
            r = limb[k]
            x, y, w, h = r
            cv.fill(r, sc, h - 5, h)
            cv.hline(r, h - 6, shade_color(sc, 0.6))
            if k == "front":
                for i in range(3):
                    cv.d.line([x + 6, y + h - 6 - i * 5, x + w - 6, y + h - 9 - i * 5], fill=strap, width=2)
                cv.d.line([x + w // 2, y + h - 6, x + w // 2, y + h - 22], fill=strap, width=2)
            elif k == "back":
                cv.fill(r, sc, h - 14, h - 5, 18, w - 18)
                cv.d.rectangle([x + 18, y + h - 14, x + w - 19, y + h - 6], outline=shade_color(sc, 0.6))
            else:
                cv.d.line([x + 4, y + h - 12, x + w - 4, y + h - 8], fill=strap, width=2)
            if st.get("ankle_ties"):
                for i in range(3):
                    yy = h - 26 - i * 6
                    cv.d.line([x, y + yy, x + w - 1, y + yy + 3], fill=strap, width=2)
        cv.fill(limb["down"], sc)


def waist(cv, st, top):
    sash = C(st["sash"])
    for k in SIDES:
        r = TORSO[k]
        cv.fill(r, sash, top, top + 12)
        cv.hline(r, top, INK)
        cv.hline(r, top + 11, INK)
        cv.stitch(r, top + 6, shade_color(sash, 0.7))
    x, y, w, h = TORSO["front"]
    kx, ky = x + w // 2, y + top + 6
    knot = C(st["knot"])
    cv.d.ellipse([kx - 6, ky - 6, kx + 6, ky + 6], fill=knot, outline=INK)
    cv.d.polygon([(kx - 4, ky + 4), (kx - 9, ky + 22), (kx - 1, ky + 20)], fill=knot, outline=INK)
    cv.d.polygon([(kx + 4, ky + 4), (kx + 9, ky + 22), (kx + 1, ky + 20)], fill=knot, outline=INK)


def pants_civil(role, gender, seed):
    st = STYLES[role]
    cv = Canvas(seed + 99)
    cloth = C(st["cloth"])
    long = st.get("long")
    for k in SIDES:
        cv.fill(TORSO[k], cloth, 94, 128)
    cv.fill(TORSO["down"], cloth)
    waist(cv, st, 96)
    if gender == "H":
        # Faldellín cerrado hasta abajo de la rodilla (o a los tobillos en sacerdotes),
        # con un delantal bordado al frente y atrás que cae un poco más.
        length = 116 if long else 84
        for limb, inner_front_right in ((LIMB_R, True), (LIMB_L, False)):
            for k in SIDES:
                garment(cv, limb[k], 0, length, st, 5)
            for k in ("front", "back"):
                x, y, w, h = limb[k]
                right_half = inner_front_right if k == "front" else not inner_front_right
                wa = w // 2 - 4
                xa = x + (w - wa if right_half else 0)
                apron = (xa, y, wa, h)
                end = min(122, length + 10)
                ac = C(st["apron"])
                cv.fill(apron, ac, 0, end)
                # orilla bordada vertical del lado de afuera y motivos en rombo
                edge_x = xa if right_half else xa + wa - 6
                cv.d.rectangle([edge_x, y, edge_x + 5, y + end - 1], fill=C(st["fringe"]) if st["fringe"] != st["cloth"] else C("#d8a632"))
                cx = xa + wa // 2 + (3 if right_half else -3)
                for my in range(y + 14, y + end - trim_height(st["trim"]) - 10, 18):
                    cv.d.polygon([(cx, my - 6), (cx + 6, my), (cx, my + 6), (cx - 6, my)], fill=C(st["cloth"]), outline=INK)
                    cv.d.rectangle([cx - 1, my - 1, cx + 1, my + 1], fill=ac)
                cv.d.rectangle([xa, y, xa + wa - 1, y + end - 1], outline=INK)
                trim(cv, apron, end - 4, st["trim"])
                cv.fringe(apron, end - 4, 4, C(st["fringe"]))
            cv.fill(limb["up"], cloth)
    else:
        # Falda (enredo) larga con franjas y pliegue.
        length = 118 if long else 108
        for limb in LIMBS:
            for k in SIDES:
                r = limb[k]
                garment(cv, r, 0, length, st, 0)
                top = length - trim_height(st["trim"])
                cv.stripe(r, top - 16, 3, C(st["yoke"]))
                cv.hline(r, length - 1, shade_color(cloth, 0.6))
            cv.fill(limb["up"], cloth)
        x, y, w, h = LIMB_L["front"]
        cv.d.line([x + 10, y, x + 6, y + length - 1], fill=shade_color(cloth, 0.65), width=2)
    sandals(cv, st)
    if gender == "M":
        anklets(cv, role)
    if st.get("patches"):
        cv.patch(LIMB_R["front"], C(st["patches"]))
    cv.finish(all_regions(list(SIDES) + ["down"], list(SIDES) + ["up"]), rough=st.get("rough", 0))
    return cv.img


# ======================================================================== guerreros
def feather_field(cv, r, base, tip, dark, size=16):
    x, y, w, h = r
    cv.d.rectangle([x, y, x + w - 1, y + h - 1], fill=dark)
    row = 0
    for yy in range(y - size // 2, y + h, size * 2 // 3):
        off = size // 2 if row % 2 else 0
        for xx in range(x - size + off, x + w, size):
            cv.d.ellipse([xx, yy, xx + size, yy + size * 1.3], fill=base, outline=INK)
            cv.d.ellipse([xx + size * 0.25, yy + size * 0.65, xx + size * 0.75, yy + size * 1.25], fill=tip)
            cv.d.line([xx + size / 2, yy + 3, xx + size / 2, yy + size * 1.2], fill=shade_color(base, 0.55))
        row += 1
    # recortar lo que se salió de la cara
    cv.img.paste(CLEAR, (x - size, y, x, y + h)) if x - size >= 0 else None


def rosettes(cv, r, base, belly=False):
    x, y, w, h = r
    cv.d.rectangle([x, y, x + w - 1, y + h - 1], fill=base)
    if belly:
        cv.d.ellipse([x + w * 0.22, y - 10, x + w * 0.78, y + h + 10], fill=C("#efd9a4"))
    n = max(3, w * h // 230)
    for _ in range(n):
        cx, cy = cv.rnd.uniform(x + 4, x + w - 4), cv.rnd.uniform(y + 2, y + h - 2)
        rr = cv.rnd.uniform(4, 6.5)
        pts = [(cx + rr * math.cos(a / 7 * 6.283 + cv.rnd.uniform(-0.3, 0.3)),
                cy + rr * math.sin(a / 7 * 6.283 + cv.rnd.uniform(-0.3, 0.3))) for a in range(7)]
        cv.d.polygon(pts, fill=C("#b56d18"))
        for a in range(5):
            ang = a / 5 * 6.283 + cv.rnd.uniform(-0.2, 0.2)
            bx, by = cx + rr * math.cos(ang), cy + rr * math.sin(ang)
            cv.d.ellipse([bx - 2, by - 2, bx + 2, by + 2], fill=INK)
        if cv.rnd.random() < 0.6:
            cv.d.ellipse([cx - 1, cy - 1, cx + 1, cy + 1], fill=INK)
    for _ in range(n // 2):
        cx, cy = cv.rnd.uniform(x + 2, x + w - 2), cv.rnd.uniform(y + 2, y + h - 2)
        cv.d.ellipse([cx - 1.5, cy - 1.5, cx + 1.5, cy + 1.5], fill=INK)


def suit(kind, part, seed):
    cv = Canvas(seed)
    if part == "shirt":
        regs = all_regions(list(SIDES) + ["up"], list(SIDES) + ["up"])
    else:
        regs = all_regions(list(SIDES) + ["down"], list(SIDES) + ["up"])
    # Pintar cada cara en su propia capa para que nada se salga a la cara vecina.
    for key, r in regs:
        layer = Canvas(cv.rnd.randint(0, 99999))
        x, y, w, h = r
        if kind == "jaguar":
            rosettes(layer, r, C("#d9962a"), belly=(key == "front" and part == "shirt" and w == 128))
        elif kind == "eagle":
            feather_field(layer, r, C("#7a5332"), C("#f1eadb"), C("#4a3220"))
            if key == "front" and w == 128 and part == "shirt":
                chest = Canvas(1)
                feather_field(chest, (x + 30, y + 12, 68, 116), C("#e9dfcc"), C("#ffffff"), C("#b8a78c"), 12)
                layer.img.paste(chest.img.crop((x + 30, y + 12, x + 98, y + 128)), (x + 30, y + 12))
                layer.d = ImageDraw.Draw(layer.img)
                layer.d.line([x + 30, y + 12, x + 30, y + 127], fill=INK)
                layer.d.line([x + 97, y + 12, x + 97, y + 127], fill=INK)
        elif kind == "general":
            feather_field(layer, r, C("#b3262a"), C("#e0b23c"), C("#6e1013"))
        cv.img.paste(layer.img.crop((x, y, x + w, y + h)), (x, y))
    cv.d = ImageDraw.Draw(cv.img)
    gold = C("#d8a632")
    trim_col = gold if kind == "general" else C("#f1ede2")
    if part == "shirt":
        for key in SIDES:
            x, y, w, h = TORSO[key]
            for xx in range(x, x + w - 4, 8):
                cv.d.polygon([(xx, y), (xx + 8, y), (xx + 4, y + 12)], fill=trim_col, outline=INK)
        for limb in LIMBS:
            for k in SIDES:
                r = limb[k]
                x, y, w, h = r
                cv.clear(r, 108, 128)  # manos
                cv.stripe(r, 96, 8, trim_col)
                for xx in range(x, x + w - 4, 6):
                    cv.d.polygon([(xx, y + 104), (xx + 6, y + 104), (xx + 3, y + 110)], fill=trim_col, outline=INK)
                if kind == "eagle" and k == "back":
                    for yy in range(y + 8, y + 88, 14):
                        cv.d.polygon([(x + 8, yy), (x + w - 8, yy), (x + w // 2, yy + 22)], fill=C("#efe7d6"), outline=INK)
        if kind == "general":
            x, y, w, h = TORSO["front"]
            cv.d.ellipse([x + 40, y + 30, x + 88, y + 78], fill=gold, outline=INK, width=2)
            cv.d.ellipse([x + 52, y + 42, x + 76, y + 66], fill=C("#2fb3c6"), outline=INK)
            for a in range(8):
                ang = a / 8 * 6.283
                cv.d.line([x + 64 + 16 * math.cos(ang), y + 54 + 16 * math.sin(ang),
                           x + 64 + 23 * math.cos(ang), y + 54 + 23 * math.sin(ang)], fill=INK, width=2)
    else:
        sash = gold if kind == "general" else C("#f1ede2")
        for k in SIDES:
            cv.stripe(TORSO[k], 98, 12, sash)
        x, y, w, h = TORSO["front"]
        cv.d.polygon([(x + 46, y + 108), (x + 82, y + 108), (x + 64, y + 127)], fill=sash, outline=INK)
        leather, lace = C("#6b4a2e"), C("#3a2616")
        for limb in LIMBS:
            for k in SIDES:
                r = limb[k]
                x, y, w, h = r
                for xx in range(x, x + w - 4, 6):
                    cv.d.polygon([(xx, y + 60), (xx + 6, y + 60), (xx + 3, y + 68)], fill=sash, outline=INK)
                cv.fill(r, leather, h - 20, h)
                for i in range(3):
                    cv.d.line([x, y + h - 18 + i * 5, x + w - 1, y + h - 15 + i * 5], fill=lace, width=2)
            cv.fill(limb["down"], leather)
    cv.finish(regs, weave=False, folds=True)
    return cv.img


def build(role, gender):
    seed = (sum(map(ord, role)) * 31 + (1 if gender == "H" else 2)) & 0xFFFF
    if role in ("General", "Eagle", "Jaguar"):
        kind = {"General": "general", "Eagle": "eagle", "Jaguar": "jaguar"}[role]
        return suit(kind, "shirt", seed), suit(kind, "pants", seed + 7)
    return shirt_civil(role, gender, seed), pants_civil(role, gender, seed)


# ======================================================================== hoja de muestra
def figure(shirt, pants, view, gender):
    fig = Image.new("RGBA", (264, 330), CLEAR)

    def face(region, src):
        x, y, w, h = region
        return src.crop((x, y, x + w, y + h))

    tk = "front" if view == "front" else "back"
    arm_a, arm_b = (LIMB_R, LIMB_L) if view == "front" else (LIMB_L, LIMB_R)
    ox, oy = 4, 64
    skin = Image.new("RGBA", (W, H), SKIN)
    torso = Image.alpha_composite(Image.alpha_composite(skin, pants), shirt)
    arms = Image.alpha_composite(skin, shirt)
    legs = Image.alpha_composite(skin, pants)
    fig.paste(face(TORSO[tk], torso), (ox + 64, oy))
    fig.paste(face(arm_a[tk], arms), (ox, oy))
    fig.paste(face(arm_b[tk], arms), (ox + 192, oy))
    fig.paste(face(arm_a[tk], legs), (ox + 64, oy + 128))
    fig.paste(face(arm_b[tk], legs), (ox + 128, oy + 128))
    d = ImageDraw.Draw(fig)
    d.rounded_rectangle([ox + 96, 6, ox + 160, oy - 2], radius=14, fill=SKIN, outline=INK)
    hair = (22, 18, 16, 255)
    if view == "front":
        d.rectangle([ox + 96, 6, ox + 160, 20], fill=hair)
        d.ellipse([ox + 112, 30, ox + 118, 36], fill=INK)
        d.ellipse([ox + 138, 30, ox + 144, 36], fill=INK)
        if gender == "M":  # trenzas (de relleno: el pelo real es 3D)
            d.rectangle([ox + 92, 12, ox + 100, 58], fill=hair)
            d.rectangle([ox + 156, 12, ox + 164, 58], fill=hair)
    else:
        d.rounded_rectangle([ox + 96, 6, ox + 160, oy - 6], radius=14, fill=hair)
    return fig


NOMBRES = {
    "Emperor": "Emperador", "Noble": "Nobles", "HighPriest": "Sumos Sacerdotes", "General": "General",
    "Eagle": "Guerreros Águila", "Jaguar": "Guerreros Jaguar", "Sage": "Grandes Sabios",
    "Elite": "Ciudadanos de Élite", "Citizen": "Ciudadanos", "Peasant": "Campesinos", "Criminal": "Criminales",
}
ORDER = ["Emperor", "Noble", "HighPriest", "General", "Eagle", "Jaguar", "Sage", "Elite", "Citizen", "Peasant", "Criminal"]


def main(out):
    os.makedirs(out, exist_ok=True)
    entries = []
    for role in ORDER:
        genders = ("H",) if role in ("General", "Eagle", "Jaguar") else ("H", "M")
        for g in genders:
            s, p = build(role, g)
            s.save(os.path.join(out, f"shirt_{role}_{g}.png"))
            p.save(os.path.join(out, f"pants_{role}_{g}.png"))
            entries.append((role, g, s, p))
    cols = 4
    cell_w, cell_h = 2 * 268 + 14, 372
    rows = math.ceil(len(entries) / cols)
    sheet = Image.new("RGB", (cols * cell_w + 20, rows * cell_h + 80), (236, 228, 210))
    sd = ImageDraw.Draw(sheet)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 20)
    big = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 28)
    sd.text((20, 18), "Vestimenta tanda 1 v2: bases 2D (frente y espalda; H = hombre, M = mujer; guerreros: mismo traje)",
            fill=(40, 30, 25), font=big)
    for i, (role, g, s, p) in enumerate(entries):
        cx = 10 + (i % cols) * cell_w
        cy = 76 + (i // cols) * cell_h
        label = NOMBRES[role] if role in ("General", "Eagle", "Jaguar") else f"{NOMBRES[role]} ({g})"
        sd.text((cx + 10, cy), label, fill=(40, 30, 25), font=font)
        for j, view in enumerate(("front", "back")):
            f = figure(s, p, view, g)
            sheet.paste(f, (cx + 10 + j * 268, cy + 30), f)
    sheet.save(os.path.join(out, "hoja_muestra.png"))
    print("ok", len(entries), "trajes")


if __name__ == "__main__":
    main(sys.argv[1])
