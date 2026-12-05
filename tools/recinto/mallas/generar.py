"""
Convierte el recinto (RecintoSagrado.luau) en mallas 3D con texturas PBR: RecintoMallas.glb

1. Corre RecintoSagrado.luau fuera de Roblox (con mock.lua) para obtener todas las partes.
2. Cada parte se vuelve geometría; los cuerpos de las pirámides salen con talud inclinado
   y los techos altos en forma de trapecio.
3. Junta la geometría por edificio y material, con UV en escala real para que las texturas
   se repitan igual en todos lados, y escribe un .glb con las texturas incluidas.

Uso: python3 generar.py      (requiere lupa, numpy, pillow, scipy)
"""
import base64
import io
import json
import math
import os
import struct
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
TEX = os.path.join(HERE, "texturas")
MAX_TRIS = 18000

# Partes que se quedan como partes en Roblox (ver esProp en RecintoSagrado.luau)
PROP_FOLDERS = {"Brasero", "Estandarte"}
PROP_NAMES = {"Pelota", "Estanque"}

# Studs por repetición de cada textura
TILE = {
    "Estuco": 16, "PiedraLabrada": 14, "PiedraEscalon": 12, "PisoLosas": 28, "Basalto": 10,
    "Madera": 8, "Paja": 8, "Petate": 6, "Tierra": 24, "Pasto": 16,
}
PINTADOS = {
    "Estuco": (226, 216, 196), "EstucoRojo": (162, 48, 38), "EstucoAzul": (60, 108, 166),
    "EstucoOcre": (204, 150, 64), "EstucoTurquesa": (44, 148, 146), "EstucoNegro": (46, 43, 41),
    "EstucoVerde": (48, 128, 76), "EstucoRosa": (206, 98, 126),
}


def run_lua():
    import lupa
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(os.path.join(HERE, "mock.lua")).read())
    L.globals().warn = lambda *a: print("WARN", *a)
    mod = L.execute(open(os.path.join(ROOT, "RecintoSagrado.luau"), encoding="utf-8").read())
    root = mod(L.eval("{VariacionColor = 0}"))
    dump = L.eval('''function(root)
     local out={}
     local function inTree(o) while o do if o==root then return true end o=rawget(o,"_parent") end return false end
     for _,o in ipairs(ALL) do
      local p=o._p
      if p.Size and p.CFrame and inTree(o) then
       local path={} local q=rawget(o,'_parent') while q and q~=root do table.insert(path,1,q._p.Name) q=rawget(q,'_parent') end
       local c=p.Color or {R=0.6,G=0.6,B=0.6}
       out[#out+1]={path=path, cls=p.ClassName, name=p.Name, size={p.Size[1],p.Size[2],p.Size[3]}, pos={p.CFrame.p[1],p.CFrame.p[2],p.CFrame.p[3]}, R=p.CFrame.R, color={c.R*255,c.G*255,c.B*255}, shape=tostring(p.Shape), tr=p.Transparency or 0, mat=tostring(p.Material), ntags=#o._tags}
      end
     end
     return out end''')
    res = dump(root)

    def conv(x):
        if lupa.lua_type(x) == "table":
            keys = list(x.keys())
            if keys and all(isinstance(k, int) for k in keys):
                return [conv(x[k]) for k in sorted(keys)]
            return {k: conv(v) for k, v in x.items()}
        return x

    return [conv(res[k]) for k in sorted(res.keys())]


def es_prop(p):
    return (p["cls"] == "SpawnLocation" or p["name"] in PROP_NAMES or p["ntags"] > 0
            or any(f in PROP_FOLDERS for f in p["path"]))


def material_key(p):
    m = p["mat"].split(".")[-1]
    c = np.array(p["color"])
    if m in ("Plaster", "Limestone") and p["name"] not in ("Aro", "SoporteAro", "PiedraOfrendas"):
        best = min(PINTADOS, key=lambda k: np.sum((np.array(PINTADOS[k]) - c) ** 2))
        if np.sum((np.array(PINTADOS[best]) - c) ** 2) < 3000:
            return best
    table = {
        "Cobblestone": "PiedraLabrada", "Limestone": "PiedraLabrada", "Sandstone": "PiedraLabrada",
        "Slate": "PiedraEscalon", "Pavement": "PisoLosas", "Basalt": "Basalto",
        "Wood": "Madera", "WoodPlanks": "Madera", "Grass": "Paja", "LeafyGrass": "Pasto",
        "Sand": "Tierra", "Fabric": "Petate", "Plaster": "Estuco",
    }
    if m == "Cobblestone" and c.mean() < 160:
        return "PiedraEscalon"
    if m in table:
        return table[m]
    # Color liso (ojos, puertas, flores...)
    return "Color_%02x%02x%02x" % tuple(int(v) for v in c)


