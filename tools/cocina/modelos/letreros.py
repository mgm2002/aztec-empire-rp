# Letreros pintados de los puestos de comida (1024x1024; 8 tablas de 512x256, 2 columnas x 4 filas).
# Uso: python3 letreros.py OUT.png
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TIPOS = ['Tamales', 'Atole', 'Caldo', 'Guisado', 'Tacos', 'Elotes', 'AguaChia', 'AguaTuna']
TW, TH = 512, 256
TINTA = (26, 22, 20, 255)
ROJO = (150, 36, 26, 255)

def ruido(w, h, escala, seed):
    r = np.random.RandomState(seed)
    small = r.rand(max(2, h // escala), max(2, w // escala))
    return np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255.0

def tabla(seed):
    w = ruido(TW, TH, 3, seed)
    vet = (0.5 + 0.5 * np.sin(np.linspace(0, 1, TH)[:, None] * 70 + w * 5)) ** 3
    col = np.array([176, 128, 76]) * np.ones((TH, TW, 1)) * (1 - 0.25 * vet[..., None]) * (0.92 + 0.12 * ruido(TW, TH, 40, seed + 1)[..., None])
    img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).convert('RGBA')
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, TW - 7, TH - 7], outline=ROJO, width=10)
    for x in range(20, TW - 20, 28):
        d.line([(x, 24), (x, 16), (x + 14, 16), (x + 14, 24), (x + 28, 24)], fill=TINTA, width=4)
        d.line([(x, TH - 24), (x, TH - 16), (x + 14, TH - 16), (x + 14, TH - 24), (x + 28, TH - 24)], fill=TINTA, width=4)
    return img, d

def vapor(d, cx, cy, n=3, sep=24):
    for k in range(n):
        x0 = cx - sep * (n - 1) / 2 + k * sep
        d.arc([x0 - 10, cy - 50, x0 + 10, cy - 20], 90, 270, fill=(236, 226, 200, 255), width=5)
        d.arc([x0 - 10, cy - 30, x0 + 10, cy - 2], 270, 90, fill=(236, 226, 200, 255), width=5)

def tamal(d, tx, ty, s=1.0, relleno=ROJO):
    w, h = 70 * s, 34 * s
    d.polygon([(tx - w, ty), (tx - w * 0.43, ty - h), (tx + w * 0.43, ty - h), (tx + w, ty), (tx + w * 0.43, ty + h), (tx - w * 0.43, ty + h)], fill=(220, 200, 140, 255), outline=TINTA)
    d.line([(tx - w * 0.43, ty - h), (tx - w * 0.43, ty + h)], fill=relleno, width=6)
    d.line([(tx + w * 0.43, ty - h), (tx + w * 0.43, ty + h)], fill=relleno, width=6)

def jarro(d, cx, cy, color, s=1.0):
    d.ellipse([cx - 44 * s, cy - 40 * s, cx + 44 * s, cy + 52 * s], fill=(176, 80, 44, 255), outline=TINTA, width=5)
    d.rectangle([cx - 28 * s, cy - 58 * s, cx + 28 * s, cy - 34 * s], fill=(176, 80, 44, 255), outline=TINTA, width=5)
    d.ellipse([cx - 24 * s, cy - 64 * s, cx + 24 * s, cy - 52 * s], fill=color, outline=TINTA, width=3)
    d.arc([cx + 30 * s, cy - 30 * s, cx + 70 * s, cy + 20 * s], 270, 90, fill=TINTA, width=7)

def tuna(d, cx, cy, s=1.0):
    d.ellipse([cx - 20 * s, cy - 26 * s, cx + 20 * s, cy + 26 * s], fill=(178, 28, 84, 255), outline=TINTA, width=3)
    for k in range(5):
        a = k * 1.2
        d.point([(cx + math.cos(a) * 9 * s, cy + math.sin(a) * 14 * s)], fill=(240, 220, 180, 255))
    d.line([(cx - 12 * s, cy - 24 * s), (cx, cy - 30 * s), (cx + 12 * s, cy - 24 * s)], fill=(96, 150, 56, 255), width=4)

def cajete(d, cx, cy, caldo):
    d.chord([cx - 80, cy - 40, cx + 80, cy + 60], 0, 180, fill=(176, 80, 44, 255), outline=TINTA, width=5)
    d.ellipse([cx - 80, cy - 4, cx + 80, cy + 16], fill=caldo, outline=TINTA, width=4)

def pez(d, cx, cy, s=1.0):
    d.ellipse([cx - 44 * s, cy - 16 * s, cx + 30 * s, cy + 16 * s], fill=(120, 150, 170, 255), outline=TINTA, width=4)
    d.polygon([(cx + 26 * s, cy), (cx + 52 * s, cy - 18 * s), (cx + 52 * s, cy + 18 * s)], fill=(120, 150, 170, 255), outline=TINTA)
    d.ellipse([cx - 32 * s, cy - 6 * s, cx - 24 * s, cy + 2 * s], fill=TINTA)

def calabaza(d, cx, cy):
    for k, dx in enumerate((-36, 0, 36)):
        d.ellipse([cx + dx - 30, cy - 40, cx + dx + 30, cy + 44], fill=(224, 150, 44, 255), outline=TINTA, width=4)
    d.rectangle([cx - 6, cy - 58, cx + 6, cy - 38], fill=(96, 120, 50, 255), outline=TINTA, width=3)

