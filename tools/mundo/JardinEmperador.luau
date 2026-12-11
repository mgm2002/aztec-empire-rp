--!nocheck
-- Jardín del Emperador v2 (entre la Casa de Águilas y el Palacio Privado, X 1785..1860, Z 104..325).
-- Se corre en la barra de comandos de Studio (ver README). Paso 1 = Agua:
--   estanques N y S y fuente central con agua de Terrain, 1 m más hondos, fondo y paredes de piedra.
-- Los bordes de piedra viejos son parte de mallas unidas de Recinto_Exterior y se quedan;
-- el agua de terreno va en celdas de 4 studs, así que donde la celda no llega al borde se pone
-- una "cornisa" de piedra por dentro (mismo ancho en los 4 lados para que se vea pareja).
-- Respaldo: ServerStorage._Respaldo_Jardin_Emperador (agua de vidrio vieja + copia del terreno).

local M = {}

local SUELO = 57.1 -- pasto del jardín
local FONDO = 52 -- fondo de piedra (celda 48..52)
local AGUA = 58.4 -- superficie del agua
local CORNISA = 58.65 -- tope de las cornisas interiores
local PIEDRA = Color3.fromRGB(214, 205, 186)

-- borde = caja exterior del borde viejo; agua = celdas de 4 alineadas, dentro del borde exterior;
-- vis = hueco de agua visible (dentro de las cornisas)
M.Pilas = {
	{ nombre = "Estanque_N", borde = { 1813, 1832, 146, 198 }, agua = { 1816, 1832, 148, 196 }, vis = { 1816, 1829, 149, 195 } },
	{ nombre = "Estanque_S", borde = { 1813, 1832, 241, 293 }, agua = { 1816, 1832, 244, 292 }, vis = { 1816, 1829, 244, 290 } },
	{ nombre = "Fuente", borde = { 1811.79, 1833.21, 208.79, 230.21 }, agua = { 1812, 1832, 212, 228 }, vis = { 1815.03, 1829.97, 212.03, 226.97 } },
}

local function caja(padre, nombre, xa, xb, ya, yb, za, zb, props)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Anchored = true
	p.Size = Vector3.new(xb - xa, yb - ya, zb - za)
	p.CFrame = CFrame.new((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2)
	p.Material = Enum.Material.Limestone
	p.Color = PIEDRA
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = padre
	return p
end

local function carpeta(padre, nombre, clase)
	local c = padre:FindFirstChild(nombre)
	if not c then
		c = Instance.new(clase or "Folder")
		c.Name = nombre
		c.Parent = padre
	end
	return c
end

function M.Raiz()
	local ri = workspace:FindFirstChild("Recinto_Imperial") or workspace
	local m = ri:FindFirstChild("Jardin_Emperador_v2")
	if not m then
		m = Instance.new("Model")
		m.Name = "Jardin_Emperador_v2"
		m.Parent = ri
	end
	return m
end

function M.Agua(opciones)
	opciones = opciones or {}
	local T = workspace.Terrain
	local SS = game:GetService("ServerStorage")
	local resp = carpeta(SS, "_Respaldo_Jardin_Emperador")
	local raiz = M.Raiz()
	local L = {}

	-- 1) agua de vidrio vieja al respaldo
	local f8 = workspace:FindFirstChild("Fuentes_v8", true)
	if f8 then
		for _, d in f8:GetChildren() do
			if d:IsA("BasePart") and d.Name:match("^Agua") then
				local p = d.Position
				if p.X > 1785 and p.X < 1860 and p.Z > 104 and p.Z < 325 then
					d:SetAttribute("RutaOriginal", d:GetFullName())
					d.Parent = resp
					table.insert(L, "vidrio al respaldo: " .. d.Name .. " Z " .. math.floor(p.Z))
				end
			end
		end
	end

	-- 2) copia del terreno (una sola vez)
	if not resp:FindFirstChild("Terreno_Jardin") then
		-- en celdas de 4 studs: X 1804..1840, Y 44..64, Z 140..300
		local reg = Region3int16.new(Vector3int16.new(451, 11, 35), Vector3int16.new(459, 15, 74))
		local copia = T:CopyRegion(reg)
		copia.Name = "Terreno_Jardin"
		copia:SetAttribute("Esquina", Vector3.new(451, 11, 35))
		copia.Parent = resp
		table.insert(L, "terreno copiado")
	end

	local agua = carpeta(raiz, "Agua")
	agua:ClearAllChildren()
	for _, pila in M.Pilas do
		local a, b, v = pila.agua, pila.borde, pila.vis
		local cx, cz = (a[1] + a[2]) / 2, (a[3] + a[4]) / 2
		local sx, sz = a[2] - a[1], a[4] - a[3]
		-- vaciar, fondo de piedra y agua
		T:FillBlock(CFrame.new(cx, 56, cz), Vector3.new(sx, 16, sz), Enum.Material.Air)
		T:FillBlock(CFrame.new(cx, 46, cz), Vector3.new(sx, 4, sz), Enum.Material.Limestone)
		T:FillBlock(CFrame.new(cx, 50, cz), Vector3.new(sx, 4, sz), Enum.Material.Limestone)
		T:FillBlock(CFrame.new(cx, (FONDO + AGUA) / 2, cz), Vector3.new(sx, AGUA - FONDO, sz), Enum.Material.Water)
		-- paredes: de la orilla exterior del borde viejo al hueco visible, del fondo a la cornisa
		local g = carpeta(agua, pila.nombre)
		caja(g, "Pared_O", b[1], v[1], FONDO, CORNISA, b[3], b[4]) -- lado de X baja (poniente)
		caja(g, "Pared_E", v[2], b[2], FONDO, CORNISA, b[3], b[4])
		caja(g, "Pared_N", v[1], v[2], FONDO, CORNISA, b[3], v[3])
		caja(g, "Pared_S", v[1], v[2], FONDO, CORNISA, v[4], b[4])
		table.insert(L, string.format("%s: agua X %g..%g Z %g..%g, visible %gx%g", pila.nombre, a[1], a[2], a[3], a[4], v[2] - v[1], v[4] - v[3]))
	end
	raiz:SetAttribute("Agua", true)
	return table.concat(L, "\n")
