"""
Genera el ModuleScript de Luau que construye el terreno de Tenochtitlan.

Lee source/heightmap.png y source/colormap.png (2000x2000) y escribe:
  - TenochtitlanTerrain.luau  (código + datos embebidos en base64)
  - TenochtitlanTerrain.rbxmx (el mismo ModuleScript, para arrastrar a Studio)

Uso:  python3 generate.py
Requiere: pillow, numpy, scipy
"""
import base64
import os
from xml.sax.saxutils import escape

import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 3072          # studs por lado
HEIGHT = 300         # altura máxima del heightmap en studs
VOX = 4              # tamaño de voxel de Roblox
N = SIZE // VOX      # 768 celdas de clase (4 studs)
NH = N // 2          # 384 muestras de altura (8 studs), se interpolan
WATER = 48           # superficie del agua en studs (gris 41 del heightmap)
CHINAMPA = 7         # chinampas 2 m (~7 studs) sobre el agua
CAUSEWAY_W = 6       # ancho de calzada en celdas (24 studs)

# Clases
LAKE, LAND, CHINAMPA_C, PLAZA, RIVER, CAUSEWAY = range(6)

GREEN = np.array([104, 121, 65.0])
BLUE = np.array([15, 74, 82.0])


def load():
    col = np.array(Image.open(os.path.join(HERE, "source/colormap.png")).convert("RGB")).astype(float)
    hm = np.array(Image.open(os.path.join(HERE, "source/heightmap.png")).convert("L")).astype(float)
    t = ((col - GREEN) @ (BLUE - GREEN)) / ((BLUE - GREEN) @ (BLUE - GREEN))
    blue = t >= 0.5
    return blue, hm


def resize(a, n, mode=Image.BOX):
    return np.array(Image.fromarray(a.astype(np.float32), "F").resize((n, n), mode))


def build():
    blue, hm = load()

    # Los pozos oscuros (por debajo del nivel del lago, gris 41) son artefactos del heightmap:
    # se rellenan con el valor válido más cercano para que no queden hoyos bajo el agua.
    bad = hm < 41
    _, (iy, ix) = nd.distance_transform_edt(bad, return_indices=True)
    hm = hm[iy, ix]

    # Islas verdes que no tocan el borde = ciudad / chinampas.
    green = ~blue
    lab, _ = nd.label(green)
    border = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
    city = green & ~np.isin(lab, border)
    sizes = nd.sum(np.ones_like(lab), lab, np.arange(lab.max() + 1))
    biggest_city = max((i for i in np.unique(lab[city])), key=lambda i: sizes[i])
    plaza = lab == biggest_city

    # Lago = zonas azules anchas; río = líneas azules delgadas.
    # Los canales entre chinampas también son lago.
    lake = nd.binary_opening(blue, structure=np.ones((11, 11), bool))
    lake |= blue & nd.binary_dilation(city, iterations=8)
    river = blue & ~lake


    # A la rejilla de 768
    f_city = resize(city, N)
    f_plaza = resize(plaza, N)
    f_river = resize(river, N, Image.BILINEAR)
    f_main = resize(green & ~city, N)     # tierra firme
    cls = np.full((N, N), LAKE, np.uint8)
    cls[f_main > 0.5] = LAND
    cls[(f_river > 0.35) & (cls == LAND)] = RIVER
    cls[f_city > 0.6] = CHINAMPA_C       # >0.6 deja canales un poco más anchos
    cls[f_plaza > 0.5] = PLAZA

    # Calzadas: de la plaza al norte, oeste y sur hasta tocar tierra firme.
    ys, xs = np.nonzero(cls == PLAZA)
    cy, cx = int(ys.mean()), int(xs.mean())
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    half = CAUSEWAY_W // 2

    def lay_v(ystart, step):
        y = ystart
        while 0 <= y < N:
            row = cls[y, cx - half:cx + half]
            if (row == LAND).sum() > half:
                break
            mask = row != PLAZA
            row[mask] = CAUSEWAY
            y += step

    def lay_h(xstart, step):
        x = xstart
        while 0 <= x < N:
            col = cls[cy - half:cy + half, x]
            if (col == LAND).sum() > half:
                break
            mask = col != PLAZA
            col[mask] = CAUSEWAY
            x += step

    lay_v(y0 - 1, -1)   # norte (Tepeyac)
    lay_h(x0 - 1, -1)   # oeste (Tlacopan)
    lay_v(y1 + 1, +1)   # sur (Iztapalapa)

    # Alturas de tierra en studs, suavizadas (el heightmap viene en escalones).
    h = hm * HEIGHT / 255.0
    h = nd.gaussian_filter(h, 3)
    h = np.maximum(h, WATER + 1.5)       # orillas un poco arriba del agua

    # Fondo del lago: más hondo lejos de la orilla.
    notlake = ~(lake | city)
    dist = nd.distance_transform_edt(~notlake) * (SIZE / 2000.0)  # studs
    floor = WATER - np.clip(4 + dist * 0.06, 4, 18)
    surf = np.where(lake | city, floor, h)
    surf = nd.gaussian_filter(surf, 1.5)
    hgrid = resize(surf, NH)
    hbytes = np.clip(np.round(hgrid * 255.0 / HEIGHT), 0, 255).astype(np.uint8)

    return cls, hbytes


def rle(cls):
    flat = cls.reshape(-1)
    out = bytearray()
    i = 0
    n = len(flat)
    while i < n:
        c = flat[i]
        j = i
        while j < n and flat[j] == c and j - i < 65535:
            j += 1
        L = j - i
        out += bytes([int(c), L & 255, L >> 8])
        i = j
    return bytes(out)


LUA_TEMPLATE = open(os.path.join(HERE, "builder_template.luau"), encoding="utf-8").read()


def main():
    cls, hbytes = build()
    cls_b64 = base64.b64encode(rle(cls)).decode()
    h_b64 = base64.b64encode(hbytes.tobytes()).decode()
    src = (LUA_TEMPLATE
           .replace("__CLS_DATA__", cls_b64)
           .replace("__H_DATA__", h_b64))
    with open(os.path.join(HERE, "TenochtitlanTerrain.luau"), "w", encoding="utf-8") as f:
        f.write(src)
    rbxmx = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
        '<Item class="ModuleScript" referent="RBX0">\n<Properties>\n'
        '<string name="Name">TenochtitlanTerrain</string>\n'
        f'<ProtectedString name="Source">{escape(src)}</ProtectedString>\n'
        '</Properties>\n</Item>\n</roblox>\n'
    )
    with open(os.path.join(HERE, "TenochtitlanTerrain.rbxmx"), "w", encoding="utf-8") as f:
        f.write(rbxmx)
    # Vista previa de clases
    pal = np.array([[12, 84, 92], [106, 127, 63], [115, 132, 74], [206, 173, 148], [40, 120, 160], [102, 92, 59]], np.uint8)
    Image.fromarray(pal[cls]).save(os.path.join(HERE, "preview_clases.png"))
    print("clases RLE bytes:", len(cls_b64), "alturas bytes:", len(h_b64), "lua:", len(src))


if __name__ == "__main__":
    main()
