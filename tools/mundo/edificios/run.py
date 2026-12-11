exec(open('plan.py').read())
import pickle
cfg=[("Calmecac","planta",61,(675,1042,108,400)),("Calmecac","oratorio",72.8,(772,945,112,205)),
     ("Mercado","planta",61,(665,1028,740,1012)),("Mercado","tribunal",72.5,(760,932,745,808))]
res={}; plots=[]
for k,niv,F,area in cfg:
    bx,W,Fl,techo,suelo,I,geo=nivel(k,F,area); x0,z0,nx,nz=geo
    cands=candidatos(bx,W,Fl,I,geo)
    lit=np.zeros(W.shape,int)
    chosen,lit=greedy(W,I,geo,cands,lit)
    if ((lit>0)&I).sum()/I.sum()<0.6:
        cands=candidatos(bx,W,Fl,I,geo,sol=1); lit=np.zeros(W.shape,int)
        chosen,lit=greedy(W,I,geo,cands,lit)
    pct=round(100*((lit>0)&I).sum()/I.sum())
    # patios: open cells not connected to border
    open_=suelo&~techo&~W
    lab,n=ndi.label(open_)
    border=set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]])))
    patios=[]
    for l in range(1,n+1):
        if l in border: continue
        m=lab==l
        if m.sum()<300: continue
        ii,jj=np.where(m); patios.append((jj.min()+x0,jj.max()+x0+1,ii.min()+z0,ii.max()+z0+1,int(m.sum()),float(np.median(Fl[m]))))
    res[(k,niv)]=dict(F=F,chosen=chosen,pct=pct,patios=patios,ncand=len(cands))
    plots.append((k,niv,W,I,lit,geo,chosen,patios)); pickle.dump((bx,W,Fl,geo),open(f'lvl_{k}_{niv}.pkl','wb'))
    print(k,niv,'cands',len(cands),'torches',len(chosen),'cov',pct,'patios',patios)
import pickle; pickle.dump((res,plots),open('run.pkl','wb'))
