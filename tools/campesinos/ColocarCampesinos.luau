-- Chinampa de los campesinos (Max, 12-dic): 48 sembríos que crecen solos
-- (24 maíz, 8 frijol, 8 calabaza, 8 chile), la casa del capataz y el lugar
-- donde aparecen los campesinos. Chinampa libre de la orilla suroeste
-- (#85 del mapa: x -678..-120, z 1688..1882).
--
-- Barra de comandos de Studio:  _G.CAMP("ensayo" | "aplicar" | "deshacer")
-- El informe sale en pantalla (StarterGui._InformeCamp) y en workspace:GetAttribute("_InformeCamp").
--
-- Pone:
--   Workspace.Campesinos
--     Sembrios        48 Parts 19x1x19 con etiqueta "Sembrio" y atributo Campesino = "Maiz"...
--     Casa_Capataz    copia de ServerStorage.Casas_Plantillas.CASA_N con la puerta hacia los sembríos
--     Capataz         pieza invisible frente a la puerta (etiqueta "Capataz"; el juego pone ahí al capataz)
--     Aparicion       pieza invisible con etiqueta "PeasantSpawn"
--     Ciudadania      pieza invisible con etiqueta "CitizenGate" (el juego pone ahí al señor que vende la ciudadanía)
--   Plantas y árboles que estorban -> ServerStorage._Respaldo_Flora_Campesinos (deshacer los regresa)

_G.CAMP = function(ACCION)
	local CS = game:GetService("CollectionService")
	local SS = game:GetService("ServerStorage")
	local SG = game:GetService("StarterGui")
	local T = workspace.Terrain
	local rep, problemas = {}, 0
	local function log(s)
		table.insert(rep, s)
	end
	local function problema(s)
		problemas += 1
		log("PROBLEMA: " .. s)
	end
	local function informe()
		local texto = table.concat(rep, "\n")
		workspace:SetAttribute("_InformeCamp", texto)
		local old = SG:FindFirstChild("_InformeCamp")
		if old then
			old:Destroy()
		end
		local g = Instance.new("ScreenGui")
		g.Name = "_InformeCamp"
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(0.7, 0.6)
		l.Position = UDim2.fromScale(0.02, 0.2)
		l.BackgroundColor3 = Color3.new(1, 1, 1)
		l.TextColor3 = Color3.new(0, 0, 0)
		l.TextSize = 16
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.Text = texto
		l.Parent = g
		g.Parent = SG
	end

	if ACCION == "deshacer" then
		local f = workspace:FindFirstChild("Campesinos")
		if f then
			f:Destroy()
		end
		local rf = SS:FindFirstChild("_Respaldo_Flora_Campesinos")
		local nf = 0
		if rf then
			for _, m in rf:GetChildren() do
				local ov = m:FindFirstChild("_PadreOriginal")
				if ov and ov.Value then
					m.Parent = ov.Value
					ov:Destroy()
					nf += 1
				end
			end
			if #rf:GetChildren() == 0 then
				rf:Destroy()
			end
		end
		log(`DESHECHO: Workspace.Campesinos quitado, {nf} plantas regresadas.`)
		informe()
		return
	end

	-- Plano ------------------------------------------------------------
	local PITCH, LADO = 21, 19
	local ZC = 1785
	local BLOQUES = { -- cultivo, columnas, filas
		{ "Maiz", 6, 4 },
		{ "Frijol", 4, 2 },
		{ "Calabaza", 4, 2 },
		{ "Chile", 4, 2 },
	}
	local plots = {}
	local x = -652
	for _, b in BLOQUES do
		local crop, cols, rows = b[1], b[2], b[3]
		for i = 0, cols - 1 do
			for j = 0, rows - 1 do
				table.insert(plots, {
					crop = crop,
					x = x + i * PITCH + PITCH / 2,
					z = ZC - rows * PITCH / 2 + j * PITCH + PITCH / 2,
				})
			end
		end
		x += cols * PITCH + 10
	end
	local CASA_X = x + 10 + 40 -- centro de la casa (la casa N mide ~79 x 87)
	local FRENTE = Vector3.new(-1, 0, 0) -- la puerta mira a los sembríos
	local APARICION = Vector3.new(CASA_X, 0, ZC + 68) -- al norte de la casa, entre la casa y la orilla

	-- Suelo: solo el Terrain.
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { T }
	rp.IgnoreWater = false
	local function suelo(px, pz)
		local r = workspace:Raycast(Vector3.new(px, 300, pz), Vector3.new(0, -400, 0), rp)
		return r and r.Position.Y, r and r.Material
	end

	if workspace:FindFirstChild("Campesinos") then
		problema("ya existe Workspace.Campesinos: deshacer primero")
	end
	local plantillas = SS:FindFirstChild("Casas_Plantillas")
	local plantilla = plantillas and plantillas:FindFirstChild("CASA_N")
	if not (plantilla and plantilla:IsA("Model")) then
		problema("falta ServerStorage.Casas_Plantillas.CASA_N")
	end

	-- Sembríos: altura = el punto más alto de 5.
	local agua = 0
	for _, p in plots do
		local ys, mojado = {}, false
		for _, o in { { 0, 0 }, { 8, 8 }, { -8, 8 }, { 8, -8 }, { -8, -8 } } do
			local y, mat = suelo(p.x + o[1], p.z + o[2])
			if y then
				table.insert(ys, y)
				if mat == Enum.Material.Water then
					mojado = true
				end
			end
		end
		if #ys < 5 or mojado then
			agua += 1
			problema(`sembrío en agua o sin suelo en ({p.x}, {p.z})`)
		else
			p.top = math.max(table.unpack(ys)) + 0.2
		end
	end

	-- Casa: altura del piso como en ClonarCasas (base de sus Colisiones).
	local casaCF, casaTam
	if plantilla then
		local col = plantilla:FindFirstChild("Colisiones")
		local base = math.huge
		for _, d in (col and col:GetDescendants() or {}) do
			if d:IsA("BasePart") then
				local cf, s = d.CFrame, d.Size
				local ext = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
				base = math.min(base, d.Position.Y - ext)
			end
		end
		if base == math.huge then
			problema("CASA_N no tiene Colisiones")
		else
			local alto = plantilla:GetPivot().Y - base
			local _, tam = plantilla:GetBoundingBox()
			casaTam = tam
			local lado = Vector3.new(-FRENTE.Z, 0, FRENTE.X)
			local mx, mz = tam.X / 2 - 4, tam.Z / 2 - 4
			local ys, mojado = {}, false
			for _, o in { { 0, 0 }, { mx, mz }, { -mx, mz }, { mx, -mz }, { -mx, -mz } } do
				local q = Vector3.new(CASA_X, 0, ZC) + lado * o[1] + FRENTE * o[2]
				local y, mat = suelo(q.X, q.Z)
				if y then
					table.insert(ys, y)
					if mat == Enum.Material.Water then
						mojado = true
					end
				end
			end
			if #ys < 5 or mojado then
				problema("la casa del capataz cae en agua o sin suelo")
			else
				local pos = Vector3.new(CASA_X, math.max(table.unpack(ys)) + alto, ZC)
				casaCF = CFrame.lookAt(pos, pos + FRENTE)
				log(`casa del capataz en ({math.round(CASA_X)}, {math.round(pos.Y)}, {ZC}); mide {math.round(tam.X)} x {math.round(tam.Z)}; el suelo varía {math.round((math.max(table.unpack(ys)) - math.min(table.unpack(ys))) * 10) / 10}`)
			end
		end
	end
	local apY = suelo(APARICION.X, APARICION.Z)
	if not apY then
		problema("sin suelo donde aparecen los campesinos")
	end

	-- Flora que estorba.
	local function esFlora(pz)
		local m = pz:FindFirstAncestorWhichIsA("Model")
		while m do
			if m:GetAttribute("Variante") or m:FindFirstChild("Colision_Tronco") or CS:HasTag(m, "FloraChinampas") or CS:HasTag(m, "FloraNueva") or CS:HasTag(m, "FloraPlantas") then
				return m
			end
			local up = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
			if not up then
				break
			end
			m = up
		end
		return nil
	end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { T }
	local flora, floraN, otros = {}, 0, {}
	local function revisa(cf, size)
		for _, q in workspace:GetPartBoundsInBox(cf, size, op) do
			local fm = esFlora(q)
			if fm then
				if not flora[fm] then
					flora[fm] = true
					floraN += 1
				end
			elseif (q.CanCollide or q.Transparency < 1) and math.max(q.Size.X, q.Size.Y, q.Size.Z) < 600 then
				otros[q:GetFullName()] = true
			end
		end
	end
	for _, p in plots do
		if p.top then
			revisa(CFrame.new(p.x, p.top + 6, p.z), Vector3.new(LADO, 12, LADO))
		end
	end
	if casaCF and casaTam then
		revisa(casaCF, Vector3.new(casaTam.X + 4, casaTam.Y, casaTam.Z + 4))
	end
	if apY then
		revisa(CFrame.new(APARICION.X, apY + 4, APARICION.Z), Vector3.new(10, 8, 10))
	end
	local nOtros = 0
	for name in otros do
		nOtros += 1
		if nOtros <= 10 then
			log("  estorba: " .. name)
		end
	end
	log(`sembríos: {#plots} ({agua} en agua); plantas/árboles que estorban (van a respaldo): {floraN}; otras piezas encimadas: {nOtros}`)

	if ACCION ~= "aplicar" then
		log(if problemas > 0 then "ENSAYO con problemas" else "ENSAYO: no cambié nada.")
		informe()
		return
	end
	if problemas > 0 then
		log("No sigo.")
		informe()
		return
	end

	local rf = SS:FindFirstChild("_Respaldo_Flora_Campesinos") or Instance.new("Folder")
	rf.Name = "_Respaldo_Flora_Campesinos"
	rf.Parent = SS
	for m in flora do
		local ov = Instance.new("ObjectValue")
		ov.Name = "_PadreOriginal"
		ov.Value = m.Parent
		ov.Parent = m
		m.Parent = rf
	end

	local raiz = Instance.new("Folder")
	raiz.Name = "Campesinos"
	local fs = Instance.new("Folder")
	fs.Name = "Sembrios"
	fs.Parent = raiz
	local cuenta = {}
	for _, p in plots do
		cuenta[p.crop] = (cuenta[p.crop] or 0) + 1
		local s = Instance.new("Part")
		s.Name = string.format("Sembrio_%s_%02d", p.crop, cuenta[p.crop])
		s.Anchored = true
		s.Size = Vector3.new(LADO, 1, LADO)
		s.CFrame = CFrame.new(p.x, p.top - 0.5, p.z)
		s.Material = Enum.Material.Ground
		s.Color = Color3.fromRGB(86, 62, 44)
		s.CastShadow = false
		s.TopSurface = Enum.SurfaceType.Smooth
		s.BottomSurface = Enum.SurfaceType.Smooth
		s:SetAttribute("Campesino", p.crop)
		s:SetAttribute("Numero", cuenta[p.crop])
		s:SetAttribute("Cultivo", "")
		s:SetAttribute("Estado", "vacio")
		CS:AddTag(s, "Sembrio")
		s.Parent = fs
	end

	-- Casa del capataz.
	local casa = plantilla:Clone()
	local delta = casaCF * plantilla:GetPivot():Inverse()
	casa:PivotTo(casaCF)
	casa.Name = "Casa_Capataz"
	for _, a in { "CasaId", "OwnerUserId", "PivotOriginal", "Letra", "CasaOriginal", "Casa", "NombreOriginal" } do
		casa:SetAttribute(a, nil)
	end
	casa:SetAttribute("Plantilla", plantilla.Name)
	CS:RemoveTag(casa, "House")
	local puerta = casa:FindFirstChild("Puerta_Principal")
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
		puerta:SetAttribute("CasaId", nil)
	end
	casa.Parent = raiz

	-- Capataz: frente a la puerta, mirando a los sembríos.
	local frentePos = casaCF.Position + FRENTE * (casaTam.Z / 2 + 4)
	local fy = suelo(frentePos.X, frentePos.Z) or (casaCF.Position.Y - 3)
	local cap = Instance.new("Part")
	cap.Name = "Capataz"
	cap.Anchored = true
	cap.CanCollide = false
	cap.CanTouch = false
	cap.Transparency = 1
	cap.Size = Vector3.new(2, 1, 2)
	cap.CFrame = CFrame.lookAt(Vector3.new(frentePos.X, fy + 0.5, frentePos.Z), Vector3.new(frentePos.X, fy + 0.5, frentePos.Z) + FRENTE)
	CS:AddTag(cap, "Capataz")
	cap.Parent = raiz

	local ap = Instance.new("Part")
	ap.Name = "Aparicion"
	ap.Anchored = true
	ap.CanCollide = false
	ap.CanTouch = false
	ap.CanQuery = false
	ap.Transparency = 1
	ap.Size = Vector3.new(6, 1, 6)
	ap.CFrame = CFrame.lookAt(Vector3.new(APARICION.X, apY + 0.5, APARICION.Z), Vector3.new(APARICION.X - 1, apY + 0.5, APARICION.Z))
	CS:AddTag(ap, "PeasantSpawn")
	ap.Parent = raiz

	-- Señor de la ciudadanía (Max, 12-dic): frente a donde aparecen, mirándolos.
	local ciuPos = Vector3.new(APARICION.X - 12, 0, APARICION.Z)
	local cy = suelo(ciuPos.X, ciuPos.Z) or apY
	local ciu = Instance.new("Part")
	ciu.Name = "Ciudadania"
	ciu.Anchored = true
	ciu.CanCollide = false
	ciu.CanTouch = false
	ciu.Transparency = 1
	ciu.Size = Vector3.new(2, 1, 2)
	ciu.CFrame = CFrame.lookAt(Vector3.new(ciuPos.X, cy + 0.5, ciuPos.Z), Vector3.new(ciuPos.X + 1, cy + 0.5, ciuPos.Z))
	CS:AddTag(ciu, "CitizenGate")
	ciu.Parent = raiz

	raiz.Parent = workspace
	log(`LISTO: {#plots} sembríos, casa del capataz, capataz y aparición en Workspace.Campesinos; {floraN} plantas a ServerStorage._Respaldo_Flora_Campesinos. Guarda tú el lugar cuando lo revises.`)
	informe()
end
