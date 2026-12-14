# Atlas de los locales v2 (2048 x 2048): friso del mercado, mantas, petate, letreros de fachada,
# tablero del Granero (solo íconos: el texto lo pone el juego), barro pintado y madejas.
# Uso: python3 atlas_locales.py OUTDIR   -> OUTDIR/atlas_locales.png + regiones en atlas_locales.json
import sys, os, json, random
import numpy as np
from PIL import Image, ImageDraw
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
W, H = 2048, 1024
A = Image.new('RGB', (W, H), (200, 190, 170)); D = ImageDraw.Draw(A)
REG = {}
def reg(nombre, x, y, w, h): REG[nombre] = (x, y, w, h); return (x, y, w, h)

def ruido(w, h, esc, seed):
    r = np.random.RandomState(seed); s = r.rand(max(2, h // esc), max(2, w // esc))
    return np.asarray(Image.fromarray((s * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255
def tinte(im, seed, f=0.10, esc=24):
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    a *= (1 + f * (ruido(a.shape[1], a.shape[0], esc, seed)[..., None] - 0.5) * 2 + 0.04 * (ruido(a.shape[1], a.shape[0], 3, seed + 1)[..., None] - 0.5))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
def pega(im, r, seed):
    x, y, w, h = r; A.paste(tinte(im.resize((w, h)), seed), (x, y))

# colores tomados de las fotos de Studio del mercado
ROJO = (121, 34, 25); ROJO_RODELA = (150, 20, 14); NEGRO = (20, 20, 18); AMAR = (182, 148, 32); JADE = (20, 110, 56)
TURQ = (35, 124, 96); BLANCO = (236, 230, 214); CREMA = (232, 216, 176); MADERA = (110, 74, 44)

# --- friso del mercado: 8 studs de largo x 2.4 de alto -> 1024 x 307 (2 rodelas por tramo)
def friso():
    w, h = 1024, 307; im = Image.new('RGB', (w, h), AMAR); d = ImageDraw.Draw(im)
    cy = h / 2
    for k in range(2):
        cx = 256 + k * 512
        d.ellipse([cx - 92, cy - 92, cx + 92, cy + 92], fill=ROJO_RODELA)
        d.ellipse([cx - 52, cy - 52, cx + 52, cy + 52], fill=BLANCO)
        d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=ROJO_RODELA)
        for s in (-1, 1):
            ox = cx + s * 192
            d.regular_polygon((ox, cy - 60, 34), 8, fill=JADE); d.regular_polygon((ox, cy + 60, 34), 8, fill=JADE)
        d.regular_polygon((cx + 256 if cx + 256 < w else cx - 256 + 0, cy, 40), 8, fill=JADE)
    return im
pega(friso(), reg('friso', 0, 0, 1024, 307), 1)

# --- mantas (4 diseños), 256 x 256 cada una
mantas = [((170, 40, 90), (240, 220, 180), (40, 120, 150)), ((220, 170, 40), (150, 34, 26), (28, 22, 20)),
          ((40, 120, 150), (236, 228, 210), (170, 40, 90)), ((236, 228, 210), (150, 34, 26), (90, 60, 140))]
for k, (c1, c2, c3) in enumerate(mantas):
    im = Image.new('RGB', (512, 512), c2); d = ImageDraw.Draw(im)
    for y in range(0, 512, 128):
        d.rectangle([0, y, 512, y + 30], fill=c1)
        for x in range(0, 512, 64): d.polygon([(x, y + 80), (x + 32, y + 50), (x + 64, y + 80), (x + 32, y + 110)], fill=c3)
    d.rectangle([0, 0, 18, 512], fill=c1); d.rectangle([494, 0, 512, 512], fill=c1)
    pega(im, reg('manta%d' % k, 1024 + k * 256, 0, 256, 256), 30 + k)

# --- petate (palma tejida), 256 x 256
def petate():
    im = Image.new('RGB', (512, 512), (196, 164, 100)); d = ImageDraw.Draw(im)
    for i in range(0, 512, 32):
        for j in range(0, 512, 32):
            if ((i + j) // 32) % 2:
                d.rectangle([i, j, i + 31, j + 31], fill=(176, 142, 82))
                d.line([(i, j + 16), (i + 31, j + 16)], fill=(150, 118, 64), width=2)
            else:
                d.line([(i + 16, j), (i + 16, j + 31)], fill=(150, 118, 64), width=2)
    d.rectangle([0, 0, 511, 511], outline=(130, 96, 50), width=14)
    return im
pega(petate(), reg('petate', 1024, 256, 256, 256), 40)

# --- madejas de hilo teñido (franjas verticales), 256 x 256
def madejas():
    im = Image.new('RGB', (256, 256)); d = ImageDraw.Draw(im)
    cols = [(178, 30, 50), (40, 70, 150), (220, 170, 40), (236, 230, 214), (30, 120, 80), (120, 50, 120), (200, 90, 30), (178, 30, 50)]
    for k, c in enumerate(cols):
        d.rectangle([k * 32, 0, k * 32 + 31, 256], fill=c)
        for y in range(0, 256, 6): d.line([(k * 32, y), (k * 32 + 31, y + 3)], fill=tuple(int(v * 0.85) for v in c))
    return im
pega(madejas(), reg('madejas', 1280, 256, 256, 256), 41)

# --- barro pintado (ollas y cántaros de la tienda): banda crema con grecas y puntos rojos, 256 x 256
def barro():
    im = Image.new('RGB', (512, 512), (172, 96, 58)); d = ImageDraw.Draw(im)
    d.rectangle([0, 190, 512, 250], fill=(236, 220, 190)); d.rectangle([0, 262, 512, 272], fill=(40, 30, 26))
    for x in range(0, 512, 64):
        d.ellipse([x + 20, 202, x + 44, 238], fill=(150, 34, 26))
        d.line([(x, 290), (x + 32, 320), (x + 64, 290)], fill=(236, 220, 190), width=6)
    d.rectangle([0, 120, 512, 130], fill=(40, 30, 26))
    return im
pega(barro(), reg('barro_pintado', 1536, 0, 256, 256), 42)
# barro crudo (piezas secándose en el taller)
im = Image.new('RGB', (256, 256), (196, 150, 112)); pega(im, reg('barro_crudo', 1792, 0, 256, 256), 43)
# tela cruda / algodón
im = Image.new('RGB', (256, 256), (238, 232, 216)); d = ImageDraw.Draw(im)
for y in range(0, 256, 4): d.line([(0, y), (256, y)], fill=(226, 218, 200))
pega(im, reg('algodon', 1536, 256, 256, 256), 44)
# tablas de madera (para que los letreros y repisas no sean lisos)
def tablas():
    im = Image.new('RGB', (256, 256), MADERA); d = ImageDraw.Draw(im); r = random.Random(3)
    for y in range(0, 256, 64):
        d.line([(0, y), (256, y)], fill=(70, 46, 26), width=4)
        for k in range(30):
            yy = y + r.randint(6, 58); d.line([(0, yy), (256, yy + r.randint(-3, 3))], fill=(96 + r.randint(-10, 10), 64, 38), width=1)
    return im
pega(tablas(), reg('tablas', 1792, 256, 256, 256), 45)

# --- letreros de fachada: 20 x 4.6 studs -> 1024 x 236 cada uno. Centro liso (el nombre lo pone el juego,
# traducible) y un medallón pintado en cada punta.
def medallon(d, cx, cy, clave, r=88):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=BLANCO, outline=NEGRO, width=5)
    d.ellipse([cx - r + 10, cy - r + 10, cx + r - 10, cy + r - 10], outline=ROJO, width=6)
    if clave == 'granero':
        for i in range(-2, 3): d.ellipse([cx + i * 20 - 13, cy - 52 + abs(i) * 8, cx + i * 20 + 13, cy + 44 - abs(i) * 8], fill=(234, 190, 50), outline=NEGRO, width=3)
        d.polygon([(cx - 54, cy + 54), (cx, cy + 16), (cx + 54, cy + 54)], fill=(90, 140, 50), outline=NEGRO)
    elif clave == 'herramientas':
        d.line([(cx - 44, cy + 52), (cx + 36, cy - 44)], fill=(120, 80, 44), width=14)
        d.polygon([(cx + 18, cy - 62), (cx + 62, cy - 36), (cx + 44, cy - 8), (cx + 8, cy - 36)], fill=(30, 30, 36), outline=NEGRO)
        d.line([(cx - 52, cy - 36), (cx + 26, cy + 52)], fill=(120, 80, 44), width=11)
        d.polygon([(cx - 62, cy - 54), (cx - 36, cy - 62), (cx - 40, cy - 30)], fill=(30, 30, 36))
    elif clave == 'textiles':
        for i in range(5): d.rectangle([cx - 52, cy - 52 + i * 21, cx + 52, cy - 36 + i * 21], fill=[(170, 40, 90), (40, 120, 150), (220, 170, 40), (170, 40, 90), (40, 120, 150)][i])
        for i in range(-2, 3): d.line([(cx + i * 21, cy - 54), (cx + i * 21, cy + 52)], fill=BLANCO, width=3)
    else:
        d.polygon([(cx - 26, cy - 54), (cx + 26, cy - 54), (cx + 19, cy - 36), (cx + 52, cy), (cx + 35, cy + 48), (cx - 35, cy + 48), (cx - 52, cy), (cx - 19, cy - 36)], fill=(176, 92, 52), outline=NEGRO)
        d.line([(cx - 50, cy + 2), (cx + 50, cy + 2)], fill=BLANCO, width=6)
for k, clave in enumerate(('granero', 'herramientas', 'textiles', 'ceramica')):
    w, h = 1024, 236; im = Image.new('RGB', (w, h), CREMA); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w - 1, h - 1], fill=ROJO); d.rectangle([14, 14, w - 15, h - 15], fill=CREMA)
    d.rectangle([24, 24, w - 25, h - 25], outline=NEGRO, width=3)
    for x in range(40, w - 40, 36): d.rectangle([x, 30, x + 18, 38], fill=JADE); d.rectangle([x, h - 39, x + 18, h - 31], fill=JADE)
    medallon(d, 118, h // 2, clave, 84); medallon(d, w - 118, h // 2, clave, 84)
    pega(im, reg('letrero_' + clave, 0, 320 + k * 240, 1024, 236), 50 + k)

# --- tablero de existencias del Granero: 10 x 7 studs -> 640 x 448. Íconos a la DERECHA (el texto del juego
# va alineado a la izquierda): 5 renglones en 0.17 .. 0.84 de alto, como reparte GraneroService.
def tablero():
    w, h = 640, 448; im = Image.new('RGB', (w, h), (214, 186, 140)); d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w - 1, h - 1], outline=(96, 62, 34), width=12)
    d.line([(24, int(0.11 * h)), (w - 24, int(0.11 * h))], fill=(150, 40, 30), width=4)
    d.line([(24, int(0.905 * h)), (w - 24, int(0.905 * h))], fill=(150, 40, 30), width=3)
    filas = [0.17 + (0.84 - 0.17) * i / 4 for i in range(5)]
    cx = int(0.9 * w)
    for i, fy in enumerate(filas):
        cy = int(fy * h); r = 26
        if i == 0:   # maíz
            d.ellipse([cx - 14, cy - r, cx + 14, cy + r], fill=(234, 190, 50), outline=NEGRO, width=2)
            d.polygon([(cx - 22, cy + r), (cx, cy - 4), (cx + 22, cy + r)], fill=(110, 160, 60))
        elif i == 1:  # frijol
            for s in (-1, 1): d.ellipse([cx + s * 13 - 12, cy - 10, cx + s * 13 + 12, cy + 10], fill=(50, 30, 30), outline=NEGRO)
        elif i == 2:  # calabaza
            d.ellipse([cx - 24, cy - 20, cx + 24, cy + 22], fill=(110, 160, 70), outline=NEGRO, width=2)
            d.line([(cx, cy - 20), (cx, cy + 22)], fill=(70, 110, 40), width=2); d.rectangle([cx - 3, cy - 28, cx + 3, cy - 18], fill=(90, 70, 40))
        elif i == 3:  # chile
            d.polygon([(cx - 22, cy - 12), (cx + 18, cy - 6), (cx + 4, cy + 22)], fill=(200, 40, 30), outline=NEGRO)
            d.rectangle([cx - 26, cy - 18, cx - 16, cy - 8], fill=(60, 120, 40))
        else:         # chía: espiga morada y semillas grises
            d.line([(cx, cy + 24), (cx, cy - 24)], fill=(70, 110, 50), width=4)
            for j in range(5): d.ellipse([cx - 9, cy - 24 + j * 8, cx + 9, cy - 16 + j * 8], fill=(120, 70, 150))
            for j in range(4): d.ellipse([cx + 14 + (j % 2) * 7, cy + 4 + (j // 2) * 7, cx + 19 + (j % 2) * 7, cy + 9 + (j // 2) * 7], fill=(110, 110, 110))
        d.line([(24, cy + 34), (w - 24, cy + 34)], fill=(190, 160, 116), width=2)
    return im
pega(tablero(), reg('tablero_granero', 1024, 512, 640, 448), 60)

# --- muestras de color liso (tintes, granos) 64 x 64 en la última fila
lisos = {'tinte_rojo': (160, 20, 40), 'tinte_azul': (30, 50, 130), 'tinte_amarillo': (220, 170, 30), 'grano_maiz': (230, 186, 60),
         'grano_frijol': (54, 32, 30), 'grano_calabaza': (226, 214, 160), 'grano_chile': (176, 36, 26), 'grano_chia': (120, 114, 110),
         'lasca': (30, 30, 36), 'agua': (60, 90, 80), 'olote': (210, 180, 120), 'brasa': (230, 90, 30)}
for k, (n, c) in enumerate(lisos.items()):
    pega(Image.new('RGB', (64, 64), c), reg(n, 1680 + (k % 4) * 90, 530 + (k // 4) * 90, 64, 64), 70 + k)

A.save(os.path.join(OUT, 'atlas_locales.png'))
json.dump({k: [v[0] / W, 1 - (v[1] + v[3]) / H, (v[0] + v[2]) / W, 1 - v[1] / H] for k, v in REG.items()}, open(os.path.join(OUT, 'atlas_locales.json'), 'w'), indent=0)
print('ok', len(REG))
