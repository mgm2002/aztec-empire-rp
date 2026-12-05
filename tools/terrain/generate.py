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
CANAL_GROW = 10      # cuántas celdas pueden crecer las chinampas hacia un canal ancho
BRIDGE_LEN = 3       # largo de cada puente en celdas
BRIDGE_EVERY = 60    # distancia entre puentes en tramos largos sobre el lago
BRIDGE_MAX_SHORT = 8 # un cruce de canal de hasta este largo se vuelve un solo puente
DOCK_CLEAR_ACROSS = 3  # canales de hasta 3 celdas: no dos embarcaderos frente a frente
DOCK_CLEAR_ALONG = 3   # ... si están a menos de 3 celdas a lo largo del canal

# Clases
LAKE, LAND, CHINAMPA_C, PLAZA, RIVER, CAUSEWAY, PLAZA_EDGE = range(7)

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


def narrow_canals(cls):
    """Junta las chinampas: en cada fila y columna, un tramo de agua entre dos chinampas
    de hasta 2*CANAL_GROW+2 celdas se rellena dejando solo un canal de 1-2 celdas en medio."""
    ch = cls == CHINAMPA_C
    water = cls == LAKE
    fill = np.zeros_like(ch)
    maxL = 2 * CANAL_GROW + 2
    for grid_ch, grid_w, out in ((ch, water, fill), (ch.T, water.T, fill.T)):
        for r in range(N):
            rc, rw = grid_ch[r], grid_w[r]
            i = 0
            while i < N:
                if rw[i] and i > 0 and rc[i - 1]:
                    j = i
                    while j < N and rw[j]:
                        j += 1
                    L = j - i
                    if j < N and rc[j] and 3 <= L <= maxL:
                        keep = 1 if L % 2 else 2
                        m0 = i + (L - keep) // 2
                        out[r, i:m0] = True
                        out[r, m0 + keep:j] = True
                    i = j
                else:
                    i += 1
    cls[fill] = CHINAMPA_C


def docks(cls, segs):
    """1 embarcadero por chinampa en su borde más largo; 2 si la chinampa es grande.
    Devuelve índices de tramos (el embarcadero va a la mitad del tramo)."""
    lab, n = nd.label(cls == CHINAMPA_C)
    area = nd.sum(np.ones_like(lab), lab, np.arange(n + 1))
    by = {}
    for idx, (d, line, a0, a1) in enumerate(segs):
        if a1 - a0 + 1 < 2:
            continue
        if d == 0:
            l = lab[line - 1, a0]
        elif d == 1:
            l = lab[line, a0]
        elif d == 2:
            l = lab[a0, line - 1]
        else:
            l = lab[a0, line]
        if l:
            by.setdefault(l, []).append((a1 - a0 + 1, d, idx))
    out = []
    for l, lst in by.items():
        lst.sort(reverse=True)
        out.append(lst[0][2])
        if area[l] >= 60:
            opposite = {0: 1, 1: 0, 2: 3, 3: 2}[lst[0][1]]
            other = [x for x in lst[1:] if x[1] == opposite] or [x for x in lst[1:] if x[1] != lst[0][1]]
            if other:
                out.append(other[0][2])
    # Quitar embarcaderos que quedan frente a frente en un canal angosto
    def info(i):
        d, line, a0, a1 = segs[i]
        return d, line, (a0 + a1 + 1) / 2
    keep = []
    for i in sorted(out):
        d, line, m = info(i)
        clash = False
        for j in keep:
            d2, line2, m2 = info(j)
            if {d, d2} in ({0, 1}, {2, 3}) and d != d2 and abs(m - m2) < DOCK_CLEAR_ALONG:
                # dir 0/2 miran a +; el otro (1/3) debe estar enfrente, con su borde más adelante
                lo, hi = (line, line2) if d in (0, 2) else (line2, line)
                if 0 < hi - lo <= DOCK_CLEAR_ACROSS:
                    clash = True
                    break
        if not clash:
            keep.append(i)
    return keep