def chile(d, cx, cy, ang=0.4):
    pts = []
    for t in np.linspace(0, 1, 12):
        x = cx + math.cos(ang) * 90 * t; y = cy + math.sin(ang) * 90 * t + 18 * math.sin(t * 3)
        pts.append((x, y))
    d.line(pts, fill=(170, 30, 20, 255), width=20, joint='curve')
    d.line([pts[0], (pts[0][0] - 14, pts[0][1] - 12)], fill=(96, 150, 56, 255), width=6)

def taco(d, cx, cy):
    d.pieslice([cx - 70, cy - 60, cx + 70, cy + 80], 180, 360, fill=(226, 204, 150, 255), outline=TINTA, width=5)
    d.chord([cx - 56, cy - 34, cx + 56, cy + 36], 180, 360, fill=(60, 34, 30, 255))
    for k in range(6):
        d.ellipse([cx - 50 + k * 18, cy - 20 + (k % 2) * 6, cx - 40 + k * 18, cy - 10 + (k % 2) * 6], fill=(96, 150, 56, 255))

def elote(d, cx, cy):
    d.line([(cx, cy + 40), (cx, cy + 96)], fill=(130, 90, 50, 255), width=10)
    d.ellipse([cx - 28, cy - 74, cx + 28, cy + 46], fill=(226, 176, 40, 255), outline=TINTA, width=5)
    r = random.Random(3)
    for j in range(-60, 40, 14):
        d.line([(cx - 24, cy + j), (cx + 24, cy + j)], fill=(176, 120, 24, 255), width=3)
    for k in range(40):
        x, y = cx + r.uniform(-20, 20), cy + r.uniform(-64, 36)
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(170, 30, 20, 255) if k % 3 else (70, 44, 24, 255))

def jarra_grande(d, cx, cy, color, semillas=False):
    """Vitrolero de barro: cuerpo alto con boca ancha y el agua asomando."""
    d.rounded_rectangle([cx - 62, cy - 70, cx + 62, cy + 80], 40, fill=(176, 80, 44, 255), outline=TINTA, width=5)
    d.ellipse([cx - 56, cy - 84, cx + 56, cy - 56], fill=color, outline=TINTA, width=4)
    if semillas:
        r = random.Random(3)
        for k in range(40):
            x = cx + r.uniform(-44, 44); y = cy - 70 + r.uniform(-8, 8)
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=TINTA)
    d.line([(cx - 60, cy + 10), (cx + 60, cy + 10)], fill=TINTA, width=3)
    for x in range(int(cx - 50), int(cx + 50), 20):
        d.polygon([(x, cy + 10), (x + 10, cy + 24), (x + 20, cy + 10)], fill=ROJO)

def vaso(d, cx, cy, color):
    d.polygon([(cx - 22, cy - 34), (cx + 22, cy - 34), (cx + 16, cy + 30), (cx - 16, cy + 30)], fill=(176, 80, 44, 255), outline=TINTA)
    d.ellipse([cx - 22, cy - 40, cx + 22, cy - 28], fill=color, outline=TINTA, width=3)

def espiga(d, cx, cy):
    """Espiga de chía (flores moradas)."""
    d.line([(cx, cy + 80), (cx, cy - 40)], fill=(80, 120, 50, 255), width=5)
    for k in range(7):
        y = cy - 40 + k * 14
        d.ellipse([cx - 10, y - 6, cx + 10, y + 6], fill=(110, 70, 150, 255), outline=TINTA, width=2)

def pinta(tipo, seed):
    img, d = tabla(seed)
    if tipo == 'Tamales':
        tamal(d, 150, 150, 1.1); tamal(d, 340, 150, 1.1, relleno=(48, 30, 30, 255)); vapor(d, 245, 110)
    elif tipo == 'Atole':
        jarro(d, 150, 160, (214, 190, 150, 255)); vapor(d, 150, 96, 2, 20)
        jarro(d, 300, 160, (178, 28, 84, 255))
        tuna(d, 410, 170); tuna(d, 452, 150, 0.8)
    elif tipo == 'Caldo':
        cajete(d, 256, 150, (176, 70, 40, 255)); pez(d, 240, 110, 1.3); vapor(d, 256, 90)
    elif tipo == 'Guisado':
        calabaza(d, 190, 150); chile(d, 300, 120, 0.5)
    elif tipo == 'Tacos':
        taco(d, 170, 150); taco(d, 340, 150)
    elif tipo == 'AguaChia':
        jarra_grande(d, 190, 150, (200, 200, 190, 255), semillas=True)
        for k, (x, y) in enumerate(((330, 190), (390, 190))):
            vaso(d, x, y, (200, 200, 190, 255))
        espiga(d, 440, 120)
    elif tipo == 'AguaTuna':
        jarra_grande(d, 190, 150, (178, 28, 84, 255))
        vaso(d, 320, 190, (178, 28, 84, 255))
        tuna(d, 395, 180, 1.1); tuna(d, 445, 165, 0.9)
    elif tipo == 'Elotes':
        elote(d, 170, 120); elote(d, 260, 120); elote(d, 350, 120)
    return img

A = Image.new('RGBA', (1024, 1024), (176, 128, 76, 255))
for i, t in enumerate(TIPOS):
    A.paste(pinta(t, 300 + i), ((i % 2) * TW, (i // 2) * TH))
A.save(sys.argv[1]); print('ok')
