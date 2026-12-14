# textura repetible de friso con greca escalonada (xicalcoliuhqui) tallada en caliza: 1024x256 = 8 x 2 studs
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
Wd, Hd = 1024, 256; rng = np.random.default_rng(5)
img = Image.new('L', (Wd, Hd), 0); d = ImageDraw.Draw(img)
T = 22   # grosor del trazo
U = 256  # una greca cada 2 studs
for k in range(Wd//U + 1):
    x0 = k*U
    # escalones que suben de izquierda a derecha
    pts = [(x0, 220)]
    for s in range(4):
        pts += [(x0 + 28 + s*28, 220 - s*36), (x0 + 28 + s*28, 220 - (s + 1)*36)]
    pts += [(x0 + 140, 76)]
    # gancho en espiral
    pts += [(x0 + 220, 76), (x0 + 220, 200), (x0 + 168, 200), (x0 + 168, 128), (x0 + 196, 128)]
    d.line(pts, fill=255, width=T, joint='curve')
d.rectangle([0, 0, Wd, 14], fill=255); d.rectangle([0, Hd - 14, Wd, Hd], fill=255)   # filetes
m = np.asarray(img.filter(ImageFilter.GaussianBlur(3)), np.float32)/255
def ruido(ex, ey, amp):
    a = rng.random((Hd//ey + 1, Wd//ex + 1)); a[-1, :] = a[0, :]; a[:, -1] = a[:, 0]
    r = Image.fromarray((a*255).astype(np.uint8)).resize((Wd + ex, Hd + ey), Image.BICUBIC).crop((0, 0, Wd, Hd))
    return (np.asarray(r, np.float32)/255 - 0.5)*amp
H = m*0.8 + ruido(8, 8, 0.06) + ruido(32, 32, 0.05)
cal = np.array([0.78, 0.74, 0.66])*np.array([0.9, 0.88, 0.84])
fondo = cal*0.8
col = fondo[None, None, :]*(1 - m[..., None]) + cal[None, None, :]*m[..., None]
# pintura roja gastada solo en el fondo hundido (poca)
roja = np.array([0.55, 0.24, 0.19])
mezcla = (1 - m)*0.13
col = col*(1 - mezcla[..., None]) + roja*mezcla[..., None]
col *= (1 + ruido(4, 4, 0.1) + ruido(16, 16, 0.1))[..., None]
gy, gx = np.gradient(H*0.06/(8/Wd))
n = np.dstack([-gx, gy, np.ones_like(H)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
ao = 0.8 + 0.22*m
Image.fromarray((np.clip(col*ao[..., None], 0, 1)*255).astype(np.uint8)).save('Greca_color.png')
Image.fromarray(((n*0.5 + 0.5)*255).astype(np.uint8)).save('Greca_normal.png')
print('ok')