def wall_segments(cls):
    """Bordes de chinampa que dan al agua, unidos en tramos rectos.
    (dir, linea, a0, a1): dir 0 = cara sur (+z), 1 = norte (-z), 2 = este (+x), 3 = oeste (-x).
    linea = coordenada del borde en celdas; a0..a1 = rango de celdas a lo largo."""
    ch = cls == CHINAMPA_C
    water = cls == LAKE
    segs = []
    def runs(mask_1d):
        out, i, n = [], 0, len(mask_1d)
        while i < n:
            if mask_1d[i]:
                j = i
                while j + 1 < n and mask_1d[j + 1]:
                    j += 1
                out.append((i, j)); i = j + 1
            else:
                i += 1
        return out
    for r in range(N - 1):
        for (a0, a1) in runs(ch[r] & water[r + 1]):
            segs.append((0, r + 1, a0, a1))
        for (a0, a1) in runs(water[r] & ch[r + 1]):
            segs.append((1, r + 1, a0, a1))
    for c in range(N - 1):
        for (a0, a1) in runs(ch[:, c] & water[:, c + 1]):
            segs.append((2, c + 1, a0, a1))
        for (a0, a1) in runs(water[:, c] & ch[:, c + 1]):
            segs.append((3, c + 1, a0, a1))
    return segs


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

    # Juntar chinampas: crecen hacia los canales anchos hasta dejar un canal de 1-2 celdas.
    narrow_canals(cls)

    # Calzadas: de la plaza al norte, oeste y sur hasta tocar tierra firme.
    ys, xs = np.nonzero(cls == PLAZA)
    cy, cx = int(ys.mean()), int(xs.mean())
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    half = CAUSEWAY_W // 2
    bridges = []   # (eje, a0, a1, c0, c1): eje 0 = norte-sur (a = fila), 1 = este-oeste (a = columna)
    causeways = [] # mismo formato, toda la calzada

    def lay(axis, start, step):
        c0, c1 = (cx - half, cx + half - 1) if axis == 0 else (cy - half, cy + half - 1)
        pos, wet = [], []
        a = start
        while 0 <= a < N:
            strip = cls[a, c0:c1 + 1] if axis == 0 else cls[c0:c1 + 1, a]
            if (strip == LAND).sum() > half:
                break
            pos.append(a)
            wet.append(bool((strip == LAKE).all()))
            strip[strip != PLAZA] = CAUSEWAY
            a += step
        if pos:
            causeways.append((axis, min(pos), max(pos), c0, c1))
        # Tramos sobre agua -> puentes
        runs, i = [], 0
        while i < len(pos):
            if wet[i]:
                j = i
                while j + 1 < len(pos) and wet[j + 1]:
                    j += 1
                runs.append((i, j))
                i = j + 1
            else:
                i += 1
        for (i, j) in runs:
            L = j - i + 1
            if L <= BRIDGE_MAX_SHORT:
                gaps = [(i, j)]
            else:
                gaps = []
                k = i + BRIDGE_EVERY // 2
                while k + BRIDGE_LEN <= j - 4:
                    gaps.append((k, k + BRIDGE_LEN - 1))
                    k += BRIDGE_EVERY
                if not gaps:
                    m = (i + j) // 2
                    gaps = [(m - 1, m + BRIDGE_LEN - 2)]
            for (gi, gj) in gaps:
                p0, p1 = sorted((pos[gi], pos[gj]))
                if axis == 0:
                    cls[p0:p1 + 1, c0:c1 + 1] = LAKE
                else:
                    cls[c0:c1 + 1, p0:p1 + 1] = LAKE
                bridges.append((axis, p0, p1, c0, c1))

    lay(0, y0 - 1, -1)   # norte (Tepeyac)
    lay(1, x0 - 1, -1)   # oeste (Tlacopan)
    lay(0, y1 + 1, +1)   # sur (Iztapalapa)

    # Orilla de la plaza (piedra volcánica): celdas de plaza que tocan algo que no es plaza.
    pl = cls == PLAZA
    edge = pl & ~nd.binary_erosion(pl, structure=np.ones((3, 3), bool), border_value=0)
    cls[edge] = PLAZA_EDGE

    # Alturas de tierra en studs, suavizadas (el heightmap viene en escalones).
    h = hm * HEIGHT / 255.0
    h = nd.gaussian_filter(h, 3)
    h = np.maximum(h, WATER + 1.5)       # orillas un poco arriba del agua

    # Fondo del lago: más hondo lejos de la orilla.
    notlake = ~(lake | city)
    dist = nd.distance_transform_edt(~notlake) * (SIZE / 2000.0)  # studs
    floor = WATER - np.clip(8 + dist * 0.08, 8, 28)   # canales ~8 studs, centro del lago ~28
    surf = np.where(lake | city, floor, h)
    surf = nd.gaussian_filter(surf, 1.5)
    hgrid = resize(surf, NH)
    hbytes = np.clip(np.round(hgrid * 255.0 / HEIGHT), 0, 255).astype(np.uint8)

    return cls, hbytes, bridges, causeways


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
    cls, hbytes, bridges, causeways = build()
    segs = wall_segments(cls)
    cls_b64 = base64.b64encode(rle(cls)).decode()
    h_b64 = base64.b64encode(hbytes.tobytes()).decode()
    seg_b64 = base64.b64encode(np.array(segs, np.uint16).tobytes()).decode()
    br_b64 = base64.b64encode(np.array(bridges, np.uint16).tobytes()).decode()
    cw_b64 = base64.b64encode(np.array(causeways, np.uint16).tobytes()).decode()
    dk = docks(cls, segs)
    dk_b64 = base64.b64encode(np.array(dk, np.uint16).tobytes()).decode()
    print("tramos de borde:", len(segs), "puentes:", len(bridges), "embarcaderos:", len(dk))
    src = (LUA_TEMPLATE
           .replace("__CLS_DATA__", cls_b64)
           .replace("__H_DATA__", h_b64)
           .replace("__SEG_DATA__", seg_b64)
           .replace("__BR_DATA__", br_b64)
           .replace("__DOCK_DATA__", dk_b64)
           .replace("__CW_DATA__", cw_b64))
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
    pal = np.array([[12, 84, 92], [106, 127, 63], [115, 132, 74], [206, 173, 148], [40, 120, 160], [102, 92, 59], [30, 30, 37]], np.uint8)
    Image.fromarray(pal[cls]).save(os.path.join(HERE, "preview_clases.png"))
    print("clases RLE bytes:", len(cls_b64), "alturas bytes:", len(h_b64), "lua:", len(src))


if __name__ == "__main__":
    main()
