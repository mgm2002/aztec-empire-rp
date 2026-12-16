import pickle, numpy as np, sys
d=pickle.load(open('/tmp/geo/parts.pkl','rb'))
names,parts,prnt=d['names'],d['parts'],d['prnt']
A=np.array([p[2:9] for p in parts]); R=[p[0] for p in parts]; C=[p[1] for p in parts]
def path(r,depth=4):
    out=[]
    while r in names and len(out)<depth:
        out.append(names[r][0]); r=prnt.get(r,-1)
    return '.'.join(reversed(out))
def box(x0,x1,z0,z1,y0=-1e9,y1=1e9,opaque=True):
    m=(A[:,0]+A[:,3]/2>=x0)&(A[:,0]-A[:,3]/2<=x1)&(A[:,2]+A[:,5]/2>=z0)&(A[:,2]-A[:,5]/2<=z1)&(A[:,1]+A[:,4]/2>=y0)&(A[:,1]-A[:,4]/2<=y1)
    if opaque: m&=A[:,6]<0.95
    return np.nonzero(m)[0]
def top(x,z,r=3):
    idx=box(x-r,x+r,z-r,z+r)
    if len(idx)==0: return None
    tops=A[idx,1]+A[idx,4]/2
    j=idx[np.argmax(tops)]
    return round(float(tops.max()),1), path(R[j])
