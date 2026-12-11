import pickle,numpy as np,math,json
from scipy import ndimage as nd
cls,br,cw=pickle.load(open('cls.pkl','rb')); canal,docks=pickle.load(open('canal.pkl','rb')); sk,cent=pickle.load(open('sk.pkl','rb'))
S=14.0; O=-5376.0; ch=cls==2; E=3.5
def edge(k): return math.ceil(k*E-0.5)*4+O
sy,sx=np.nonzero(sk); P=np.c_[O+(sx+.5)*S,O+(sy+.5)*S]
R=170
LL=[tuple(d) for d in docks]; A=np.array(LL)
md=np.sqrt(((P[:,None,:]-A[None])**2).sum(-1)).min(1)
picks=[]
while md.max()>R:
    i=md.argmax(); picks.append(i); md=np.minimum(md,np.sqrt(((P-P[i])**2).sum(1)))
out=[]
for i in picks:
    r,c=sy[i],sx[i]
    # walk in 4 dirs to first chinampa cell; take nearest
    best=None
    for dr,dc in((0,1),(0,-1),(1,0),(-1,0)):
        for s in range(1,6):
            rr,cc=r+dr*s,c+dc*s
            if ch[rr,cc]:
                if best is None or s<best[0]: best=(s,dr,dc,rr,cc)
                break
    if not best: print('sin orilla',i); continue
    s,dr,dc,rr,cc=best
    # boundary between (rr-dr,cc-dc) water and (rr,cc) chinampa
    if dc:  # along X
        k=cc if dc>0 else cc+1
        x=edge(k)+dc*6; z=O+(rr+.5)*S
        nx,nz=-dc,0
    else:
        k=rr if dr>0 else rr+1
        z=edge(k)+dr*6; x=O+(cc+.5)*S
        nx,nz=0,-dr
    out.append(dict(x=round(x,1),z=round(z,1),nx=nx,nz=nz))
print(len(out))
json.dump(out,open('orillas.json','w'))
