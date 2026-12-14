# Atlas 1024x1024 de las estacas de chinampa (una sola textura para todo el borde).
# Mitad de arriba (v 0.5..1): madera de estaca (u = vuelta, v = altura, agua abajo).
# Mitad de abajo (v 0..0.5): varas tejidas (u = 14 studs a lo largo, v = altura).
# Uso: python texturas.py OUTDIR [tablas]   -> atlas_color.png, atlas_normal.png
import sys, os, numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1]
TABLAS = len(sys.argv) > 2 and sys.argv[2] == 'tablas'
rng = np.random.default_rng(11)
S = 1024
H2 = S // 2


def blur(a, r):
    return np.array(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))) / 255


def ruido(h, w, cel, r):
    a = rng.random((max(2, h // cel), max(2, w // cel)))
    return blur(np.array(Image.fromarray((a * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)) / 255, r)


# ---------- estaca: madera vieja, fibras verticales, nudos, mancha de agua ----------
W1, Hh = S, H2
y = np.arange(Hh)[:, None] / Hh  # 0 = arriba de la estaca, 1 = abajo (bajo el agua)
fib = np.array(Image.fromarray((rng.random((Hh // 40, W1 // 2)) * 255).astype(np.uint8)).resize((W1, Hh), Image.BICUBIC)) / 255
fib2 = np.array(Image.fromarray((rng.random((Hh // 12, W1 // 6)) * 255).astype(np.uint8)).resize((W1, Hh), Image.BICUBIC)) / 255
n1 = ruido(Hh, W1, 32, 6)
grietas = np.zeros((Hh, W1))
for k in range(70):
    cx = rng.uniform(0, W1); cy = rng.uniform(0, Hh); L = rng.uniform(30, 160); w = rng.uniform(1.5, 3.5)
    xx = np.arange(W1)[None, :]; yy = np.arange(Hh)[:, None]
    d = np.abs(xx - cx - 3 * np.sin(yy / 17 + k)) / w
    m = (np.abs(yy - cy) < L / 2)
    grietas = np.maximum(grietas, np.exp(-d ** 2) * m)
alt_w = np.clip(0.55 + 0.25 * (fib - 0.5) + 0.2 * (fib2 - 0.5) + 0.15 * (n1 - 0.5) - 0.55 * grietas, 0, 1)
seca = np.array([118, 100, 78]); gris = np.array([132, 122, 106]); osc = np.array([52, 40, 30])
t = alt_w[..., None]
col_w = osc * (1 - t) + (seca * (1 - n1[..., None]) + gris * n1[..., None]) * t
# corteza en parches (más oscura, rugosa)
cort = np.clip((ruido(Hh, W1, 64, 10) - 0.58) * 5, 0, 1)[..., None]
col_w = col_w * (1 - cort * 0.6) + np.array([70, 56, 42]) * cort * 0.6
# nivel del agua: la estaca va de -1.5 a ~+5.5 studs; v del 0 (arriba) al 1 (abajo)
# el agua (z=0) queda en y = 5.5/7.5 ~ 0.73 ; mojado desde ~0.62
moj = np.clip((y - 0.60) / 0.1, 0, 1)
alga = np.clip((y - 0.68) / 0.06, 0, 1) * np.clip(ruido(Hh, W1, 24, 4) * 1.6 - 0.3, 0, 1)
col_w = col_w * (1 - 0.45 * moj[..., None])
col_w = col_w * (1 - 0.5 * alga[..., None]) + np.array([58, 66, 40]) * 0.5 * alga[..., None]
alt_w = alt_w * (1 - 0.3 * moj)

# ---------- banda: varas tejidas (o tablas) ----------
W2 = S
xx = np.arange(W2)[None, :] / W2  # 1 textura = 14 studs = 2 estacas
yy = np.arange(H2)[:, None] / H2  # 0 = arriba (z=+4.6), 1 = abajo (z=-1.5)
if not TABLAS:
    filas = 15
    fy = yy * filas
    fila = np.floor(fy); fr = fy - fila
    # cada vara sube y baja entre estacas (pasa por delante/detrás): sombra alterna
    fase = (fila % 2)[..., None][..., 0]
    onda = np.cos((xx * 2 + fase * 0.5) * 2 * np.pi)  # 2 estacas por textura
    centro = 0.5 + 0.16 * onda
    dist = np.abs(fr - centro) / 0.44
    perfil = np.sqrt(np.clip(1 - dist ** 2, 0, 1)) * (0.8 + 0.2 * np.abs(np.sin((fr - centro) * 2.2 * np.pi * 1.6)))  # 2-3 varitas por hilera
    hueco = (dist > 1).astype(float)
    luz = 0.4 + 0.6 * (0.5 + 0.5 * onda)  # al frente más luz, atrás más sombra
    nv = ruido(H2, W2, 16, 3)
    fibv = np.array(Image.fromarray((rng.random((H2 // 2, W2 // 50)) * 255).astype(np.uint8)).resize((W2, H2), Image.BICUBIC)) / 255
    alt_b = np.clip(perfil * (0.6 + 0.4 * (0.5 + 0.5 * onda)) + 0.08 * (fibv - 0.5), 0, 1)
    tono = (rng.random(filas + 1)[fila.astype(int)] * 0.25 + 0.85)[..., None]
    vara = np.array([128, 104, 70]) * tono * (0.75 + 0.25 * nv[..., None]) + 18 * (fibv[..., None] - 0.5)
    lodo = np.array([46, 38, 28])
    col_b = vara * (luz * (0.55 + 0.45 * perfil))[..., None] * (1 - hueco[..., None]) + lodo * hueco[..., None]
else:
    filas = 6
    fy = yy * filas
    fila = np.floor(fy); fr = fy - fila
    junta = np.exp(-((np.minimum(fr, 1 - fr)) / 0.035) ** 2)
    corte = np.floor(xx * 2 + (fila % 3) * 0.37)  # tablas de 7-14 studs
    xr = (xx * 2 + (fila % 3) * 0.37) % 1
    junta_v = np.exp(-((np.minimum(xr, 1 - xr)) / 0.006) ** 2)
    vet = np.array(Image.fromarray((rng.random((H2 // 3, W2 // 60)) * 255).astype(np.uint8)).resize((W2, H2), Image.BICUBIC)) / 255
    alt_b = np.clip(0.7 + 0.2 * (vet - 0.5) - 0.7 * junta - 0.6 * junta_v, 0, 1)
    tono = (rng.random(200)[(fila * 7 + corte).astype(int) % 200] * 0.25 + 0.85)[..., None]
    col_b = np.array([120, 92, 62]) * tono * (0.8 + 0.3 * (vet[..., None] - 0.5)) * (1 - 0.7 * np.maximum(junta, junta_v)[..., None])
# agua: banda de -1.5 a +4.6 => z=0 en yy = 4.6/6.1 ~ 0.75
mojb = np.clip((yy - 0.64) / 0.1, 0, 1)
algb = np.clip((yy - 0.72) / 0.05, 0, 1) * np.clip(ruido(H2, W2, 24, 4) * 1.6 - 0.3, 0, 1)
col_b = col_b * (1 - 0.45 * mojb[..., None])
col_b = col_b * (1 - 0.5 * algb[..., None]) + np.array([58, 66, 40]) * 0.5 * algb[..., None]
alt_b = alt_b * (1 - 0.2 * mojb)
col = np.zeros((S, S, 3)); alt = np.zeros((S, S))
col[:H2] = col_w; alt[:H2] = alt_w        # filas de imagen 0..511 = v 1..0.5 (madera)
col[H2:] = col_b; alt[H2:] = alt_b        # filas 512..1023 = v 0.5..0 (banda)
Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)).save(os.path.join(OUT, 'atlas_color.png'))
# normal desde la altura
gy, gx = np.gradient(blur(alt, 1.0) * 1.0)
k = 6.0
nx, ny, nz = -gx * k, gy * k, np.ones_like(alt)
l = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
nrm = np.stack([nx / l, ny / l, nz / l], -1) * 0.5 + 0.5
Image.fromarray((nrm * 255).astype(np.uint8)).save(os.path.join(OUT, 'atlas_normal.png'))
print('ok', 'tablas' if TABLAS else 'varas')