end

-- Regresa todo como estaba antes de M.Agua.
function M.QuitarAgua()
	local SS = game:GetService("ServerStorage")
	local resp = SS:FindFirstChild("_Respaldo_Jardin_Emperador")
	local raiz = M.Raiz()
	if raiz:FindFirstChild("Agua") then
		raiz.Agua:Destroy()
	end
	if resp then
		local copia = resp:FindFirstChild("Terreno_Jardin")
		if copia then
			local e = copia:GetAttribute("Esquina")
			workspace.Terrain:PasteRegion(copia, Vector3int16.new(e.X, e.Y, e.Z), true)
		end
		local f8 = workspace:FindFirstChild("Fuentes_v8", true)
		for _, d in resp:GetChildren() do
			if d:IsA("BasePart") and f8 then
				d.Parent = f8
			end
		end
	end
	raiz:SetAttribute("Agua", nil)
	return "agua vieja restaurada"
end

-- ---------------------------------------------------------------- Paso 2: detalles
-- Piedras de paso, bancas junto a la fuente, pebeteros, asiento del Emperador en el pabellón
-- y una luz tenue bajo el agua de la fuente. Re-ejecutable: borra Detalles antes.
local PASTO = 57.0
local PABELLON = 59.06 -- piso del pabellón sur

-- {plantilla, x, z, giro en grados, y del piso}
M.Muebles = {
	{ "Muebles_Lujo/Mueble_Banca_Jardin", 1822.5, 203.6, 0, PASTO },
	{ "Muebles_Lujo/Mueble_Banca_Jardin", 1822.5, 235.4, 180, PASTO },
	{ "Muebles_Lujo/Mueble_Pebetero_Alto", 1814.5, 203.6, 0, PASTO },
	{ "Muebles_Lujo/Mueble_Pebetero_Alto", 1830.5, 203.6, 0, PASTO },
	{ "Muebles_Lujo/Mueble_Pebetero_Alto", 1814.5, 235.4, 0, PASTO },
	{ "Muebles_Lujo/Mueble_Pebetero_Alto", 1830.5, 235.4, 0, PASTO },
	{ "Muebles_Lujo/Mueble_Icpalli_Rojo", 1822.5, 312.5, 180, PABELLON }, -- mira a la fuente,
	{ "Muebles/Mueble_Petate_Decorado", 1817.0, 306.5, 90, PABELLON },
	{ "Muebles/Mueble_Petate_Decorado", 1828.0, 306.5, 90, PABELLON },
}
M.Giro = {} -- giro extra por plantilla (se ajusta al ver la foto)

local function plantilla(ruta)
	local o = game:GetService("ServerStorage"):FindFirstChild("Recinto")
	for parte in ruta:gmatch("[^/]+") do
		o = o and o:FindFirstChild(parte)
	end
	return o
end

