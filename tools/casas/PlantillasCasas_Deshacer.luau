-- PlantillasCasas_Deshacer: regresa lo que hizo PlantillasCasas_Preparar.
--   * Cada casa con atributo PivotOriginal vuelve a ese pivote.
--   * Cada tapiz con atributo PadreOriginal vuelve a Workspace.Arte_de_los_Dioses.Tapices.
-- Busca en Workspace.Casas y en ServerStorage (por si ya se movieron ahí).
-- Barra de comandos de Studio: pegar y Ctrl+Enter.

local ServerStorage = game:GetService("ServerStorage")

local arte = workspace:FindFirstChild("Arte_de_los_Dioses")
local destino = arte and arte:FindFirstChild("Tapices")
assert(destino, "No encontré Workspace.Arte_de_los_Dioses.Tapices")

local pivotes, tapices = 0, 0
local function deshacer(raiz: Instance)
	for _, casa in raiz:GetChildren() do
		if not (casa:IsA("Model") and string.match(casa.Name, "^CASA_%u$")) then
			continue
		end
		local antes = casa:GetAttribute("PivotOriginal")
		if typeof(antes) == "CFrame" then
			casa.WorldPivot = antes
			casa:SetAttribute("PivotOriginal", nil)
			casa:SetAttribute("Frente", nil)
			pivotes += 1
		end
		local carpeta = casa:FindFirstChild("Tapices")
		if carpeta then
			for _, tapiz in carpeta:GetChildren() do
				if tapiz:GetAttribute("PadreOriginal") then
					tapiz:SetAttribute("PadreOriginal", nil)
					tapiz.Parent = destino
					tapices += 1
				end
			end
			if #carpeta:GetChildren() == 0 then
				carpeta:Destroy()
			end
		end
	end
end

local casas = workspace:FindFirstChild("Casas")
if casas then
	deshacer(casas)
end
deshacer(ServerStorage)
for _, hijo in ServerStorage:GetChildren() do
	if hijo:IsA("Folder") then
		deshacer(hijo)
	end
end
print(`Deshecho: {pivotes} pivotes regresados, {tapices} tapices regresados a Arte_de_los_Dioses.Tapices.`)
