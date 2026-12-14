-- Arma el letrero de alistarse como Guerrero (Model Letrero_Guerreros, Tablero con etiqueta WarriorSign)
-- y el escudo de Escudo_Guerrero. Barra de comandos de Studio. Cambia x,z al lugar del cuartel; luego se puede mover a mano.
local ok,err=pcall(function()
local old=workspace:FindFirstChild("Letrero_Guerreros") if old then old:Destroy() end
local m=Instance.new("Model") m.Name="Letrero_Guerreros"
local x,z=1522,751 local hit=workspace:Raycast(Vector3.new(x,120,z),Vector3.new(0,-100,0)) local y=hit and hit.Position.Y or 63.3
local function part(n,size,cf,color,mat) local p=Instance.new("Part") p.Name=n p.Size=size p.CFrame=cf p.Anchored=true p.Color=color p.Material=mat p.TopSurface=Enum.SurfaceType.Smooth p.BottomSurface=Enum.SurfaceType.Smooth p.Parent=m return p end
local wood=Color3.fromRGB(105,70,42)
part("Poste_Izq",Vector3.new(0.6,7,0.6),CFrame.new(x-2.4,y+3.5,z),wood,Enum.Material.Wood)
part("Poste_Der",Vector3.new(0.6,7,0.6),CFrame.new(x+2.4,y+3.5,z),wood,Enum.Material.Wood)
local t=part("Tablero",Vector3.new(5.6,3.4,0.35),CFrame.new(x,y+5.2,z),Color3.fromRGB(196,160,112),Enum.Material.WoodPlanks)
local b=part("Base",Vector3.new(6.4,0.5,1.6),CFrame.new(x,y+0.25,z),Color3.fromRGB(150,140,125),Enum.Material.Slate)
local e=game.ServerStorage.Vestimenta.Escudo_Guerrero.Handle:Clone() e.Name="Escudo" e.Anchored=true e.CanCollide=false
for _,c in e:GetChildren() do if c:IsA("Attachment") then c:Destroy() end end
e.CFrame=CFrame.new(x,y+5.2,z-0.35) e.Parent=m
m.PrimaryPart=t m.Parent=workspace
game:GetService("CollectionService"):AddTag(t,"WarriorSign")
local cam=workspace.CurrentCamera cam.CameraType=Enum.CameraType.Scriptable cam.FieldOfView=50 cam.CFrame=CFrame.lookAt(Vector3.new(x+3,y+6,z-14),Vector3.new(x,y+4,z))
print("LETRERO ok",y,e.Size)
end) if not ok then print("LETRERO error",err) end
