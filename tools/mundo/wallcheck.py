def coltop(walls,px,pz,ymax):
    t=None
    for w in walls:
        x,y,z,a,b,c,d,sx,sy,sz=w
        dx,dz=px-x,pz-z; lx=a*dx+b*dz; lz=c*dx+d*dz
        if abs(lx)<=sx/2 and abs(lz)<=sz/2 and y-sy/2<=ymax:
            top=y+sy/2; t=top if t is None else max(t,top)
    return t
