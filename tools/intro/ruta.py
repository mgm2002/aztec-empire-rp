# Ruta de la intro (Config/Intro Full.Keys). Uso: python3 ruta.py [keys_sim.py] > keys.lua
# Genera una ruta suave: posiciones por waypoints (Catmull-Rom centrípeta,
# suavizada por longitud de arco salvo en la puerta), velocidad suavizada en el
# tiempo. Mirada estilo dron: giro (yaw) e inclinación (pitch) suavizados aparte;
# la vuelta larga (Jaguares -> norte -> poniente -> Templo Mayor) es una órbita a
# ritmo parejo con rampas suaves, un poco más lenta frente al centro palaciego.
# Ajustes por variable de entorno: SIGP (studs), SIGV, SY, SY2, SPITCH (s), AHEAD (s),
# WIN="a,b", ORBIT="inicio,fin", PALACIO="t,adelanto°,ancho".
# Con un argumento escribe además KEYS para sim.py (python3 sim.py keys_sim.py).
import numpy as np, math, json, sys
V=lambda *a: np.array(a,float)
TOTAL=30.0
# (pos, speed relative)  -- speed in studs/s before scaling
WP=[
 (V(-3400,140,558), 900),
 (V(-1500,125,558), 880),
 (V(-150,105,559), 700),
 (V(380,86,559), 380),
 (V(560,73,559), 250),
 (V(600,73,559), 230),
 (V(636,73,559), 210),
 (V(662,74,567), 180),
 (V(692,79,612), 150),
 (V(716,87,690), 130),
 (V(731,93,760), 115),
 (V(739,93,806), 105),
 (V(745,83,852), 95),
 (V(749,77,896), 95),
 (V(753,83,940), 100),
 (V(752,96,988), 110),
 (V(766,87,1042), 125),
 (V(812,71,1098), 140),
 (V(885,70,1130), 155),
 (V(968,80,1122), 175),
 (V(1062,92,1092), 195),
 (V(1213,102,1037), 205),
 (V(1385,112,957), 205),
 (V(1560,108,892), 200),
 (V(1695,114,842), 195),
 (V(1800,126,786), 195),
 (V(1846,138,690), 200),
 (V(1853,147,555), 200),
 (V(1838,152,430), 195),
 (V(1800,152,335), 185),
 (V(1730,148,270), 185),
 (V(1630,142,236), 195),
 (V(1500,138,222), 200),
 (V(1400,138,228), 190),
 (V(1265,145,262), 170),
 (V(1160,158,330), 145),
 (V(1095,178,410), 120),
 (V(1078,198,478), 100),
 (V(1100,213,532), 85),
 (V(1155,212,551), 70),
 (V(1222,194,556), 55),
 (V(1288,170,556), 45),
]
# Puntos de interés: (t_center_start, t_end, target) en tiempo de la ruta; ventanas con rampas
def build_curve(P):
    # centripetal CR dense polyline
    pts=[P[0]-(P[1]-P[0])]+list(P)+[P[-1]+(P[-1]-P[-2])]
    out=[]
    for i in range(1,len(pts)-2):
        p0,p1,p2,p3=pts[i-1],pts[i],pts[i+1],pts[i+2]
        def tj(ti,a,b): return ti+np.linalg.norm(b-a)**0.5+1e-6
        t0=0;t1=tj(t0,p0,p1);t2=tj(t1,p1,p2);t3=tj(t2,p2,p3)
        n=200
        for k in range(n):
            t=t1+(t2-t1)*k/n
            a1=(t1-t)/(t1-t0)*p0+(t-t0)/(t1-t0)*p1
            a2=(t2-t)/(t2-t1)*p1+(t-t1)/(t2-t1)*p2
            a3=(t3-t)/(t3-t2)*p2+(t-t2)/(t3-t2)*p3
            b1=(t2-t)/(t2-t0)*a1+(t-t0)/(t2-t0)*a2
            b2=(t3-t)/(t3-t1)*a2+(t-t1)/(t3-t1)*a3
            out.append(((t2-t)/(t2-t1)*b1+(t-t1)/(t2-t1)*b2, i-1+k/n))
    out.append((P[-1],len(P)-1))
    return out
