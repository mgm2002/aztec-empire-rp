--!nocheck
-- EstacasMalla: cambia las estacas de las chinampas (17,600 Parts) por mallas de Blender
-- (estacas con varas tejidas, opción A que eligió Max el 13-dic).
--
-- Antes: Max importa tools/estacas/EstacasChinampa_v2.glb con el Importador 3D (como modelo)
-- y deja el modelo en ServerStorage (o Workspace). (v2 = tejido con la cara hacia el agua;
-- el v1 lo tenía hacia la tierra y solo se veía con DoubleSided.) Debe traer 7 MeshPart:
-- Estacas10A, Estacas10B, Estacas6, Estacas4, Estacas3, Estacas2, Estacas1.
--
-- Uso en la barra de comandos (pegar el archivo completo), cambiando ACCION:
--   "ensayo"    -> solo las orillas a menos de RADIO_ENSAYO studs de la cámara
--   "aplicar"   -> todas las orillas que falten
--   "girar"     -> voltea las mallas ya puestas (si las varas quedaron del lado de la tierra)
--   "palos"     -> quita los palos viejos que quedaron junto a orillas ya hechas
--   "deshacer"  -> borra las mallas y regresa los palos y muros como estaban
--
-- Qué hace en cada orilla:
--   * El terreno hace un talud de ~2-4 studs en cada orilla: el tejido se pone al pie del
--     talud (medido con rayos al terreno en cada orilla) y el muro de tablas se vuelve una
--     tapa de pasto entre el pasto de la chinampa y el tejido (con colisión).
--   * Los palos (Part Cylinder) se mueven a ServerStorage._Respaldo_Estacas.
--   * Pone las mallas sin colisión en Workspace.TenochtitlanDetalles.EstacasMalla.
-- No toca terreno, árboles ni embarcaderos.

local ACCION = "ensayo"
local RADIO_ENSAYO = 300
local HACIA_AGUA_Z = 1 -- +Z de la malla mira al agua (Studio gira el glb 180°; confirmado en el 2.º ensayo 14-dic). Si sale al revés: "girar".
local EXTRA_TALUD = 0.9 -- studs extra hacia el agua: el terreno que se ve llega más lejos que el que tocan los rayos
local TAPA = true -- tapa de pasto (el muro viejo) sobre el talud, entre el pasto y el tejido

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
			if w:GetAttribute("_SizeOrig") then
				w.Size = w:GetAttribute("_SizeOrig")
				w.CFrame = w:GetAttribute("_CFOrig")
				w.Material = Enum.Material[w:GetAttribute("_MatOrig")]
				w.Color = w:GetAttribute("_ColorOrig")
			end
			w.CastShadow = true
			for _, a in { "_TranspOrig", "_SizeOrig", "_CFOrig", "_MatOrig", "_ColorOrig", "_EstacaHecha", "_Talud" } do
				w:SetAttribute(a, nil)
			end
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
local PLANTILLA = "EstacasChinampa_v2" -- modelo importado que se usa primero (si existe)
local raices = { SS, workspace }
for _, raiz in { SS, workspace } do
	local m = raiz:FindFirstChild(PLANTILLA, true)
	if m then
		table.insert(raices, 1, m)
	end
end
for _, raiz in raices do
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
local soloTierra = RaycastParams.new()
soloTierra.FilterType = Enum.RaycastFilterType.Include
soloTierra.FilterDescendantsInstances = { workspace.Terrain }
soloTierra.IgnoreWater = true
local function alturaTierra(p: Vector3): number
	local r = workspace:Raycast(Vector3.new(p.X, NIVEL_AGUA + 30, p.Z), Vector3.new(0, -80, 0), soloTierra)
	return r and r.Position.Y or -math.huge
end
-- distancia desde la orilla (línea del muro) hasta donde el talud ya está bajo el agua
local function pieTalud(orilla0: Vector3, t: Vector3, o: Vector3, L: number): number
	local ds = {}
	for _, f in { -0.3, 0, 0.3 } do
		local p0 = orilla0 + t * (L * f)
		local d = 0
		while d < 6 and alturaTierra(p0 + o * d) > NIVEL_AGUA + 0.3 do
			d += 0.25
		end
		table.insert(ds, d)
	end
	table.sort(ds)
	return ds[2]
end
local colorPasto = workspace.Terrain:GetMaterialColor(Enum.Material.LeafyGrass)

-- ---------- recolectar muros y palos ----------
local muros, palos = {}, {}
for _, p in estacas:GetChildren() do
	if p:IsA("Part") then
		if p.Shape == Enum.PartType.Cylinder then
			table.insert(palos, p)
		elseif p.Material == Enum.Material.WoodPlanks or p:GetAttribute("_EstacaHecha") then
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

