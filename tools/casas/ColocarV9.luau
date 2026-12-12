--!nocheck
-- ColocarV9: pone el plano v9 de las chinampas (aprobado por Max 12-dic 2:17 AM).
--   * Quita las 75 casas del v5 (se guardan en ServerStorage._Respaldo_Casas_v5).
--   * 80 casas: 71 en chinampas + 4 palacios de calzada (mismos lugares del v5
--     con el reparto v6/v9), 4 palacios del recinto en su lugar original y la
--     casa E subida junto a la barda del Palacio Norte.
--   * Caminos de las chinampas: tierra de Terrain (LeafyGrass -> Ground).
--   * Árboles junto a caminos y vegetación en los huecos (de ServerStorage.Flora_Plantillas).
--   * 5 jardines privados (4 palacios de calzada + casa E): barda, puerta del
--     dueño (copia de la puerta de su casa, hija de la casa), pasto, estanque
--     con agua de Terrain, caminos de losa, árboles y plantas.
-- Se carga con DATOS (DatosV9.luau) y ACCION = "ensayo" | "aplicar" | "continuar" | "deshacer".
-- Todo lo nuevo va en Workspace.Chinampas_v9 o lleva el atributo V9.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local T = workspace.Terrain
local LETRAS = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N" }
local TAG_V = "FloraChinampas"
local rnd = Random.new(20261212)

local rep, problemas = {}, 0
local function log(s)
	table.insert(rep, s)
	print("[V9] " .. s)
end
local function problema(s)
	problemas += 1
	log("PROBLEMA: " .. s)
end
local function reporte()
	workspace:SetAttribute("_InformeV9", table.concat(rep, "\n"))
end

local casas = workspace:FindFirstChild("Casas")
local plantillasSS = SS:FindFirstChild("Casas_Plantillas")

local soloT = RaycastParams.new()
soloT.FilterType = Enum.RaycastFilterType.Include
soloT.FilterDescendantsInstances = { T }
soloT.IgnoreWater = false
local function suelo(x, z, desde)
	local r = workspace:Raycast(Vector3.new(x, desde or 200, z), Vector3.new(0, -260, 0), soloT)
	return r and r.Position.Y, r and r.Material
end

local function carpeta(padre, nombre)
	local f = padre:FindFirstChild(nombre)
	if not f then
		f = Instance.new("Folder")
		f.Name = nombre
		f.Parent = padre
	end
	return f
end

local function alineado(a, b)
	local a4, b4 = math.round(a / 4) * 4, math.round(b / 4) * 4
	if b4 <= a4 then
		b4 = a4 + 4
	end
	return a4, b4
end
local function region(x0, z0, x1, z1, y0, y1)
	local ax, bx = alineado(x0, x1)
	local az, bz = alineado(z0, z1)
	return Region3.new(Vector3.new(ax, y0, az), Vector3.new(bx, y1, bz)):ExpandToGrid(4)
end

-- Flora ---------------------------------------------------------------------
local DATF = {
	Ahuejote = { r = 1.1, e = { 0.8, 1.1 } }, Ahuehuete = { r = 3.2, e = { 0.6, 0.75 } },
	Capulin = { r = 0.8, e = { 0.95, 1.3 } }, Cacaloxochitl = { r = 0.7, e = { 1.0, 1.4 } },
	Yoloxochitl = { r = 1.0, e = { 0.85, 1.15 } }, Maguey = { e = { 0.8, 1.15 } },
	Nopal = { e = { 0.8, 1.15 } }, Tule = { e = { 0.85, 1.2 } },
}
local PL, VAR
local function cargarPlantillas()
	PL = SS:FindFirstChild("Flora_Plantillas")
	if not PL then
		problema("falta ServerStorage.Flora_Plantillas")
		return
	end
	VAR = {}
	for _, p in PL:GetChildren() do
		local esp = p.Name:match("^(%a+)_%d+$")
		if esp and p:IsA("MeshPart") then
			VAR[esp] = VAR[esp] or {}
			table.insert(VAR[esp], p)
		end
	end
	for esp in DATF do
		if not VAR[esp] then
			problema("no hay plantillas de " .. esp)
		end
	end
