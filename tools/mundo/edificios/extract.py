import re,json
rx=re.compile(r"CFrame=\[([-\d.]+),([-\d.]+),([-\d.]+)\]R\[([-\d.]+),([-\d.]+),([-\d.]+),([-\d.]+)\]")
rs=re.compile(r" Size=\[([-\d.]+),([-\d.]+),([-\d.]+)\]")
K,X0,Y0,Z0=3.65623,1607.75,57.1625,544.321
def aLocal(xa,xb,ya,yb,za,zb):
    return (-205-(xb-X0)/K,-205-(xa-X0)/K,80+(za-Z0)/K,80+(zb-Z0)/K,(ya-Y0)/K,(yb-Y0)/K)
src=open('/mnt/project-files/palacio/calmecac/studio/CalmecacMuros50_barra_REAL.lua').read()
def luatab(name):
    i=src.index(name+" = {"); j=i+len(name)+3; d=0; k=j
    while True:
        ch=src[k]
        if ch=='{': d+=1
        elif ch=='}':
            d-=1
            if d==0: break
        k+=1
    return src[j:k+1]
def parse(t): return json.loads(t.replace('{','[').replace('}',']'))
zonas=parse(luatab("D.zonas")); esc=parse(luatab("D.escaleras"))
col=parse(luatab("D.col")) if "D.col = {" in src else None
print(len(zonas),len(esc),col and len(col))
def dentro(b,r,t):
    for i in range(len(r)//2):
        if b[2*i]<r[2*i]-t or b[2*i+1]>r[2*i+1]+t: return False
    return True
out={"Calmecac":dict(walls=[],floor=[],lights=[]),"Mercado":dict(walls=[],floor=[],lights=[])}
last={}
for line in open("dump2.tsv"):
    c,p,props=(line.rstrip("\n").split("\t")+[""])[:3]
    for k,pre in (("Calmecac","DataModel/Workspace/Calmecac/"),("Mercado","DataModel/Workspace/Model/Mercado/")):
        if not p.startswith(pre): continue
        rest=p[len(pre):].split("/")
        m=rx.search(props); s=rs.search(props)
        if c in("Part","MeshPart") and m and s:
            x,y,z,a,b,cc,d=map(float,m.groups()); sx,sy,sz=map(float,s.groups()); last[k]=(x,y,z)
            if rest[0]=="Colisiones" and rest[1]=="Colision":
                if k=="Calmecac":
                    hx=abs(a)*sx/2+abs(b)*sz/2; hz=abs(cc)*sx/2+abs(d)*sz/2; hy=sy/2
                    bb=aLocal(x-hx,x+hx,y-hy,y+hy,z-hz,z+hz)
                    enz=any(dentro(bb,r,0.06) for r in zonas)
                    if enz and any(dentro(bb,s_,0.06) for s_ in esc): enz=False
                    if enz: continue
                (out[k]["walls"] if sy>6 else out[k]["floor"]).append((x,y,z,a,b,cc,d,sx,sy,sz))
        if c=="PointLight" and k in last:
            out[k]["lights"].append(last[k]+(rest[0],"/".join(rest[:2])))
if col:
    for t in col:
        x,y,z,sx,sy,sz=t[:6]
        (out["Calmecac"]["walls"] if sy>6 else out["Calmecac"]["floor"]).append((x,y,z,1,0,0,1,sx,sy,sz))
for k,v in out.items(): print(k,len(v["walls"]),len(v["floor"]),len(v["lights"]),set(l[3] for l in v["lights"]))
json.dump(out,open("cm/estructuras.json","w"))