# ---------------------------------------------------------------- geometría
def unit_box():
    v = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
    quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return v, quads


def frustum(size, inset):
    """Caja con la cara de arriba más chica (talud). inset en studs por lado."""
    sx, sy, sz = size
    ix, iz = min(inset, sx * 0.3), min(inset, sz * 0.3)
    v = []
    for y, (hx, hz) in ((-sy / 2, (sx / 2, sz / 2)), (sy / 2, (sx / 2 - ix, sz / 2 - iz))):
        v += [[-hx, y, -hz], [hx, y, -hz], [hx, y, hz], [-hx, y, hz]]
    v = np.array(v, float)
    quads = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return v, quads


def wedge_geo():
    v = np.array([[-.5, -.5, -.5], [.5, -.5, -.5], [-.5, -.5, .5], [.5, -.5, .5], [-.5, .5, .5], [.5, .5, .5]])
    polys = [(0, 1, 3, 2), (2, 3, 5, 4), (0, 4, 5, 1), (0, 2, 4), (1, 5, 3)]
    return v, polys


def cylinder_geo(n):
    # eje X, radio 0.5, largo 1
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    ring0 = np.stack([np.full(n, -.5), .5 * np.cos(a), .5 * np.sin(a)], 1)
    ring1 = ring0.copy()
    ring1[:, 0] = .5
    v = np.vstack([ring0, ring1])
    polys = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    polys.append(tuple(range(n - 1, -1, -1)))
    polys.append(tuple(n + i for i in range(n)))
    return v, polys


def sphere_geo(nu=12, nv=8):
    v, polys = [], []
    for j in range(nv + 1):
        th = math.pi * j / nv
        for i in range(nu):
            ph = 2 * math.pi * i / nu
            v.append([.5 * math.sin(th) * math.cos(ph), .5 * math.cos(th), .5 * math.sin(th) * math.sin(ph)])
    for j in range(nv):
        for i in range(nu):
            a, b = j * nu + i, j * nu + (i + 1) % nu
            polys.append((a, b, b + nu, a + nu))
    return np.array(v), polys


class Mesh:
    def __init__(self):
        self.P, self.N, self.UV = [], [], []

    def add_poly(self, pts, tile, outward_hint=None):
        pts = np.asarray(pts, float)
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        for k in range(3, len(pts)):
            if np.linalg.norm(n) > 1e-9:
                break
            n = np.cross(pts[k - 1] - pts[0], pts[k] - pts[0])
        ln = np.linalg.norm(n)
        if ln < 1e-9:
            return
        n = n / ln
        if outward_hint is not None and np.dot(n, pts.mean(0) - outward_hint) < 0:
            n = -n
            pts = pts[::-1]
        ax = np.argmax(np.abs(n))
        if ax == 1:
            uv = pts[:, [0, 2]]
        elif ax == 0:
            uv = pts[:, [2, 1]]
        else:
            uv = pts[:, [0, 1]]
        uv = uv / tile
        for k in range(1, len(pts) - 1):
            for idx in (0, k, k + 1):
                self.P.append(pts[idx])
                self.N.append(n)
                self.UV.append((uv[idx][0], -uv[idx][1]))

    @property
    def tris(self):
        return len(self.P) // 3


def part_polys(p):
    size = np.array(p["size"], float)
    shape = p["shape"]
    name = p["name"]
    if p["cls"] == "WedgePart":
        v, polys = wedge_geo()
        v = v * size
    elif shape.endswith("Cylinder"):
        r = max(size[1], size[2]) / 2
        v, polys = cylinder_geo(int(np.clip(round(r * 2.2), 10, 40)))
        v = v * size
    elif shape.endswith("Ball"):
        v, polys = sphere_geo()
        v = v * size
    elif name.startswith("Cuerpo"):
        v, polys = frustum(size, size[1] * 0.24)
    elif name == "TechoAlto":
        v, polys = frustum(size, size[1] * 0.2)
    else:
        v, polys = unit_box()
        v = v * size
    R = np.array(p["R"], float).reshape(3, 3)
    w = v @ R.T + np.array(p["pos"], float)
    return w, polys


def build(parts, origin):
    groups = {}
    for p in parts:
        if es_prop(p) or p["tr"] >= 1:
            continue
        b = p["path"][0] if p["path"] else "Recinto"
        key = (b, material_key(p))
        mk = key[1]
        tile = TILE.get(mk, TILE["Estuco"] if mk.startswith("Estuco") else 8)
        w, polys = part_polys(p)
        w = w - origin
        center = w.mean(0)
        g = groups.setdefault(key, [Mesh()])
        if g[-1].tris > MAX_TRIS:
            g.append(Mesh())
        for poly in polys:
            g[-1].add_poly(w[list(poly)], tile, center)
    return groups