end
-- Centro de cada variante respecto a la base del tronco: se mide de un árbol ya puesto
-- (FloraNueva/FloraPlantas guardan Variante); si no hay, se usa la mitad de la altura.
local CENTRO = {}
local function medirCentros()
	for _, tag in { "FloraNueva", "FloraPlantas" } do
		for _, m in CS:GetTagged(tag) do
			local v = m:GetAttribute("Variante")
			if v and not CENTRO[v] and m:IsA("Model") and m.PrimaryPart then
				local p = m.PrimaryPart
				local plant = PL and PL:FindFirstChild(v)
				local t = m:FindFirstChild("Colision_Tronco")
				local s = plant and p.Size.Y / plant.Size.Y or 1
				if not t then
					continue
				end
				local base = t.Position - Vector3.new(0, t.Size.Y / 2 - 0.5, 0)
				-- local en ejes del árbol (giro aleatorio en Y) / escala
				local giro = CFrame.new(base) * (p.CFrame - p.CFrame.Position).Rotation
				CENTRO[v] = giro:PointToObjectSpace(p.Position) / s
			end
		end
	end
end
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Exclude
op.FilterDescendantsInstances = { T }
local function hayEstorbo(pos, tam)
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, tam.Y / 2 + 0.6, 0)), tam, op) do
		if (p.CanCollide or p.Transparency < 1) and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 600 then
			return p
		end
	end
	return nil
end
local function poner(esp, base, padre)
	local lista = VAR[esp]
	local plant = lista[rnd:NextInteger(1, #lista)]
	local d = DATF[esp]
	local s = rnd:NextNumber(d.e[1], d.e[2])
	local m = Instance.new("Model")
	m.Name = esp
	local p = plant:Clone()
	p.Size = plant.Size * s
	local c = CENTRO[plant.Name] or Vector3.new(0, plant.Size.Y / 2, 0)
	local giro = CFrame.new(base) * CFrame.Angles(0, rnd:NextNumber(0, math.pi * 2), 0)
	p.CFrame = giro * CFrame.new(c * s)
	p.Anchored = true
	p.Parent = m
	if d.r then
		local t = Instance.new("Part")
		t.Name = "Colision_Tronco"
		t.Anchored = true
		t.Transparency = 1
		t.CastShadow = false
		t.CanTouch = false
		local h = math.min(14, plant.Size.Y * 0.45) * s
		t.Size = Vector3.new(d.r * 2 * s, h, d.r * 2 * s)
		t.CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 0.5, 0))
		t.Parent = m
	end
	m.PrimaryPart = p
	m:SetAttribute("Variante", plant.Name)
	CS:AddTag(m, TAG_V)
	m.Parent = padre
	return m
end
local CAJA = { Maguey = Vector3.new(8, 4, 8), Nopal = Vector3.new(5, 6, 5), Tule = Vector3.new(4, 5, 4) }
local function plantarLista(lista, padre, cuenta, conAgua)
	local n, salt = 0, 0
	for _, a in lista do
		local x, z, esp = a[1], a[2], a[3]
		local y, mat = suelo(x, z)
		if not y or (mat == Enum.Material.Water and not conAgua) then
			salt += 1
			continue
		end
		local base = Vector3.new(x, y - (esp == "Tule" and 1.2 or 0.3), z)
		local caja = CAJA[esp] or Vector3.new(4, 8, 4)
		if hayEstorbo(base, caja) then
			salt += 1
			continue
		end
		if cuenta then
			poner(esp, base, padre)
		end
		n += 1
	end
	return n, salt
end

-- Casas -----------------------------------------------------------------------
local plantilla = {}
local function revisarPlantillas()
	if not plantillasSS then
		problema("falta ServerStorage.Casas_Plantillas")
		return
	end
	for _, L in LETRAS do
		local p = plantillasSS:FindFirstChild("CASA_" .. L)
		if not (p and p:IsA("Model")) then
			problema("falta la plantilla CASA_" .. L)
			continue
		end
		local col = p:FindFirstChild("Colisiones")
		local base = math.huge
		for _, d in (col and col:GetDescendants() or {}) do
			if d:IsA("BasePart") then
				local cf, s = d.CFrame, d.Size
				local ext = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
				base = math.min(base, d.Position.Y - ext)
			end
		end
		plantilla[L] = { modelo = p, alto = p:GetPivot().Y - base }
	end
end

