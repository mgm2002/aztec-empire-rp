import json,math,numpy as np
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from scipy import ndimage as ndi
D=json.load(open('estructuras.json'))
TORCH_R=20; MIN_SEP=13; META=0.65; MIN_GAIN=15
def boxes(k): return D[k]['walls']+D[k]['floor']
def raster(bx,x0,z0,nx,nz,pred):
    """returns bool mask of cells inside boxes satisfying pred, and arrays of bottom/top"""
    gx,gz=np.meshgrid(np.arange(nx)+x0+0.5,np.arange(nz)+z0+0.5)
    M=np.zeros((nz,nx),bool)
    for w in bx:
        x,y,z,a,b,c,d,sx,sy,sz=w
        if not pred(w): continue
        hx=abs(a)*sx/2+abs(c)*sz/2; hz=abs(b)*sx/2+abs(d)*sz/2
        j0,j1=max(0,int(x-hx-x0)-1),min(nx,int(x+hx-x0)+2); i0,i1=max(0,int(z-hz-z0)-1),min(nz,int(z+hz-z0)+2)
        if j0>=j1 or i0>=i1: continue
        dx,dz=gx[i0:i1,j0:j1]-x,gz[i0:i1,j0:j1]-z
        m=(abs(a*dx+b*dz)<=sx/2)&(abs(c*dx+d*dz)<=sz/2); M[i0:i1,j0:j1]|=m
    return M
def topmap(bx,x0,z0,nx,nz,ymax):
    gx,gz=np.meshgrid(np.arange(nx)+x0+0.5,np.arange(nz)+z0+0.5)
    T=np.full((nz,nx),-1e9)
    for w in bx:
        x,y,z,a,b,c,d,sx,sy,sz=w; top=y+sy/2
        if top>ymax: continue
        hx=abs(a)*sx/2+abs(c)*sz/2; hz=abs(b)*sx/2+abs(d)*sz/2
        j0,j1=max(0,int(x-hx-x0)-1),min(nx,int(x+hx-x0)+2); i0,i1=max(0,int(z-hz-z0)-1),min(nz,int(z+hz-z0)+2)
        if j0>=j1 or i0>=i1: continue
        dx,dz=gx[i0:i1,j0:j1]-x,gz[i0:i1,j0:j1]-z
        m=(abs(a*dx+b*dz)<=sx/2)&(abs(c*dx+d*dz)<=sz/2)
        sub=T[i0:i1,j0:j1]; sub[m]=np.maximum(sub[m],top)
    return T
def holds(bx,px,pz,y0,y1):
    for w in bx:
        x,y,z,a,b,c,d,sx,sy,sz=w; dx,dz=px-x,pz-z
        if abs(a*dx+b*dz)<=sx/2 and abs(c*dx+d*dz)<=sz/2 and y-sy/2<=y0 and y+sy/2>=y1: return True
    return False
def vis(W,x0,z0,px,pz,R):
    M=np.zeros(W.shape,bool); nz,nx=W.shape
    for ang in np.arange(0,360,1.5):
        dx,dz=math.cos(math.radians(ang)),math.sin(math.radians(ang)); t=0
        while t<R:
            i,j=int(pz-z0+dz*t),int(px-x0+dx*t)
            if i<0 or j<0 or i>=nz or j>=nx or W[i,j]: break
            M[i,j]=True; t+=0.5
    return M
def nivel(k,F,area):
    """area = (xmin,xmax,zmin,zmax) region; F = nominal floor"""
    bx=boxes(k); x0,x1,z0,z1=area; nx,nz=int(x1-x0),int(z1-z0)
    band=F+3.5
    W=raster(bx,x0,z0,nx,nz,lambda w: w[1]-w[8]/2<=band<=w[1]+w[8]/2)
    Fl=topmap(bx,x0,z0,nx,nz,F+2.0)
    techo=raster(bx,x0,z0,nx,nz,lambda w: w[1]-w[8]/2>=F+7 and min(w[7],w[9])>3 and w[1]-w[8]/2<F+30)
    suelo=(Fl>F-2.5)
    I=techo&~W&suelo
    I=ndi.binary_opening(I,iterations=1)
    return bx,W,Fl,techo,suelo,I,(x0,z0,nx,nz)
def candidatos(bx,W,Fl,I,geo,sol=2):
    x0,z0,nx,nz=geo; cands=[]
    for i in range(2,nz-2):
        for j in range(2,nx-2):
            if not I[i,j]: continue
            for di,dj in((1,0),(-1,0),(0,1),(0,-1)):
                if W[i+di,j+dj]:
                    # wall must continue +-2 cells along
                    if not all(W[i+di+s*dj,j+dj+s*di] for s in range(-sol,sol+1) if s): break
                    px,pz=j+x0+0.5,i+z0+0.5  # celda junto al muro (como en las casas)
                    f=Fl[i,j]
                    for h in(6.5,7.0,7.5,5.5,9.0):  # h = altura de la llama sobre el piso
                        if holds(bx,px+dj*1.2,pz+di*1.2,f+h-2.6,f+h+0.3): cands.append((px,pz,-dj,-di,f,h)); break
                    break
    return cands
def greedy(W,I,geo,cands,lit,meta=META,maxn=200,sep_extra=()):
    x0,z0,nx,nz=geo; chosen=[]; cache={}
    for n in range(maxn):
        if ((lit>0)&I).sum()/I.sum()>=meta: break
        best=None
        for c in cands:
            if any(math.hypot(c[0]-q[0],c[1]-q[1])<MIN_SEP for q in chosen+list(sep_extra)): continue
            key=(c[0],c[1])
            if key not in cache: cache[key]=vis(W,x0,z0,c[0]+c[2]*0.8,c[1]+c[3]*0.8,TORCH_R)&I
            g=int((cache[key]&(lit==0)).sum())
            if best is None or g>best[0]: best=(g,c)
        if not best or best[0]<MIN_GAIN: break
        chosen.append(best[1]); lit+=cache[(best[1][0],best[1][1])]
    return chosen,lit
