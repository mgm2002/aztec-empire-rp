import json,pickle,numpy as np
res,plots=pickle.load(open('run.pkl','rb'))
D=json.load(open('estructuras.json')); L=json.load(open('libres.json'))
RUTA={"Calmecac":"Calmecac","Mercado":"Model/Mercado"}
out=[]
for k in ("Calmecac","Mercado"):
    bx=D[k]['walls']+D[k]['floor']
    caja=[round(min(b[0] for b in bx),1),round(max(b[0] for b in bx),1),round(min(b[2] for b in bx),1),round(max(b[2] for b in bx),1)]
    ant=[]; n=0
    for (kk,niv),r in res.items():
        if kk!=k: continue
        for c in r['chosen']:
            n+=1; px,pz,nx_,nz_,f,h=c
            ant.append(dict(n=n,nivel=niv,x=round(px,1),y=round(f+h-1.5,2),z=round(pz,1),nx=int(nx_),nz=int(nz_)))
    lib=[dict(n=i+1,**{kk:vv for kk,vv in l.items() if kk!='edificio'}) for i,l in enumerate([l for l in L if l['edificio']==k])]
    out.append(dict(edificio=k,ruta=RUTA[k],caja=caja,antorchas=ant,libres=lib))
    print(k,len(ant),len(lib),caja)
json.dump(out,open('datos_edificios.json','w'),indent=0)
def lua(v,ind=""):
    if isinstance(v,dict): return "{"+", ".join(f"{k}={lua(x)}" for k,x in v.items())+"}"
    if isinstance(v,list): return "{"+", ".join(lua(x) for x in v)+"}"
    if isinstance(v,str): return '"'+v+'"'
    if isinstance(v,bool): return "true" if v else "false"
    if isinstance(v,float): return repr(round(float(v),2))
    return repr(int(v)) if hasattr(v,"__index__") else repr(v)
s="-- Generado por tools/mundo/edificios/gen_datos.py (11 dic 2026). No editar a mano.\n-- Antorchas de pared (x,y,z = centro de Antorcha_Pared_Tex; nx,nz = hacia dónde mira)\n-- y fuegos de pie (x,z y piso) del Calmécac y del mercado. caja = min/max X y Z de los\n-- centros de sus Colision, para revisar que el edificio no se haya movido.\nreturn {\n"
for e in out:
    s+="\t{\n\t\tedificio = %s,\n\t\truta = %s,\n\t\tcaja = %s,\n\t\tantorchas = {\n"%(lua(e['edificio']),lua(e['ruta']),lua(e['caja']))
    for a in e['antorchas']: s+="\t\t\t"+lua(a)+",\n"
    s+="\t\t},\n\t\tlibres = {\n"
    for a in e['libres']: s+="\t\t\t"+lua(a)+",\n"
    s+="\t\t},\n\t},\n"
s+="}\n"
open('../DatosAntorchasEdificios.luau','w').write(s)