local function planCasas()
	local plan = {}
	for _, d in DATOS.DESTINOS do
		local id, L, x, z, fx, fz, chin, mira = table.unpack(d)
		local t = plantilla[L]
		if not t then
			continue
		end
		local frente = Vector3.new(fx, 0, fz)
		local _, tam = t.modelo:GetBoundingBox()
		local lado = Vector3.new(-fz, 0, fx)
		local mx, mz = tam.X / 2 - 4, tam.Z / 2 - 4
		local alturas, agua = {}, false
		for _, o in { { 0, 0 }, { mx, mz }, { -mx, mz }, { mx, -mz }, { -mx, -mz } } do
			local p = Vector3.new(x, 0, z) + lado * o[1] + frente * o[2]
			local y, mat = suelo(p.X, p.Z)
			if y then
				table.insert(alturas, y)
				agua = agua or mat == Enum.Material.Water
			end
		end
		if #alturas < 5 then
			problema(`casa {id}: no encontré suelo`)
			continue
		end
		if agua then
			problema(`casa {id} ({L}): parte cae en agua`)
		end
		local pos = Vector3.new(x, math.max(table.unpack(alturas)) + t.alto, z)
		table.insert(plan, { id = id, L = L, cf = CFrame.lookAt(pos, pos + frente), chin = chin, mira = mira, tam = tam })
	end
	for _, r in DATOS.RECINTO do
		local id, L, dz = r[1], r[2], r[3]
		local t = plantilla[L]
		if t then
			local cf, tam = t.modelo:GetBoundingBox()
			table.insert(plan, {
				id = id, L = L, cf = CFrame.new(0, 0, dz) * t.modelo:GetPivot(), chin = 0,
				mira = dz == 0 and "recinto (lugar original)" or "recinto (subida)", tam = tam, recinto = true, movida = dz ~= 0,
			})
		end
	end
	return plan
end

local function huella(c)
	-- caja de la casa en el mundo (para estorbos): centro y medidas en ejes de la casa
	local t = plantilla[c.L]
	local bbcf, bbs = t.modelo:GetBoundingBox()
	local rel = t.modelo:GetPivot():ToObjectSpace(bbcf)
	return c.cf * rel, bbs
end

local function unidadesFlora()
	local det = workspace:FindFirstChild("TenochtitlanDetalles")
	local u = {}
	for _, n in { "ArbolesPlaza", "Flora_Plantas", "Arboles" } do
		local raiz = det and det:FindFirstChild(n)
		if raiz then
			for _, m in raiz:GetDescendants() do
				if m:IsA("Model") and (m:FindFirstChild("Colision_Tronco") or m.Parent == raiz and not m:FindFirstChildWhichIsA("Model")) then
					table.insert(u, m)
				end
			end
		end
	end
	return u
end
local function posFlora(m)
	local t = m:FindFirstChild("Colision_Tronco")
	return if t and t:IsA("BasePart") then t.Position else m:GetPivot().Position
end

-- Jardines ----------------------------------------------------------------------
local ALTO_BARDA, ALTO_COLISION, GRUESO = 10, 21, 2
local COLOR_BARDA = Color3.fromRGB(214, 204, 184)
local COLOR_FRISO = Color3.fromRGB(150, 45, 35)
local function parte(nombre, cf, tam, padre, props)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = tam
	p.CFrame = cf
	p.Material = Enum.Material.Limestone
	p.Color = COLOR_BARDA
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = padre
	return p
end

-- Puerta del jardín: copia de la puerta de la casa, movida y girada.
local function copiaPuerta(casa, gx, gz, nx, nz, y0)
	local orig = casa:FindFirstChild("Puerta_Principal")
	if not orig then
		return nil
	end
	local vano = orig:FindFirstChild("Vano")
	local interior = orig:GetAttribute("Interior")
	if not (vano and typeof(interior) == "Vector3") then
		return nil
	end
	local fondoVano = vano.Position.Y - vano.Size.Y / 2
	local dir = Vector3.new(interior.X, 0, interior.Z).Unit
	local desde = CFrame.lookAt(Vector3.new(vano.Position.X, fondoVano, vano.Position.Z), Vector3.new(vano.Position.X, fondoVano, vano.Position.Z) + dir)
	local hacia = CFrame.lookAt(Vector3.new(gx, y0, gz), Vector3.new(gx + nx, y0, gz + nz))
	local delta = hacia * desde:Inverse()
	local p = orig:Clone()
	p.Name = "Puerta_Jardin"
	p:PivotTo(delta * orig:GetPivot())
	for _, h in { "Hoja_I", "Hoja_D" } do
		local hoja = p:FindFirstChild(h)
		if hoja then
			for _, a in { "PivotAbierta", "PivotCerrada" } do
				local v = hoja:GetAttribute(a)
				if typeof(v) == "CFrame" then
					hoja:SetAttribute(a, delta * v)
				end
			end
		end
	end
	p:SetAttribute("Interior", delta:VectorToWorldSpace(interior))
	p:SetAttribute("Abierta", false)
	p:SetAttribute("V9", true)
	-- ancho y alto del vano en ejes de la puerta nueva
	local vn = p:FindFirstChild("Vano")
	local local_ = hacia:VectorToObjectSpace(vn.CFrame:VectorToWorldSpace(vn.Size))
	return p, math.abs(local_.X), vn.Size.Y
