import sys, json, glob, os
from PIL import Image, ImageDraw, ImageFont
d = sys.argv[1]; out = sys.argv[2]; names = sys.argv[3].split(',')
f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 22)
f2 = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 18)
tris = {}
for j in sorted(glob.glob(d + '/tris_*.json'), key=os.path.getmtime):
    try: tris.update(json.load(open(j)))
    except Exception: pass
W = 360; rows = []
for n in names:
    a = Image.open(f'{d}/{n}_alta.png').convert('RGB'); l = Image.open(f'{d}/{n}_ligera.png').convert('RGB')
    a = a.resize((W, int(a.height*W/a.width))); l = l.resize((W, int(l.height*W/l.width)))
    r = Image.new('RGB', (2*W+20, a.height+70), (245,242,236)); r.paste(a, (0,60)); r.paste(l, (W+20,60))
    dr = ImageDraw.Draw(r); t = tris.get(n, {})
    dr.text((8,6), n.replace('_',' '), fill=(40,30,20), font=f)
    dr.text((8,34), f"original {t.get('alta','?'):,} tri", fill=(90,70,50), font=f2)
    dr.text((W+28,34), f"ligera {t.get('ligera','?'):,} tri", fill=(30,110,40), font=f2)
    rows.append(r)
cols = 2; rw = rows[0].width; rh = max(r.height for r in rows)
sheet = Image.new('RGB', (cols*rw+(cols+1)*20, ((len(rows)+cols-1)//cols)*(rh+20)+20), (225,220,210))
for i, r in enumerate(rows): sheet.paste(r, (20+(i%cols)*(rw+20), 20+(i//cols)*(rh+20)))
sheet.save(out, quality=88); print(out, sheet.size)