-- llamas de partículas -> Fire de Roblox (regla de Max)
local function fuegoRoblox(modelo)
	for _, e in modelo:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Name == "Llama" then
			local f = Instance.new("Fire")
			f.Size = 3
			f.Heat = 6
			f.Enabled = e.Enabled
			f.Parent = e.Parent
		end
	end
	-- llama de malla (cono) -> Fire, y luz tenue sin sombra
	for _, e in modelo:GetDescendants() do
		if e:IsA("MeshPart") and e.Name:match("^Fuego") and not e:FindFirstChildOfClass("Fire") then
			local f = Instance.new("Fire")
			f.Size = 3.5
			f.Heat = 7
			f.Parent = e
			e.Transparency = 1
			e.CastShadow = false
			local luz = e:FindFirstChildOfClass("PointLight")
			if luz then
				luz.Range = 16
				luz.Brightness = 0.7
				luz.Shadows = false
				luz:SetAttribute("BrilloBase", 0.7)
				game:GetService("CollectionService"):AddTag(luz, "LuzFuego")
			end
			-- punto [E] para prender/apagar y que FireService lo maneje de día y de noche
			local donante = workspace:FindFirstChild("Recinto_Imperial")
				and workspace.Recinto_Imperial:FindFirstChild("Recinto_Exterior")
				and workspace.Recinto_Imperial.Recinto_Exterior.Adornos:FindFirstChild("Mueble_Antorcha_Ocote")
			local inter = donante and donante:FindFirstChild("Interaccion")
			if inter and not modelo:FindFirstChild("Interaccion") then
				local c = inter:Clone()
				for _, punto in c:GetDescendants() do
					if punto:IsA("BasePart") then
						punto.CFrame = CFrame.new(e.Position)
						punto:SetAttribute("Apagado", nil)
						punto:SetAttribute("ApagadoManual", nil)
					end
				end
				c.Parent = modelo
			end
		end
	end
	for _, e in modelo:GetDescendants() do
		if e:IsA("ParticleEmitter") and (e.Name == "Llama" or e.Name == "Nucleo" or e.Name == "Chispas" or e.Name == "Humo") then
			e:Destroy()
		end
	end
end

