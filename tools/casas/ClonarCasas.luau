-- ClonarCasas: pasa CASA_A..N a ServerStorage.Casas_Plantillas y pone las 75
-- casas del plano v5 (reparto_75_v5.json, aprobado por Max 12-dic) en
-- Workspace.Casas, cada una con su puerta hacia sus sembríos, su embarcadero o
-- su calzada. Requiere haber corrido PlantillasCasas_Preparar.
--   * Altura: el Terrain más alto de 5 puntos de la huella.
--   * Árboles o plantas dentro de una huella se guardan en
--     ServerStorage._Respaldo_Flora_Casas (no se borran).
--   * Cada copia: nombre Casa_NN_L, atributos CasaId, Plantilla, Chinampa,
--     PuertaMira; sin dueño. Las posiciones guardadas de la puerta se ajustan.
-- Ensayo (por defecto): _G.CASAS_SOLO_LISTAR = true. Real: = false.
-- Deshacer: ClonarCasas_Deshacer.luau.

local DESTINOS = { -- id, letra, x, z, frente x, frente z, chinampa (0 = isla), hacia dónde mira la puerta
	{ 1, "E", 1029.0, -425.0, 0, 1, 37, "sembrios" },
	{ 2, "E", 233.0, 371.0, 1, 0, 53, "sembrios" },
	{ 3, "E", 1421.0, -425.0, 0, 1, 38, "sembrios" },
	{ 4, "F", 218.0, 690.0, 1, 0, 64, "sembrios" },
	{ 5, "F", 218.0, 836.0, 1, 0, 64, "sembrios" },
	{ 6, "F", 2150.0, 315.5, 1, 0, 54, "sembrios" },
	{ 7, "F", 2150.0, 468.5, 1, 0, 54, "sembrios" },
	{ 8, "G", 2150.0, 679.5, 1, 0, 59, "sembrios" },
	{ 9, "G", 2150.0, 832.5, 1, 0, 59, "sembrios" },
	{ 10, "G", 1436.0, 1547.0, 1, 0, 87, "sembrios" },
	{ 11, "G", 749.0, -440.0, 0, 1, 36, "sembrios" },
	{ 12, "G", 218.0, 91.0, 1, 0, 50, "sembrios" },
	{ 13, "H", 218.0, 1057.0, 1, 0, 69, "sembrios" },
	{ 14, "H", 1674.0, -399.0, 1, 0, 39, "sembrios" },
	{ 15, "H", 2150.0, 91.0, 1, 0, 45, "sembrios" },
	{ 16, "H", 2150.0, 1057.0, 1, 0, 65, "sembrios" },
	{ 17, "H", 1674.0, 1547.0, 1, 0, 88, "sembrios" },
	{ 18, "H", 456.0, -392.0, 1, 0, 35, "sembrios" },
	{ 19, "I", 218.0, -147.0, 1, 0, 44, "sembrios" },
	{ 20, "I", 273.0, 1254.0, 0, 1, 74, "sembrios" },
	{ 21, "I", 1912.0, -399.0, 1, 0, 40, "sembrios" },
	{ 22, "I", 2150.0, -154.0, 1, 0, 43, "sembrios" },
	{ 23, "I", -20.0, 305.0, 1, 0, 52, "sembrios" },
	{ 24, "I", -20.0, 437.0, 1, 0, 52, "sembrios" },
	{ 25, "J", 1348.0, -677.0, 0, 1, 29, "sembrios" },
	{ 26, "J", 1494.0, -677.0, 0, 1, 29, "sembrios" },
	{ 27, "J", -19.0, 690.0, 1, 0, 63, "sembrios" },
	{ 28, "J", -19.0, 836.0, 1, 0, 63, "sembrios" },
	{ 29, "J", 471.0, 1547.0, 1, 0, 86, "sembrios" },
	{ 30, "J", 2151.0, 1295.0, 1, 0, 75, "sembrios" },
	{ 31, "J", 1913.0, 1547.0, 1, 0, 89, "sembrios" },
	{ 32, "J", 2443.0, 289.0, 0, 1, 55, "sembrios" },
	{ 33, "K", 2395.5, 654.0, 0, 1, 60, "embarcadero" },
	{ 34, "K", 2395.5, 756.0, 0, -1, 60, "embarcadero" },
	{ 35, "K", 2395.5, 858.0, 0, -1, 60, "embarcadero" },
	{ 36, "K", 1432.0, 1727.5, 0, 1, 91, "sembrios" },
	{ 37, "K", 1522.0, 1727.5, 0, 1, 91, "sembrios" },
	{ 38, "K", 939.5, -802.0, 0, 1, 28, "embarcadero" },
	{ 39, "K", 939.5, -700.0, 0, 1, 28, "embarcadero" },
	{ 40, "K", 939.5, -598.0, 0, 1, 28, "embarcadero" },
	{ 41, "L", -22.5, 46.0, 1, 0, 49, "sembrios" },
	{ 42, "L", -22.5, 136.0, 1, 0, 49, "sembrios" },
	{ 43, "L", -22.5, 1012.0, 1, 0, 68, "sembrios" },
	{ 44, "L", -22.5, 1102.0, 1, 0, 68, "sembrios" },
	{ 45, "L", 2399.5, 46.0, 1, 0, 46, "sembrios" },
	{ 46, "L", 2399.5, 136.0, 1, 0, 46, "sembrios" },
	{ 47, "L", 1670.0, 1727.5, 0, 1, 92, "sembrios" },
	{ 48, "L", 1760.0, 1727.5, 0, 1, 92, "sembrios" },
	{ 49, "L", 2395.5, 1057.0, 0, -1, 70, "embarcadero" },
	{ 50, "M", 701.5, -802.0, 0, 1, 27, "embarcadero" },
	{ 51, "M", 701.5, -700.0, 0, 1, 27, "embarcadero" },
	{ 52, "M", 701.5, -598.0, 0, -1, 27, "embarcadero" },
	{ 53, "M", 214.0, -442.5, 0, 1, 34, "sembrios" },
	{ 54, "M", 304.0, -442.5, 0, 1, 34, "sembrios" },
	{ 55, "M", 1667.5, -802.0, 0, 1, 30, "embarcadero" },
	{ 56, "M", 1667.5, -700.0, 0, -1, 30, "embarcadero" },
	{ 57, "M", 1667.5, -598.0, 0, 1, 30, "embarcadero" },
	{ 58, "M", 229.5, 1502.0, 1, 0, 80, "sembrios" },
	{ 59, "M", 229.5, 1592.0, 1, 0, 80, "sembrios" },
	{ 60, "N", 2147.5, -444.0, 1, 0, 41, "sembrios" },
	{ 61, "N", 2147.5, -354.0, 1, 0, 41, "sembrios" },
	{ 62, "N", 2143.5, 1491.5, 0, 1, 81, "embarcadero" },
	{ 63, "N", 2143.5, 1588.5, 0, -1, 81, "embarcadero" },
	{ 64, "N", -26.5, 1253.5, 0, 1, 73, "embarcadero" },
	{ 65, "N", -26.5, 1350.5, 0, -1, 73, "embarcadero" },
	{ 66, "N", 1908.0, 1727.5, 0, 1, 93, "sembrios" },
	{ 67, "N", 1998.0, 1727.5, 0, 1, 93, "sembrios" },
	{ 68, "N", 2399.5, 1250.0, 1, 0, 76, "sembrios" },
	{ 69, "N", 2399.5, 1340.0, 1, 0, 76, "sembrios" },
	{ 70, "N", 455.5, -810.5, -1, 0, 26, "embarcadero" },
	{ 71, "N", 552.5, -810.5, 1, 0, 26, "embarcadero" },
	{ 72, "A", 1381.0, 1238.5, -1, 0, 0, "calzada" },
	{ 73, "B", 1056.5, -142.5, 1, 0, 0, "calzada" },
	{ 74, "C", 538.5, 396.0, 0, 1, 0, "calzada" },
	{ 75, "D", 538.5, 724.0, 0, -1, 0, "calzada" },
}

