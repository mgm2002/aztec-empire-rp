import re,collections,json,math
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon
H={"Palacio_Oriente":"Palacios_Nobles/Palacio_Oriente","Palacio_Norte":"Palacios_Nobles/Palacio_Norte","Palacio_Poniente":"Palacios_Nobles/Palacio_Poniente","Palacio_Sur":"Palacios_Nobles/Palacio_Sur","Casa_Clase_Alta":"Casa_Clase_Alta","MediaAlta_3":"Casas_Media_Alta/Casa_MediaAlta_3","MediaAlta_4":"Casas_Media_Alta/Casa_MediaAlta_4","MediaAlta_1":"Casas_Media_Alta/Casa_MediaAlta_1","MediaAlta_2":"Casas_Media_Alta/Casa_MediaAlta_2","Casa_Clase_Baja":"Casa_Clase_Baja","Baja_3":"Casas_Baja/Casa_Baja_3","Baja_2":"Casas_Baja/Casa_Baja_2","Baja_1":"Casas_Baja/Casa_Baja_1","Baja_4":"Casas_Baja/Casa_Baja_4"}
rx=re.compile(r"CFrame=\[([-\d.]+),([-\d.]+),([-\d.]+)\]R\[([-\d.]+),([-\d.]+),([-\d.]+),([-\d.]+)\]")
rs=re.compile(r" Size=\[([-\d.]+),([-\d.]+),([-\d.]+)\]")
data={k:dict(walls=[],floor=[],mob=[],lights=[],cort=[]) for k in H}
lastpart={}
for line in open("dump2.tsv"):
    c,p,props=(line.rstrip("\n").split("\t")+[""])[:3]
    for k,h in H.items():
        pre="DataModel/Workspace/"+h+"/"
        if not p.startswith(pre): continue
        rest=p[len(pre):].split("/")
        m=rx.search(props); s=rs.search(props)
        if c in("Part","MeshPart","UnionOperation") and m and s:
            x,y,z,a,b,cc,d=map(float,m.groups()); sx,sy,sz=map(float,s.groups())
            lastpart[k]=(x,y,z)
            if rest[0]=="Colisiones":
                (data[k]["walls"] if sy>6 else data[k]["floor"]).append((x,y,z,a,b,cc,d,sx,sy,sz))
            elif rest[0]=="Mobiliario" and len(rest)==3:
                data[k]["mob"].append((x,z,rest[1]))
            elif rest[0]=="Cortinas" and len(rest)<=3:
                data[k]["cort"].append((x,z))
        if c=="PointLight" and k in lastpart:
            data[k]["lights"].append(lastpart[k]+(rest[0],"/".join(rest[:2])))
json.dump(data,open("casas.json","w"))
def rect(x,z,a,b,cc,d,sx,sz):
    pts=[]
    for u,v in((-1,-1),(1,-1),(1,1),(-1,1)):
        lx,lz=u*sx/2,v*sz/2
        pts.append((x+a*lx+cc*lz, z+b*lx+d*lz))
    return pts
fig,axs=plt.subplots(4,4,figsize=(24,24))
for ax,(k,dd) in zip(axs.flat,data.items()):
    for w in dd["floor"]:
        ax.add_patch(Polygon(rect(w[0],w[2],w[3],w[4],w[5],w[6],w[7],w[9]),fc="#eee",ec="#ccc",lw=0.3))
    for w in dd["walls"]:
        ax.add_patch(Polygon(rect(w[0],w[2],w[3],w[4],w[5],w[6],w[7],w[9]),fc="#555",ec="none"))
    if dd["cort"]: ax.scatter(*zip(*dd["cort"]),s=3,c="#c9a",marker="s")
    if dd["mob"]: ax.scatter([m[0] for m in dd["mob"]],[m[1] for m in dd["mob"]],s=4,c="#48a")
    L=dd["lights"]
    if L: ax.scatter([l[0] for l in L],[l[2] for l in L],s=40,c="orange",edgecolors="r")
    ax.set_title(f"{k}  muros={len(dd['walls'])} luces={len(L)}"); ax.set_aspect("equal"); ax.autoscale()
plt.tight_layout(); plt.savefig("planos_raw.png",dpi=50)
