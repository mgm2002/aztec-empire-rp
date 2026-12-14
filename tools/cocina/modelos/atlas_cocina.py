# Atlas 2048 (se guarda a 1024) de la cocina: platillos, comal, olla y puesto de comida.
# Rejilla de 4x4 celdas de 512. Uso: python3 atlas_obj.py OUT.png
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N = 2048; C = 512
REG = {}
NOMBRES = [['madera', 'manta', 'petate', 'toldo'],
           ['tortilla', 'totomoxtle', 'nopal', 'atole'],
           ['guisado', 'barro', 'barro_negro', 'letrero'],
           ['cesteria', 'piedra', 'tamal', 'solidos']]
for i, fila in enumerate(NOMBRES):
    for j, n in enumerate(fila):
        REG[n] = (j * C, i * C, (j + 1) * C, (i + 1) * C)
SOL = ['cordon', 'hoja_verde', 'tuna', 'totomoxtle', 'chile_rojo', 'chile_verde', 'chile_seco', 'frijol',
       'ceniza', 'carne_calab', 'brasa', 'hueso', 'madera_osc', 'cobre', 'negro', 'blanco']
COL = {'cordon': (150, 120, 76), 'hoja_verde': (70, 120, 44), 'tuna': (178, 28, 84), 'totomoxtle': (206, 186, 132),
       'chile_rojo': (150, 22, 14), 'chile_verde': (52, 92, 30), 'chile_seco': (92, 18, 12), 'frijol': (52, 30, 30),
       'ceniza': (120, 116, 108), 'carne_calab': (224, 150, 44), 'brasa': (240, 110, 30), 'hueso': (210, 200, 170),
       'madera_osc': (78, 52, 32), 'cobre': (168, 98, 54), 'negro': (20, 20, 20), 'blanco': (236, 232, 222)}
TELAS = [(214, 168, 46), (44, 36, 40), (74, 110, 52), (164, 40, 30)]  # maiz, frijol, calabaza, chile