end

local function hacerJardin(j, casa, raiz, aplicar)
	local f = aplicar and carpeta(raiz, "Jardin_" .. j.palacio) or nil
	-- suelo del jardín: el más alto de 5 puntos del rectángulo principal
	local r1 = j.rects[1]
	local ys = {}
	for _, q in { { 0.5, 0.5 }, { 0.1, 0.1 }, { 0.9, 0.1 }, { 0.1, 0.9 }, { 0.9, 0.9 } } do
		local y, mat = suelo(r1[1] + (r1[2] - r1[1]) * q[1], r1[3] + (r1[4] - r1[3]) * q[2])
		if y then
			table.insert(ys, y)
		end
		if mat == Enum.Material.Water then
			problema(`jardín {j.palacio}: hay agua adentro`)
		end
	end
	if #ys == 0 then
		problema(`jardín {j.palacio}: sin suelo`)
		return
	end
	local y0 = math.max(table.unpack(ys))
	local _, matC = suelo((r1[1] + r1[2]) / 2, (r1[3] + r1[4]) / 2)
	log(`jardín {j.palacio}: suelo Y {math.round(y0 * 10) / 10} ({matC and matC.Name}), variación {math.round((y0 - math.min(table.unpack(ys))) * 10) / 10}`)
	if not aplicar then
		return
	end
	f:SetAttribute("SueloY", y0)
	-- Terrain: respaldo, pasto, losas, estanque
	local resp = carpeta(SS, "_Respaldo_Jardines_V9")
	local xs0, xs1, zs0, zs1 = math.huge, -math.huge, math.huge, -math.huge
	for _, r in j.rects do
		xs0, xs1, zs0, zs1 = math.min(xs0, r[1]), math.max(xs1, r[2]), math.min(zs0, r[3]), math.max(zs1, r[4])
	end
	local reg = region(xs0 - 8, zs0 - 8, xs1 + 8, zs1 + 8, y0 - 16, y0 + 12)
	-- CopyRegion pide Region3int16 en vóxeles (4 studs)
	local mn = reg.CFrame.Position - reg.Size / 2
	local mx = mn + reg.Size
	local tr = T:CopyRegion(Region3int16.new(
		Vector3int16.new(math.round(mn.X / 4), math.round(mn.Y / 4), math.round(mn.Z / 4)),
		Vector3int16.new(math.round(mx.X / 4) - 1, math.round(mx.Y / 4) - 1, math.round(mx.Z / 4) - 1)
	))
	tr.Name = "Jardin_" .. j.palacio
	tr:SetAttribute("Esquina", mn)
	tr.Parent = resp
	for _, r in j.rects do
		local rg = region(r[1] + 2, r[3] + 2, r[2] - 2, r[4] - 2, y0 - 6, y0 + 4)
		for _, m in { Enum.Material.Pavement, Enum.Material.Basalt, Enum.Material.Ground, Enum.Material.Sand, Enum.Material.LeafyGrass, Enum.Material.Limestone, Enum.Material.Cobblestone, Enum.Material.Slate, Enum.Material.Concrete, Enum.Material.Mud } do
			T:ReplaceMaterial(rg, 4, m, Enum.Material.Grass)
		end
	end
	for _, c in j.caminos do
		T:ReplaceMaterial(region(c[1], c[3], c[2], c[4], y0 - 6, y0 + 4), 4, Enum.Material.Grass, Enum.Material.Pavement)
	end
	local e = j.estanque
	local ex, ez = (e[1] + e[2]) / 2, (e[3] + e[4]) / 2
	local ew, ed = e[2] - e[1], e[4] - e[3]
	T:FillBlock(CFrame.new(ex, y0 - 1.5, ez), Vector3.new(ew + 4, 9, ed + 4), Enum.Material.Air)
	T:FillBlock(CFrame.new(ex, y0 - 7, ez), Vector3.new(ew + 4, 3, ed + 4), Enum.Material.Limestone)
	T:FillBlock(CFrame.new(ex, y0 - 3.3, ez), Vector3.new(ew, 4.4, ed), Enum.Material.Water)
	-- orilla de piedra (Parts) alrededor del agua
	local pf = carpeta(f, "Estanque")
	local alto = 6.2 -- de y0-5 a y0+1.2
	local cy = y0 - 5 + alto / 2
	parte("Orilla_N", CFrame.new(ex, cy, e[3] - 1), Vector3.new(ew + 4, alto, 2), pf)
	parte("Orilla_S", CFrame.new(ex, cy, e[4] + 1), Vector3.new(ew + 4, alto, 2), pf)
	parte("Orilla_O", CFrame.new(e[1] - 1, cy, ez), Vector3.new(2, alto, ed), pf)
	parte("Orilla_E", CFrame.new(e[2] + 1, cy, ez), Vector3.new(2, alto, ed), pf)
	-- puerta
	local p = j.puerta
	local puerta, anchoP, altoP = copiaPuerta(casa, p[1], p[2], p[3], p[4], y0)
	if puerta then
		puerta.Parent = casa -- hija de la casa: la abre su dueño
	else
		problema(`jardín {j.palacio}: la casa no tiene Puerta_Principal con Vano e Interior`)
		anchoP, altoP = 8, 9
	end
	local hueco = anchoP + 1
	-- barda
	local bf = carpeta(f, "Barda")
	for i, s in j.barda do
		local x0, z0, x1, z1 = s[1], s[2], s[3], s[4]
		local tramos = { { x0, z0, x1, z1 } }
		local horiz = z0 == z1
		if (horiz and math.abs(z0 - p[2]) < 0.5 and p[1] > math.min(x0, x1) and p[1] < math.max(x0, x1))
			or (not horiz and math.abs(x0 - p[1]) < 0.5 and p[2] > math.min(z0, z1) and p[2] < math.max(z0, z1)) then
			if horiz then
				tramos = { { x0, z0, p[1] - hueco / 2, z1 }, { p[1] + hueco / 2, z0, x1, z1 } }
			else
				tramos = { { x0, z0, x1, p[2] - hueco / 2 }, { x0, p[2] + hueco / 2, x1, z1 } }
			end
			-- marco de la puerta: 2 pilares, dintel y colisión arriba
			local n = Vector3.new(p[3], 0, p[4])
			local lat = Vector3.new(-p[4], 0, p[3])
			local c0 = Vector3.new(p[1], y0, p[2])
			local altoM = math.max(ALTO_BARDA + 1.5, altoP + 2)
			for _, sg in { -1, 1 } do
				local q = c0 + lat * sg * (hueco / 2 + 1.25)
				parte("Pilar", CFrame.lookAt(q + Vector3.new(0, altoM / 2 - 1, 0), q + Vector3.new(0, altoM / 2 - 1, 0) + n), Vector3.new(2.5, altoM + 2, 3), bf)
			end
			local dq = c0 + Vector3.new(0, altoP + (altoM - altoP) / 2, 0)
			parte("Dintel", CFrame.lookAt(dq, dq + n), Vector3.new(hueco + 5, altoM - altoP, 3), bf)
			parte("Friso_Dintel", CFrame.lookAt(dq + Vector3.new(0, (altoM - altoP) / 2 + 0.35, 0), dq + n), Vector3.new(hueco + 5.4, 0.7, 3.4), bf, { Color = COLOR_FRISO, Material = Enum.Material.SmoothPlastic })
			local altoC = math.max(ALTO_COLISION, altoM + 4)
			local cq = c0 + Vector3.new(0, (altoM + altoC) / 2, 0)
			parte("Colision_Puerta", CFrame.lookAt(cq, cq + n), Vector3.new(hueco, altoC - altoM, 2), bf, { Transparency = 1, CastShadow = false, CanTouch = false })
		end
		for k, t in tramos do
			local a = Vector3.new(t[1], 0, t[2])
			local b = Vector3.new(t[3], 0, t[4])
			local largo = (b - a).Magnitude
			if largo < 0.5 then
				continue
			end
			local mid = (a + b) / 2
			local dir = (b - a).Unit
			local cf = CFrame.lookAt(Vector3.new(mid.X, y0 + ALTO_BARDA / 2 - 2, mid.Z), Vector3.new(mid.X, y0 + ALTO_BARDA / 2 - 2, mid.Z) + dir)
			parte(`Muro_{i}_{k}`, cf, Vector3.new(GRUESO, ALTO_BARDA + 4, largo + GRUESO), bf)
			parte(`Friso_{i}_{k}`, cf * CFrame.new(0, ALTO_BARDA / 2 + 2.35, 0), Vector3.new(GRUESO + 0.4, 0.7, largo + GRUESO + 0.4), bf, { Color = COLOR_FRISO, Material = Enum.Material.SmoothPlastic })
			parte(`Colision_{i}_{k}`, cf * CFrame.new(0, ALTO_BARDA / 2 + 2 + (ALTO_COLISION - ALTO_BARDA) / 2, 0), Vector3.new(GRUESO, ALTO_COLISION - ALTO_BARDA, largo + GRUESO), bf, { Transparency = 1, CastShadow = false, CanTouch = false })
		end
	end
	-- árboles y plantas (los que ya estaban adentro se quedan)
	local vf = carpeta(f, "Vegetacion")
	local na = plantarLista(j.arboles, vf, true)
	local np = plantarLista(j.plantas, vf, true, true)
	log(`jardín {j.palacio}: puerta {puerta and "ok" or "NO"} (vano {math.round(anchoP * 10) / 10} x {math.round(altoP * 10) / 10}), {na} árboles, {np} plantas`)
