# Atlas de la planta de chia (2048 dibujado, se guarda a 1024). Mismo estilo que atlas.py de plantas_v3.
# Uso: python3 atlas_chia.py OUT.png
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 2048
REG = {
    'hojas':   (0, 0, 1024, 1024),      # 4 hojas de 512 (2x2)
    'espiga':  (1024, 0, 1536, 1024),   # espiga en flor (morada)
    'espiga2': (1536, 0, 2048, 1024),   # espiga madurando (cáliz verde-pardo con poco morado)
    'mata':    (0, 1024, 1024, 2048),   # silueta de ramas con hojas (relleno)
    'solidos': (1024, 1024, 1536, 1536),
    # objetos (bolsita, costal, jicara): mismas texturas que atlas_objetos.png de objetos_v1
    'tela':     (1536, 1024, 2048, 1152),  # manta de la bolsita con franja morada
    'semillas': (1536, 1152, 2048, 1536),  # semillas de chia sueltas
    'ixtle':    (1024, 1536, 1536, 2048),
    'jicara':   (1536, 1536, 2048, 2048),
}
OBJ_ATLAS = '/mnt/project-files/agricultura/objetos_v1/atlas_objetos.png'
SOL = ['tallo', 'tallo_osc', 'morado', 'semilla', 'semilla_clara', 'gel', 'jicara', 'jicara_osc',
       'costal', 'costal_osc', 'amarre', 'tierra', 'hoja_osc', 'blanco', 'negro', 'barro']
COL = {'tallo': (86, 118, 52), 'tallo_osc': (62, 86, 40), 'morado': (92, 70, 150), 'semilla': (70, 66, 62),
       'semilla_clara': (150, 140, 126), 'gel': (178, 176, 160), 'jicara': (120, 74, 36), 'jicara_osc': (80, 46, 22),
       'costal': (176, 150, 104), 'costal_osc': (132, 108, 72), 'amarre': (150, 128, 84), 'tierra': (74, 52, 36),
       'hoja_osc': (44, 76, 32), 'blanco': (226, 220, 204), 'negro': (20, 20, 20), 'barro': (150, 86, 52)}

