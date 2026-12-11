import pickle,json,math,numpy as np,matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
from plan_vis import vis
res,plots=pickle.load(open('run.pkl','rb')); L=json.load(open('libres.json'))
TIT={("Calmecac","planta"):"Calmécac, planta baja",("Calmecac","oratorio"):"Calmécac, oratorio (arriba del basamento)",
     ("Mercado","planta"):"Mercado, galerías y plaza",("Mercado","tribunal"):"Mercado, edificio de arriba (plataforma norte)"}
fig=plt.figure(figsize=(26,24))
gs=fig.add_gridspec(3,2,height_ratios=[1.25,1.1,0.55])
axes=[fig.add_subplot(gs[0,0]),fig.add_subplot(gs[1,0]),fig.add_subplot(gs[0,1]),fig.add_subplot(gs[1,1])]
order=[0,2,1,3]
for ax,(k,niv,W,I,lit,geo,chosen,patios) in zip([axes[0],axes[2],axes[1],axes[3]],plots):
    x0,z0,nx,nz=geo
    libres=[l for l in L if l['edificio']==k] if niv=='planta' else []
    open_=np.zeros(W.shape,bool)
    for p in patios:
        if p[4]>1500 and not (p[0]<=x0+5 and p[1]>=x0+nx-5): open_[int(p[2]-z0):int(p[3]-z0),int(p[0]-x0):int(p[1]-x0)]=True
    open_&=~W
    lit2=np.zeros(W.shape,int)
    for l in libres: lit2+=vis(W,x0,z0,l['x'],l['z'],l['rango'])
    img=np.ones(W.shape+(3,)); img[I]=(.88,.88,.88); img[open_&~I]=(.80,.90,.78)
    tot=lit+lit2; g=np.clip(tot,0,3)/3; zone=(I|open_)&(tot>0)
    for ch,cv in zip(range(3),(1,.80,.45)): img[...,ch]=np.where(zone,img[...,ch]*(1-.65*g)+cv*.65*g,img[...,ch])
    img[W]=(.22,.22,.22)
    ax.imshow(img,origin='lower',extent=[x0,x0+nx,z0,z0+nz],interpolation='nearest')
    for c in chosen: ax.plot(c[0],c[1],'*',ms=13,mfc='#d22',mec='k')
    for l in libres:
        if 'Ocote' in l['tipo']: ax.plot(l['x'],l['z'],'^',ms=11,mfc='#f80',mec='k')
        else: ax.plot(l['x'],l['z'],'o',ms=13,mfc='#c40',mec='k')
    cov=res[(k,niv)]['pct']
    ax.set_title(f"{TIT[(k,niv)]}: {len(chosen)} antorchas de pared"+(f" + {len(libres)} fuegos de pie" if libres else "")+f"\ncuartos y galerías techadas alumbrados: {cov}%",fontsize=15)
    ax.set_xticks([]); ax.set_yticks([]); ax.invert_yaxis()
ax=fig.add_subplot(gs[2,:]); ax.axis('off')
ax.text(0.01,0.95,"Iluminación del Calmécac y del mercado (vista desde arriba; la entrada del Calmécac queda abajo)\n\n"
"★ rojo = antorcha de pared (la misma de las casas: alcance 20, brillo 0.75, sin sombra)\n"
"● café = tlecuilli de pedestal: 1 en cada patio chico y 4 en el patio grande del Calmécac, 2 al centro de la plaza (alcance 24-28)\n"
"▲ naranja = antorcha de ocote de pie alrededor de la plaza del mercado (alcance 22, brillo 0.8)\n"
"amarillo = zona que alumbran · gris = techado · verde = patio o plaza al aire libre\n\n"
"Todas se prenden solas al oscurecer y se pueden apagar con [E], como las de las casas. Las 39 luces tenues que ya tiene el Calmécac se quedan.",
fontsize=16,va='top',transform=ax.transAxes)
plt.tight_layout(); plt.savefig('/mnt/project-files/mundo/planos_calmecac_mercado.png',dpi=70)
print('ok')
