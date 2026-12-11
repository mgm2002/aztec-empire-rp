import pickle,numpy as np
from scipy import ndimage as nd
from skimage.morphology import skeletonize
cls,br,cw=pickle.load(open('cls.pkl','rb')); canal,docks=pickle.load(open('canal.pkl','rb'))
S=14.0; O=-5376.0
ch=cls==2
cy,cx=np.nonzero(canal); P=np.c_[O+(cx+.5)*S,O+(cy+.5)*S]
D=np.array(docks)
dist=np.sqrt(((P[:,None,:]-D[None,:,:])**2).sum(-1)).min(1)
for r in (100,150,200,300): print(r,round((dist<=r).mean()*100))
sk=skeletonize(canal)
# junctions: skeleton pixels with >=3 neighbors
nb=nd.convolve(sk.astype(int),np.ones((3,3),int),mode='constant')-sk
J=sk&(nb>=3)
lab,n=nd.label(nd.binary_dilation(J,iterations=1)); cent=nd.center_of_mass(J,lab,range(1,n+1))
print('junctions',n, 'skeleton px',sk.sum())
pickle.dump((sk,cent),open('sk.pkl','wb'))
