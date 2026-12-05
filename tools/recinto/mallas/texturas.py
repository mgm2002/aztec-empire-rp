"""
Genera texturas PBR repetibles (1024 x 1024) para el recinto:
color (albedo), normales y rugosidad (canal G de metallicRoughness, como pide glTF).
Todo es procedural, sin fotos, así que no hay problemas de licencia.

Uso: python3 texturas.py [carpeta_salida]
"""
import os
import sys

import numpy as np
from PIL import Image

S = 1024
rng = np.random.default_rng(1325)


def fbm(beta=2.0, lo=2, seed=None):
    """Ruido fractal repetible (se pega sin costuras) con espectro 1/f^beta."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((S, S))
    f = np.fft.fftfreq(S)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt(fx ** 2 + fy ** 2)
    k[0, 0] = 1
    amp = 1 / k ** (beta / 2)
    amp[k < lo / S] = 0
    n = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
    n = (n - n.mean()) / (n.std() + 1e-9)
    return n


def stretched(sx, sy, beta=2.0, seed=None):
    """Ruido estirado (vetas de madera, paja)."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((S, S))
    f = np.fft.fftfreq(S)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt((fx * sx) ** 2 + (fy * sy) ** 2)
    k[0, 0] = 1
    n = np.real(np.fft.ifft2(np.fft.fft2(w) / k ** (beta / 2)))
    return (n - n.mean()) / (n.std() + 1e-9)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def blocks(rows, wmin, wmax, mortar, seed):
    """Aparejo de bloques. Devuelve (id de bloque, distancia al borde en px)."""
    r = np.random.default_rng(seed)
    ids = np.zeros((S, S), np.int32)
    dist = np.zeros((S, S), np.float32)
    rh = S / rows
    y = np.arange(S)
    nid = 0
    for i in range(rows):
        y0, y1 = int(round(i * rh)), int(round((i + 1) * rh))
        # anchos que suman S exacto (repetible)
        ws = []
        while sum(ws) < S:
            ws.append(int(r.uniform(wmin, wmax) * S))
        ws[-1] -= sum(ws) - S
        if ws[-1] < wmin * S * 0.5:
            ws[-2] += ws[-1]
            ws.pop()
        off = int(r.uniform(0, S))
        x = 0
        for w in ws:
            nid += 1
            xs = (np.arange(x, x + w) + off) % S
            ids[y0:y1, xs] = nid
            ly = np.minimum(np.arange(y0, y1) - y0, y1 - 1 - np.arange(y0, y1))[:, None]
            lx = np.minimum(np.arange(w), w - 1 - np.arange(w))[None, :]
            dist[y0:y1, xs] = np.minimum(ly, lx)
            x += w
    return ids, dist


