--!nocheck
-- EstacasMalla: cambia las estacas de las chinampas (17,600 Parts) por mallas de Blender
-- (estacas con varas tejidas, opción A que eligió Max el 13-dic).
--
-- Antes: Max importa tools/estacas/EstacasChinampa.glb con el Importador 3D (como modelo)
-- y deja el modelo en ServerStorage (o Workspace). Debe traer 7 MeshPart:
-- Estacas10A, Estacas10B, Estacas6, Estacas4, Estacas3, Estacas2, Estacas1.
--
-- Uso en la barra de comandos (pegar el archivo completo), cambiando ACCION:
--   "ensayo"    -> solo las orillas a menos de RADIO_ENSAYO studs de la cámara
--   "aplicar"   -> todas las orillas que falten
--   "girar"     -> voltea las mallas ya puestas (si las varas quedaron del lado de la tierra)
--   "deshacer"  -> borra las mallas y regresa los palos y muros como estaban
--
-- Qué hace en cada orilla:
--   * El muro de tablas (Part WoodPlanks) se QUEDA como caja de colisión, invisible.
--   * Los palos (Part Cylinder) se mueven a ServerStorage._Respaldo_Estacas.
--   * Pone las mallas sin colisión en Workspace.TenochtitlanDetalles.EstacasMalla.
-- No toca terreno, árboles ni embarcaderos.

local ACCION = "ensayo"
local RADIO_ENSAYO = 300
local HACIA_AGUA_Z = 1 -- +Z de la malla importada mira al agua (Studio gira el glb 180°). Si sale al revés: "girar".

local SS = game:GetService("ServerStorage")
local PASO = 7
-- Caja de cada módulo en Blender (X a lo largo, Y hacia el agua desde la orilla, Z arriba desde el agua)
local MOD = {
	Estacas10A = { n = 10, cy = 0.906, cz = 2.462 },
	Estacas10B = { n = 10, cy = 1.003, cz = 2.430 },
	Estacas6 = { n = 6, cy = 0.967, cz = 2.528 },
	Estacas4 = { n = 4, cy = 0.818, cz = 2.388 },
	Estacas3 = { n = 3, cy = 0.919, cz = 2.144 },
	Estacas2 = { n = 2, cy = 0.716, cz = 2.245 },
	Estacas1 = { n = 1, cy = 0.930, cz = 2.199 },
}
local NIVEL_AGUA = 48

local det = workspace:FindFirstChild("TenochtitlanDetalles")
assert(det, "No encontré Workspace.TenochtitlanDetalles")
local estacas = det:FindFirstChild("Estacas")
assert(estacas, "No encontré TenochtitlanDetalles.Estacas")

