import re,sys
c=open('MueblesV6_cuerpo.lua',encoding='utf-8').read()
d=open('../datos_v6.lua',encoding='utf-8').read()
c=c.replace('--@@DATOS@@',d).replace('local SOLO_LISTAR = true','local SOLO_LISTAR = '+('true' if 'ensayo' in sys.argv[1] else 'false'))
out=[]
for l in c.split('\n'):
    t=l.strip()
    if not t or t.startswith('--'): continue
    t=re.sub(r'\s+--\s.*$','',t)
    out.append(t)
env_a='''local __L = {}
local function __p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end table.insert(__L, table.concat(t, " ")) end
local print, warn = __p, function(...) __p("AVISO:", ...) end
local function __main()'''
env_b='''end
local __ok, __e = pcall(__main)
if not __ok then table.insert(__L, "ERROR: " .. tostring(__e)) end
local __s = Instance.new("Script") __s.Disabled = true __s.Name = "_Rep_MueblesV6" __s.Source = table.concat(__L, "\\n") __s.Parent = game.ServerStorage
game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(__s)'''
s=env_a+'\n'+'\n'.join(out)+'\n'+env_b+'\n'
open(sys.argv[1],'w',encoding='utf-8').write(s)
print(sys.argv[1],len(s))
