-- PruebaVestimenta.lua (barra de comandos, modo edición): 22 maniquíes (11 roles, H y M) en Workspace._Prueba_Vestimenta.
-- Después: _G.VCAM("H"|"M", primero, último, distancia (negativa = de espaldas), altura) para encuadrar.
local O=require(game.ReplicatedStorage.Shared.Config.Outfits)
local P=game:GetService("Players")
local SS=game:GetService("ServerStorage")
local roles={"Emperor","Noble","HighPriest","Citizen","Peasant","Sage","Elite","General","Eagle","Jaguar","Criminal"}
local f=workspace:FindFirstChild("_Prueba_Vestimenta") if f then f:Destroy() end
f=Instance.new("Folder") f.Name="_Prueba_Vestimenta" f.Parent=workspace
local cam=workspace.CurrentCamera
local look=(cam.CFrame.LookVector*Vector3.new(1,0,1)).Unit
local right=Vector3.new(-look.Z,0,look.X)
local rp=RaycastParams.new() rp.FilterDescendantsInstances={f}
local hit=workspace:Raycast(cam.CFrame.Position,cam.CFrame.LookVector*400,rp)
local C=hit and hit.Position or (cam.CFrame.Position+look*30)
if _G.VEST then C=_G.VEST.C look=_G.VEST.look right=_G.VEST.right end
_G.VEST={C=C,look=look,right=right,rigs={}}
local log={}
local BOD={H={Torso=86500008,LeftArm=86500054,RightArm=86500036,LeftLeg=86500064,RightLeg=86500078,HeightScale=1,WidthScale=1},M={Torso=86499666,LeftArm=86499716,RightArm=86499698,LeftLeg=86499753,RightLeg=86499793,HeightScale=0.97,WidthScale=1}}
for gi,g in ipairs({"H","M"}) do
 for i,r in ipairs(roles) do
  local o=O.Roles[r] local b=BOD[g]
  local d=Instance.new("HumanoidDescription")
  d.Torso=b.Torso d.LeftArm=b.LeftArm d.RightArm=b.RightArm d.LeftLeg=b.LeftLeg d.RightLeg=b.RightLeg
  d.HeightScale=b.HeightScale d.WidthScale=b.WidthScale d.BodyTypeScale=0 d.ProportionScale=0
  local hr=(O.RoleHair[r] or O.DefaultHair)[g] d.HairAccessory=tostring(hr)
  local s=O.SkinColor d.HeadColor=s d.TorsoColor=s d.LeftArmColor=s d.RightArmColor=s d.LeftLegColor=s d.RightLegColor=s
  local ok,m=pcall(function() return P:CreateHumanoidModelFromDescription(d,Enum.HumanoidRigType.R15) end)
  if ok then
   m.Name=r.."_"..g
   local h=m:FindFirstChildOfClass("Humanoid")
   local sh=Instance.new("Shirt") sh.ShirtTemplate="rbxassetid://"..O.Images[o.Shirt[g]] sh.Parent=m
   local pa=Instance.new("Pants") pa.PantsTemplate="rbxassetid://"..O.Images[o.Pants[g]] pa.Parent=m
   local k=(i-6)+(gi-1)*13
   local pos=C+right*(k*3.4)
   local g2=workspace:Raycast(pos+Vector3.new(0,40,0),Vector3.new(0,-90,0),rp)
   if g2 then pos=g2.Position end
   local y=h.HipHeight+m.HumanoidRootPart.Size.Y/2
   m.HumanoidRootPart.Anchored=true
   m:PivotTo(CFrame.lookAt(pos+Vector3.new(0,y,0),pos+Vector3.new(0,y,0)-look))
   m.Parent=f
   local miss={}
   for _,n in ipairs(o.Accessories[g]) do
    local t=SS.Vestimenta:FindFirstChild(n)
    if t then h:AddAccessory(t:Clone()) else miss[#miss+1]=n end
   end
   log[#log+1]=m.Name..(#miss>0 and (" falta "..table.concat(miss,",")) or "")
  else log[#log+1]=r.."_"..g.." ERROR "..tostring(m) end
 end
end
_G.VCAM=function(g,i1,i2,dist,up)
 local V=_G.VEST local mid=(i1+i2)/2
 local p=V.C+V.right*((mid-6+(g=="M" and 13 or 0))*3.4)+Vector3.new(0,(up or 3),0)
 cam.CameraType=Enum.CameraType.Scriptable cam.FieldOfView=40
 cam.CFrame=CFrame.lookAt(p-V.look*(dist or 12)+Vector3.new(0,0.5,0),p)
end
_G.VCAM("H",1,6,17)
print("VEST "..table.concat(log," | "))