end

-- ACCIONES --------------------------------------------------------------------
local function ensayoOAplicar(aplicar)
	assert(casas, "No encontré Workspace.Casas")
	if workspace:FindFirstChild("Chinampas_v9") then
		problema("ya existe Workspace.Chinampas_v9: corre primero ACCION=\"deshacer\"")
	end
	revisarPlantillas()
	cargarPlantillas()
	if problemas > 0 then
		return
	end
	medirCentros()
	local nc = 0
	for _ in CENTRO do
		nc += 1
	end
	log(`centros de flora medidos: {nc} de {#PL:GetChildren()}`)
	local v5 = {}
	for _, c in casas:GetChildren() do
		if c:GetAttribute("CasaId") then
			table.insert(v5, c)
		end
	end
	log(`casas del v5 en el mundo: {#v5}`)
	local plan = planCasas()
	log(`casas por poner: {#plan}`)
	local cuenta = {}
	for _, c in plan do
		cuenta[c.L] = (cuenta[c.L] or 0) + 1
	end
	local t = {}
	for _, L in LETRAS do
		table.insert(t, `{L} {cuenta[L] or 0}`)
	end
	log("Por letra: " .. table.concat(t, ", "))

	-- flora del v5 que regresa a su lugar antes de revisar estorbos
	local respV5 = SS:FindFirstChild("_Respaldo_Flora_Casas")
	if aplicar then
		local rv5 = carpeta(SS, "_Respaldo_Casas_v5")
		for _, c in v5 do
			c.Parent = rv5
		end
		if respV5 then
			for _, m in respV5:GetChildren() do
				local ov = m:FindFirstChild("_PadreOriginal")
				if ov and ov.Value then
					m.Parent = ov.Value
					ov:Destroy()
					m:SetAttribute("_V5Respaldo", true)
				end
			end
		end
	end
	-- estorbos de las casas
	local estorbos = {}
	local cajas = {}
	for _, c in plan do
		if not c.recinto or c.movida then
			local cf, s = huella(c)
			table.insert(cajas, { cf = cf, s = s, id = c.id })
		end
	end
	for _, m in unidadesFlora() do
		local pnt = posFlora(m)
		for _, k in cajas do
			local q = k.cf:PointToObjectSpace(pnt)
			if math.abs(q.X) <= k.s.X / 2 + 4 and math.abs(q.Z) <= k.s.Z / 2 + 4 then
				table.insert(estorbos, { m = m, casa = k.id })
				break
			end
		end
	end
	log(`árboles/plantas que estorban a casas: {#estorbos}`)
	-- revisión de suelo de los jardines
	for _, j in DATOS.JARDINES do
		hacerJardin(j, nil, nil, false)
	end
	-- caminos: cuántos caen en LeafyGrass
	local enPasto = 0
	for _, k in DATOS.CAMINOS do
		local _, mat = suelo((k[1] + k[3]) / 2, (k[2] + k[4]) / 2)
		if mat == Enum.Material.LeafyGrass then
			enPasto += 1
		end
	end
	log(`caminos: {#DATOS.CAMINOS} (con LeafyGrass al centro: {enPasto})`)
	if not aplicar then
		local na, sa = plantarLista(DATOS.ARBOLES, nil, false)
		local nv, sv = plantarLista(DATOS.VEGETACION, nil, false)
		log(`árboles de caminos: {na} caben, {sa} se saltan; vegetación de huecos: {nv} caben, {sv} se saltan`)
		log(if problemas > 0 then `ENSAYO con {problemas} problema(s).` else "ENSAYO sin problemas: no cambié nada.")
		return
	end
	if problemas > 0 then
		log("No sigo: hay problemas.")
		return
	end

	local raiz = Instance.new("Folder")
	raiz.Name = "Chinampas_v9"
	raiz.Parent = workspace
	-- flora estorbo -> respaldo
	local rf = carpeta(SS, "_Respaldo_Flora_V9")
	for _, e in estorbos do
		local ov = Instance.new("ObjectValue")
		ov.Name = "_PadreOriginal"
		ov.Value = e.m.Parent
		ov.Parent = e.m
		e.m.Parent = rf
	end
	-- casas
	local porId = {}
	for _, c in plan do
		local t = plantilla[c.L]
		local m = t.modelo:Clone()
		for _, a in { "NombreOriginal", "Letra", "CasaOriginal", "Casa", "PivotOriginal", "OwnerUserId" } do
			m:SetAttribute(a, nil)
		end
		local delta = c.cf * t.modelo:GetPivot():Inverse()
		m:PivotTo(c.cf)
		for _, d in m:GetDescendants() do
			if CS:HasTag(d, "HouseDoor") then
				for _, h in { "Hoja_I", "Hoja_D" } do
					local hoja = d:FindFirstChild(h)
					if hoja then
						for _, a in { "PivotAbierta", "PivotCerrada" } do
							local v = hoja:GetAttribute(a)
							if typeof(v) == "CFrame" then
								hoja:SetAttribute(a, delta * v)
							end
						end
					end
				end
				local inter = d:GetAttribute("Interior")
				if typeof(inter) == "Vector3" then
					d:SetAttribute("Interior", delta:VectorToWorldSpace(inter))
				end
				d:SetAttribute("CasaId", c.id)
			end
		end
		m.Name = string.format("Casa_%02d_%s", c.id, c.L)
		m:SetAttribute("CasaId", c.id)
		m:SetAttribute("Plantilla", "CASA_" .. c.L)
		m:SetAttribute("Chinampa", c.chin)
		m:SetAttribute("PuertaMira", c.mira)
		m:SetAttribute("V9", true)
		m.Parent = casas
		porId[c.id] = m
	end
	log(`casas puestas: {#plan}`)
	-- caminos de tierra
	local nr = 0
	for _, k in DATOS.CAMINOS do
		T:ReplaceMaterial(region(k[1], k[2], k[3], k[4], 40, 72), 4, Enum.Material.LeafyGrass, Enum.Material.Ground)
		nr += 1
	end
	log(`caminos pintados: {nr}`)
	-- jardines (antes que la vegetación de huecos, para que no se encimen)
	local jf = carpeta(raiz, "Jardines")
	for _, j in DATOS.JARDINES do
		local casa = porId[j.casaId]
		if casa then
			hacerJardin(j, casa, jf, true)
		else
			problema(`jardín {j.palacio}: no encontré la casa {j.casaId}`)
		end
	end
	-- árboles y vegetación
	local af = carpeta(raiz, "Arboles_Caminos")
	local na, sa = plantarLista(DATOS.ARBOLES, af, true)
	local vf = carpeta(raiz, "Vegetacion_Huecos")
	local nv, sv = plantarLista(DATOS.VEGETACION, vf, true)
	log(`árboles de caminos: {na} ({sa} saltados); vegetación de huecos: {nv} ({sv} saltados)`)
	log(`LISTO v9. Respaldo: ServerStorage._Respaldo_Casas_v5, _Respaldo_Flora_V9, _Respaldo_Jardines_V9.`)
