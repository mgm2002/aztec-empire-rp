import json,math,numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon
D=json.load(open("casas.json"))
DOORS={ # name: (x,y,z,width,exterior dir, floor)
"Baja_1":(1966.2,61.2,-141.4,8.6,"+X",57.1),"Baja_2":(1966.2,61.2,16.4,8.5,"+X",57.1),"Baja_3":(1966.2,61.2,1087.2,8.6,"+X",57.1),"Baja_4":(1966.2,61.2,1242.9,7.2,"+X",57.1),
"Casa_Clase_Baja":(1953.1,63.7,229.8,4.3,"+X",59.6),"Casa_Clase_Alta":(1977.3,64.0,955.1,9.6,"+X",60.0),
"MediaAlta_1":(1042.0,64.9,-176.1,8.6,"-Z",60.3),"MediaAlta_2":(822.4,64.3,-176.3,6.4,"-Z",60.3),"MediaAlta_3":(503.9,65.3,347.9,8.6,"-X",60.7),"MediaAlta_4":(503.9,64.9,108.6,7.2,"-X",60.3),
"Palacio_Norte":(1924.2,66.8,551.4,14.3,"+Z",61.4),"Palacio_Poniente":(1307.4,66.1,-132.4,13.5,"-X",60.7),"Palacio_Sur":(540.2,67.5,645.4,14.3,"-Z",62.1),"Palacio_Oriente":(1098.7,66.5,1242.6,14.3,"-X",62.4)}
LETRA={"Palacio_Oriente":"A","Palacio_Norte":"B","Palacio_Poniente":"C","Palacio_Sur":"D","Casa_Clase_Alta":"E","MediaAlta_3":"F","MediaAlta_4":"G","MediaAlta_1":"H","MediaAlta_2":"I","Casa_Clase_Baja":"J","Baja_3":"K","Baja_2":"L","Baja_1":"M","Baja_4":"N"}
BUDGET={"A":8,"B":8,"C":7,"D":7,"E":6,"F":5,"G":5,"H":5,"I":4,"J":4,"K":3,"L":3,"M":3,"N":3}
def exist_r(name):
    for k,r in (("Antorcha",14),("Pebetero",14),("Brasero_Grande",12),("Fuego_Brasero",12),("Brasero",10),("Fogon",10),("Fogata",10),("Tlecuil",9),("Altar",5),("Sahumador",4)):
        if k in name: return r
    return 0
DIRS={"+X":(1,0),"-X":(-1,0),"+Z":(0,1),"-Z":(0,-1)}
TORCH_R=16; MIN_GAIN=70; MIN_SEP=14; H_TORCH=7
out={}; figs=[]
def raster(walls,floor):
    xs=[];zs=[]
    for w in walls:
        x,y,z,a,b,c,d,sx,sy,sz=w; r=math.hypot(sx,sz)/2; xs+=[x-r,x+r]; zs+=[z-r,z+r]
    x0,x1,z0,z1=min(xs)-4,max(xs)+4,min(zs)-4,max(zs)+4
    nx,nz=int(x1-x0)+1,int(z1-z0)+1
    W=np.zeros((nz,nx),bool); B=np.full((nz,nx),np.nan)
    gx,gz=np.meshgrid(np.arange(nx)+x0+0.5,np.arange(nz)+z0+0.5)
    for w in walls:
        x,y,z,a,b,c,d,sx,sy,sz=w
        if max(sx,sz)<6: continue
        dx,dz=gx-x,gz-z; lx=a*dx+b*dz; lz=c*dx+d*dz
        m=(abs(lx)<=sx/2)&(abs(lz)<=sz/2); W|=m; B[m]=np.fmin(B[m],y-sy/2) if False else np.where(np.isnan(B[m]),y-sy/2,np.minimum(B[m],y-sy/2))
    return W,x0,z0,B
def vis(W,x0,z0,px,pz,R):
    M=np.zeros(W.shape,bool); nz,nx=W.shape
    for ang in np.arange(0,360,1.5):
        dx,dz=math.cos(math.radians(ang)),math.sin(math.radians(ang)); t=0
        while t<R:
            i,j=int(pz-z0+dz*t),int(px-x0+dx*t)
            if i<0 or j<0 or i>=nz or j>=nx or W[i,j]: break
            M[i,j]=True; t+=0.5
    return M
