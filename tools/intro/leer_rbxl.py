import sys, struct, numpy as np, lz4.block, zstandard, pickle
data=open(sys.argv[1],'rb').read()
def deint(b,n,w=4):
    a=np.frombuffer(b[:n*w],dtype=np.uint8).reshape(w,n).T  # bytes interleaved
    return a
def rfloats(b,n):
    a=deint(b,n).astype(np.uint32)
    u=(a[:,0]<<24)|(a[:,1]<<16)|(a[:,2]<<8)|a[:,3]
    u=((u>>1)|((u&1)<<31)).astype(np.uint32)
    return u.view(np.float32)
def rints(b,n):
    a=deint(b,n).astype(np.uint32)
    u=(a[:,0]<<24)|(a[:,1]<<16)|(a[:,2]<<8)|a[:,3]
    v=(u>>1).astype(np.int64) ^ -(u&1).astype(np.int64)
    return v
pos=32
classes={}; props={}; prnt=None
while pos<len(data):
    name=data[pos:pos+4]; comp,unc=struct.unpack('<II',data[pos+4:pos+12]); pos+=16
    if comp==0: body=data[pos:pos+unc]; pos+=unc
    else:
        raw=data[pos:pos+comp]; pos+=comp
        body=zstandard.ZstdDecompressor().decompress(raw,max_output_size=unc) if raw[:4]==b'\x28\xb5\x2f\xfd' else lz4.block.decompress(raw,uncompressed_size=unc)
    if name==b'END\x00': break
    if name==b'INST':
        cid,ln=struct.unpack('<iI',body[:8]); cname=body[8:8+ln].decode(); p=8+ln
        fmt=body[p]; cnt,=struct.unpack('<i',body[p+1:p+5]); refs=np.cumsum(rints(body[p+5:],cnt))
        classes[cid]=(cname,refs)
    elif name==b'PROP':
        cid,ln=struct.unpack('<iI',body[:8]); pname=body[8:8+ln].decode(); p=8+ln; t=body[p]; p+=1
        cname,refs=classes[cid]; n=len(refs)
        if pname in ('Name',) and t==1:
            out=[]
            for i in range(n):
                sl,=struct.unpack('<I',body[p:p+4]); out.append(body[p+4:p+4+sl].decode('utf-8','replace')); p+=4+sl
            props[(cid,pname)]=out
        elif pname in ('size','Size') and t==0x0E:
            props[(cid,'Size')]=np.stack([rfloats(body[p:],n),rfloats(body[p+4*n:],n),rfloats(body[p+8*n:],n)],1)
        elif pname=='Transparency' and t==4:
            props[(cid,pname)]=rfloats(body[p:],n)
        elif pname=='CFrame' and t==0x10:
            rots=[]
            for i in range(n):
                rid=body[p]; p+=1
                if rid==0: rots.append(struct.unpack('<9f',body[p:p+36])); p+=36
                else: rots.append(rid)
            P=np.stack([rfloats(body[p:],n),rfloats(body[p+4*n:],n),rfloats(body[p+8*n:],n)],1)
            props[(cid,'Pos')]=P
            props[(cid,'Rot')]=rots
    elif name==b'PRNT':
        cnt,=struct.unpack('<i',body[1:5]); ch=np.cumsum(rints(body[5:],cnt)); pa=np.cumsum(rints(body[5+4*cnt:],cnt))
        prnt=dict(zip(ch.tolist(),pa.tolist()))

AX=[np.array(v,float) for v in [(1,0,0),(0,1,0),(0,0,1),(-1,0,0),(0,-1,0),(0,0,-1)]]
def rotm(r):
    if isinstance(r,tuple): return np.array(r,float).reshape(3,3)
    k=r-1; a,b=k//6,k%6
    r0=AX[a]; r1=AX[b]; r2=np.cross(r0,r1)
    return np.stack([r0,r1,r2])
names={}; parts=[]
for cid,(cname,refs) in classes.items():
    nm=props.get((cid,'Name'))
    if nm:
        for r,s in zip(refs.tolist(),nm): names[r]=(s,cname)
    if (cid,'Pos') in props and (cid,'Size') in props:
        P=props[(cid,'Pos')]; S=props[(cid,'Size')]; T=props.get((cid,'Transparency'))
        RO=props.get((cid,'Rot'))
        for i,r in enumerate(refs.tolist()):
            s=S[i].astype(float)
            if RO is not None:
                try: s=np.abs(rotm(RO[i]))@s
                except Exception: s=np.full(3,s.max())
            parts.append((r,cname,float(P[i,0]),float(P[i,1]),float(P[i,2]),float(s[0]),float(s[1]),float(s[2]),float(T[i]) if T is not None else 0.0))
pickle.dump({'names':names,'parts':parts,'prnt':prnt},open(sys.argv[2],'wb'))
print('parts',len(parts),'names',len(names))