end

-- continuar: si "aplicar" se cortó después de poner las casas, hace jardines y vegetación
local function continuar()
	local raiz = workspace:FindFirstChild("Chinampas_v9")
	assert(raiz, "no existe Chinampas_v9")
	cargarPlantillas()
	revisarPlantillas()
	if problemas > 0 then
		return
	end
	medirCentros()
	local viejo = raiz:FindFirstChild("Jardines")
	if viejo then
		viejo:Destroy()
	end
	local rj = SS:FindFirstChild("_Respaldo_Jardines_V9")
	if rj and #rj:GetChildren() > 0 then
		problema("ya hay respaldos de jardines: no sigo")
		return
	end
	local porId = {}
	for _, c in casas:GetChildren() do
		if c:GetAttribute("V9") then
			porId[c:GetAttribute("CasaId")] = c
		end
	end
	local jf = carpeta(raiz, "Jardines")
	for _, j in DATOS.JARDINES do
		local casa = porId[j.casaId]
		if casa then
			hacerJardin(j, casa, jf, true)
		else
			problema(`jardín {j.palacio}: no encontré la casa {j.casaId}`)
		end
	end
	local af = carpeta(raiz, "Arboles_Caminos")
	local na, sa = plantarLista(DATOS.ARBOLES, af, true)
	local vf = carpeta(raiz, "Vegetacion_Huecos")
	local nv, sv = plantarLista(DATOS.VEGETACION, vf, true)
	log(`árboles de caminos: {na} ({sa} saltados); vegetación de huecos: {nv} ({sv} saltados)`)
	log("LISTO v9 (continuación).")