-- 1) Revisar --------------------------------------------------------------
local ensayo = _G.CASAS_SOLO_LISTAR ~= false
local SS = game:GetService("ServerStorage")
local casas = workspace:FindFirstChild("Casas")
assert(casas, "No encontré Workspace.Casas")
local LETRAS = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N" }

local lineas, problemas = {}, 0
local function log(t)
	table.insert(lineas, t)
	print(t)
end
local function problema(t)
	problemas += 1
	log("PROBLEMA: " .. t)
end

local plantillasSS = SS:FindFirstChild("Casas_Plantillas")
local yaHay = 0
for _, c in casas:GetChildren() do
	if c:GetAttribute("CasaId") then
		yaHay += 1
	end
end
if yaHay > 0 then
	problema(`ya hay {yaHay} copias en Workspace.Casas: corre primero ClonarCasas_Deshacer`)
end

local plantilla = {}
for _, L in LETRAS do
	local p = casas:FindFirstChild("CASA_" .. L) or (plantillasSS and plantillasSS:FindFirstChild("CASA_" .. L))
	if not (p and p:IsA("Model")) then
		problema("falta CASA_" .. L)
	elseif typeof(p:GetAttribute("PivotOriginal")) ~= "CFrame" then
		problema("CASA_" .. L .. " no está preparada (corre antes PlantillasCasas_Preparar)")
	else
		local col = p:FindFirstChild("Colisiones")
		local base = math.huge
		for _, d in (col and col:GetDescendants() or {}) do
			if d:IsA("BasePart") then
				local cf, s = d.CFrame, d.Size
				local ext = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
				base = math.min(base, d.Position.Y - ext)
			end
		end
		if base == math.huge then
			problema("CASA_" .. L .. " no tiene piezas en Colisiones")
		else
			local piv = p:GetPivot()
			plantilla[L] = { modelo = p, alto = piv.Y - base }
		end
	end
