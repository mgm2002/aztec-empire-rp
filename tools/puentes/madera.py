# texturas repetibles de madera (color + normal), 1024 px
import numpy as np
from PIL import Image
N = 1024; rng = np.random.default_rng(7)
def ruido(ex, ey, amp):
    a = rng.random((N//ey + 1, N//ex + 1)); a[-1, :] = a[0, :]; a[:, -1] = a[:, 0]
    r = Image.fromarray((a*255).astype(np.uint8)).resize((N + ex, N + ey), Image.BICUBIC).crop((0, 0, N, N))
    return (np.asarray(r, np.float32)/255 - 0.5)*amp
def guardar(nombre, col, H, k):
    gy, gx = np.gradient(H*k)
    n = np.dstack([-gx, gy, np.ones_like(H)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray((np.clip(col, 0, 1)*255).astype(np.uint8)).save(f'{nombre}_color.png')
    Image.fromarray(((n*0.5 + 0.5)*255).astype(np.uint8)).save(f'{nombre}_normal.png')
# Tablon: veta a lo largo de U (x). Un tile = 1 tablon de ancho (V) y 8 studs de largo
y = np.linspace(0, 1, N, endpoint=False)[:, None]
veta = ruido(256, 4, 1.0) + ruido(128, 2, 0.6) + ruido(512, 16, 0.8)
anillos = np.sin((y*14 + veta*1.2)*2*np.pi)
H = 0.5 + 0.12*anillos + ruido(64, 2, 0.15)
borde = np.clip(np.minimum(y, 1 - y)/0.04, 0, 1)        # cantos redondeados
H = H*borde**0.5
base = np.array([0.50, 0.36, 0.22])
col = base[None, None, :]*(1 + 0.18*anillos[..., None] + ruido(32, 2, 0.25)[..., None] + ruido(256, 64, 0.2)[..., None])
col *= (0.6 + 0.4*borde)[..., None]
guardar('Tablon', col, H, 0.06*N/8)
# Tronco: corteza clara de ahuejote/cedro, veta vertical en V (a lo largo del tronco = U)
fis = ruido(64, 6, 1.0) + ruido(16, 3, 0.5)
H = np.clip(0.5 + fis*0.6, 0, 1)
crest = np.clip((np.abs(np.sin((y*10 + ruido(128, 8, 0.6))*np.pi)) - 0.1)*3, 0, 1)
H = H*0.6 + crest*0.4
base = np.array([0.36, 0.28, 0.20])
col = base[None, None, :]*(0.7 + 0.5*H[..., None] + ruido(16, 4, 0.2)[..., None])
guardar('Tronco', col, H, 0.08*N/4)
print('ok')