def ruido(w, h, escala, seed):
    r = np.random.RandomState(seed)
    small = r.rand(max(2, h // escala), max(2, w // escala))
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im).astype(np.float32) / 255.0

def a_img(col, alfa=None):
    h, w = col.shape[:2]
    a = np.zeros((h, w, 4), np.float32); a[..., :3] = col; a[..., 3] = 255 if alfa is None else alfa
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')

def tinte(img, seed, fuerza=0.18, escala=24):
    a = np.asarray(img).astype(np.float32)
    n = ruido(a.shape[1], a.shape[0], escala, seed)[..., None] - 0.5
    f = ruido(a.shape[1], a.shape[0], 4, seed + 1)[..., None] - 0.5
    a[..., :3] *= (1 + fuerza * n * 2 + 0.06 * f)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')

A = Image.new('RGBA', (N, N), (0, 0, 0, 0))
def pega(nombre, img): A.paste(img, REG[nombre][:2])
xs = np.linspace(0, 1, C)[None, :]; ys = np.linspace(0, 1, C)[:, None]
uno = np.ones((C, C, 1))

def tejido(base, hilos, contraste, seed, grueso=0.0):
    u = 0.5 + 0.5 * np.cos(xs * math.pi * 2 * hilos); v = 0.5 + 0.5 * np.cos(ys * math.pi * 2 * hilos)
    cel = ((np.floor(xs * hilos * 2) + np.floor(ys * hilos * 2)) % 2)
    t = np.where(cel > 0, u, v) * 0.6 + 0.4 * (u * v)
    irr = ruido(C, C, 6, seed) - 0.5
    col = np.array(base) * uno * (1 - contraste / 2 + contraste * t[..., None] + grueso * irr[..., None])
    return col

def madera():
    w = ruido(C, C, 3, 5)
    vetas = 0.5 + 0.5 * np.sin(xs * 90 + w * 6 + ruido(C, C, 60, 6) * 8)
    vetas = vetas ** 3
    col = np.array([132, 92, 56]) * uno * (1.0 - 0.35 * vetas[..., None]) * (0.92 + 0.12 * ruido(C, C, 2, 7)[..., None])
    pega('madera', tinte(a_img(col), 8, 0.1))

def manta():
    col = tejido((214, 204, 180), 70, 0.18, 15, 0.1)
    pega('manta', tinte(a_img(col), 16, 0.1, 30))

def masa():
    g = ruido(C, C, 3, 41) * 0.5 + ruido(C, C, 20, 42) * 0.5
    col = np.array([222, 198, 132]) * uno * (0.8 + 0.3 * g[..., None])
    pega('masa', tinte(a_img(col), 43, 0.06, 30))

def barro():
    g = ruido(C, C, 3, 61) * 0.5 + ruido(C, C, 30, 62) * 0.5
    col = np.array([168, 92, 54]) * uno * (0.8 + 0.3 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img)
    # banda bruñida con grecas negras arriba (para la orilla del cajete)
    d.rectangle([0, 0, C, 70], fill=(132, 60, 36, 255))
    for x in range(0, C, 64):
        d.line([(x + 8, 60), (x + 8, 20), (x + 40, 20), (x + 40, 44), (x + 24, 44)], fill=(30, 20, 18, 255), width=6)
    d.line([(0, 72), (C, 72)], fill=(30, 20, 18, 255), width=5)
    pega('barro', tinte(img.filter(ImageFilter.GaussianBlur(0.8)), 63, 0.08))

def jicara():
    g = ruido(C, C, 4, 71)
    col = np.array([116, 40, 26]) * uno * (0.85 + 0.25 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img)
    # interior (mitad inferior de la celda): natural, claro
    d.rectangle([0, 300, C, C], fill=(200, 160, 100, 255))
    # flores amarillas pintadas en la parte de fuera
    r = random.Random(72)
    for x in range(30, C, 85):
        y = 150 + r.randint(-15, 15)
        for k in range(5):
            a = k * 2 * math.pi / 5
            d.ellipse([x + math.cos(a) * 14 - 10, y + math.sin(a) * 14 - 10, x + math.cos(a) * 14 + 10, y + math.sin(a) * 14 + 10], fill=(222, 170, 40, 255))
        d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(40, 90, 70, 255))
    d.line([(0, 40), (C, 40)], fill=(222, 170, 40, 255), width=8); d.line([(0, 260), (C, 260)], fill=(222, 170, 40, 255), width=8)
    pega('jicara', tinte(img.filter(ImageFilter.GaussianBlur(0.8)), 73, 0.1))

def cesteria():
    t = 18
    u = (np.floor(xs * t) % 2); v = (np.floor(ys * t * 1.5) % 2)
    cel = (u + v) % 2
    sh = 0.5 + 0.5 * np.cos(xs * math.pi * 2 * t) * np.where(cel > 0, 1, 0) + 0.5 * np.cos(ys * math.pi * 3 * t) * np.where(cel > 0, 0, 1)
    col = np.array([186, 150, 92]) * uno * (0.65 + 0.4 * sh[..., None]) * (0.9 + 0.15 * ruido(C, C, 4, 81)[..., None])
    pega('cesteria', tinte(a_img(col), 82, 0.12))

