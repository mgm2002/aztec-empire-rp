# textura repetible de sillares de caliza (color + normal), 1024 px = 4x4 studs
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
N = 1024; rng = np.random.default_rng(3)
def ruido(esc, amp):
    a = rng.random((N//esc + 1, N//esc + 1)); a[-1, :] = a[0, :]; a[:, -1] = a[:, 0]   # repetible
    r = Image.fromarray((a*255).astype(np.uint8)).resize((N + esc, N + esc), Image.BICUBIC).crop((0, 0, N, N))
    return (np.asarray(r, np.float32)/255 - 0.5)*amp
def hacer(nombre, filas, cols, tono):
    H = np.zeros((N, N), np.float32); col = np.zeros((N, N, 3), np.float32)
    alto = N//filas; jun = 9
    for f in range(filas):
        off = (f % 2)*(N//cols//2) + int(rng.integers(-30, 30))
        ws = rng.uniform(0.75, 1.25, cols); ws = (ws/ws.sum()*N).astype(int); ws[-1] = N - ws[:-1].sum()
        x = off
        for w in ws:
            img = Image.new('L', (N, N), 0); d = ImageDraw.Draw(img)
            for dx in (-N, 0, N):
                d.rounded_rectangle([x + dx + jun, f*alto + jun, x + dx + w - jun, (f + 1)*alto - jun], radius=14, fill=255)
            m = np.asarray(img.filter(ImageFilter.GaussianBlur(4)), np.float32)/255
            h = rng.uniform(0.8, 1.0); H = np.maximum(H, m*h)
            c = np.array(tono)*rng.uniform(0.9, 1.08)
            col = col*(1 - m[..., None]) + c*m[..., None]
            x += w
    mort = np.array(tono)*0.8
    col = col*np.clip(H*1.6, 0, 1)[..., None] + mort*(1 - np.clip(H*1.6, 0, 1))[..., None]
    Hs = H + ruido(4, 0.05) + ruido(16, 0.08) + ruido(64, 0.06)
    col *= (1 + ruido(8, 0.12) + ruido(32, 0.1) + ruido(2, 0.05))[..., None]
    gy, gx = np.gradient(Hs*0.05/(4/N))
    n = np.dstack([-gx, gy, np.ones_like(H)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    ao = np.clip(0.75 + 0.3*H, 0, 1.05)
    Image.fromarray((np.clip(col*ao[..., None], 0, 1)*255).astype(np.uint8)).save(f'{nombre}_color.png')
    Image.fromarray(((n*0.5 + 0.5)*255).astype(np.uint8)).save(f'{nombre}_normal.png')
CALIZA = (0.78, 0.74, 0.66)
hacer('Sillares', 4, 3, CALIZA)
hacer('Losas', 3, 3, (0.74, 0.7, 0.63))
print('ok')
