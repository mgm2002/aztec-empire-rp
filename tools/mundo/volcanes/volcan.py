# Popocatépetl (humeante) e Iztaccíhuatl lejanos para MALLAS. Unidades: studs; el glb va en
# metros (1 stud = 0.28 m). Cada pieza cabe en 2048 studs (límite de MeshPart).
import numpy as np, trimesh, math, json, os
from PIL import Image
from scipy.ndimage import gaussian_filter
rng = np.random.default_rng(7)
M = 1.0  # el importador de Studio lee el glb como 1 unidad = 1 stud
OUT = "/home/claude/volcan/out"; os.makedirs(OUT, exist_ok=True)

def fbm(n, octs, seed):
    r = np.random.default_rng(seed); acc = np.zeros((n, n)); amp = 1.0; tot = 0
    for o in range(octs):
        s = max(1.0, n / (4 * 2 ** o))
        acc += amp * gaussian_filter(r.standard_normal((n, n)), s, mode="wrap") * s ** 0.5
        tot += amp; amp *= 0.5
    acc -= acc.mean(); return acc / (np.abs(acc).max() + 1e-9)

def popo(N, R, H):
    x = np.linspace(-R, R, N); X, Z = np.meshgrid(x, x)
    r = np.hypot(X, Z); th = np.arctan2(Z, X)
    t = r / R
    gull = 0.035 * np.sin(23 * th + 3 * np.sin(5 * th)) + 0.025 * np.sin(41 * th + 1.7) + 0.02 * np.sin(9 * th)
    te = np.clip(t * (1 + gull * np.clip(t * 3, 0, 1)), 0, 1.2)
    h = H * np.clip(1 - te, 0, 1) ** 1.55
    rc = 0.05; rim = H * (1 - rc) ** 1.55
    h = np.where(t < rc, rim - 0.07 * H * (1 - (t / rc) ** 2), h)
    h += 0.025 * H * fbm(N, 5, 1) * np.clip(t * 2, 0, 1) * np.clip(1 - t, 0, 1) * 4
    return X, Z, np.maximum(h, 0)

def izta(N, L, W, H):
    u = np.linspace(-L / 2, L / 2, N); X, Z = np.meshgrid(np.linspace(-L / 2, L / 2, N), u)
    uu = Z / (L / 2)
    # cabeza (norte, -Z), pecho, rodillas, pies
    ridge = (0.78 * np.exp(-((uu + 0.66) / 0.16) ** 2) + 1.0 * np.exp(-((uu + 0.05) / 0.22) ** 2)
             + 0.86 * np.exp(-((uu - 0.45) / 0.15) ** 2) + 0.72 * np.exp(-((uu - 0.78) / 0.12) ** 2)
             + 0.55 * np.exp(-((uu) / 0.75) ** 2))
    ridge = np.clip(ridge, 0, 1.05) * np.clip(1 - np.abs(uu) ** 6, 0, 1)
    wv = W / 2 * (0.75 + 0.35 * ridge)
    tv = np.abs(X) / wv
    h = H * ridge * np.clip(1 - tv, 0, 1) ** 1.35
    h *= 1 + 0.06 * fbm(N, 5, 2)
    h += 0.02 * H * fbm(N, 6, 3) * (h > 1)
    return X, Z, np.maximum(h, 0)

def textura(h, H, snow, name, seed):
    n = h.shape[0]
    nz = fbm(n, 6, seed)
    gy, gx = np.gradient(h)
    slope = np.hypot(gx, gy); slope /= slope.max() + 1e-9
    f = h / H
    base = np.array([78, 92, 66.0]); rock = np.array([112, 102, 94.0]); hi = np.array([146, 140, 136.0])
    nieve = np.array([238, 241, 246.0])
    c = np.where((f < 0.35)[..., None], base, rock)
    a = np.clip((f - 0.25) / 0.2, 0, 1)[..., None]; c = base * (1 - a) + rock * a
    b = np.clip((f - 0.55) / 0.15, 0, 1)[..., None]; c = c * (1 - b) + hi * b
    sl = snow + 0.05 * nz - 0.06 * slope
    s = np.clip((f - sl) / 0.04, 0, 1)[..., None]; c = c * (1 - s) + nieve * s
    c *= (1 + 0.12 * nz)[..., None]
    img = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)
    img.save(f"{OUT}/{name}_color.png"); return img

