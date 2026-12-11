import math,numpy as np
def vis(W,x0,z0,px,pz,R):
    M=np.zeros(W.shape,bool); nz,nx=W.shape
    for ang in np.arange(0,360,1.5):
        dx,dz=math.cos(math.radians(ang)),math.sin(math.radians(ang)); t=0
        while t<R:
            i,j=int(pz-z0+dz*t),int(px-x0+dx*t)
            if i<0 or j<0 or i>=nz or j>=nx or W[i,j]: break
            M[i,j]=True; t+=0.5
    return M