P=[w[0] for w in WP]; SP=np.array([w[1] for w in WP],float)
dense=build_curve(P)
X=np.array([d[0] for d in dense]); U=np.array([d[1] for d in dense])
seg=np.linalg.norm(np.diff(X,axis=0),axis=1); S=np.concatenate([[0],np.cumsum(seg)])
# speed at each dense point: smooth (cosine) interpolation of waypoint speeds by waypoint index
def speed_at(u):
    i=int(min(math.floor(u),len(SP)-2)); f=u-i
    f=(1-math.cos(math.pi*f))/2
    return SP[i]*(1-f)+SP[i+1]*f
v=np.array([speed_at(u) for u in U])
dt=seg/((v[:-1]+v[1:])/2); T=np.concatenate([[0],np.cumsum(dt)])
scale=T[-1]/TOTAL; T=T/scale
print('-- raw total',T[-1]*scale,'scale',scale)
# suavizado de posiciones por longitud de arco (no en la puerta: X<660)
SIGP=float(__import__('os').environ.get('SIGP','14'))
if SIGP>0:
    ds_=1.0; sg=np.arange(0,S[-1],ds_); Xg=np.stack([np.interp(sg,S,X[:,k]) for k in range(3)],1)
    kk=int(3*SIGP/ds_); w=np.exp(-0.5*((np.arange(-kk,kk+1)*ds_)/SIGP)**2); w/=w.sum()
    Xp=np.pad(Xg,((kk,kk),(0,0)),mode='edge'); Xs=np.stack([np.convolve(Xp[:,j],w,mode='valid') for j in range(3)],1)
    xs_raw=Xg[:,0]; blend=np.clip((xs_raw-660)/40,0,1)[:,None]
    Xg=Xg*(1-blend)+Xs*blend
    Ug=np.interp(sg,S,U); Tg=np.interp(sg,S,T)
    X=Xg; U=Ug; T=Tg
    seg=np.linalg.norm(np.diff(X,axis=0),axis=1); S=np.concatenate([[0],np.cumsum(seg)])
# suavizado de la velocidad en el tiempo (sin tirones de aceleración)
SIGV=float(__import__('os').environ.get('SIGV','0.7'))
if SIGV>0:
    dtg=0.01; tg=np.arange(0,TOTAL+1e-9,dtg); sgt=np.interp(tg,T,S)
    vg=np.gradient(sgt,dtg)
    kk=int(3*SIGV/dtg); w=np.exp(-0.5*((np.arange(-kk,kk+1)*dtg)/SIGV)**2); w/=w.sum()
    vp=np.pad(vg,(kk,kk),mode='edge'); vs=np.convolve(vp,w,mode='valid')
    s2=np.concatenate([[0],np.cumsum((vs[1:]+vs[:-1])/2*dtg)]); s2*=S[-1]/s2[-1]
    T=np.interp(S,s2,tg)
    print('-- v start',round(vs[0]),'v end',round(vs[-1]))
def pos_at(t):
    return np.array([np.interp(t,T,X[:,k]) for k in range(3)])
def wp_time(i):
    j=np.argmin(np.abs(U-i)); return T[j]
WT=[wp_time(i) for i in range(len(P))]
for i,(w,t) in enumerate(zip(WP,WT)): pass #print(i,w[0].astype(int).tolist(),round(t,2))
CURVE={'T':T.tolist(),'X':X.tolist(),'WT':WT}

d=CURVE; T=np.array(d['T']); X=np.array(d['X'])
def pos(t): return np.array([np.interp(t,T,X[:,k]) for k in range(3)])
A='ahead'
AHEAD=float(__import__('os').environ.get('AHEAD','2.8'))
LK=[(0,(1100,85,559)),(5.4,(1100,80,560)),(7.2,(867,72,880)),(9.2,(867,68,895)),(10.9,(885,55,1220)),
    (11.9,(995,57,1235)),(13.0,(1280,75,1185)),(14.3,(1640,150,1015)),(15.2,(1760,150,960)),
    (16.6,A),(17.6,A),(18.5,(1835,95,200)),(19.1,(1820,88,170)),(21.4,A),(22.8,A),(23.9,(1250,188,548)),
    (25.2,(1450,198,548)),(26.4,(1592,203,548)),(30,(1594,202,547))]
