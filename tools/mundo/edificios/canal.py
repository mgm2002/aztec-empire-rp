import pickle,numpy as np,re
from scipy import ndimage as nd
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
cls,br,cw=pickle.load(open('cls.pkl','rb'))
LAKE,LAND,CH,PLAZA,RIVER,CAUSE,PE=range(7)
S=14.0; O=-5376.0
ch=(cls==CH)
water=(cls==LAKE)
# canal = water cells with chinampa within 3 cells on both sides (rows or cols)
d=nd.distance_transform_edt(~ch)
canal=water&(d<=3)
# restrict to water near city: within 2 cells of chinampa in two opposite directions
def opp(mask,k=4):
    out=np.zeros_like(mask)
    for dy,dx in((0,1),(1,0)):
        a=np.zeros_like(mask); b=np.zeros_like(mask)
        for s in range(1,k+1):
            a|=np.roll(ch,(s*dy,s*dx),(0,1)); b|=np.roll(ch,(-s*dy,-s*dx),(0,1))
        out|=a&b
    return mask&out
canal=opp(water,4)
print('canal cells',canal.sum(),'~studs length',canal.sum()*S/1.5)
docks=[]
for line in open('/home/claude/dump2.tsv'):
    p=line.split('\t')
    if len(p)>2 and p[1].endswith('Embarcaderos/Embarcadero/Part'):
        m=re.search(r'CFrame=\[([-\d\.]+),([-\d\.]+),([-\d\.]+)\]',p[2]); x,y,z=map(float,m.groups())
        if abs(y-48)<0.1: docks.append((x,z))
print('docks',len(docks))
ys,xs=np.nonzero(ch|canal); 
fig,ax=plt.subplots(figsize=(20,20))
img=np.ones(cls.shape+(3,)); img[cls==LAKE]=(.75,.85,.95); img[ch]=(.6,.8,.5); img[canal]=(0,0,.8); img[cls==PLAZA]=(.7,.7,.7); img[cls==CAUSE]=(.5,.4,.3)
ax.imshow(img,extent=[O,O+768*S,O+768*S,O],interpolation='nearest')
dx=np.array(docks); ax.plot(dx[:,0],dx[:,1],'r.',ms=6)
ax.set_xlim(O+xs.min()*S-200,O+xs.max()*S+200); ax.set_ylim(O+ys.max()*S+200,O+ys.min()*S-200)
plt.savefig('canal.png',dpi=40)
pickle.dump((canal,docks),open('canal.pkl','wb'))
