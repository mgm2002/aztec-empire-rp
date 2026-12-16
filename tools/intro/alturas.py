import pickle, numpy as np
exec(open('/tmp/introscripts/geoq.py').read())
ws=[r for r,(n,c) in names.items() if n=='Workspace' and c=='Workspace'][0]
memo={}
def top(r):
    # returns (in_ws, top-level child ref, is_colision, chain names)
    ch=[]
    x=r
    while x in prnt:
        ch.append(x); x=prnt[x]
        if x==ws: return ch[::-1]
    return None
# models having Colisiones: map ancestor ref -> True
hascol=set()
for r,(n,c) in names.items():
    if n=='Colisiones': hascol.add(prnt.get(r,-1))
def build(X0,X1,Z0,Z1,CELL,out):
    NX,NZ=int((X1-X0)/CELL),int((Z1-Z0)/CELL)
    H=np.full((NZ,NX),-1e9,np.float32); cnt=0
    for i,r in enumerate(R):
        x,y,z,sx,sy,sz,t=A[i]
        if x+sx/2<X0 or x-sx/2>X1 or z+sz/2<Z0 or z-sz/2>Z1: continue
        if C[i]=='Terrain' or sx>400 or sz>400: continue
        ch=top(r)
        if not ch: continue
        nm=[names[a][0] for a in ch]
        iscol=any('olision' in n for n in nm)
        if not iscol:
            if t>=0.95: continue
            if max(sx,sz)>40 and any(a in hascol for a in ch): continue
        i0=max(0,int((x-sx/2-X0)//CELL)); i1=min(NX-1,int((x+sx/2-X0)//CELL))
        j0=max(0,int((z-sz/2-Z0)//CELL)); j1=min(NZ-1,int((z+sz/2-Z0)//CELL))
        sl=H[j0:j1+1,i0:i1+1]; np.maximum(sl,y+sy/2,out=sl); cnt+=1
    np.save(out,H); print(out,cnt,H.shape)
build(300,2200,-400,1400,2,'/tmp/geo/hsmart.npy')