fig,axs=plt.subplots(4,4,figsize=(26,26))
for ax,(k,dd) in zip(axs.flat,sorted(D.items(),key=lambda kv:LETRA[kv[0]])):
    L=LETRA[k]; door=DOORS[k]; floor=door[5]
    W,x0,z0,B=raster(dd["walls"],floor)
    # inside = bbox of walls (low) shrink
    ii,jj=np.where(W); I=np.zeros(W.shape,bool); I[ii.min():ii.max()+1,jj.min():jj.max()+1]=True; I&=~W
    lit=np.zeros(W.shape,int)
    for l in dd["lights"]:
        r=exist_r(l[4])
        if r: lit+=vis(W,x0,z0,l[0],l[2],r)
    lit_exist=lit.copy()
    # candidates
    cands=[]; nz,nx=W.shape
    for i in range(1,nz-1,2):
        for j in range(1,nx-1):
            if not I[i,j]: continue
            for di,dj in((1,0),(-1,0),(0,1),(0,-1)):
                if W[i+di,j+dj]:
                    cands.append((j+x0+0.5,i+z0+0.5,-dj,-di,float(B[i+di,j+dj]))); break
    for i in range(1,nz-1):
        for j in range(1,nx-1,2):
            if not I[i,j]: continue
            for di,dj in((1,0),(-1,0)):
                if W[i+di,j+dj]: cands.append((j+x0+0.5,i+z0+0.5,-dj,-di,float(B[i+di,j+dj]))); break
    # exclude near main door inside (leaves open inward) 
    ddx,ddz=DIRS[door[4]]
    def near_door(px,pz): return math.hypot(px-door[0],pz-door[2])<door[3]/2+5
    def solid(c):
        j=int(c[0]-x0); i=int(c[1]-z0); nx_,nz_=c[2],c[3]
        wi,wj=i-nz_,j-nx_
        for s_ in(-2,-1,1,2):
            ii,jj=wi+s_*abs(nx_),wj+s_*abs(nz_)
            if not(0<=ii<W.shape[0] and 0<=jj<W.shape[1]) or not W[ii,jj]: return False
        return True
    cands=[c for c in cands if solid(c)]
    cands=[c for c in cands if not near_door(c[0],c[1]) and not any(math.hypot(c[0]-q[0],c[1]-q[1])<3 for q in dd['cort'])]
    vcache={}
    chosen=[]
    for n in range(BUDGET[L]):
        best=None
        for c in cands:
            if any(math.hypot(c[0]-q[0],c[1]-q[1])<MIN_SEP for q in chosen): continue
            key=(c[0],c[1])
            if key not in vcache: vcache[key]=vis(W,x0,z0,c[0],c[1],TORCH_R)&I
            g=int((vcache[key]&(lit==0)).sum())
            if best is None or g>best[0]: best=(g,c)
        if not best or best[0]<MIN_GAIN: break
        chosen.append(best[1]); lit+=vcache[(best[1][0],best[1][1])]
    # door torches outside
    tx,tz=-ddz,ddx; off=door[3]/2+2.2; out_d=1.5+0.45
    doorT=[(door[0]+s*off*tx+ddx*out_d, door[2]+s*off*tz+ddz*out_d, ddx,ddz) for s in(-1,1)]
    cover=(lit>0)&I; pct=100*cover.sum()/I.sum(); pct0=100*((lit_exist>0)&I).sum()/I.sum()
    out[k]={"letra":L,"piso":floor,"interior":[(round(c[0],1),round(c[4]+H_TORCH,1),round(c[1],1),c[2],c[3]) for c in chosen],
            "puerta":[(round(c[0],1),round(floor+H_TORCH,1),round(c[1],1),c[2],c[3]) for c in doorT],"cobertura":[round(pct0),round(pct)]}
    ext=[x0,x0+W.shape[1],z0,z0+W.shape[0]]
    img=np.ones(W.shape+(3,))
    img[I]=(0.93,0.93,0.93)
    glow=np.clip(lit,0,3)/3
    for ch,cv in zip(range(3),(1.0,0.82,0.5)):
        img[...,ch]=np.where(I&(lit>0), img[...,ch]*(1-0.6*glow)+cv*0.6*glow, img[...,ch])
    img[W]=(0.25,0.25,0.25)
    ax.imshow(img,origin="lower",extent=ext,interpolation="nearest")
    for l in dd["lights"]:
        if exist_r(l[4]): ax.plot(l[0],l[2],"o",ms=5,mfc="orange",mec="#a50")
    for n,c in enumerate(chosen,1):
        ax.plot(c[0],c[1],"*",ms=16,mfc="#d22",mec="k"); ax.annotate(str(n),(c[0],c[1]),xytext=(c[0]+c[2]*3.5,c[1]+c[3]*3.5),ha="center",va="center",fontsize=11,weight="bold")
    for c in doorT: ax.plot(c[0],c[1],"*",ms=16,mfc="#26c",mec="k")
    ax.annotate("",xy=(door[0]+ddx*7,door[2]+ddz*7),xytext=(door[0],door[2]),arrowprops=dict(arrowstyle="->",color="#26c",lw=2))
    ax.set_title(f"CASA_{L} ({k})  antorchas: {len(chosen)} dentro + 2 en la puerta\nzona alumbrada: {round(pct0)}% antes → {round(pct)}% después",fontsize=13)
    ax.set_xticks([]);ax.set_yticks([])
for ax in axs.flat[14:]: ax.axis("off")
axs.flat[14].text(0.02,0.9,"Plano de iluminación (vista desde arriba)\n\n★ rojo = antorcha de pared nueva (número)\n★ azul = antorcha a los lados de la puerta principal\n● naranja = fuego que ya existe (fogón, brasero, altar)\n→ azul = hacia la calle\namarillo = zona que alumbra (más intenso = 2 o 3 luces)\n\nLuz por antorcha: alcance ~16 studs, ámbar suave,\nsin sombras; los muros cortan la luz.",fontsize=15,va="top",transform=axs.flat[14].transAxes)
plt.tight_layout(); plt.savefig("planos_antorchas.png",dpi=80)
json.dump(out,open("antorchas.json","w"),indent=0)
tot=sum(len(v["interior"])+2 for v in out.values()); print("total",tot)
for k,v in out.items(): print(v["letra"],k,len(v["interior"]),v["cobertura"])
