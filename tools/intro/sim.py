import numpy as np, sys, json, math
HS=np.load('/tmp/geo/hsmart.npy'); SX0,SZ0,SC=300,-400,2
HC=np.load('/tmp/geo/hmap.npy'); CX0,CZ0,CC=-3700,-500,8
def hmax(x,z,r=4):
    if 300<=x<2200 and -400<=z<1400:
        i=int((x-SX0)//SC); j=int((z-SZ0)//SC); k=max(1,int(r//SC))
        v=HS[max(0,j-k):j+k+1, max(0,i-k):i+k+1]
        return float(v.max()) if v.size else -1e9
    i=int((x-CX0)//CC); j=int((z-CZ0)//CC)
    if i<0 or j<0 or i>=HC.shape[1] or j>=HC.shape[0]: return -1e9
    return float(HC[max(0,j-1):j+2, max(0,i-1):i+2].max())
V=np.array
def bg(P,T,t):
    p0,p1,p2,p3=P;t0,t1,t2,t3=T
    a1=p0*(t1-t)/(t1-t0)+p1*(t-t0)/(t1-t0)
    a2=p1*(t2-t)/(t2-t1)+p2*(t-t1)/(t2-t1)
    a3=p2*(t3-t)/(t3-t2)+p3*(t-t2)/(t3-t2)
    b1=a1*(t2-t)/(t2-t0)+a2*(t-t0)/(t2-t0)
    b2=a2*(t3-t)/(t3-t1)+a3*(t-t1)/(t3-t1)
    return b1*(t2-t)/(t2-t1)+b2*(t-t1)/(t2-t1)
class Spline:
    def __init__(s,pts): s.p=pts
    def at(s,t):
        p=s.p;n=len(p)
        if t<=p[0][0]: return p[0][1],p[0][2]
        if t>=p[-1][0]: return p[-1][1],p[-1][2]
        i=0
        while i<n-2 and t>p[i+1][0]: i+=1
        P1,P2=p[i],p[i+1]
        P0=p[i-1] if i>0 else (2*P1[0]-P2[0],2*P1[1]-P2[1],2*P1[2]-P2[2])
        P3=p[i+2] if i+2<n else (2*P2[0]-P1[0],2*P2[1]-P1[1],2*P2[2]-P1[2])
        T=(P0[0],P1[0],P2[0],P3[0])
        return bg((P0[1],P1[1],P2[1],P3[1]),T,t), bg((P0[2],P1[2],P2[2],P3[2]),T,t)
def ease(el,total,e,ein,eout):
    e=min(e,total/2); eI=e if ein else 0; eO=e if eout else 0
    if eI<=0 and eO<=0: return min(max(el,0),total)
    c=total/(total-eI/2-eO/2); I=lambda x:x**3-x**4/2
    t=min(max(el,0),total)
    if eI>0 and t<eI: return c*eI*I(t/eI)
    if eO>0 and t>total-eO: return total-c*eO*I((total-t)/eO)
    return c*(eI/2+(t-eI))
def build(keys):
    pts=[]
    for k in keys:
        P=V(k['P'],float); L=V(k['L'],float); d=L-P; d/=np.linalg.norm(d)
        pts.append((k['T'],P,P+d*300))
    return Spline(pts)
def run(keys,ease_s=2.2,ein=False,label=True,dt=0.02,gate=True):
    sp=build(keys); T0=keys[0]['T']; T1=keys[-1]['T']; total=T1-T0
    prev=None; prevd=None; worst=[]; rep=[]
    segs={}
    t=0.0
    while t<=total+1e-9:
        u=T0+ease(t,total,ease_s,ein,True)
        P,L=sp.at(u); d=(L-P)/np.linalg.norm(L-P)
        h=hmax(P[0],P[2]); cl=P[1]-h
        occ=None
        for dd in (4,8,12,16,22,30):
            q=P+d*dd
            if q[1]<hmax(q[0],q[2],2)+0.5: occ=dd;break
        sp_=np.linalg.norm(P-prev)/dt if prev is not None else 0
        ang=math.degrees(math.acos(max(-1,min(1,float(np.dot(d,prevd))))))/dt if prevd is not None else 0
        # segment label = last key passed
        ki=max(i for i,k in enumerate(keys) if k['T']<=u+1e-9)
        s=segs.setdefault(ki,[1e9,0,0,None,0])
        if cl<s[0]: s[0]=cl; s[3]=(round(t,2),[round(float(v)) for v in P])
        s[1]=max(s[1],sp_); s[2]=max(s[2],ang)
        if occ: s[4]+=1
        if gate and 598<=P[0]<=636: worst.append((round(float(P[2]),2),round(float(P[1]),1)))
        prev=P; prevd=d; t+=dt
    for ki,s in sorted(segs.items()):
        k=keys[ki]
        print(f"k{ki:2d} T{k['T']:5.2f} {k.get('n',''):14s} minCl {s[0]:6.1f} at {s[3]}  vmax {s[1]:5.0f}  angmax {s[2]:5.0f}  occl {s[4]}")
    if worst: zs=[w[0] for w in worst]; print('gate Z range',min(zs),max(zs),'Y',min(w[1] for w in worst),max(w[1] for w in worst))
    return sp
if __name__=='__main__':
    exec(open(sys.argv[1]).read())
    run(KEYS)
