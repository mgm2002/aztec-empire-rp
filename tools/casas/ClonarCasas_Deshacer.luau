-- ClonarCasas_Deshacer: quita las copias, regresa CASA_A..N a Workspace.Casas
-- y regresa los árboles/plantas a su lugar. Barra de comandos: pegar y Ctrl+Enter.
local SS = game:GetService("ServerStorage")
local casas = workspace:FindFirstChild("Casas")
assert(casas, "No encontré Workspace.Casas")
local quitadas, regresadas, flora = 0, 0, 0
for _, c in casas:GetChildren() do
	if c:GetAttribute("CasaId") then
		c:Destroy()
		quitadas += 1
	end
end
local pl = SS:FindFirstChild("Casas_Plantillas")
if pl then
	for _, c in pl:GetChildren() do
		if string.match(c.Name, "^CASA_%u$") then
			c.Parent = casas
			regresadas += 1
		end
	end
	if #pl:GetChildren() == 0 then
		pl:Destroy()
	end
end
local resp = SS:FindFirstChild("_Respaldo_Flora_Casas")
if resp then
	for _, m in resp:GetChildren() do
		local ref = m:FindFirstChild("_PadreOriginal")
		if ref and ref.Value then
			m.Parent = ref.Value
			ref:Destroy()
			flora += 1
		end
	end
	if #resp:GetChildren() == 0 then
		resp:Destroy()
	end
end
print(`Deshecho: {quitadas} copias quitadas, {regresadas} casas regresadas a Workspace.Casas, {flora} árboles/plantas regresados.`)