def solidos():
    x0, y0 = REG['solidos'][:2]
    for i, n in enumerate(SOL):
        im = Image.new('RGBA', (128, 128), COL[n] + (255,))
        A.paste(tinte(im, 100 + i, 0.08, 16), (x0 + (i % 4) * 128, y0 + (i // 4) * 128))


def petate():
    t = 22
    d1 = (np.floor((xs + ys) * t) % 2); d2 = (np.floor((xs - ys) * t) % 2)
    cel = (d1 + d2) % 2
    sh = np.where(cel > 0, 0.5 + 0.5 * np.cos((xs + ys) * math.pi * 2 * t), 0.5 + 0.5 * np.cos((xs - ys) * math.pi * 2 * t))
    col = np.array([196, 168, 110]) * uno * (0.7 + 0.35 * sh[..., None]) * (0.9 + 0.15 * ruido(C, C, 5, 111)[..., None])
    pega('petate', tinte(a_img(col), 112, 0.1))

def toldo():
    # franjas de manta teñida: rojo, crudo, añil, crudo (a lo largo de u)
    cols = [(168, 44, 30), (222, 208, 176), (204, 150, 48), (34, 110, 104)]
    im = np.zeros((C, C, 3))
    for k in range(8):
        c = cols[k % 4]
        im[:, k * 64:(k + 1) * 64] = tejido(c, 70, 0.18, 120 + k, 0.08)[:, k * 64:(k + 1) * 64]
    img = a_img(im); d = ImageDraw.Draw(img)
    for x in range(0, C, 32):  # orilla con picos (abajo de la celda)
        d.polygon([(x, C - 40), (x + 16, C - 4), (x + 32, C - 40)], fill=(168, 44, 30, 255))
    d.rectangle([0, C - 48, C, C - 40], fill=(222, 208, 176, 255))
    pega('toldo', tinte(img, 121, 0.1, 30))

def tortilla():
    g = ruido(C, C, 3, 131) * 0.5 + ruido(C, C, 18, 132) * 0.5
    col = np.array([226, 204, 150]) * uno * (0.86 + 0.2 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img); r = random.Random(133)
    for k in range(70):  # manchas tostadas del comal
        x, y = r.uniform(0, C), r.uniform(0, C); s = r.uniform(6, 22)
        d.ellipse([x - s, y - s * 0.8, x + s, y + s * 0.8], fill=(150, 110, 62, 255) if k % 3 else (96, 66, 40, 255))
    pega('tortilla', tinte(img.filter(ImageFilter.GaussianBlur(3)), 134, 0.06))

def totomoxtle():
    fib = ruido(C, C, 1, 141)
    fib = np.asarray(Image.fromarray((fib * 255).astype(np.uint8)).resize((C // 64, C), Image.BICUBIC).resize((C, C), Image.BICUBIC)).astype(np.float32) / 255
    col = np.array([214, 194, 140]) * uno * (0.62 + 0.55 * fib[..., None]) * (0.92 + 0.1 * ruido(C, C, 30, 142)[..., None])
    pega('totomoxtle', tinte(a_img(col), 143, 0.08, 20))

def atole():
    # mitad de arriba: atole (espuma clara); abajo: champurrado de cacao
    g = ruido(C, C, 6, 151)
    a1 = np.array([214, 190, 150]) * uno * (0.88 + 0.18 * g[..., None])
    a2 = np.array([110, 66, 44]) * uno * (0.85 + 0.2 * g[..., None])
    m = (ys < 0.5)[..., None] * np.ones((1, C, 1))
    col = a1 * m + a2 * (1 - m)
    img = a_img(col); d = ImageDraw.Draw(img); r = random.Random(152)
    for k in range(160):  # burbujas
        x, y = r.uniform(0, C), r.uniform(0, C); s = r.uniform(2, 7)
        c = (236, 222, 196, 255) if y < C / 2 else (150, 100, 70, 255)
        d.ellipse([x - s, y - s, x + s, y + s], outline=c, width=2)
    pega('atole', tinte(img.filter(ImageFilter.GaussianBlur(1)), 153, 0.05))

def guisado():
    # caldillo de chile rojo con trozos de calabaza
    g = ruido(C, C, 4, 161)
    col = np.array([150, 44, 24]) * uno * (0.8 + 0.3 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img); r = random.Random(162)
    for k in range(90):
        x, y = r.uniform(0, C), r.uniform(0, C); s = r.uniform(10, 22)
        d.rounded_rectangle([x - s, y - s * 0.8, x + s, y + s * 0.8], radius=5, fill=(224, 150, 44, 255) if k % 4 else (70, 104, 44, 255))
    for k in range(40):
        x, y = r.uniform(0, C), r.uniform(0, C)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(236, 150, 90, 255))  # brillos de grasa
    pega('guisado', tinte(img.filter(ImageFilter.GaussianBlur(1.2)), 163, 0.08))

def barro_negro():
    g = ruido(C, C, 3, 171) * 0.5 + ruido(C, C, 40, 172) * 0.5
    col = np.array([62, 46, 38]) * uno * (0.7 + 0.5 * g[..., None])
    hollin = np.clip(ruido(C, C, 20, 173) - 0.4, 0, 1)[..., None] * 1.6
    col = col * (1 - 0.6 * hollin)
    pega('barro_negro', tinte(a_img(col), 174, 0.1))

def piedra():
    g = ruido(C, C, 2, 181) * 0.4 + ruido(C, C, 12, 182) * 0.4 + ruido(C, C, 50, 183) * 0.2
    col = np.array([92, 86, 82]) * uno * (0.7 + 0.5 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img); r = random.Random(184)
    for k in range(900):  # poros del tezontle / basalto
        x, y = r.uniform(0, C), r.uniform(0, C); s = r.uniform(1, 3.5)
        d.ellipse([x - s, y - s, x + s, y + s], fill=(40, 36, 34, 255))
    pega('piedra', tinte(img, 185, 0.1))

def tamal():
    # arriba (y 0-255): masa del tamal con relleno de frijol (izq.) o salsa (der.)
    # abajo (256-511): granos de elote asado con manchas tostadas y chile en polvo
    g = ruido(C, C, 3, 191)
    col = np.array([230, 208, 150]) * uno * (0.88 + 0.16 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img)
    d.rectangle([C * 0.18, C * 0.18, C * 0.32, C * 0.32], fill=(48, 30, 30, 255))
    d.rectangle([C * 0.68, C * 0.18, C * 0.82, C * 0.32], fill=(160, 40, 22, 255))
    img = img.filter(ImageFilter.GaussianBlur(2.5)); d = ImageDraw.Draw(img); r = random.Random(193)
    d.rectangle([0, 256, C, C], fill=(150, 104, 30, 255))
    filas = 14; an = C / filas
    for i in range(filas):
        for j in range(12):
            x = i * an + an / 2; y = 256 + j * (256 / 12) + (256 / 24 if i % 2 else 0)
            f = r.uniform(0.85, 1.1); c = tuple(min(255, int(v * f)) for v in (232, 186, 52))
            if r.random() < 0.18: c = (92, 60, 24)
            d.rounded_rectangle([x - an * 0.44, y - 9, x + an * 0.44, y + 9], radius=5, fill=c + (255,))
    for k in range(260):
        x, y = r.uniform(0, C), r.uniform(256, C); s_ = r.uniform(1.5, 4)
        d.ellipse([x - s_, y - s_, x + s_, y + s_], fill=(170, 34, 18, 255))
    pega('tamal', tinte(img, 192, 0.06))

def nopal():
    # penca verde con areolas (puntos claros con espinas)
    g = ruido(C, C, 5, 211) * 0.6 + ruido(C, C, 30, 212) * 0.4
    col = np.array([78, 128, 56]) * uno * (0.78 + 0.35 * g[..., None])
    img = a_img(col); d = ImageDraw.Draw(img); r = random.Random(213)
    for i in range(9):
        for j in range(9):
            x = (i + 0.5 + (0.5 if j % 2 else 0)) * C / 9 + r.uniform(-6, 6); y = (j + 0.5) * C / 9 + r.uniform(-6, 6)
            d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(196, 196, 150, 255))
            for k in range(3):
                a = r.uniform(0, 6.28)
                d.line([(x, y), (x + math.cos(a) * 14, y + math.sin(a) * 14)], fill=(236, 232, 210, 255), width=2)
    pega('nopal', tinte(img.filter(ImageFilter.GaussianBlur(0.7)), 214, 0.08))


def letrero():
    # arriba (y 0-255): tabla pintada con olla, mazorca y tamal; abajo (256-511): carrizo vertical
    im = Image.new('RGBA', (C, C))
    w = ruido(C, 256, 3, 201)
    vet = (0.5 + 0.5 * np.sin(np.linspace(0, 1, C)[None, :] * 0 + np.linspace(0, 1, 256)[:, None] * 70 + w * 5)) ** 3
    tabla = np.array([176, 128, 76]) * np.ones((256, C, 1)) * (1 - 0.25 * vet[..., None])
    t = a_img(tabla); d = ImageDraw.Draw(t)
    d.rectangle([6, 6, C - 7, 249], outline=(150, 36, 26, 255), width=10)
    for x in range(20, C - 20, 28):  # greca escalonada arriba y abajo
        d.line([(x, 24), (x, 16), (x + 14, 16), (x + 14, 24), (x + 28, 24)], fill=(26, 22, 20, 255), width=4)
        d.line([(x, 232), (x, 240), (x + 14, 240), (x + 14, 232), (x + 28, 232)], fill=(26, 22, 20, 255), width=4)
    # olla
    cx, cy = 120, 140
    d.ellipse([cx - 52, cy - 46, cx + 52, cy + 58], fill=(176, 80, 44, 255), outline=(26, 22, 20, 255), width=5)
    d.rectangle([cx - 30, cy - 62, cx + 30, cy - 40], fill=(176, 80, 44, 255), outline=(26, 22, 20, 255), width=5)
    for k in range(3):  # vapor
        x0 = cx - 24 + k * 24
        d.arc([x0 - 10, cy - 110, x0 + 10, cy - 80], 90, 270, fill=(236, 226, 200, 255), width=5)
        d.arc([x0 - 10, cy - 90, x0 + 10, cy - 62], 270, 90, fill=(236, 226, 200, 255), width=5)
    d.line([(cx - 44, cy + 6), (cx + 44, cy + 6)], fill=(26, 22, 20, 255), width=4)
    # mazorca
    mx, my = 270, 130
    d.ellipse([mx - 26, my - 70, mx + 26, my + 70], fill=(226, 176, 40, 255), outline=(26, 22, 20, 255), width=5)
    for j in range(-60, 61, 16):
        d.line([(mx - 22, my + j), (mx + 22, my + j)], fill=(176, 120, 24, 255), width=3)
    d.polygon([(mx - 6, my + 66), (mx - 44, my + 100), (mx - 10, my + 40)], fill=(96, 150, 56, 255), outline=(26, 22, 20, 255))
    d.polygon([(mx + 6, my + 66), (mx + 44, my + 100), (mx + 10, my + 40)], fill=(96, 150, 56, 255), outline=(26, 22, 20, 255))
    # tamal
    tx, ty = 400, 150
    d.polygon([(tx - 70, ty), (tx - 30, ty - 34), (tx + 30, ty - 34), (tx + 70, ty), (tx + 30, ty + 34), (tx - 30, ty + 34)], fill=(220, 200, 140, 255), outline=(26, 22, 20, 255))
    d.line([(tx - 30, ty - 34), (tx - 30, ty + 34)], fill=(150, 36, 26, 255), width=6)
    d.line([(tx + 30, ty - 34), (tx + 30, ty + 34)], fill=(150, 36, 26, 255), width=6)
    im.paste(tinte(t, 202, 0.08), (0, 0))
    # carrizo
    x = np.linspace(0, 1, C)[None, :]
    caña = 0.55 + 0.45 * np.cos(x * math.pi * 2 * 22) ** 2
    nudos = (np.abs((np.linspace(0, 1, 256)[:, None] * 3 + (np.floor(x * 22) * 0.37)) % 1 - 0.5) < 0.02)
    col = np.array([170, 150, 96]) * np.ones((256, C, 1)) * (0.6 + 0.45 * caña[..., None]) * (1 - 0.3 * nudos[..., None])
    im.paste(tinte(a_img(col), 203, 0.12), (0, 256))
    pega('letrero', im)

madera(); manta(); petate(); toldo(); tortilla(); totomoxtle(); nopal(); atole()
guisado(); barro(); barro_negro(); letrero(); cesteria(); piedra(); tamal(); solidos()
arr = np.asarray(A).astype(np.float32)
rgb = arr[..., :3].copy(); al = arr[..., 3:4] / 255
blur = np.asarray(Image.fromarray(np.clip(rgb * al, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))).astype(np.float32)
wb = np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))).astype(np.float32)[..., None] / 255
arr[..., :3] = rgb * al + blur / np.maximum(wb, 1e-3) * (1 - al)
Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA').resize((1024, 1024), Image.LANCZOS).save(sys.argv[1]); print('ok')