-- mueve al respaldo los palos de un muro (recorre todas las celdas a lo largo del muro)
local function palosDeMuro(c: Vector3, t: Vector3, n0: Vector3, Lw: number): number
	local k, vistos = 0, {}
	local paso = -Lw / 2 - 32
	while paso <= Lw / 2 + 32 do
		local q = c + t * paso
		for dx = -1, 1 do
			for dz = -1, 1 do
				local llaveQ = llave(q.X + dx * 32, q.Z + dz * 32)
				if not vistos[llaveQ] then
					vistos[llaveQ] = true
					local lista = rejilla[llaveQ]
					if lista then
						for _, p in lista do
							if p.Parent == estacas then
								local d = p.Position - c
								if math.abs(d:Dot(t)) <= Lw / 2 + 0.6 and math.abs(d:Dot(n0)) < 1.2 then
									p.Parent = resp
									k += 1
								end
							end
						end
					end
				end
			end
		end
		paso += 16
	end
	return k
end

-- ---------- palos: quita los palos que quedaron junto a orillas ya hechas ----------
if ACCION == "palos" then
	local k, n = 0, 0
	for _, w in muros do
		local cf, sz = w:GetAttribute("_CFOrig"), w:GetAttribute("_SizeOrig")
		if w:GetAttribute("_EstacaHecha") and cf and sz then
			local alongX = sz.X > sz.Z
			k += palosDeMuro(cf.Position, alongX and Vector3.xAxis or Vector3.zAxis, alongX and Vector3.zAxis or Vector3.xAxis,
				alongX and sz.X or sz.Z)
			n += 1
			if n % 100 == 0 then
				task.wait()
			end
		end
	end
	local quedan = 0
	for _, p in estacas:GetChildren() do
		if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
			quedan += 1
		end
	end
	print(string.format("[Estacas] palos: %d orillas revisadas, %d palos más al respaldo, quedan %d palos en Estacas", n, k, quedan))
	return
end


-- embarcaderos: en esa punta no se alarga el tejido (ahí está la escalera)
local muelles = {}
local emb = det:FindFirstChild("Embarcaderos")
if emb then
	for _, m in emb:GetChildren() do
		if m:IsA("Model") then
			table.insert(muelles, m:GetPivot().Position)
		end
	end
end
local function junto_a_muelle(p: Vector3): boolean
	for _, q in muelles do
		if (Vector3.new(p.X - q.X, 0, p.Z - q.Z)).Magnitude < 14 then
			return true
		end
	end
	return false
end

local hechos, mallas, movidos, dudas, sumaTalud = 0, 0, 0, 0, 0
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
	local orilla0 = Vector3.new(c.X, NIVEL_AGUA, c.Z) - o * 0.5 -- el muro está 0.5 hacia el agua
	local talud = math.max(0, pieTalud(orilla0, t, o, L) - 0.5) + EXTRA_TALUD -- el tejido (0.4-0.6 de la malla) cae al pie
	-- en las esquinas el tejido se alarga lo mismo que se movió hacia el agua, para que se junten
	local ea = junto_a_muelle(orilla0 - t * (L / 2)) and 0 or talud
	local eb = junto_a_muelle(orilla0 + t * (L / 2)) and 0 or talud
	local orilla = orilla0 + o * talud + t * ((eb - ea) / 2)
	local Lw = L -- largo del muro (para palos y tapa)
	L = L + ea + eb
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
		mp.DoubleSided = false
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
	movidos += palosDeMuro(c, t, n0, Lw)
	-- el muro se vuelve tapa de pasto sobre el talud (o caja invisible si TAPA = false)
	w:SetAttribute("_TranspOrig", w.Transparency)
	w:SetAttribute("_SizeOrig", w.Size)
	w:SetAttribute("_CFOrig", w.CFrame)
	w:SetAttribute("_MatOrig", w.Material.Name)
	w:SetAttribute("_ColorOrig", w.Color)
	w:SetAttribute("_Talud", talud)
	w:SetAttribute("_EstacaHecha", true)
	if TAPA then
		local arriba = alturaTierra(orilla0 - o * 2)
		if arriba < NIVEL_AGUA then
			arriba = NIVEL_AGUA + 4
		end
		local d0, d1 = -1.5, talud + 0.3 -- de un poco adentro del pasto hasta detrás del tejido
		local ancho = d1 - d0
		local grueso = 0.8
		local Lt = Lw + ea + eb
		local centroTapa = orilla0 + o * ((d0 + d1) / 2) + t * ((eb - ea) / 2)
			+ Vector3.new(0, arriba - NIVEL_AGUA - grueso / 2 + 0.05, 0)
		w.Size = alongX and Vector3.new(Lt, grueso, ancho) or Vector3.new(ancho, grueso, Lt)
		w.CFrame = CFrame.new(centroTapa)
		w.Material = Enum.Material.LeafyGrass
		w.Color = colorPasto
		w.Transparency = 0
		w.CastShadow = false
	else
		w.Transparency = 1
		w.CastShadow = false
	end
	hechos += 1
	sumaTalud += talud
	if hechos % 40 == 0 then
		task.wait()
	end
end
print(string.format("[Estacas] %s: %d orillas, %d mallas, %d palos al respaldo, %d orillas sin agua clara (usé los palos), talud medio %.2f studs",
	ACCION, hechos, mallas, movidos, dudas, hechos > 0 and sumaTalud / hechos or 0))
