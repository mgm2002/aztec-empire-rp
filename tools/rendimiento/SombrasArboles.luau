--!nocheck
-- Quita (o regresa) la sombra de las hojas de los árboles nuevos.
-- Pedido de Max (2026-12-13): las hojas parpadean por las sombras del sol.
-- Se pega en la barra de comandos de Studio (modo edición).
--   ACCION = "quitar"   -> CastShadow = false en cada malla con hojas transparentes
--   ACCION = "regresar" -> vuelve a poner CastShadow = true donde se quitó
-- Marca cada pieza cambiada con el atributo SombraQuitada para poder regresarla.
local ACCION = ACCION or "quitar"
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local raices = {}
for _, tag in ipairs({ "FloraNueva", "FloraChinampas", "FloraPlantas" }) do
	for _, m in ipairs(CS:GetTagged(tag)) do
		table.insert(raices, m)
	end
end
local pl = SS:FindFirstChild("Flora_Plantillas")
if pl then
	table.insert(raices, pl)
end

local function hojas(p)
	if not p:IsA("MeshPart") then
		return false
	end
	local sa = p:FindFirstChildOfClass("SurfaceAppearance")
	return sa ~= nil and sa.AlphaMode == Enum.AlphaMode.Transparency
end

local vistos, n = {}, 0
local function revisar(p)
	if vistos[p] then
		return
	end
	vistos[p] = true
	if ACCION == "quitar" then
		if hojas(p) and p.CastShadow then
			p.CastShadow = false
			p:SetAttribute("SombraQuitada", true)
			n += 1
		end
	elseif ACCION == "regresar" then
		if p:IsA("BasePart") and p:GetAttribute("SombraQuitada") then
			p.CastShadow = true
			p:SetAttribute("SombraQuitada", nil)
			n += 1
		end
	end
end

for _, r in ipairs(raices) do
	revisar(r)
	for _, d in ipairs(r:GetDescendants()) do
		revisar(d)
	end
end
game:GetService("ChangeHistoryService"):SetWaypoint("SombrasArboles " .. ACCION)
warn("SOMBRAS " .. ACCION .. ": " .. n .. " piezas")