FOV=[(0,62),(4,58),(5.6,58),(6.8,62),(10.5,62),(12.5,58),(14.5,60),(17,58),(23,58),(25,60),(27,58),(30,56)]
FOG=[(0,0.55),(2.2,0.2),(3.9,-0.1),(5.2,-0.3),(7,-0.2),(13,-0.15),(21,-0.2),(26,-0.3),(30,-0.3)]
def tgt(entry,t):
    if entry=='ahead':
        q=pos(min(t+AHEAD,30)); p=pos(t)
        if np.linalg.norm(q-p)<5: q=p+ (pos(min(t+0.1,30))-pos(max(t-0.1,0)))*20
        return q+np.array([0,-12,0])
    return np.array(entry,float)
def raw_dir(t):
    p=pos(t)
    for i in range(len(LK)-1):
        t0,e0=LK[i];t1,e1=LK[i+1]
        if t0<=t<=t1: break
    f=(t-t0)/(t1-t0); f=f*f*(3-2*f)
    a=tgt(e0,t)-p; b=tgt(e1,t)-p; a/=np.linalg.norm(a); b/=np.linalg.norm(b)
    c=float(np.clip(np.dot(a,b),-1,1)); om=math.acos(c)
    if om<1e-4: return a
    v=(math.sin((1-f)*om)*a+math.sin(f*om)*b)/math.sin(om); return v/np.linalg.norm(v)
dt=0.02; ts=np.arange(0,30+1e-9,dt)
D=np.array([raw_dir(t) for t in ts])
# Estilo dron: giro horizontal (yaw) e inclinación (pitch) se suavizan aparte,
# con sigma variable en el tiempo (más suave en la vuelta larga), como un gimbal.
import os as _os
SY=float(_os.environ.get('SY','1.1')); SY2=float(_os.environ.get('SY2','2.0')); SP_=float(_os.environ.get('SPITCH','1.6'))
WA,WB=[float(x) for x in _os.environ.get("WIN","14.0,24.8").split(",")]
yaw=np.unwrap(np.arctan2(D[:,0],D[:,2])); pit=np.arcsin(np.clip(D[:,1],-1,1))
def sig_y(t):
    lam=min(1,max(0,min(t-(WA-1),(WB+1)-t))); lam=lam*lam*(3-2*lam)
    return SY*(1-lam)+SY2*lam
def sig_p(t): return SP_
def vsmooth(arr,sigf):
    n=len(arr); out=np.empty(n)
    for i in range(n):
        sg=sigf(ts[i]); k=max(1,int(3*sg/dt)); idx=np.clip(np.arange(i-k,i+k+1),0,n-1)
        w=np.exp(-0.5*((np.arange(-k,k+1)*dt)/sg)**2); out[i]=(arr[idx]*w).sum()/w.sum()
    return out
yaw_s=vsmooth(yaw,sig_y); pit_s=vsmooth(pit,sig_p)
# vuelta larga a ritmo constante (órbita de dron): de LA a LB el giro va con
# velocidad pareja (rampa suave al entrar y al salir) hasta quedar viendo el templo.
LA,LB=[float(x) for x in _os.environ.get("ORBIT","13.2,28.0").split(",")]
ia=int(round(LA/dt)); ib=int(round(LB/dt))
r0=(yaw_s[ia+1]-yaw_s[ia-1])/(2*dt); y0=yaw_s[ia]; y1=yaw[ib]
tt=ts[ia:ib+1]-LA; Lr=LB-LA; R1,R2=1.5,2.2
def ss(x): x=np.clip(x,0,1); return x*x*(3-2*x)
up=ss(tt/R1); dn=1-ss((tt-(Lr-R2))/R2)
# r(t)=(r0+(R-r0)*up)*dn ; área = y1-y0 -> R lineal
# pasa frente al centro palaciego viéndolo de reojo: ancla de giro en PT
PT,PL,PW=[float(x) for x in _os.environ.get("PALACIO","18.6,12,2.4").split(",")]
ip=int(round(PT/dt)); yp=yaw[ip]+np.radians(PL)
m=ss((tt-(PT-LA)+PW/2)/PW)
B0=r0*(1-up)*dn; B1=up*(1-m)*dn; B2=up*m*dn
def cum(f): return np.concatenate([[0],np.cumsum((f[1:]+f[:-1])/2*dt)])
C0,C1,C2=cum(B0),cum(B1),cum(B2); k=ip-ia
M=np.array([[C1[k],C2[k]],[C1[-1],C2[-1]]]); rhs=np.array([yp-y0-C0[k],y1-y0-C0[-1]])
R1,R2=np.linalg.solve(M,rhs); R=R2
rr=B0+R1*B1+R2*B2
print('-- orbit rates',round(np.degrees(R1),1),round(np.degrees(R2),1))
yo=y0+np.concatenate([[0],np.cumsum((rr[1:]+rr[:-1])/2*dt)])
yaw_s=yaw_s.copy(); yaw_s[ia:ib+1]=yo; yaw_s[ib+1:]=yaw[ib+1:]
print('-- orbit rate',round(np.degrees(R),1),'deg/s')
Ds=np.stack([np.sin(yaw_s)*np.cos(pit_s),np.sin(pit_s),np.cos(yaw_s)*np.cos(pit_s)],1)
sig=SY
ang=np.degrees(np.arccos(np.clip((Ds[1:]*Ds[:-1]).sum(1),-1,1)))/dt
i=np.argmax(ang); print('-- max ang/s',round(ang.max(),1),'at t',round(ts[i],2))
yr=np.degrees(np.diff(yaw_s))/dt; ya=np.diff(yr)/dt
print('-- max yaw/s',round(abs(yr).max(),1),'max yaw accel',round(abs(ya).max(),1),'max pitch/s',round(abs(np.degrees(np.diff(pit_s))/dt).max(),1))
for lo,hi in [(0,6),(6,10),(10,13),(13,17),(17,21),(21,25),(25,30)]:
    m=(ts[1:]>=lo)&(ts[1:]<hi); print(f'--  {lo}-{hi}: max {ang[m].max():.0f} deg/s')
