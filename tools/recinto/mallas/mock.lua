-- Minimal Roblox mocks
local V = {}
V.__index = function(t,k)
  if k=="X" then return t[1] elseif k=="Y" then return t[2] elseif k=="Z" then return t[3] end
  if k=="Magnitude" then return math.sqrt(t[1]^2+t[2]^2+t[3]^2) end
end
local function v3(x,y,z) return setmetatable({x or 0,y or 0,z or 0}, V) end
V.__add=function(a,b) return v3(a[1]+b[1],a[2]+b[2],a[3]+b[3]) end
V.__sub=function(a,b) return v3(a[1]-b[1],a[2]-b[2],a[3]-b[3]) end
V.__mul=function(a,b) if type(a)=="number" then a,b=b,a end if type(b)=="number" then return v3(a[1]*b,a[2]*b,a[3]*b) end return v3(a[1]*b[1],a[2]*b[2],a[3]*b[3]) end
V.__div=function(a,b) return v3(a[1]/b,a[2]/b,a[3]/b) end
V.__unm=function(a) return v3(-a[1],-a[2],-a[3]) end
Vector3={new=v3}
Vector2={new=function(x,y) return {x,y} end}
local CF={}
local function cf(p, R) return setmetatable({p=p, R=R or {1,0,0, 0,1,0, 0,0,1}}, CF) end
CF.__index=function(t,k) if k=="Position" then return t.p end if k=="X" then return t.p[1] end if k=="Y" then return t.p[2] end if k=="Z" then return t.p[3] end end
local function rmul(A,B) local C={} for i=0,2 do for j=0,2 do local s=0 for k=0,2 do s=s+A[i*3+k+1]*B[k*3+j+1] end C[i*3+j+1]=s end end return C end
local function rv(A,v) return v3(A[1]*v[1]+A[2]*v[2]+A[3]*v[3], A[4]*v[1]+A[5]*v[2]+A[6]*v[3], A[7]*v[1]+A[8]*v[2]+A[9]*v[3]) end
CF.__mul=function(a,b)
  if getmetatable(b)==CF then return cf(a.p + rv(a.R,b.p), rmul(a.R,b.R)) end
  return a.p + rv(a.R,b)
end
CFrame={new=function(x,y,z) if type(x)=="table" then return cf(v3(x[1],x[2],x[3])) end return cf(v3(x or 0,y or 0,z or 0)) end,
 Angles=function(rx,ry,rz)
   local cx,sx,cy,sy,cz,sz=math.cos(rx),math.sin(rx),math.cos(ry),math.sin(ry),math.cos(rz),math.sin(rz)
   local Rx={1,0,0, 0,cx,-sx, 0,sx,cx}
   local Ry={cy,0,sy, 0,1,0, -sy,0,cy}
   local Rz={cz,-sz,0, sz,cz,0, 0,0,1}
   return cf(v3(0,0,0), rmul(rmul(Rx,Ry),Rz))
 end}
Color3={fromRGB=function(r,g,b) return {R=r/255,G=g/255,B=b/255} end, new=function(r,g,b) return {R=r,G=g,B=b} end}
Random={new=function(seed) local st=seed return {NextNumber=function(self) st=(st*1103515245+12345)%2147483648 return st/2147483648 end} end}
BrickColor={new=function(c) return c end}
UDim2={new=function(...) return {...} end}
PhysicalProperties={new=function(...) return {...} end}
local function enumProxy(path) return setmetatable({}, {__index=function(t,k) return enumProxy(path.."."..k) end, __tostring=function() return path end}) end
Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,kk) return k.."."..kk end}) end})
ALL={}
local Inst={}
Inst.__index=function(t,k)
  local m=rawget(Inst,k); if m then return m end
  if k=="Parent" then return rawget(t,"_parent") end
  local pr=rawget(t,"_p"); if k=="Position" and pr.CFrame then return pr.CFrame.p end
  return pr[k]
end
Inst.__newindex=function(t,k,v)
  if k=="Parent" then
    local old=rawget(t,"_parent"); if old then old._children[t]=nil end
    rawset(t,"_parent",v); if v then v._children[t]=true end
  else t._p[k]=v end
end
function Inst.Destroy(self) self.Parent=nil; self._dead=true end
function Inst.FindFirstChild(self,n) for c in pairs(self._children) do if c._p.Name==n then return c end end end
function Inst.GetChildren(self) local r={} for c in pairs(self._children) do r[#r+1]=c end return r end
function Inst.IsA(self,c) if c=='BasePart' then local k=self._p.ClassName return k=='Part' or k=='WedgePart' or k=='SpawnLocation' or k=='MeshPart' end return self._p.ClassName==c end
function Inst.GetDescendants(self) local r={} local function rec(o) for c in pairs(o._children) do r[#r+1]=c rec(c) end end rec(self) return r end
function Inst.SetAttribute(self,k,v) self._attr[k]=v end
Instance={new=function(cls) local o=setmetatable({_p={ClassName=cls}, _children={}, _attr={}, _tags={}}, Inst); ALL[#ALL+1]=o; return o end}
workspace=Instance.new("Workspace")
local CS={AddTag=function(self,i,t) i._tags[#i._tags+1]=t end, GetTags=function(self,i) return i._tags end}
SS=Instance.new('ServerStorage')
game={GetService=function(self,n) if n=='ServerStorage' then return SS end return CS end}
task={wait=function() end}