def ruido(w, h, escala, seed):
    r = np.random.RandomState(seed)
    small = r.rand(max(2, h // escala), max(2, w // escala))
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im).astype(np.float32) / 255.0

def tinte(img, seed, fuerza=0.18, escala=24):
    a = np.asarray(img).astype(np.float32)
    n = ruido(a.shape[1], a.shape[0], escala, seed)[..., None] - 0.5
    f = ruido(a.shape[1], a.shape[0], 4, seed + 1)[..., None] - 0.5
    a[..., :3] *= (1 + fuerza * n * 2 + 0.06 * f)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')

A = Image.new('RGBA', (N, N), (0, 0, 0, 0))

def contorno_hoja(cx, base_y, L, W, dientes=14, seed=0):
    """Hoja ovada aserrada: base abajo (base_y), punta arriba."""
    r = random.Random(seed); izq, der = [], []
    for i in range(121):
        t = i / 120
        ancho = W * math.sin(math.pi * min(1, t ** 0.8)) * (1 - 0.25 * t) * (0.25 + 0.75 * min(1, t * 4))
        diente = 0.028 * W * max(0, math.sin(t * dientes * math.pi)) ** 3 * (0.3 + t) if 0.08 < t < 0.95 else 0
        y = base_y - t * L
        izq.append((cx - ancho / 2 - diente, y)); der.append((cx + ancho / 2 + diente, y))
    return izq + der[::-1]

def hojas():
    x0, y0, _, _ = REG['hojas']
    tonos = [(66, 112, 44), (78, 124, 50), (56, 100, 38), (88, 128, 56)]
    for k, col in enumerate(tonos):
        im = Image.new('RGBA', (512, 512), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
        L, W = 488, 300
        d.polygon(contorno_hoja(256, 506, L, W, dientes=24 + 2 * k, seed=k), fill=col + (255,))
        cv = tuple(min(255, int(c * 1.4)) for c in col) + (255,)
        d.line([(256, 508), (256, 40)], fill=cv, width=6)
        for j in range(7):
            y = 450 - j * 56
            for sg in (-1, 1):
                d.line([(256, y), (256 + sg * (120 - j * 12), y - 70)], fill=tuple(min(255, int(c * 1.22)) for c in col) + (255,), width=3)
        a = np.asarray(im).astype(np.float32)
        xs = np.linspace(-1, 1, 512)[None, :]; ys = np.linspace(0, 1, 512)[:, None]
        a[..., :3] *= (1.1 - 0.22 * np.abs(xs) - 0.05 * ys)[..., None]
        # rugosidad (hoja de chia: algo arrugada)
        a[..., :3] *= (1 + 0.09 * (ruido(512, 512, 6, 40 + k)[..., None] - 0.5))
        A.paste(tinte(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA'), 80 + k, 0.1, 20), (x0 + (k % 2) * 512, y0 + (k // 2) * 512))

def espiga(nombre, seed, flor=True):
    x0, y0, x1, y1 = REG[nombre]; w, h = x1 - x0, y1 - y0
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r = random.Random(seed)
    cx = w / 2
    d.line([(cx, h - 2), (cx, 40)], fill=(80, 110, 48, 255), width=12)
    # verticilos (anillos) de flores, más juntos y chicos hacia la punta
    y = h - 60; k = 0
    while y > 50:
        t = 1 - y / h
        ancho = 150 * (1 - 0.55 * t) + r.uniform(-8, 8)
        for i in range(14):
            u = (i / 13) * 2 - 1
            px = cx + u * ancho / 2 + r.uniform(-6, 6); py = y + r.uniform(-14, 10) - abs(u) * 10
            # cáliz
            cal = (int(r.uniform(70, 96)), int(r.uniform(104, 126)), int(r.uniform(44, 58)), 255) if flor else \
                  (int(r.uniform(104, 130)), int(r.uniform(104, 120)), int(r.uniform(56, 70)), 255)
            d.ellipse([px - 14, py - 18, px + 14, py + 12], fill=cal)
            if flor and r.random() < 0.9:
                mor = (int(r.uniform(84, 112)), int(r.uniform(52, 80)), int(r.uniform(150, 196)), 255)
                fx = px + r.uniform(-6, 6); fy = py - 18
                d.ellipse([fx - 16, fy - 20, fx + 16, fy + 8], fill=mor)
                d.ellipse([fx - 4, fy - 2, fx + 4, fy + 5], fill=(196, 180, 226, 255)) if r.random() < 0.4 else None
            elif not flor and r.random() < 0.15:
                fx = px + r.uniform(-4, 4); fy = py - 14
                d.ellipse([fx - 8, fy - 10, fx + 8, fy + 4], fill=(110, 92, 150, 255))
        y -= 52 - 22 * t; k += 1
    # botón de la punta
    d.ellipse([cx - 22, 24, cx + 22, 76], fill=(84, 110, 52, 255) if not flor else (104, 92, 170, 255))
    A.paste(tinte(im, seed + 3, 0.12, 20), (x0, y0))

def mata():
    x0, y0, x1, y1 = REG['mata']; w, h = x1 - x0, y1 - y0
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r = random.Random(7)
    def hoja(x, y, ang, L, col):
        pts = contorno_hoja(0, 0, L, L * 0.62, dientes=10)
        ca, sa = math.cos(ang), math.sin(ang)
        d.polygon([(x + (py * -1) * ca - px * sa, y + (py * -1) * sa + px * ca) for px, py in pts], fill=col)
    def rama(x, y, a, L, gros, niv, osc):
        seg = 7
        for s in range(seg):
            a += r.uniform(-0.08, 0.08)
            nx, ny = x + math.cos(a) * L / seg, y + math.sin(a) * L / seg
            d.line([(x, y), (nx, ny)], fill=(78, 106, 48, 255), width=max(3, int(gros)))
            x, y = nx, ny
            for lado in (-1, 1):  # hojas opuestas
                g = r.uniform(0.85, 1.1) * osc
                col = (int(r.uniform(56, 76) * g), int(r.uniform(98, 120) * g), int(r.uniform(36, 50) * g), 255)
                hoja(x, y, a + lado * r.uniform(0.9, 1.3), r.uniform(70, 100) * (1 - 0.4 * s / seg), col)
            if niv < 1 and s in (2, 4) and r.random() < 0.85:
                rama(x, y, a + r.choice((-1, 1)) * r.uniform(0.35, 0.6), L * 0.6, gros * 0.7, niv + 1, osc)
        # espiguita morada en la punta
        for i in range(6):
            px, py = x + math.cos(a) * i * 12, y + math.sin(a) * i * 12
            d.ellipse([px - 10, py - 10, px + 10, py + 10], fill=(int(100 * osc + 10), int(84 * osc), int(176 * osc + 20), 255))
    for capa, osc in ((0, 0.55), (1, 0.85)):
        for j in range(6):
            rama(w / 2 + r.uniform(-30, 30), h - 4, -math.pi / 2 + (j - 2.5) * 0.15 + r.uniform(-0.06, 0.06), h * r.uniform(0.6, 0.82), 9, 0, osc)
    A.paste(tinte(im, 9, 0.14, 24), (x0, y0))

def solidos():
    x0, y0, _, _ = REG['solidos']
    for i, n in enumerate(SOL):
        cx, cy = x0 + (i % 4) * 128, y0 + (i // 4) * 128
        im = Image.new('RGBA', (128, 128), COL[n] + (255,))
        if n in ('semilla', 'semilla_clara'):  # moteado de semillas de chia
            dd = ImageDraw.Draw(im); rr = random.Random(i)
            for _ in range(140):
                px, py = rr.uniform(0, 128), rr.uniform(0, 128); g = rr.uniform(0.6, 1.5)
                c = tuple(min(255, int(v * g)) for v in COL[n])
                dd.ellipse([px - 3, py - 2, px + 3, py + 2], fill=c + (255,))
        A.paste(tinte(im, 60 + i, 0.08, 16), (cx, cy))

def de_objetos(nombre_obj, celda):
    # celda (fila, col) en la rejilla 4x4 de atlas_objetos.png (1024 -> celdas de 256)
    im = Image.open(OBJ_ATLAS).convert('RGBA')
    f, c = celda; q = im.size[0] // 4
    x0, y0, x1, y1 = REG[nombre_obj]
    A.paste(im.crop((c * q, f * q, (c + 1) * q, (f + 1) * q)).resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))

def tela():
    x0, y0, x1, y1 = REG['tela']; w, h = x1 - x0, y1 - y0
    im = Image.open(OBJ_ATLAS).convert('RGBA'); q = im.size[0] // 4
    base = im.crop((2 * q, 0, 3 * q, q)).resize((512, 512), Image.LANCZOS).crop((0, 0, w, h))  # manta
    d = ImageDraw.Draw(base)
    for yy, hh, col in ((84, 14, (92, 70, 150)), (102, 5, (60, 44, 110)), (70, 5, (60, 44, 110))):
        d.rectangle([0, yy, w, yy + hh], fill=col + (255,))
    for xx in range(0, w, 32):  # grequita de puntos
        d.ellipse([xx + 12, 88, xx + 20, 96], fill=(226, 220, 204, 255))
    A.paste(tinte(base, 5, 0.06, 16), (x0, y0))

def semillas():
    x0, y0, x1, y1 = REG['semillas']; w, h = x1 - x0, y1 - y0
    im = Image.new('RGBA', (w, h), (40, 38, 36, 255)); d = ImageDraw.Draw(im); r = random.Random(17)
    for _ in range(5200):
        x, y = r.uniform(-6, w + 6), r.uniform(-6, h + 6); a = r.uniform(0, math.pi)
        L, Wd = 11 * r.uniform(0.85, 1.15), 7.5 * r.uniform(0.85, 1.1)
        g = r.choice([(84, 80, 74), (110, 104, 96), (62, 58, 54), (150, 142, 128), (124, 112, 98)])
        f = r.uniform(0.85, 1.15); c = tuple(min(255, int(v * f)) for v in g)
        pts = [(x + math.cos(a) * L / 2 * math.cos(t) - math.sin(a) * Wd / 2 * math.sin(t),
                y + math.sin(a) * L / 2 * math.cos(t) + math.cos(a) * Wd / 2 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 10)]
        d.polygon(pts, fill=c + (255,))
        if r.random() < 0.5:
            d.ellipse([x - 2, y - 1.5, x + 1, y + 1], fill=tuple(min(255, int(v * 1.4)) for v in c) + (255,))
    A.paste(im, (x0, y0))

if __name__ == '__main__':
    tela(); semillas(); de_objetos('ixtle', (0, 1)); de_objetos('jicara', (2, 3))
    hojas(); espiga('espiga', 21, True); espiga('espiga2', 33, False); mata(); solidos()
    arr = np.asarray(A).astype(np.float32)
    rgb = arr[..., :3].copy(); al = arr[..., 3:4] / 255
    blur = np.asarray(Image.fromarray(np.clip(rgb * al, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10))).astype(np.float32)
    wb = np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10))).astype(np.float32)[..., None] / 255
    fill = blur / np.maximum(wb, 1e-3)
    arr[..., :3] = rgb * al + fill * (1 - al)
    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA').resize((1024, 1024), Image.LANCZOS)
    out.save(sys.argv[1]); print('ok', sys.argv[1])
