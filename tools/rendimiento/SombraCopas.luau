--!nocheck
-- Sombra de copa escondida (Max, 2026-12-13): las hojas ya no dan sombra
-- (SombrasArboles.luau) porque su sombra detallada parpadea cuando Roblox
-- recalcula las sombras del sol. En su lugar cada árbol lleva, escondidos
-- dentro de la copa, un elipsoide y un cilindro sencillos que sí dan sombra.
-- Se pega en la barra de comandos con DatosCopas inlineado como DATOS.
--   ACCION = "poner"  -> crea Sombra_Copa y Sombra_Tronco (etiqueta SombraArbol)
--   ACCION = "quitar" -> borra todo lo que tenga la etiqueta SombraArbol
local ACCION = ACCION or "poner"
local CS = game:GetService("CollectionService")
local TAG = "SombraArbol"
-- Ajuste visto en Studio: copa al 62% (no se asoma entre las hojas) y
-- tronco al 60% de grueso, con material de hojas/madera por si se ve un poco.
local ESCALA_COPA = 0.62
local ESCALA_TRONCO = 0.6

local function parte(nombre, size, cf, color, material, padre)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Locked = true
	p.Material = material
	p.Color = color
	p.Size = size
	p.CFrame = cf
	CS:AddTag(p, TAG)
	p.Parent = padre
	return p
end

local n, revisados = 0, 0
if ACCION == "quitar" then
	for _, p in ipairs(CS:GetTagged(TAG)) do
		p:Destroy()
		n += 1
	end
else
	for _, tag in ipairs({ "FloraNueva", "FloraChinampas" }) do
		for _, m in ipairs(CS:GetTagged(tag)) do
			if m:IsA("Model") and not m:FindFirstChild("Sombra_Copa") then
				for _, p in ipairs(m:GetChildren()) do
					local d = p:IsA("MeshPart") and DATOS[p.Name]
					if d then
						revisados += 1
						local k = p.Size / d.Size
						local base = p.CFrame * CFrame.new(-d.Centro * k)
						local copa = parte("Sombra_Copa", d.CopaSize * k * ESCALA_COPA, base * CFrame.new(d.Copa * k), Color3.fromRGB(42, 52, 32), Enum.Material.LeafyGrass, m)
						local malla = Instance.new("SpecialMesh")
						malla.MeshType = Enum.MeshType.Sphere
						malla.Parent = copa
						local alto = d.TroncoAlto * k.Y
						local r = d.TroncoRadio * k.X * ESCALA_TRONCO
						local tronco = parte("Sombra_Tronco", Vector3.new(alto, r * 2, r * 2), base * CFrame.new(0, alto / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(60, 48, 38), Enum.Material.Wood, m)
						tronco.Shape = Enum.PartType.Cylinder
						n += 2
						break
					end
				end
			end
		end
	end
end
game:GetService("ChangeHistoryService"):SetWaypoint("SombraCopas " .. ACCION)
warn("SOMBRACOPAS " .. ACCION .. ": " .. n .. " piezas, " .. revisados .. " árboles")