function M.Detalles()
	local raiz = M.Raiz()
	local L = {}
	local det = raiz:FindFirstChild("Detalles")
	if det then
		det:Destroy()
	end
	det = Instance.new("Folder")
	det.Name = "Detalles"
	det.Parent = raiz

	-- piedras de paso (de andador a andador, frente a las bancas)
	local pp = carpeta(det, "Piedras_de_Paso")
	for _, z in { 172, 267 } do
		for i, x in { 1817.9, 1820.8, 1823.7, 1826.6 } do
			local p = Instance.new("Part")
			p.Name = "Piedra_" .. z .. "_" .. i
			p.Shape = Enum.PartType.Cylinder
			p.Anchored = true
			p.Material = Enum.Material.Limestone
			p.Color = Color3.fromRGB(190, 182, 166)
			p.Size = Vector3.new(AGUA + 0.3 - FONDO, 2.6, 2.6)
			p.CFrame = CFrame.new(x, (FONDO + AGUA + 0.3) / 2, z + (i % 2 == 0 and 0.35 or -0.35)) * CFrame.Angles(0, 0, math.rad(90))
			p.Parent = pp
		end
	end

	-- muebles
	local mu = carpeta(det, "Muebles")
	for _, m in M.Muebles do
		local t = plantilla(m[1])
		if t then
			local c = t:Clone()
			local giro = m[4] + (M.Giro[m[1]] or 0)
			c:PivotTo(CFrame.new(m[2], 0, m[3]) * CFrame.Angles(0, math.rad(giro), 0))
			local cf, sz = c:GetBoundingBox()
			c:PivotTo(c:GetPivot() + Vector3.new(m[2] - cf.X, m[5] - (cf.Y - sz.Y / 2), m[3] - cf.Z))
			fuegoRoblox(c)
			c.Parent = mu
		else
			table.insert(L, "FALTA plantilla " .. m[1])
		end
	end

	-- luz bajo el agua de la fuente
	local foco = Instance.new("Part")
	foco.Name = "Luz_Fuente"
	foco.Anchored = true
	foco.CanCollide = false
	foco.CanQuery = false
	foco.CanTouch = false
	foco.Transparency = 1
	foco.Size = Vector3.new(1, 1, 1)
	foco.CFrame = CFrame.new(1822.5, 55.5, 219.5)
	local luz = Instance.new("PointLight")
	luz.Range = 16
	luz.Brightness = 0.6
	luz.Color = Color3.fromRGB(255, 214, 160)
	luz.Shadows = false
	luz.Parent = foco
	foco.Parent = det

	local n = 0
	for _, d in det:GetDescendants() do
		if d:IsA("Fire") then
			n += 1
		end
	end
	table.insert(L, string.format("piedras %d, muebles %d, Fire %d", #pp:GetChildren(), #mu:GetChildren(), n))
	return table.concat(L, "\n")
end

-- ---------------------------------------------------------------- Paso 3: altar del agua
-- Max importa Altar_Agua.glb (modelos\jardin_emperador). El altar encierra el pedestal viejo de la fuente;
-- 4 cabezas de serpiente echan chorros al agua y la vasija de Tláloc borbotea. Re-ejecutable.
M.ALTAR = { centro = Vector3.new(1822.5, 0, 219.5), base = 56.0, ancho = 12.36, giro = 0 }
M.BOCA = { dist = 6.09, alto = 3.96, vasija = 13.0 } -- en studs desde el centro y la base

local function chorro(padre, nombre, pos, dir, opciones)
	local a = Instance.new("Attachment")
	a.Name = nombre
	a.WorldCFrame = CFrame.lookAt(pos, pos + dir)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Agua"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(214, 236, 240), Color3.fromRGB(170, 210, 220))
	e.LightEmission = 0.15
	e.LightInfluence = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, opciones.tam * 0.6), NumberSequenceKeypoint.new(1, opciones.tam) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(opciones.vel * 0.92, opciones.vel)
	e.SpreadAngle = Vector2.new(opciones.abre, opciones.abre)
	e.Acceleration = Vector3.new(0, -opciones.g, 0)
	e.Lifetime = NumberRange.new(opciones.vida * 0.85, opciones.vida)
	e.Rate = opciones.tasa
	e.EmissionDirection = Enum.NormalId.Front
	e.Drag = 0.3
	e.Parent = a
	a.Parent = padre
	return a
end

function M.Altar()
	local raiz = M.Raiz()
	local L = {}
	-- el importado (fuera de la carpeta del jardín)
	local modelo
	for _, d in workspace:GetChildren() do
		if d.Name:match("^Altar_Agua") and d ~= raiz then
			modelo = d
		end
	end
	local viejo = raiz:FindFirstChild("Altar_Agua")
	if not modelo and not viejo then
		return "FALTA importar Altar_Agua.glb"
	end
	if modelo then
		if viejo then
			viejo:Destroy()
		end
		if not modelo:IsA("Model") then
			local m = Instance.new("Model")
			modelo.Parent = m
			modelo = m
		end
		modelo.Name = "Altar_Agua"
		modelo.Parent = raiz
	else
		modelo = viejo
	end
	for _, p in modelo:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = true
			p.CastShadow = true
			if p:IsA("MeshPart") then
				p.CollisionFidelity = Enum.CollisionFidelity.Box
			end
		end
	end
	local a = M.ALTAR
	modelo:PivotTo(CFrame.new(a.centro.X, 100, a.centro.Z) * CFrame.Angles(0, math.rad(a.giro), 0))
	local cf, sz = modelo:GetBoundingBox()
	local horiz = math.max(sz.X, sz.Z)
	if math.abs(horiz - a.ancho) > 0.05 then
		modelo:ScaleTo(modelo:GetScale() * a.ancho / horiz)
		cf, sz = modelo:GetBoundingBox()
	end
	modelo:PivotTo(modelo:GetPivot() + Vector3.new(a.centro.X - cf.X, a.base - (cf.Y - sz.Y / 2), a.centro.Z - cf.Z))
	cf, sz = modelo:GetBoundingBox()
	table.insert(L, string.format("altar centro (%.2f, %.2f, %.2f) medidas (%.2f, %.2f, %.2f)", cf.X, cf.Y, cf.Z, sz.X, sz.Y, sz.Z))

	-- chorros
	local ch = raiz:FindFirstChild("Chorros")
	if ch then
		ch:Destroy()
	end
	ch = Instance.new("Part")
	ch.Name = "Chorros"
	ch.Anchored = true
	ch.CanCollide = false
	ch.CanQuery = false
	ch.CanTouch = false
	ch.Transparency = 1
	ch.Size = Vector3.new(1, 1, 1)
	ch.CFrame = CFrame.new(a.centro.X, a.base, a.centro.Z)
	ch.Parent = raiz
	local B = M.BOCA
	for i, d in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
		local pos = Vector3.new(a.centro.X, a.base + B.alto, a.centro.Z) + d * B.dist
		chorro(ch, "Boca_" .. i, pos, (d + Vector3.new(0, -0.15, 0)).Unit, { tam = 0.45, vel = 3.2, abre = 5, g = 22, vida = 0.5, tasa = 45 })
	end
	chorro(ch, "Vasija", Vector3.new(a.centro.X, a.base + B.vasija - 0.3, a.centro.Z), Vector3.new(0, 1, 0), { tam = 0.5, vel = 4.5, abre = 14, g = 26, vida = 0.38, tasa = 30 })
	table.insert(L, "chorros 5")
	return table.concat(L, "\n")
end

return M