def mallas(X, Z, h, img, name, tile=1800, minh=3):
    n = X.shape[0]
    x0, x1, z0, z1 = X.min(), X.max(), Z.min(), Z.max()
    V = np.stack([X, h, Z], -1).reshape(-1, 3)
    UV = np.stack([(X - x0) / (x1 - x0), 1 - (Z - z0) / (z1 - z0)], -1).reshape(-1, 2)
    idx = np.arange(n * n).reshape(n, n)
    a, b, c, d = idx[:-1, :-1], idx[:-1, 1:], idx[1:, :-1], idx[1:, 1:]
    F = np.concatenate([np.stack([a, c, b], -1).reshape(-1, 3), np.stack([b, c, d], -1).reshape(-1, 3)])
    hv = h.reshape(-1)
    F = F[hv[F].max(1) > minh]
    cen = V[F].mean(1)
    nx = int(math.ceil((x1 - x0) / tile)); nzt = int(math.ceil((z1 - z0) / tile))
    piezas = []
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=img, metallicFactor=0, roughnessFactor=1)
    for i in range(nx):
        for j in range(nzt):
            sel = ((cen[:, 0] >= x0 + i * tile) & (cen[:, 0] < x0 + (i + 1) * tile + (i == nx - 1)) &
                   (cen[:, 2] >= z0 + j * tile) & (cen[:, 2] < z0 + (j + 1) * tile + (j == nzt - 1)))
            if sel.sum() == 0: continue
            f = F[sel]; u, inv = np.unique(f, return_inverse=True)
            m = trimesh.Trimesh(V[u] * M, inv.reshape(-1, 3), process=False,
                                visual=trimesh.visual.TextureVisuals(uv=UV[u], material=mat))
            ext = (V[u].max(0) - V[u].min(0))
            assert ext.max() <= 2048, ext
            piezas.append((f"{name}_{len(piezas)+1}", m, len(f), ext.round().tolist()))
    return piezas

def fumarola(H, largo=1900, sube=1150):
    # columna de humo que sube del cráter y se dobla con el viento (+X local); 2 piezas
    ts = np.linspace(0, 1, 60); k = 24
    path = np.stack([largo * ts ** 1.6, H + sube * (1 - (1 - ts) ** 2), 160 * np.sin(ts * 5)], -1)
    rad = 70 + 480 * ts ** 0.8
    rings = []
    for i, t in enumerate(ts):
        tg = path[min(i + 1, 59)] - path[max(i - 1, 0)]; tg /= np.linalg.norm(tg)
        up = np.array([0, 0, 1.0]); n1 = np.cross(tg, up); n1 /= np.linalg.norm(n1); n2 = np.cross(tg, n1)
        ring = []
        for j in range(k):
            a = 2 * math.pi * j / k
            w = 1 + 0.22 * math.sin(3 * a + 7 * t) + 0.15 * math.sin(5 * a + 13 * t + 1) + 0.1 * rng.standard_normal()
            ring.append(path[i] + rad[i] * w * (math.cos(a) * n1 + math.sin(a) * n2))
        rings.append(ring)
    rings = np.array(rings)
    piezas = []
    for nombre, a, b in (("Fumarola_A", 0, 34), ("Fumarola_B", 33, 60)):
        R = rings[a:b]; n = len(R); verts = R.reshape(-1, 3); faces = []
        for i in range(n - 1):
            for j in range(k):
                p, q = i * k + j, i * k + (j + 1) % k
                faces += [[p, p + k, q], [q, p + k, q + k]]
        m = trimesh.Trimesh(verts * M, np.array(faces), process=False)
        m.visual = trimesh.visual.ColorVisuals(m, face_colors=[205, 200, 196, 255])
        ext = verts.max(0) - verts.min(0); assert ext.max() <= 2048, ext
        piezas.append((nombre, m, len(faces), ext.round().tolist()))
    return piezas

HP, RP = 2000.0, 3500.0
X, Z, h = popo(151, RP, HP)
imgP = textura(h, HP, 0.64, "popo", 11)
HI = 1700.0
X2, Z2, h2 = izta(161, 7200.0, 3900.0, HI)
imgI = textura(h2, HI, 0.70, "izta", 12)
info = {}
for nombre, Xs, Zs, hs, img in (("Popocatepetl", X, Z, h, imgP), ("Iztaccihuatl", X2, Z2, h2, imgI)):
    piezas = mallas(Xs, Zs, hs, img, nombre)
    sc = trimesh.Scene()
    for nm, m, nf, ext in piezas:
        sc.add_geometry(m, node_name=nm, geom_name=nm)
    if nombre == "Popocatepetl":
        for nm, fm, nf, ext in fumarola(HP):
            sc.add_geometry(fm, node_name=nm, geom_name=nm)
            piezas.append((nm, fm, nf, ext))
    sc.export(f"{OUT}/{nombre}.glb")
    info[nombre] = [(p[0], p[2], p[3]) for p in piezas]
    print(nombre, "piezas", len(piezas), "tris", sum(p[2] for p in piezas), "max por pieza", max(p[2] for p in piezas))
json.dump(info, open(f"{OUT}/info.json", "w"), indent=1)
