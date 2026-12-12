# normal y color (piedra y pintada) a 1024 desde el mapa de alturas de 2048
import numpy as np
from PIL import Image, ImageFilter
H = np.load('altura.npy'); Z = np.load('zonas.npy'); N = H.shape[0]
rng = np.random.default_rng(7)
# grano de piedra
def ruido(esc, amp):
    r = Image.fromarray((rng.random((N//esc, N//esc))*255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
    return (np.asarray(r, np.float32)/255 - 0.5)*amp
Hs = H + ruido(2, 0.008) + ruido(4, 0.012) + ruido(16, 0.02) + ruido(128, 0.03)
dentro = H > 0.01
PROF = 0.32; PX = 12.8/(N*1000/2048*2)           # studs de relieve para H=1 y studs por pixel
gy, gx = np.gradient(Hs*PROF/PX)
n = np.dstack([-gx, gy, np.ones_like(H)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
n[~dentro] = (0, 0, 1)
nm = ((n*0.5 + 0.5)*255).astype(np.uint8)
def cuartos(img, base):
    h = N//2
    for i, (x, y) in enumerate(((0, 0), (h, 0), (0, h), (h, h))):
        img.crop((x, y, x + h, y + h)).resize((1024, 1024), Image.LANCZOS).save(f'{base}_{i}.png')
    img.resize((1024, 1024), Image.LANCZOS).save(base + '.png')
cuartos(Image.fromarray(nm), 'Piedra_Sol_normal')
# oclusion de cavidades
blur = np.asarray(Image.fromarray((H*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10*N/2048)), np.float32)/255
ao = np.clip(1 - (blur - H)*2.6, 0.45, 1.08)
blur2 = np.asarray(Image.fromarray((H*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(40*N/2048)), np.float32)/255
ao *= np.clip(1 - (blur2 - H)*0.8, 0.7, 1.05)
def srgb(c): return np.array(c, np.float32)/255
PIEDRA = srgb((172, 166, 154))
manchas = 1 + ruido(32, 0.12) + ruido(256, 0.1) + ruido(4, 0.06) + ruido(2, 0.04)
base = PIEDRA[None, None, :]*manchas[..., None]
def guardar(col, nombre):
    col = col*ao[..., None]
    col[~dentro] = PIEDRA*0.95
    cuartos(Image.fromarray((np.clip(col, 0, 1)*255).astype(np.uint8)), nombre[:-4])
guardar(base.copy(), 'Piedra_Sol_color_piedra.png')
# pintada (reconstruccion), desgastada: mezcla 0.55 sobre la piedra
PAL = {1: (178, 64, 50), 2: (205, 190, 160), 3: (70, 140, 150), 4: (80, 150, 120), 5: (190, 75, 55), 6: (222, 180, 80),
       7: (225, 180, 90), 8: (70, 140, 150), 9: (70, 140, 150), 10: (226, 170, 70), 11: (222, 180, 80)}
pint = base.copy()
for z, c in PAL.items():
    m = Z == z; pint[m] = pint[m]*0.45 + srgb(c)*manchas[m][..., None]*0.55
guardar(pint, 'Piedra_Sol_color_pintada.png')
cu = (PIEDRA[None, None, :]*(1 + ruido(32, 0.12) + ruido(4, 0.06))[..., None])[:512, :512]
Image.fromarray((np.clip(cu, 0, 1)*255).astype(np.uint8)).save('Piedra_Sol_cuerpo.png')
print('ok')
