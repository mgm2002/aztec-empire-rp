import pickle,json,numpy as np,matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
cls,br,cw=pickle.load(open('cls.pkl','rb')); canal,docks=pickle.load(open('canal.pkl','rb'))
S=14.0; O=-5376.0; ch=cls==2
B=json.load(open('orillas.json'))
fig,ax=plt.subplots(figsize=(16,17))
img=np.ones(cls.shape+(3,)); img[cls==0]=(.78,.87,.95); img[ch]=(.64,.8,.55); img[canal]=(.2,.35,.75); img[cls==3]=(.75,.75,.75); img[cls==6]=(.6,.6,.6); img[cls==5]=(.55,.45,.35)
ax.imshow(img,extent=[O,O+768*S,O+768*S,O],interpolation='nearest')
d=np.array(docks); ax.plot(d[:,0],d[:,1],'o',ms=7,mfc='#ffb347',mec='k',label=f'{len(docks)} antorchas en los embarcaderos (en el marco de la puerta)')
b=np.array([(o['x'],o['z']) for o in B]); ax.plot(b[:,0],b[:,1],'^',ms=9,mfc='#d22',mec='k',label=f'{len(B)} antorchas de ocote en la orilla, donde no hay embarcadero cerca')
ys,xs=np.nonzero(ch); ax.set_xlim(O+xs.min()*S-150,O+xs.max()*S+150); ax.set_ylim(O+ys.max()*S+150,O+ys.min()*S-150)
ax.set_xticks([]); ax.set_yticks([])
ax.legend(loc='lower left',fontsize=13)
ax.set_title("Luz austera en los canales de las chinampas: azul oscuro = canal\nNingún tramo de canal queda a más de 170 studs de una antorcha · alcance 16-18, brillo 0.45, sin sombra",fontsize=15)
plt.tight_layout(); plt.savefig('/mnt/project-files/mundo/planos_canales.png',dpi=60)
