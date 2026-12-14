-- Corrige asientos [E] al revés en los muebles de lujo (v5/v6): el colocador usaba el LookVector del pivote como frente,
-- pero esos muebles miran hacia su -LookVector. Gira 180° cada Seat/Punto (sentado o cruzado) que mire igual que el pivote
-- y recorre el Seat 0.6 studs hacia el frente. No toca los del kit (atributo Kit) ni los de acostarse. Se puede correr 2 veces.
local SOLO_LISTAR = _G.VOLTEAR_SOLO_LISTAR == true
local L = {}
local function log(s) table.insert(L, s) end
local raiz = workspace:FindFirstChild("Muebles_Imperiales", true)
local n, nv, ya = 0, 0, 0
local porTipo = {}
if raiz then
	for _, m in ipairs(raiz:GetDescendants()) do
		if m:IsA("Model") and m:GetAttribute("Kit") ~= true then
			local fol = m:FindFirstChild("Interaccion")
			if fol then
				local piv = m:GetPivot()
				local lv = Vector3.new(piv.LookVector.X, 0, piv.LookVector.Z)
				if lv.Magnitude > 0.5 then
					lv = lv.Unit
					for _, p in ipairs(fol:GetChildren()) do
						local esSeat = p:IsA("Seat")
						local esPunto = p:IsA("BasePart") and p.Name:match("^Punto") and p:GetAttribute("Pose") ~= "acostado"
							and p:GetAttribute("Tipo") ~= "fuego" and p:GetAttribute("Tipo") ~= "fuego_auto"
						if esSeat or esPunto then
							n += 1
							local d = p.CFrame.LookVector:Dot(lv)
							if d > 0.7 then
								nv += 1
								local k = m.Name:gsub("^Mueble_", "")
								porTipo[k] = (porTipo[k] or 0) + 1
								if not SOLO_LISTAR then
									local c = p.CFrame
									local pos = c.Position - (esSeat and lv * 0.6 or Vector3.zero)
									p.CFrame = CFrame.fromMatrix(pos, -c.RightVector, c.UpVector, -c.ZVector)
									p:SetAttribute("Volteado", true)
								end
							elseif d < -0.7 then ya += 1 end
						end
					end
				end
			end
		end
	end
end
local t = {} for k, v in pairs(porTipo) do table.insert(t, k .. " x" .. v) end table.sort(t)
log(("[VoltearAsientos] %s %d de %d asientos/puntos (ya bien: %d)"):format(SOLO_LISTAR and "voltearía" or "volteé", nv, n, ya))
log("Por mueble: " .. table.concat(t, ", "))
-- otros muebles de lujo fuera de Muebles_Imperiales con asiento [E]: solo listar para revisarlos a ojo
local otros = {}
for _, p in ipairs(workspace:GetDescendants()) do
	if p:IsA("Seat") and not (raiz and p:IsDescendantOf(raiz)) then
		local m = p:FindFirstAncestorWhichIsA("Model")
		if m and m.Name:match("^Mueble_") and m:GetAttribute("Kit") ~= true then
			local q = p.Position
			table.insert(otros, ("%s (%.0f, %.0f, %.0f) en %s"):format(m.Name, q.X, q.Y, q.Z, m.Parent and m.Parent.Name or "?"))
		end
	end
end
log(("Otros asientos de muebles fuera de Muebles_Imperiales: %d"):format(#otros))
for i = 1, math.min(#otros, 60) do log("  " .. otros[i]) end
local s = Instance.new("Script"); s.Disabled = true; s.Name = "_Rep_Voltear_" .. os.time(); s.Source = table.concat(L, "\n"); s.Parent = game.ServerStorage
game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(s)