def save(out, name, albedo, height, rough, strength):
    a = np.clip(albedo, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(os.path.join(out, f"{name}_color.jpg"), quality=90)
    Image.fromarray(normal_from_height(height, strength)).save(os.path.join(out, f"{name}_normal.jpg"), quality=92)
    mr = np.zeros((S, S, 3), np.uint8)
    mr[..., 1] = np.clip(rough * 255, 0, 255).astype(np.uint8)
    Image.fromarray(mr).save(os.path.join(out, f"{name}_rough.jpg"), quality=90)


def col(rgb):
    return np.array(rgb, float)[None, None, :]


def estuco(out):
    base = fbm(2.6, 1, 11)
    fine = fbm(1.2, 40, 12)
    mottle = fbm(3.0, 1, 13)
    h = 0.6 * base + 0.25 * fine
    lum = 1 + 0.05 * mottle + 0.03 * fine
    albedo = col((226, 216, 196)) * lum[..., None]
    save(out, "Estuco", albedo, h, 0.82 + 0.06 * fine, 1.2)
    return lum, h, fine


def estuco_pintado(out, name, rgb, lum, h, fine, seed):
    wear = fbm(2.2, 3, seed)
    chip = (wear > 2.1).astype(float)  # pintura caída: se ve el estuco blanco
    chip = np.clip(chip + (fbm(1.0, 60, seed + 1) > 2.8), 0, 1)
    paint = col(rgb) * (lum[..., None] * (1 + 0.06 * wear[..., None]))
    white = col((226, 216, 196)) * lum[..., None]
    albedo = paint * (1 - chip[..., None]) + white * chip[..., None]
    save(out, name, albedo, h - 0.3 * chip, 0.75 + 0.1 * chip + 0.05 * fine, 1.2)


def piedra_bloques(out, name, rows, wmin, wmax, tint, var, seed):
    ids, dist = blocks(rows, wmin, wmax, 0, seed)
    r = np.random.default_rng(seed)
    nb = ids.max() + 1
    blk = r.normal(0, 1, (nb, 1)) * var * np.array([[1.0, 0.92, 0.8]]) + r.normal(0, 1.2, (nb, 3))
    shade = r.uniform(0.82, 1.12, nb)
    surf = fbm(2.0, 6, seed + 1)
    pits = fbm(1.0, 80, seed + 2)
    mortar_w = 5
    edge = np.clip(dist / mortar_w, 0, 1)
    chipped = np.clip(dist / 14 + 0.15 * surf, 0, 1)
    h = edge * (0.8 + 0.25 * surf) + 0.1 * pits - 0.4 * (1 - chipped)
    c = (col(tint) + blk[ids][..., :]) * shade[ids][..., None]
    c = c * (1 + 0.07 * surf[..., None] + 0.05 * pits[..., None])
    mortar = col((150, 140, 125)) * (1 + 0.05 * pits[..., None])
    m = edge[..., None]
    albedo = c * m + mortar * (1 - m)
    save(out, name, albedo, h, 0.86 - 0.08 * edge + 0.04 * pits, 3.5)


def losas(out):
    # Losas grandes e irregulares
    ids, dist = blocks(5, 0.16, 0.32, 0, 21)
    piedra_like = fbm(1.8, 4, 22)
    r = np.random.default_rng(23)
    nb = ids.max() + 1
    shade = r.uniform(0.85, 1.1, nb)
    tone = r.normal(0, 6, (nb, 1)) + r.normal(0, 1.5, (nb, 3))
    edge = np.clip(dist / 6, 0, 1)
    h = edge * (0.6 + 0.3 * piedra_like) + 0.08 * fbm(1.0, 90, 24)
    albedo = (col((178, 170, 156)) + tone[ids]) * shade[ids][..., None] * (1 + 0.06 * piedra_like[..., None])
    albedo = albedo * edge[..., None] + col((110, 104, 94)) * (1 - edge[..., None])
    save(out, "PisoLosas", albedo, h, 0.88, 3.0)


def basalto(out):
    n = fbm(1.6, 4, 31)
    pores = (fbm(0.6, 120, 32) > 1.9).astype(float)
    h = 0.5 * n - 0.9 * pores
    albedo = col((78, 74, 72)) * (1 + 0.12 * n[..., None]) * (1 - 0.35 * pores[..., None])
    save(out, "Basalto", albedo, h, 0.92, 3.0)


def madera(out):
    grain = stretched(1, 14, 2.0, 41)
    fine = stretched(1, 40, 1.2, 42)
    planks = 4
    x = np.arange(S)
    gap = (np.minimum(x % (S // planks), S // planks - 1 - x % (S // planks)) < 4).astype(float)[None, :].repeat(S, 0)
    r = np.random.default_rng(43)
    ps = r.uniform(0.85, 1.1, planks)[(x // (S // planks))][None, :]
    lum = (1 + 0.12 * grain + 0.06 * fine) * ps
    albedo = col((122, 84, 50)) * lum[..., None] * (1 - 0.6 * gap[..., None])
    h = 0.3 * grain + 0.2 * fine - 1.2 * gap
    save(out, "Madera", albedo, h, 0.8, 2.0)


def paja(out):
    a = stretched(30, 1, 1.4, 51)
    b = stretched(12, 1, 2.0, 52)
    rows = 8
    y = np.arange(S)
    band = ((y % (S // rows)) / (S // rows))[:, None].repeat(S, 1)
    h = 0.6 * a + 0.3 * b + 0.8 * band
    lum = 1 + 0.15 * a + 0.1 * b - 0.25 * (1 - band)
    albedo = col((196, 164, 98)) * lum[..., None]
    save(out, "Paja", albedo, h, 0.95, 2.5)


def petate(out):
    n = 16
    y, x = np.mgrid[0:S, 0:S]
    cell = S // n
    cx, cy = (x // cell) % 2, (y // cell) % 2
    over = (cx ^ cy).astype(float)
    lx = (x % cell) / cell
    ly = (y % cell) / cell
    strand = np.where(over > 0, np.sin(ly * np.pi), np.sin(lx * np.pi))
    fib = np.where(over > 0, stretched(1, 30, 1.2, 61), stretched(30, 1, 1.2, 62))
    h = strand + 0.15 * fib
    albedo = col((200, 170, 112)) * (0.85 + 0.15 * strand[..., None] + 0.05 * fib[..., None])
    save(out, "Petate", albedo, h, 0.9, 2.0)


def tierra(out):
    n = fbm(2.0, 2, 71)
    g = fbm(0.8, 100, 72)
    albedo = col((176, 146, 108)) * (1 + 0.08 * n[..., None] + 0.06 * g[..., None])
    save(out, "Tierra", albedo, 0.5 * n + 0.3 * g, 0.95, 1.5)


def pasto(out):
    n = fbm(2.0, 3, 81)
    b = fbm(0.8, 150, 82)
    albedo = col((80, 128, 56)) * (1 + 0.15 * n[..., None] + 0.12 * b[..., None])
    save(out, "Pasto", albedo, 0.3 * n + 0.5 * b, 0.95, 1.5)


PINTADOS = {
    "EstucoRojo": (162, 48, 38),
    "EstucoAzul": (60, 108, 166),
    "EstucoOcre": (204, 150, 64),
    "EstucoTurquesa": (44, 148, 146),
    "EstucoNegro": (46, 43, 41),
    "EstucoVerde": (48, 128, 76),
    "EstucoRosa": (206, 98, 126),
}


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "texturas")
    os.makedirs(out, exist_ok=True)
    lum, h, fine = estuco(out)
    for i, (name, rgb) in enumerate(PINTADOS.items()):
        estuco_pintado(out, name, rgb, lum, h, fine, 100 + i * 7)
    piedra_bloques(out, "PiedraLabrada", 8, 0.14, 0.3, (186, 174, 154), 9, 1)
    piedra_bloques(out, "PiedraEscalon", 6, 0.18, 0.4, (136, 128, 118), 7, 2)
    losas(out)
    basalto(out)
    madera(out)
    paja(out)
    petate(out)
    tierra(out)
    pasto(out)
    print("texturas en", out)


if __name__ == "__main__":
    main()
