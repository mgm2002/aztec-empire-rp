import json,math
D=json.load(open("casas.json")); A=json.load(open("antorchas.json"))
PATH={"Palacio_Oriente":"Palacios_Nobles/Palacio_Oriente","Palacio_Norte":"Palacios_Nobles/Palacio_Norte","Palacio_Poniente":"Palacios_Nobles/Palacio_Poniente","Palacio_Sur":"Palacios_Nobles/Palacio_Sur","Casa_Clase_Alta":"Casa_Clase_Alta","MediaAlta_3":"Casas_Media_Alta/Casa_MediaAlta_3","MediaAlta_4":"Casas_Media_Alta/Casa_MediaAlta_4","MediaAlta_1":"Casas_Media_Alta/Casa_MediaAlta_1","MediaAlta_2":"Casas_Media_Alta/Casa_MediaAlta_2","Casa_Clase_Baja":"Casa_Clase_Baja","Baja_3":"Casas_Baja/Casa_Baja_3","Baja_2":"Casas_Baja/Casa_Baja_2","Baja_1":"Casas_Baja/Casa_Baja_1","Baja_4":"Casas_Baja/Casa_Baja_4"}
H=6.5; OFF=0.45
def inside(walls,px,pz,relax=False):
    hits=[]
    for w in walls:
        x,y,z,a,b,c,d,sx,sy,sz=w
        if (not relax) and (sy<=6 or max(sx,sz)<6): continue
        dx,dz=px-x,pz-z; lx=a*dx+b*dz; lz=c*dx+d*dz
        if abs(lx)<=sx/2 and abs(lz)<=sz/2: hits.append(w)
    return min(hits,key=lambda w:w[1]-w[8]/2) if hits else None
out=[]
for k,v in A.items():
    walls=D[k]["walls"]; floor=v["piso"]
    items=[]
    for n,(x,y,z,nx,nz) in enumerate(v["interior"],1):
        # march toward wall
        t=0; w=None
        while t<4:
            w=inside(walls,x-nx*t,z-nz*t)
            if w: break
            t+=0.05
        if not w: print("no wall",k,n); continue
        fx,fz=x-nx*t,z-nz*t
        bottom=w[1]-w[8]/2
        items.append(dict(n=n,tipo="dentro",x=round(fx+nx*OFF,2),y=round(bottom+H,2),z=round(fz+nz*OFF,2),nx=nx,nz=nz))
    for n,(x,y,z,nx,nz) in enumerate(v["puerta"],1):
        # x,z currently ~ outside; march back toward wall (-n) to find exterior face
        t=0; w=None
        while t<6:
            w=inside(walls+D[k]['floor'],x-nx*t,z-nz*t,True)
            if w: break
            t+=0.05
        if not w: print("no wall door",k,n,x,z); continue
        fx,fz=x-nx*t,z-nz*t
        items.append(dict(n=n,tipo="puerta",x=round(fx+nx*OFF,2),y=round(floor+H,2),z=round(fz+nz*OFF,2),nx=nx,nz=nz))
    out.append(dict(casa=k,ruta=PATH[k],letra=v["letra"],antorchas=items))
out.sort(key=lambda e:e["letra"])
json.dump(out,open("antorchas_final.json","w"),indent=1)
print(sum(len(e["antorchas"]) for e in out))