end

local function deshacer()
	local n = 0
	if casas then
		for _, c in casas:GetChildren() do
			if c:GetAttribute("V9") then
				c:Destroy()
				n += 1
			end
		end
	end
	local raiz = workspace:FindFirstChild("Chinampas_v9")
	if raiz then
		raiz:Destroy()
	end
	-- terreno: jardines (copia) y caminos (de vuelta a LeafyGrass)
	local rj = SS:FindFirstChild("_Respaldo_Jardines_V9")
	if rj then
		for _, tr in rj:GetChildren() do
			local esq = tr:GetAttribute("Esquina")
			if typeof(esq) == "Vector3" then
				T:PasteRegion(tr, Vector3int16.new(esq.X / 4, esq.Y / 4, esq.Z / 4), true)
			end
		end
		rj:Destroy()
	end
	for _, k in DATOS.CAMINOS do
		T:ReplaceMaterial(region(k[1], k[2], k[3], k[4], 40, 72), 4, Enum.Material.Ground, Enum.Material.LeafyGrass)
	end
	local rf = SS:FindFirstChild("_Respaldo_Flora_V9")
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
	-- flora del v5 de vuelta a su respaldo
	local rv = carpeta(SS, "_Respaldo_Flora_Casas")
	for _, m in workspace:GetDescendants() do
		if m:GetAttribute("_V5Respaldo") then
			local ov = Instance.new("ObjectValue")
			ov.Name = "_PadreOriginal"
			ov.Value = m.Parent
			ov.Parent = m
			m:SetAttribute("_V5Respaldo", nil)
			m.Parent = rv
		end
	end
	local rv5 = SS:FindFirstChild("_Respaldo_Casas_v5")
	local n5 = 0
	if rv5 and casas then
		for _, c in rv5:GetChildren() do
			c.Parent = casas
			n5 += 1
		end
		rv5:Destroy()
	end
	log(`DESHECHO: {n} casas v9 quitadas, {n5} casas v5 regresadas, {nf} plantas regresadas, caminos y jardines restaurados.`)
end

local ok, err = pcall(function()
	if ACCION == "aplicar" then
		ensayoOAplicar(true)
	elseif ACCION == "continuar" then
		continuar()
	elseif ACCION == "deshacer" then
		deshacer()
	else
		ensayoOAplicar(false)
	end
end)
if not ok then
	log("ERROR: " .. tostring(err))
end
reporte()
