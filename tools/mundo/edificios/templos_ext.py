import re,json,collections
rx=re.compile(r'CFrame=\[([-\d\.]+),([-\d\.]+),([-\d\.]+)\]R\[([-\d\.]+),([-\d\.]+),([-\d\.]+),([-\d\.]+)\]'); rs=re.compile(r'Size=\[([-\d\.]+),([-\d\.]+),([-\d\.]+)\]')
T=["Templo_Mayor","Templos_Gemelos","Templo_Quetzalcoatl","Juego_de_Pelota","Coatepantli"]
out={t:dict(col=[],luces=[]) for t in T}
last=None
for line in open('dump2.tsv'):
    p=line.rstrip('\n').split('\t')
    if len(p)<3: continue
    path=p[1].split('/')
    if len(path)<4 or path[1]!='Workspace' or path[2] not in out: continue
    m=rx.search(p[2]); z=rs.findall(p[2])
    if m and z and p[0] in('Part','MeshPart'):
        x,y,zz,a,b,c,d=map(float,m.groups()); sx,sy,sz=map(float,z[-1])
        last=(x,y,zz)
        if path[3]=='Colisiones': out[path[2]]['col'].append((x,y,zz,a,b,c,d,sx,sy,sz,path[-1]))
    if p[0]=='PointLight': out[path[2]]['luces'].append(last+(re.search(r'Brightness=([\d\.]+)',p[2]).group(1),re.search(r'Range=([\d\.]+)',p[2]).group(1)))
json.dump(out,open('tm/estr.json','w'))
for t in T:
    c=out[t]['col']; print(t,len(c),collections.Counter(x[-1] for x in c),'X',round(min(x[0] for x in c)),round(max(x[0] for x in c)),'Z',round(min(x[2] for x in c)),round(max(x[2] for x in c)),'Ytop',round(max(x[1]+x[8]/2 for x in c)), out[t]['luces'][:3])
