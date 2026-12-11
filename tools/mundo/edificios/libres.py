import pickle,json,math,numpy as np
from scipy import ndimage as ndi
def lv(k,n): return pickle.load(open(f'lvl_{k}_{n}.pkl','rb'))
def libre(k,n,px,pz,clear=3.5,buscar=10):
    bx,W,Fl,geo=lv(k,n); x0,z0,nx,nz=geo
    Wd=ndi.binary_dilation(W,iterations=int(clear))
    best=None
    for r in np.arange(0,buscar,0.5):
        for a in np.arange(0,360,15):
            x,z=px+r*math.cos(math.radians(a)),pz+r*math.sin(math.radians(a))
            j,i=int(x-x0),int(z-z0)
            if 0<=i<nz and 0<=j<nx and not Wd[i,j]:
                # floor: no bumps around (altars, stairs)
                win=Fl[max(0,i-3):i+4,max(0,j-3):j+4]
                if win.max()-win.min()<0.6: return (round(x,1),round(float(Fl[i,j]),2),round(z,1))
    return None
L=[]
def add(k,n,tipo,px,pz,rango,brillo,clear=3.5):
    p=libre(k,n,px,pz,clear)
    if p is None: print('SIN LUGAR',k,tipo,px,pz); return
    if math.hypot(p[0]-px,p[2]-pz)>0.1: print('movido',k,tipo,(px,pz),'->',p)
    L.append(dict(edificio=k,tipo=tipo,x=p[0],piso=p[1],z=p[2],rango=rango,brillo=brillo))
# Calmécac: 4 patios chicos (1 tlecuilli al centro) y patio central (4)
for (a,b,c,d) in [(719,760,190,248),(957,997,190,248),(719,760,277,336),(957,997,277,336)]:
    if a==957 and c==277: c=316  # en el patio con el temazcal: entre éste y la galería sur
    add("Calmecac","planta","Mueble_Tlecuilli_Pedestal",(a+b)/2,(c+d)/2,24,0.9)
for px,pz in [(833,228),(883,228),(833,312),(883,312)]:
    add("Calmecac","planta","Mueble_Tlecuilli_Pedestal",px,pz,24,0.9)
# Mercado: anillo de antorchas de ocote en la orilla de la plaza + 2 tlecuilli al centro
X0,X1,Z0,Z1=703,988,803,967; ins=8
xs=np.linspace(X0+ins,X1-ins,7)
for x in xs:
    add("Mercado","planta","Mueble_Antorcha_Ocote",x,Z1-ins,22,0.8)
    if not (815<x<875): add("Mercado","planta","Mueble_Antorcha_Ocote",x,Z0+ins+4,22,0.8)
for z in np.linspace(Z0+ins+4,Z1-ins,5)[1:-1]:
    add("Mercado","planta","Mueble_Antorcha_Ocote",X0+ins,z,22,0.8)
    add("Mercado","planta","Mueble_Antorcha_Ocote",X1-ins,z,22,0.8)
for px in (800,890):
    add("Mercado","planta","Mueble_Tlecuilli_Pedestal",px,885,28,0.9)
json.dump(L,open('libres.json','w'),indent=0)
import collections; print(len(L),collections.Counter((l['edificio'],l['tipo']) for l in L))