end

-- Suelo: solo el Terrain. Se toma el punto más alto de 5 (centro y 4 esquinas).
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { workspace.Terrain }
local function suelo(x, z)
	local r = workspace:Raycast(Vector3.new(x, 500, z), Vector3.new(0, -700, 0), rp)
	return r and r.Position.Y, r and r.Material
end

local plan = {}
for _, d in DESTINOS do
	local id, L, x, z, fx, fz, chin, mira = table.unpack(d)
	local t = plantilla[L]
	if not t then
		continue
	end
	local frente = Vector3.new(fx, 0, fz)
	local _, tam = t.modelo:GetBoundingBox() -- en ejes del pivote (frente = -Z local)
	local lado = Vector3.new(-fz, 0, fx)
	local mx, mz = tam.X / 2 - 4, tam.Z / 2 - 4
	local alturas, agua = {}, false
	for _, o in { { 0, 0 }, { mx, mz }, { -mx, mz }, { mx, -mz }, { -mx, -mz } } do
		local p = Vector3.new(x, 0, z) + lado * o[1] + frente * o[2]
		local y, mat = suelo(p.X, p.Z)
		if not y then
			problema(`casa {id}: no encontré suelo en ({math.round(p.X)}, {math.round(p.Z)})`)
		else
			table.insert(alturas, y)
			if mat == Enum.Material.Water then
				agua = true
			end
		end
	end
	if #alturas == 5 then
		local alto, bajo = math.max(table.unpack(alturas)), math.min(table.unpack(alturas))
		if agua then
			problema(`casa {id} ({L}): parte de la casa cae en agua`)
		end
		if alto - bajo > 3 then
			log(`AVISO casa {id} ({L}): el suelo varía {math.round((alto - bajo) * 10) / 10} studs`)
		end
		local pos = Vector3.new(x, alto + t.alto, z)
		table.insert(plan, { id = id, L = L, cf = CFrame.lookAt(pos, pos + frente), chin = chin, mira = mira, tam = tam })
	end
end

-- Flora que quedaría dentro de una casa (árboles de la plaza, plantas, árboles de chinampa).
local det = workspace:FindFirstChild("TenochtitlanDetalles")
local raices = {}
for _, n in { "ArbolesPlaza", "Flora_Plantas", "Arboles" } do
	local f = det and det:FindFirstChild(n)
	if f then
		table.insert(raices, f)
	end
end
local function unidades(raiz)
	local u = {}
	for _, m in raiz:GetDescendants() do
		if m:IsA("Model") and (m:FindFirstChild("Colision_Tronco") or m.Parent == raiz and not m:FindFirstChildWhichIsA("Model")) then
			table.insert(u, m)
		end
	end
	return u