local function folder(parent, name, class)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new(class or "Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

-- ---------- deshacer ----------
if ACCION == "deshacer" then
	local m = det:FindFirstChild("EstacasMalla")
	if m then
		m:Destroy()
	end
	local resp = SS:FindFirstChild("_Respaldo_Estacas")
	local np = 0
	if resp then
		for _, p in resp:GetChildren() do
			p.Parent = estacas
			np += 1
		end
		resp:Destroy()
	end
	local nw = 0
	for _, w in estacas:GetChildren() do
		local t = w:GetAttribute("_TranspOrig")
		if t ~= nil then
			w.Transparency = t
			w:SetAttribute("_TranspOrig", nil)
			w:SetAttribute("_EstacaHecha", nil)
			nw += 1
		end
	end
	print(string.format("[Estacas] Deshecho: %d palos regresados, %d muros visibles otra vez", np, nw))
	return
end

-- ---------- girar ----------
if ACCION == "girar" then
	local m = det:FindFirstChild("EstacasMalla")
	local n = 0
	if m then
		for _, p in m:GetDescendants() do
			if p:IsA("MeshPart") then
				local o = p:GetAttribute("_Afuera") -- vector hacia el agua
				local base = p:GetAttribute("_Orilla") -- punto de la orilla a nivel del agua
				local mod = MOD[p:GetAttribute("_Modulo")]
				if o and base and mod then
					local up = Vector3.yAxis
					local zLocal = -p.CFrame.ZVector -- voltear el sentido de Z
					local xLocal = up:Cross(zLocal)
					local pos = base + up * mod.cz + o * mod.cy
					p.CFrame = CFrame.fromMatrix(pos, xLocal, up, zLocal)
					n += 1
				end
			end
		end
	end
	print(string.format("[Estacas] Volteadas %d mallas. Si así quedan bien, cambia HACIA_AGUA_Z a %d para 'aplicar'.", n, -HACIA_AGUA_Z))
	return
end

-- ---------- plantillas ----------
local tpl = {}
for _, raiz in { SS, workspace } do
	for _, d in raiz:GetDescendants() do
		if d:IsA("MeshPart") and MOD[d.Name] and not tpl[d.Name] and not d:FindFirstAncestor("EstacasMalla") then
			tpl[d.Name] = d
		end
	end
end
for nombre in MOD do
	assert(tpl[nombre], "Falta la malla " .. nombre .. ": importa EstacasChinampa.glb primero")
end
for nombre, t in tpl do
	-- la malla debe medir n*7 a lo largo (eje X de la parte)
	local largo = MOD[nombre].n * PASO
	if math.abs(t.Size.X - largo) > 0.5 then
		warn(string.format("[Estacas] %s mide %.2f en X (esperaba %d). Revisa la escala del importador.", nombre, t.Size.X, largo))
	end
end

-- ---------- lado del agua por terreno ----------
local soloT = RaycastParams.new()
soloT.FilterType = Enum.RaycastFilterType.Include
soloT.FilterDescendantsInstances = { workspace.Terrain }
soloT.IgnoreWater = false
local function esAgua(p: Vector3): boolean
	local r = workspace:Raycast(Vector3.new(p.X, NIVEL_AGUA + 30, p.Z), Vector3.new(0, -60, 0), soloT)
	return r ~= nil and r.Material == Enum.Material.Water
end

-- ---------- recolectar muros y palos ----------
local muros, palos = {}, {}
for _, p in estacas:GetChildren() do
	if p:IsA("Part") then
		if p.Shape == Enum.PartType.Cylinder then
			table.insert(palos, p)
		elseif p.Material == Enum.Material.WoodPlanks then
			table.insert(muros, p)
		end
	end
end
print(string.format("[Estacas] %d muros y %d palos en TenochtitlanDetalles.Estacas", #muros, #palos))

local centro = workspace.CurrentCamera and workspace.CurrentCamera.Focus.Position or Vector3.zero
local function cerca(p: Vector3): boolean
	if ACCION ~= "ensayo" then
		return true
	end
	return (Vector3.new(p.X, 0, p.Z) - Vector3.new(centro.X, 0, centro.Z)).Magnitude < RADIO_ENSAYO
end

local destino = folder(det, "EstacasMalla", "Model")
local resp = folder(SS, "_Respaldo_Estacas")

-- palos por celda de 32 studs para encontrarlos rápido
local rejilla = {}
local function llave(x, z)
	return math.floor(x / 32) .. "," .. math.floor(z / 32)
end
for _, p in palos do
	local k = llave(p.Position.X, p.Position.Z)
	rejilla[k] = rejilla[k] or {}
	table.insert(rejilla[k], p)
end

local hechos, mallas, movidos, dudas = 0, 0, 0, 0
for i, w in muros do
	if w:GetAttribute("_EstacaHecha") or not cerca(w.Position) then
		continue
	end
	local alongX = w.Size.X > w.Size.Z
	local L = alongX and w.Size.X or w.Size.Z
	local t = alongX and Vector3.xAxis or Vector3.zAxis
	local n0 = alongX and Vector3.zAxis or Vector3.xAxis
	local c = w.Position
	-- hacia dónde está el agua
	local a1, a2 = esAgua(c + n0 * 3), esAgua(c - n0 * 3)
	local o
	if a1 and not a2 then
		o = n0
	elseif a2 and not a1 then
		o = -n0
	else
		-- respaldo: los palos están 0.4 studs más hacia el agua que el muro
		local suma = 0
		for dx = -1, 1 do
			for dz = -1, 1 do
				local lista = rejilla[llave(c.X + dx * 32, c.Z + dz * 32)]
				if lista then
					for _, p in lista do
						local d = p.Position - c
						if math.abs(d:Dot(t)) <= L / 2 + 0.5 and math.abs(d:Dot(n0)) < 1 then
							suma += d:Dot(n0)
						end
					end
				end
			end
		end
		o = suma >= 0 and n0 or -n0
		dudas += 1
	end
	local orilla = Vector3.new(c.X, NIVEL_AGUA, c.Z) - o * 0.5 -- el muro está 0.5 hacia el agua
	-- módulos: estacas cada ~7 studs
	local n = math.max(1, math.floor(L / PASO + 0.5))
	local partes, r, alt = {}, n, 0
	while r >= 10 do
		table.insert(partes, alt % 2 == 0 and "Estacas10A" or "Estacas10B")
		alt += 1
		r -= 10
	end
	for _, q in { 6, 4, 3, 2, 1 } do
		while r >= q do
			table.insert(partes, "Estacas" .. q)
			r -= q
		end
	end
	local esc = L / (n * PASO)
	local zLocal = o * HACIA_AGUA_Z
	local xLocal = Vector3.yAxis:Cross(zLocal)
	local s = -L / 2
	local grupo = Instance.new("Model")
	grupo.Name = "Orilla"
	for _, nom in partes do
		local m = MOD[nom]
		local Lm = m.n * PASO * esc
		local base = orilla + t * (s + Lm / 2)
		local mp = tpl[nom]:Clone()
		mp.Size = Vector3.new(mp.Size.X * esc, mp.Size.Y, mp.Size.Z)
		mp.CFrame = CFrame.fromMatrix(base + Vector3.yAxis * m.cz + o * m.cy, xLocal, Vector3.yAxis, zLocal)
		mp.Anchored = true
		mp.CanCollide = false
		mp.CanQuery = false
		mp.CanTouch = false
		mp:SetAttribute("_Modulo", nom)
		mp:SetAttribute("_Afuera", o)
		mp:SetAttribute("_Orilla", base)
		mp.Parent = grupo
		mallas += 1
		s += Lm
	end
	grupo.Parent = destino
	-- palos de esta orilla al respaldo
	for dx = -1, 1 do
		for dz = -1, 1 do
			local lista = rejilla[llave(c.X + dx * 32, c.Z + dz * 32)]
			if lista then
				for _, p in lista do
					if p.Parent == estacas then
						local d = p.Position - c
						if math.abs(d:Dot(t)) <= L / 2 + 0.6 and math.abs(d:Dot(n0)) < 1.2 then
							p.Parent = resp
							movidos += 1
						end
					end
				end
			end
		end
	end
	-- el muro se queda como caja de colisión invisible
	w:SetAttribute("_TranspOrig", w.Transparency)
	w:SetAttribute("_EstacaHecha", true)
	w.Transparency = 1
	w.CastShadow = false
	hechos += 1
	if hechos % 40 == 0 then
		task.wait()
	end
end
print(string.format("[Estacas] %s: %d orillas, %d mallas, %d palos al respaldo, %d orillas sin agua clara (usé los palos)",
	ACCION, hechos, mallas, movidos, dudas))