# ---------------------------------------------------------------- glTF
def write_glb(groups, path, preview_json=None):
    bin_ = bytearray()
    views, accessors, meshes, nodes, materials, textures, images = [], [], [], [], [], [], []
    mat_index, img_index = {}, {}

    def add_view(data, target=None):
        while len(bin_) % 4:
            bin_.append(0)
        off = len(bin_)
        bin_.extend(data)
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target:
            v["target"] = target
        views.append(v)
        return len(views) - 1

    def add_image(fname):
        if fname in img_index:
            return img_index[fname]
        data = open(os.path.join(TEX, fname), "rb").read()
        bv = add_view(data)
        images.append({"bufferView": bv, "mimeType": "image/png" if fname.endswith(".png") else "image/jpeg", "name": fname.rsplit(".", 1)[0]})
        textures.append({"source": len(images) - 1, "sampler": 0})
        img_index[fname] = len(textures) - 1
        return img_index[fname]

    def get_mat(mk):
        if mk in mat_index:
            return mat_index[mk]
        if mk.startswith("Color_"):
            h = mk[6:]
            rgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
            m = {"name": mk, "pbrMetallicRoughness": {"baseColorFactor": [*[c ** 2.2 for c in rgb], 1], "metallicFactor": 0, "roughnessFactor": 0.7}}
        else:
            m = {
                "name": mk,
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": add_image(f"{mk}_color.jpg")},
                    "metallicRoughnessTexture": {"index": add_image(f"{mk}_rough.jpg")},
                    "metallicFactor": 0,
                    "roughnessFactor": 1,
                },
                "normalTexture": {"index": add_image(f"{mk}_normal.jpg")},
            }
        materials.append(m)
        mat_index[mk] = len(materials) - 1
        return mat_index[mk]

    total = 0
    for (b, mk), lst in sorted(groups.items()):
        for i, mesh in enumerate(lst):
            if mesh.tris == 0:
                continue
            P = np.array(mesh.P, np.float32)
            N = np.array(mesh.N, np.float32)
            UV = np.array(mesh.UV, np.float32)
            idx = np.arange(len(P), dtype=np.uint32)
            # quitar vértices repetidos
            key = np.round(np.hstack([P, N, UV]), 4)
            uniq, inv = np.unique(key, axis=0, return_inverse=True)
            inv = inv.reshape(-1)
            P2, N2, UV2 = uniq[:, 0:3].astype(np.float32), uniq[:, 3:6].astype(np.float32), uniq[:, 6:8].astype(np.float32)
            idx = inv.astype(np.uint32)
            acc = []
            for arr, typ in ((P2, "VEC3"), (N2, "VEC3"), (UV2, "VEC2")):
                bv = add_view(arr.tobytes(), 34962)
                a = {"bufferView": bv, "componentType": 5126, "count": len(arr), "type": typ}
                if arr is P2:
                    a["min"] = P2.min(0).tolist()
                    a["max"] = P2.max(0).tolist()
                accessors.append(a)
                acc.append(len(accessors) - 1)
            bv = add_view(idx.tobytes(), 34963)
            accessors.append({"bufferView": bv, "componentType": 5125, "count": len(idx), "type": "SCALAR"})
            name = f"{b}_{mk}" + (f"_{i + 1}" if len(lst) > 1 else "")
            meshes.append({"name": name, "primitives": [{"attributes": {"POSITION": acc[0], "NORMAL": acc[1], "TEXCOORD_0": acc[2]}, "indices": len(accessors) - 1, "material": get_mat(mk)}]})
            nodes.append({"name": name, "mesh": len(meshes) - 1})
            total += mesh.tris
    gltf = {
        "asset": {"version": "2.0", "generator": "aztec-empire-rp tools/recinto/mallas/generar.py"},
        "scene": 0,
        "scenes": [{"name": "RecintoMallas", "nodes": [len(nodes)]}],
        "nodes": nodes + [{"name": "RecintoMallas", "children": list(range(len(nodes)))}],
        "meshes": meshes,
        "materials": materials,
        "textures": textures,
        "images": images,
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(bin_)}],
    }
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    while len(bin_) % 4:
        bin_.append(0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack("<II", len(bin_), 0x004E4942))
        f.write(bin_)
    return len(nodes), total


def main():
    if not os.path.isdir(TEX) or not os.listdir(TEX):
        subprocess.check_call([sys.executable, os.path.join(HERE, "texturas.py"), TEX])
    parts = run_lua()
    origin = np.array([1218.0, 55.0, 558.0])  # centro del recinto con la escala 3.5 del terreno
    groups = build(parts, origin)
    out = os.path.join(HERE, "RecintoMallas.glb")
    n, tris = write_glb(groups, out)
    biggest = max(m.tris for lst in groups.values() for m in lst)
    print(f"{out}: {n} mallas, {tris} triángulos (la más grande: {biggest}), {os.path.getsize(out) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