end
local estorbos = {}
for _, raiz in raices do
	for _, m in unidades(raiz) do
		local tronco = m:FindFirstChild("Colision_Tronco")
		local p = if tronco and tronco:IsA("BasePart") then tronco.Position else m:GetPivot().Position
		for _, c in plan do
			local q = c.cf:PointToObjectSpace(p)
			if math.abs(q.X) <= c.tam.X / 2 + 4 and math.abs(q.Z) <= c.tam.Z / 2 + 4 then
				table.insert(estorbos, { m = m, casa = c.id })
				break
			end
		end
	end
end

log(`{#plan} casas por poner, {#estorbos} árboles/plantas estorban (se guardan en ServerStorage._Respaldo_Flora_Casas)`)
for _, e in estorbos do
	log(`  estorba en casa {e.casa}: {e.m:GetFullName()}`)
end
if #plan ~= #DESTINOS then
	problema(`solo {#plan} de {#DESTINOS} destinos tienen lugar`)
end

-- 2) Aplicar --------------------------------------------------------------
if problemas > 0 then
	log(`No cambié nada: {problemas} problema(s).`)
elseif ensayo then
	local cuenta = {}
	for _, c in plan do
		cuenta[c.L] = (cuenta[c.L] or 0) + 1
	end
	local t = {}
	for _, L in LETRAS do
		table.insert(t, `{L} {cuenta[L] or 0}`)
	end
	log("Por letra: " .. table.concat(t, ", "))
	log("ENSAYO: no cambié nada. Para aplicar: _G.CASAS_SOLO_LISTAR = false y vuelve a correrlo.")
else
	-- Flora fuera (con ObjectValue al padre original para regresarla).
	local resp = SS:FindFirstChild("_Respaldo_Flora_Casas") or Instance.new("Folder")
	resp.Name = "_Respaldo_Flora_Casas"
	resp.Parent = SS
	for _, e in estorbos do
		local ref = Instance.new("ObjectValue")
		ref.Name = "_PadreOriginal"
		ref.Value = e.m.Parent
		ref.Parent = e.m
		e.m.Parent = resp
	end
	-- Plantillas a ServerStorage.
	if not plantillasSS then
		plantillasSS = Instance.new("Folder")
		plantillasSS.Name = "Casas_Plantillas"
		plantillasSS.Parent = SS
	end
	for _, L in LETRAS do
		plantilla[L].modelo.Parent = plantillasSS
	end
	-- Copias.
	for _, c in plan do
		local t = plantilla[c.L].modelo
		local copia = t:Clone()
		local delta = c.cf * t:GetPivot():Inverse()
		copia:PivotTo(c.cf)
		copia.Name = string.format("Casa_%02d_%s", c.id, c.L)
		copia:SetAttribute("CasaId", c.id)
		copia:SetAttribute("Plantilla", t.Name)
		copia:SetAttribute("Chinampa", c.chin)
		copia:SetAttribute("PuertaMira", c.mira)
		copia:SetAttribute("PivotOriginal", nil)
		copia:SetAttribute("OwnerUserId", nil)
		local puerta = copia:FindFirstChild("Puerta_Principal")
		if puerta then
			for _, hoja in puerta:GetChildren() do
				for _, a in { "PivotAbierta", "PivotCerrada" } do
					local v = hoja:GetAttribute(a)
					if typeof(v) == "CFrame" then
						hoja:SetAttribute(a, delta * v)
					end
				end
			end
			local int = puerta:GetAttribute("Interior")
			if typeof(int) == "Vector3" then
				puerta:SetAttribute("Interior", delta:VectorToWorldSpace(int))
			end
			puerta:SetAttribute("CasaId", c.id)
		end
		copia.Parent = casas
	end
	log(`LISTO: {#plan} casas puestas en Workspace.Casas, plantillas en ServerStorage.Casas_Plantillas, {#estorbos} árboles/plantas a ServerStorage._Respaldo_Flora_Casas. Guarda tú el lugar cuando lo revises.`)
end
workspace:SetAttribute("_InformeClonar", table.concat(lineas, " | "))