for (tl,e) in LK:
    if e!='ahead' and tl<29.9:
        j=int(round(tl/dt)); p=pos(tl); q=np.array(e,float)-p; q/=np.linalg.norm(q)
        print(f'-- LK {tl:5.1f} off-center {math.degrees(math.acos(min(1,float(np.dot(q,Ds[j]))))):5.1f} deg')
ang=np.degrees(np.arccos(np.clip((Ds[1:]*Ds[:-1]).sum(1),-1,1)))/dt
i=np.argmax(ang); print('-- max ang/s',round(ang.max(),1),'at t',round(ts[i],2)); 
for lo,hi in [(0,6),(6,10),(10,13),(13,17),(17,21),(21,25),(25,30)]:
    m=(ts[1:]>=lo)&(ts[1:]<hi); print(f'--  {lo}-{hi}: max {ang[m].max():.0f} deg/s')
def interp(tab,t):
    xs=[a for a,_ in tab]; ys=[b for _,b in tab]; return float(np.interp(t,xs,ys))
# keys: sample every <=0.5 s and <=60 studs
keys=[]; t=0.0; last=None
WT=d['WT']
forced=[WT[i] for i in (3,4,5,6,7,8)]
times=[0.0]
while times[-1]<30-1e-6:
    t0=times[-1]; step=0.5
    def dirat(t): return Ds[min(int(round(t/dt)),len(Ds)-1)]
    while step>0.05 and (np.linalg.norm(pos(min(t0+step,30))-pos(t0))>140 or math.degrees(math.acos(min(1,float(np.dot(dirat(t0),dirat(min(t0+step,30)))))))>12): step*=0.8
    nxt=min(30.0,t0+step)
    f=[x for x in forced if t0+0.05<x<nxt-0.05]
    times.append(f[0] if f else nxt)
# force exact gate samples
for i,t in enumerate(times):
    j=int(round(t/dt)); P=pos(t); Dd=Ds[min(j,len(Ds)-1)]
    keys.append(dict(T=round(t,3),P=tuple(round(float(x),1) for x in P),L=tuple(round(float(x),1) for x in P+Dd*300),fov=round(interp(FOV,t),1),fog=round(interp(FOG,t),2)))
print('-- keys',len(keys))
import sys as _s
for k in keys:
    P=k['P'];L=k['L']
    _s.stdout.write(f"{{ T = {k['T']:g}, Position = V({P[0]:g}, {P[1]:g}, {P[2]:g}), LookAt = V({L[0]:g}, {L[1]:g}, {L[2]:g}), Fov = {k['fov']:g}, Fog = {k['fog']:g} }},\n")
if len(_s.argv)>1:
    with open(_s.argv[1],'w') as fh:
        fh.write('KEYS='+repr([dict(T=k['T'],P=list(k['P']),L=list(k['L'])) for k in keys])+'\n')
