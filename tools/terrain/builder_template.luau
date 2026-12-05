--!native
--[[
	TenochtitlanTerrain
	Construye el terreno del mapa por código. Con Escala = 1 mide 3072 x 3072 studs.

	Uso (en Studio, NO en Play):
	  1. Pon este ModuleScript en ServerStorage.
	  2. En la Command Bar (Ver > Command Bar) pega:
	       require(game.ServerStorage.TenochtitlanTerrain)()
	  3. Espera a que la Output diga "Terreno listo".

	Opciones (todas opcionales):
	  require(game.ServerStorage.TenochtitlanTerrain)({
	      Escala = 3.5,           -- tamaño horizontal: 1 = 3072 studs, 3.5 = 10752 studs
	      AlturaCerros = 0.65,    -- 1 = altura original del heightmap
	      AlturaChinampas = 4,    -- studs sobre el agua (3.5 = 1 m)
	      AlturaCalzadas = 8,     -- studs sobre el agua; los botes pasan bajo los puentes
	      Calzadas = true,
	      Puentes = true,
	      Estacas = true,         -- borde de palos de madera en las chinampas
	      EspacioEstacas = 8,     -- studs entre palos (más chico = más partes)
	      AlturaPuentes = 2.3,    -- los puentes suben sobre la calzada
	      Embarcaderos = true,
	      Arboles = true,         -- clona Ahuejote, Ahuejote2 y Ahuejote3 de Workspace
	      Hojas = true,           -- clona workspace.Hojas flotando en el agua
	      CantidadHojas = 800,
	      EspacioArboles = 32,    -- studs entre árboles (más chico = más partes)
	      AlturaPlaza = 3,        -- la isla de la plaza sube sobre las chinampas
	      AnchoPastoPlaza = 200,  -- franja de pasto en la plaza antes de la piedra
	      EspacioArbolesCalzada = 80,
	      SoloAmbiente = true,    -- solo cambia luz, agua y neblina (rápido)
	      MaterialPlaza = Enum.Material.Pavement,
	  })

	Este archivo lo genera tools/terrain/generate.py. No edites los datos a mano.
]]

local DEFAULTS = {
	Centro = Vector3.new(0, 0, 0), -- centro del mapa a nivel de la base
	Escala = 3.5, -- tamaño horizontal: 1 = 3072 studs por lado, 3.5 = 10752 studs
	AlturaCerros = 0.65, -- multiplica la altura de cerros sobre el agua (1 = original)
	AlturaMax = 300, -- altura que equivale al blanco del heightmap
	NivelAgua = 48, -- studs sobre la base
	AlturaChinampas = 4, -- studs sobre el agua (3.5 = 1 m)
	AlturaCalzadas = 8, -- studs sobre el agua; deja ~7 studs bajo los puentes para botes
	Calzadas = true,
	Puentes = true,
	Estacas = true, -- borde de palos de madera alrededor de las chinampas
	EspacioEstacas = 8, -- studs entre palos verticales (más chico = más partes)
	AlturaPuentes = 2.3, -- studs que los puentes suben sobre la calzada (con rampas)
	Embarcaderos = true, -- 1 o 2 embarcaderos de madera con escalera por chinampa
	Arboles = true, -- clona workspace.Ahuejote en hilera en los bordes de las chinampas
	-- Modelos de árbol en Workspace: { nombre, fracción de su altura que se entierra }
	ModelosArbol = { { "Ahuejote", 0 }, { "Ahuejote2", 0.18 }, { "Ahuejote3", 0 } },
	AlturaArbolMin = 30, -- cada árbol se escala a una altura al azar entre estos dos valores
	AlturaArbolMax = 60,
	Hojas = true, -- pone el modelo "Hojas" flotando al ras del agua en lugares al azar
	ModeloHojas = "Hojas",
	CantidadHojas = 800,
	EspacioArboles = 32, -- studs entre árboles (más chico = más partes)
	MaterialPlaza = Enum.Material.Pavement, -- piso de piedra de la plaza mayor
	AlturaPlaza = 3, -- studs extra de la isla de la plaza sobre las chinampas
	MaterialOrillaPlaza = Enum.Material.Basalt, -- orilla de piedra volcánica
	AnchoPastoPlaza = 200, -- franja de pasto desde la orilla de la plaza hacia adentro (studs)
	ArbolesPlaza = true, -- hilera de árboles donde empieza el pasto de la plaza
	EspacioArbolesPlaza = 28,
	ArbolesCalzadas = true, -- pares de árboles a los lados de las calzadas
	EspacioArbolesCalzada = 80,
	MarcosEmbarcadero = true, -- marco de puerta de madera en cada embarcadero
	Ambiente = true, -- configura luz, neblina, nubes y color del agua
	SoloAmbiente = false, -- true: solo aplica la luz/agua/neblina, sin rehacer el terreno
	BorrarTerrenoAntes = true,
	ChunkCeldas = 32, -- celdas de 4 studs por bloque
}

local N = 768 -- celdas de clase (4 studs)
local NH = 384 -- muestras de altura (8 studs)

local LAKE, LAND, CHINAMPA, PLAZA, RIVER, CAUSEWAY, PLAZA_EDGE = 0, 1, 2, 3, 4, 5, 6

local CLS_DATA = "__CLS_DATA__"
local H_DATA = "__H_DATA__"
local SEG_DATA = "__SEG_DATA__" -- bordes de chinampa: dir, linea, a0, a1 (uint16)
local BR_DATA = "__BR_DATA__" -- puentes: eje, a0, a1, c0, c1 (uint16)
local DOCK_DATA = "__DOCK_DATA__" -- embarcaderos: índice del tramo de borde (uint16)
local CW_DATA = "__CW_DATA__" -- calzadas: eje, a0, a1, c0, c1 (uint16)

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function b64decode(s: string): buffer
	local lookup = table.create(256, 0)
	for i = 1, 64 do
		lookup[string.byte(B64, i)] = i - 1
	end
	local len = #s
	local pad = 0
	if string.sub(s, -2) == "==" then
		pad = 2
	elseif string.sub(s, -1) == "=" then
		pad = 1
	end
	local outLen = (len // 4) * 3 - pad
	local out = buffer.create(outLen)
	local o = 0
	for i = 1, len, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local n = lookup[a] * 262144 + lookup[b] * 4096 + lookup[c] * 64 + lookup[d]
		if o < outLen then buffer.writeu8(out, o, n // 65536) end
		if o + 1 < outLen then buffer.writeu8(out, o + 1, (n // 256) % 256) end
		if o + 2 < outLen then buffer.writeu8(out, o + 2, n % 256) end
		o += 3
	end
	return out
end

local function decodeClasses(): buffer
	local rle = b64decode(CLS_DATA)
	local cls = buffer.create(N * N)
	local p = 0
	for i = 0, buffer.len(rle) - 1, 3 do
		local c = buffer.readu8(rle, i)
		local L = buffer.readu16(rle, i + 1)
		buffer.fill(cls, p, c, L)
		p += L
	end
	assert(p == N * N, "Datos de clases corruptos")
	return cls
end

return function(opciones)
	local cfg = table.clone(DEFAULTS)
	for k, v in pairs(opciones or {}) do
		cfg[k] = v
	end

	local terrain = workspace.Terrain

	local function aplicarAmbiente()
		local Lighting = game:GetService("Lighting")
		pcall(function()
			Lighting.Technology = Enum.Technology.Future
		end)
		Lighting.ClockTime = 14.5
		Lighting.GeographicLatitude = 19.4 -- Valle de México
		Lighting.Brightness = 2.4
		Lighting.Ambient = Color3.fromRGB(92, 88, 80)
		Lighting.OutdoorAmbient = Color3.fromRGB(128, 122, 108)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 222)
		Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
		Lighting.EnvironmentDiffuseScale = 1
		Lighting.EnvironmentSpecularScale = 1
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.3
		Lighting.ExposureCompensation = 0.1
		local function get(parent, class, name)
			local o = parent:FindFirstChildOfClass(class)
			if not o then
				o = Instance.new(class)
				o.Name = name
				o.Parent = parent
			end
			return o
		end
		-- Neblina del valle: calima cálida que se pierde en los cerros
		local atm = get(Lighting, "Atmosphere", "Atmosphere")
		atm.Density = 0.34
		atm.Offset = 0.2
		atm.Color = Color3.fromRGB(205, 196, 176)
		atm.Decay = Color3.fromRGB(112, 120, 132)
		atm.Glare = 0.35
		atm.Haze = 1.8
		local cc = get(Lighting, "ColorCorrectionEffect", "ColorCorrection")
		cc.Brightness = 0.02
		cc.Contrast = 0.08
		cc.Saturation = 0.1
		cc.TintColor = Color3.fromRGB(255, 249, 238)
		local bloom = get(Lighting, "BloomEffect", "Bloom")
		bloom.Intensity = 0.35
		bloom.Size = 24
		bloom.Threshold = 1.6
		local rays = get(Lighting, "SunRaysEffect", "SunRays")
		rays.Intensity = 0.04
		rays.Spread = 0.6
		local clouds = get(terrain, "Clouds", "Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.55
		clouds.Color = Color3.fromRGB(245, 242, 236)
		-- Agua del lago de Texcoco: verde turquesa, algo turbia y tranquila
		terrain.WaterColor = Color3.fromRGB(38, 92, 84)
		terrain.WaterTransparency = 0.45
		terrain.WaterReflectance = 0.55
		terrain.WaterWaveSize = 0.06
		terrain.WaterWaveSpeed = 5
		print("[Terreno] Luz, neblina, nubes y agua configuradas")
	end
	if cfg.Ambiente or cfg.SoloAmbiente then
		aplicarAmbiente()
	end
	if cfg.SoloAmbiente then
		return
	end

	local t0 = os.clock()
	print("[Terreno] Decodificando datos...")
	local cls = decodeClasses()
	local hb = b64decode(H_DATA)
	-- Caja de la plaza (celdas originales), para la franja de pasto y los árboles
	local pMinI, pMinJ, pMaxI, pMaxJ = N, N, -1, -1
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local c = buffer.readu8(cls, j * N + i)
			if c == PLAZA or c == PLAZA_EDGE then
				if i < pMinI then pMinI = i end
				if i > pMaxI then pMaxI = i end
				if j < pMinJ then pMinJ = j end
				if j > pMaxJ then pMaxJ = j end
			end
		end
	end
	local hScale = cfg.AlturaMax / 255
	local W = cfg.NivelAgua
	local top = W + cfg.AlturaChinampas
	local E = cfg.Escala
	local NC = math.floor(N * E / 32) * 32 -- celdas de 4 studs por lado, múltiplo de 32
	local sizeStuds = NC * 4
	local AC = cfg.AlturaCerros
	print(string.format("[Terreno] Mapa de %d x %d studs (Escala %s)", sizeStuds, sizeStuds, tostring(E)))
	if sizeStuds > 32000 then
		warn("[Terreno] El mapa pasa de 32,000 studs. Roblox puede fallar o dar problemas de física lejos del centro.")
	end

	local function hAt(u: number, v: number): number
		-- muestra bilineal de la rejilla de 384 (u, v en coordenadas de esa rejilla)
		if u < 0 then u = 0 elseif u > NH - 1 then u = NH - 1 end
		if v < 0 then v = 0 elseif v > NH - 1 then v = NH - 1 end
		local x0, y0 = math.floor(u), math.floor(v)
		local x1, y1 = math.min(x0 + 1, NH - 1), math.min(y0 + 1, NH - 1)
		local fx, fy = u - x0, v - y0
		local a = buffer.readu8(hb, y0 * NH + x0)
		local b = buffer.readu8(hb, y0 * NH + x1)
		local c = buffer.readu8(hb, y1 * NH + x0)
		local d = buffer.readu8(hb, y1 * NH + x1)
		return ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy) * hScale
	end

	-- Devuelve altura de superficie, material, y tope de agua (o nil) para la celda (i = columna, j = fila)
	local function cell(i: number, j: number)
		-- (i, j) en la rejilla escalada; se pasa a la rejilla original de 768
		local oi, oj = (i + 0.5) * N / NC, (j + 0.5) * N / NC
		local u, v = oi / 2 - 0.5, oj / 2 - 0.5
		local ci, cj = math.min(N - 1, math.floor(oi)), math.min(N - 1, math.floor(oj))
		local c = buffer.readu8(cls, cj * N + ci)
		local h = hAt(u, v)
		if h > W then
			h = W + (h - W) * AC
		end
		if c == CAUSEWAY and not cfg.Calzadas then
			c = LAKE
		end
		if c == LAKE then
			if h >= W - 0.5 then
				return math.max(h, W + 0.5), Enum.Material.Sand, nil
			end
			return h, Enum.Material.Mud, W
		elseif c == CHINAMPA then
			return top, Enum.Material.LeafyGrass, nil
		elseif c == PLAZA then
			-- distancia en studs desde la orilla exterior de la plaza
			local dEdge = math.min(oi - pMinI, pMaxI + 1 - oi, oj - pMinJ, pMaxJ + 1 - oj) * (sizeStuds / N)
			if dEdge < cfg.AnchoPastoPlaza then
				return top + cfg.AlturaPlaza, Enum.Material.Grass, nil
			end
			return top + cfg.AlturaPlaza, cfg.MaterialPlaza, nil
		elseif c == PLAZA_EDGE then
			return top + cfg.AlturaPlaza, cfg.MaterialOrillaPlaza, nil
		elseif c == CAUSEWAY then
			return W + cfg.AlturaCalzadas, Enum.Material.Ground, nil
		elseif c == RIVER then
			h = math.max(h, W + 1)
			return h - 5, Enum.Material.Mud, h - 1.5
		end
		-- Tierra firme: pendiente para decidir roca o pasto
		h = math.max(h, W + 1)
		local dx = hAt(u + 0.5, v) - hAt(u - 0.5, v)
		local dz = hAt(u, v + 0.5) - hAt(u, v - 0.5)
		local slope = math.sqrt(dx * dx + dz * dz) * AC / (sizeStuds / NH)
		local mat
		if slope > 0.9 or h > W + 180 * AC then
			mat = Enum.Material.Rock
		elseif h < W + 4 then
			mat = Enum.Material.Sand
		elseif slope > 0.55 then
			mat = Enum.Material.Ground
		else
			mat = Enum.Material.Grass
		end
		return h, mat, nil
	end

	if cfg.BorrarTerrenoAntes then
		print("[Terreno] Borrando terreno anterior...")
		terrain:Clear()
	end

	local AIR, WATER = Enum.Material.Air, Enum.Material.Water
	local CH = cfg.ChunkCeldas
	local origin = cfg.Centro - Vector3.new(sizeStuds / 2, 0, sizeStuds / 2)
	local total = (NC // CH) * (NC // CH)
	local done = 0

	for cj = 0, NC - 1, CH do
		for ci = 0, NC - 1, CH do
			-- Precalcular columnas del bloque
			local S, M, Wt = {}, {}, {}
			local maxY = 0
			for z = 1, CH do
				local sRow, mRow, wRow = table.create(CH), table.create(CH), table.create(CH)
				for x = 1, CH do
					local s, m, wt = cell(ci + x - 1, cj + z - 1)
					sRow[x], mRow[x], wRow[x] = s, m, wt or -1
					local hi = math.max(s, wt or 0)
					if hi > maxY then maxY = hi end
				end
				S[z], M[z], Wt[z] = sRow, mRow, wRow
			end
			local ny = math.max(1, math.ceil(maxY / 4) + 1)

			local mats = table.create(CH)
			local occs = table.create(CH)
			for x = 1, CH do
				local mx, ox = table.create(ny), table.create(ny)
				for y = 1, ny do
					local my, oy = table.create(CH), table.create(CH)
					local ybot = (y - 1) * 4
					for z = 1, CH do
						local s, m, wt = S[z][x], M[z][x], Wt[z][x]
						local occ = (s - ybot) / 4
						if occ >= 1 then
							my[z], oy[z] = m, 1
						elseif occ > 0 then
							if wt > ybot then
								if occ >= 0.5 then
									my[z], oy[z] = m, 1
								else
									my[z], oy[z] = WATER, 1
								end
							else
								my[z], oy[z] = m, occ
							end
						elseif wt > ybot then
							my[z], oy[z] = WATER, math.min(1, (wt - ybot) / 4)
						else
							my[z], oy[z] = AIR, 0
						end
					end
					mx[y], ox[y] = my, oy
				end
				mats[x], occs[x] = mx, ox
			end

			local min = origin + Vector3.new(ci * 4, 0, cj * 4)
			local region = Region3.new(min, min + Vector3.new(CH * 4, ny * 4, CH * 4))
			terrain:WriteVoxels(region, 4, mats, occs)

			done += 1
			if done % 4 == 0 then
				if done % math.max(48, total // 50) == 0 then
					print(string.format("[Terreno] %d%%", math.floor(done / total * 100)))
				end
				task.wait()
			end
		end
	end

	print(string.format("[Terreno] Terreno listo en %.1f s", os.clock() - t0))

	----------------------------------------------------------------
	-- Detalles: estacas, embarcaderos, árboles y puentes
	----------------------------------------------------------------
	local old = workspace:FindFirstChild("TenochtitlanDetalles")
	if old then
		old:Destroy()
	end
	if not (cfg.Estacas or cfg.Arboles or cfg.Hojas or cfg.Embarcaderos or (cfg.Puentes and cfg.Calzadas)) then
		return
	end
	local root = Instance.new("Model")
	root.Name = "TenochtitlanDetalles"

	local cs = sizeStuds / N -- studs por celda original
	-- Borde k de la rejilla original -> studs, alineado con los voxeles reales del terreno
	local function edgeStud(k: number): number
		return math.ceil(k * NC / N - 0.5) * 4
	end
	local ox, oz = origin.X, origin.Z
	local baseY = origin.Y
	local made = 0
	local function part(parent, size, cf, mat, color, shape)
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Material = mat
		p.Color = color
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanTouch = false
		if shape then
			p.Shape = shape
			p.CastShadow = false
			p.CanQuery = false
		end
		p.Parent = parent
		made += 1
		if made % 400 == 0 then
			task.wait()
		end
		return p
	end
	local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cilindro de pie
	local WOOD = Color3.fromRGB(120, 88, 56)
	local WOOD_DARK = Color3.fromRGB(104, 78, 50)

	-- Embarcaderos: tramo -> true
	local dockSeg = {}
	if cfg.Embarcaderos then
		local dk = b64decode(DOCK_DATA)
		for o = 0, buffer.len(dk) - 2, 2 do
			dockSeg[buffer.readu16(dk, o)] = true
		end
	end
	-- Medidas del embarcadero (coordenadas locales: t a lo largo del borde, o hacia el agua)
	local DOCK_LEN, DOCK_OUT = 16, 6
	local STAIR_T, STAIR_W, STEPS = -4, 5, 3
	local GAP0, GAP1 = STAIR_T - STAIR_W / 2 - 0.5, STAIR_T + STAIR_W / 2 + 0.5

	-- Modelos de Workspace (árboles y hojas)
	local function loadTemplate(name: string, sink: number?)
		local m = workspace:FindFirstChild(name)
		if not (m and m:IsA("PVInstance")) then
			warn(string.format("[Terreno] No encontré el modelo '%s' en Workspace; lo salto.", name))
			return nil
		end
		local pivot = m:GetPivot()
		local bbCf, bbSize
		if m:IsA("Model") then
			bbCf, bbSize = m:GetBoundingBox()
		else
			bbCf, bbSize = m.CFrame, m.Size
		end
		return {
			inst = m,
			isModel = m:IsA("Model"),
			bottom = (bbCf.Position.Y - bbSize.Y / 2) - pivot.Position.Y, -- del pivote a la base
			height = math.max(bbSize.Y, 0.1),
			rot = pivot.Rotation,
			sink = sink or 0, -- fracción de la altura que se entierra
		}
	end
	local rng = Random.new(1521)
	local planted = 0
	-- Clona t con altura total `height`, con su base en baseY (menos lo que se entierra)
	local function place(t, x: number, z: number, baseY: number, height: number, parent)
		local c = t.inst:Clone()
		local sc = height / t.height
		if t.isModel then
			c:ScaleTo(c:GetScale() * sc)
		elseif c:IsA("BasePart") then
			c.Size *= sc
		end
		local y = baseY - t.bottom * sc - t.sink * height
		c:PivotTo(CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0) * t.rot)
		if c:IsA("BasePart") then
			c.Anchored = true
		end
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		c.Parent = parent
		planted += 1
		if planted % 50 == 0 then
			task.wait()
		end
	end

	local treeTpls = {}
	if cfg.Arboles then
		for _, def in cfg.ModelosArbol do
			local t = loadTemplate(def[1], def[2])
			if t then
				table.insert(treeTpls, t)
			end
		end
		if #treeTpls == 0 then
			warn("[Terreno] No hay modelos de árbol en Workspace; no pongo árboles.")
		end
	end
	local trees
	local function tree(x: number, z: number, groundY: number)
		local t = treeTpls[rng:NextInteger(1, #treeTpls)]
		place(t, x, z, groundY - 0.3, rng:NextNumber(cfg.AlturaArbolMin, cfg.AlturaArbolMax), trees)
	end
	local tpl = #treeTpls > 0

	if cfg.Estacas or tpl or cfg.Embarcaderos then
		print("[Terreno] Poniendo estacas, embarcaderos y árboles en las chinampas...")
		local stakes = Instance.new("Model")
		stakes.Name = "Estacas"
		stakes.Parent = root
		local docksM = Instance.new("Model")
		docksM.Name = "Embarcaderos"
		docksM.Parent = root
		trees = Instance.new("Model")
		trees.Name = "Arboles"
		trees.Parent = root

		local segs = b64decode(SEG_DATA)
		local wallColor = Color3.fromRGB(110, 82, 52)
		local postColor = Color3.fromRGB(128, 96, 62)
		local y0 = baseY + W - 1.5
		local y1 = baseY + top + 0.4
		local wallH = y1 - y0
		local postH = wallH + 0.8
		local d = 1.3
		local spacing = math.max(1.5, cfg.EspacioEstacas)
		local treeSpacing = math.max(8, cfg.EspacioArboles)
		local groundY = baseY + top
		local dockTop = baseY + W + 0.5

		local idx = 0
		for o = 0, buffer.len(segs) - 8, 8 do
			local dir = buffer.readu16(segs, o)
			local line = buffer.readu16(segs, o + 2)
			local a0 = buffer.readu16(segs, o + 4)
			local a1 = buffer.readu16(segs, o + 6) + 1
			local isDock = dockSeg[idx] == true
			idx += 1
			local s0, s1 = edgeStud(a0), edgeStud(a1)
			local len = s1 - s0
			local mid = (s0 + s1) / 2
			local out = (dir == 0 or dir == 2) and 1 or -1
			local alongX = dir <= 1
			local edgeLine = edgeStud(line)
			-- Punto del mundo a partir de (t a lo largo, o hacia el agua desde el borde)
			local function at(t: number, oo: number, y: number): Vector3
				if alongX then
					return Vector3.new(ox + mid + t, y, oz + edgeLine + out * oo)
				else
					return Vector3.new(ox + edgeLine + out * oo, y, oz + mid + t)
				end
			end
			local function sz(lt: number, h: number, lo: number): Vector3
				return alongX and Vector3.new(lt, h, lo) or Vector3.new(lo, h, lt)
			end

			-- Árboles
			if tpl and len >= 12 then
				local nt = math.max(1, math.floor(len / treeSpacing))
				for k = 0, nt - 1 do
					local t = -len / 2 + (k + 0.5) * (len / nt) + rng:NextNumber(-2, 2)
					if not (isDock and math.abs(t - STAIR_T) < 5) then
						local p = at(t, -3, 0)
						tree(p.X, p.Z, groundY)
					end
				end
			end

			-- Muro de tablas y palos (con hueco para la escalera del embarcadero)
			if cfg.Estacas then
				local pieces = {}
				if isDock then
					table.insert(pieces, { -len / 2 - 0.5, GAP0 })
					table.insert(pieces, { GAP1, len / 2 + 0.5 })
				else
					table.insert(pieces, { -len / 2 - 0.5, len / 2 + 0.5 })
				end
				for _, pc in pieces do
					local ta, tb = pc[1], pc[2]
					if tb - ta > 0.2 then
						part(stakes, sz(tb - ta, wallH, 1), CFrame.new(at((ta + tb) / 2, 0.5, y0 + wallH / 2)),
							Enum.Material.WoodPlanks, wallColor)
					end
				end
				local n = math.max(1, math.floor(len / spacing))
				for k = 0, n do
					local t = -len / 2 + k * (len / n)
					if not (isDock and t > GAP0 and t < GAP1) then
						part(stakes, Vector3.new(postH, d, d), CFrame.new(at(t, 0.9, y0 + postH / 2)) * UPRIGHT,
							Enum.Material.Wood, postColor, Enum.PartType.Cylinder)
					end
				end
			end

			-- Embarcadero al ras del agua con escalera
			if isDock then
				local dock = Instance.new("Model")
				dock.Name = "Embarcadero"
				dock.Parent = docksM
				local deck = part(dock, sz(DOCK_LEN, 1, DOCK_OUT - 1), CFrame.new(at(0, 1 + (DOCK_OUT - 1) / 2, dockTop - 0.5)),
					Enum.Material.WoodPlanks, WOOD)
				dock.PrimaryPart = deck
				-- Pilotes en las esquinas de afuera
				for _, t in { -DOCK_LEN / 2 + 0.6, DOCK_LEN / 2 - 0.6 } do
					part(dock, Vector3.new(6, 1.1, 1.1), CFrame.new(at(t, DOCK_OUT - 0.6, dockTop - 2.5)) * UPRIGHT,
						Enum.Material.Wood, WOOD_DARK, Enum.PartType.Cylinder)
				end
				-- Marco de puerta para que se vea desde lejos dónde está el embarcadero
				if cfg.MarcosEmbarcadero then
					local fh = (top + 10) - (W - 1.5)
					local half = STAIR_W / 2 + 0.75
					for _, sgn in { -1, 1 } do
						part(dock, sz(1.5, fh, 1.5), CFrame.new(at(STAIR_T + sgn * half, 0.5, y0 + fh / 2)),
							Enum.Material.WoodPlanks, WOOD)
					end
					part(dock, sz(STAIR_W + 4.5, 1.5, 2), CFrame.new(at(STAIR_T, 0.5, y0 + fh + 0.75)),
						Enum.Material.WoodPlanks, WOOD)
				end
				-- Escalones del borde de la chinampa al muelle
				local drop = (baseY + top) - dockTop
				local rise = drop / (STEPS + 1)
				for k = 1, STEPS do
					local stepTop = baseY + top - k * rise
					local h = stepTop - (dockTop - 1)
					part(dock, sz(STAIR_W, h, 1), CFrame.new(at(STAIR_T, (k - 1) + 0.5, stepTop - h / 2)),
						Enum.Material.WoodPlanks, WOOD_DARK)
				end
			end
		end
	end

	local function clsAt(i: number, j: number): number
		if i < 0 or j < 0 or i >= N or j >= N then
			return -1
		end
		return buffer.readu8(cls, j * N + i)
	end
	local function nearCauseway(ci: number, cj: number, r: number): boolean
		for dj = -r, r do
			for di = -r, r do
				if clsAt(ci + di, cj + dj) == CAUSEWAY then
					return true
				end
			end
		end
		return false
	end

	if tpl and cfg.ArbolesPlaza and pMaxI >= 0 then
		print("[Terreno] Poniendo árboles en la plaza...")
		local folder = Instance.new("Model")
		folder.Name = "ArbolesPlaza"
		folder.Parent = root
		trees = folder
		local ground = baseY + top + cfg.AlturaPlaza
		local inset = cs + 8 -- después de la orilla de piedra volcánica
		local x0, x1 = edgeStud(pMinI) + inset, edgeStud(pMaxI + 1) - inset
		local z0, z1 = edgeStud(pMinJ) + inset, edgeStud(pMaxJ + 1) - inset
		local sp = math.max(8, cfg.EspacioArbolesPlaza)
		local function row(ax, az, bx, bz)
			local L = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
			local n = math.max(1, math.floor(L / sp))
			for k = 0, n do
				local x, z = ax + (bx - ax) * k / n, az + (bz - az) * k / n
				local ci, cj = math.floor(x / cs), math.floor(z / cs)
				if not nearCauseway(ci, cj, 3) then
					tree(ox + x, oz + z, ground)
				end
			end
		end
		row(x0, z0, x1, z0)
		row(x1, z0, x1, z1)
		row(x1, z1, x0, z1)
		row(x0, z1, x0, z0)
	end

	if tpl and cfg.ArbolesCalzadas and cfg.Calzadas then
		print("[Terreno] Poniendo árboles en las calzadas...")
		local folder = Instance.new("Model")
		folder.Name = "ArbolesCalzadas"
		folder.Parent = root
		trees = folder
		local ground = baseY + W + cfg.AlturaCalzadas
		local cw = b64decode(CW_DATA)
		local sp = math.max(16, cfg.EspacioArbolesCalzada)
		for o = 0, buffer.len(cw) - 10, 10 do
			local axis = buffer.readu16(cw, o)
			local a0, a1 = buffer.readu16(cw, o + 2), buffer.readu16(cw, o + 4) + 1
			local c0, c1 = buffer.readu16(cw, o + 6), buffer.readu16(cw, o + 8) + 1
			local sA, sB = edgeStud(a0), edgeStud(a1)
			local sides = { edgeStud(c0) + 6, edgeStud(c1) - 6 }
			local n = math.floor((sB - sA) / sp)
			for k = 0, n do
				local a = sA + sp / 2 + k * sp
				if a < sB then
					for _, c in sides do
						local x, z
						if axis == 0 then
							x, z = c, a
						else
							x, z = a, c
						end
						local ci, cj = math.floor(x / cs), math.floor(z / cs)
						local da, db = (axis == 0) and 0 or 1, (axis == 0) and 1 or 0
						-- solo sobre la calzada firme, lejos de los puentes
						if clsAt(ci, cj) == CAUSEWAY and clsAt(ci - da, cj - db) == CAUSEWAY
							and clsAt(ci + da, cj + db) == CAUSEWAY then
							tree(ox + x, oz + z, ground)
						end
					end
				end
			end
		end
	end

	if cfg.Hojas then
		local t = loadTemplate(cfg.ModeloHojas, 0)
		if t then
			print("[Terreno] Poniendo hojas en el agua...")
			local folder = Instance.new("Model")
			folder.Name = "Hojas"
			folder.Parent = root
			-- Caja de la ciudad (chinampas) para poner la mayoría de las hojas en los canales
			local minI, minJ, maxI, maxJ = N, N, 0, 0
			for j = 0, N - 1 do
				for i = 0, N - 1 do
					if buffer.readu8(cls, j * N + i) == CHINAMPA then
						if i < minI then minI = i end
						if i > maxI then maxI = i end
						if j < minJ then minJ = j end
						if j > maxJ then maxJ = j end
					end
				end
			end
			local f = NC / N
			local count, tries = 0, 0
			while count < cfg.CantidadHojas and tries < cfg.CantidadHojas * 30 do
				tries += 1
				local i, j
				if rng:NextNumber() < 0.75 then
					i = rng:NextInteger(math.floor(minI * f), math.floor(maxI * f))
					j = rng:NextInteger(math.floor(minJ * f), math.floor(maxJ * f))
				else
					i = rng:NextInteger(0, NC - 1)
					j = rng:NextInteger(0, NC - 1)
				end
				local _, _, wt = cell(i, j)
				if wt == W then
					local x = origin.X + (i + rng:NextNumber()) * 4
					local z = origin.Z + (j + rng:NextNumber()) * 4
					local h = t.height * rng:NextNumber(0.8, 1.25)
					place(t, x, z, baseY + W - 0.05, h, folder)
					count += 1
				end
			end
		end
	end

	if cfg.Puentes and cfg.Calzadas then
		print("[Terreno] Poniendo puentes...")
		local folder = Instance.new("Model")
		folder.Name = "Puentes"
		folder.Parent = root
		local br = b64decode(BR_DATA)
		local roadTop = baseY + W + cfg.AlturaCalzadas
		local lift = math.max(0, cfg.AlturaPuentes)
		local deckTop = roadTop + lift
		local RAMP = 6
		for o = 0, buffer.len(br) - 10, 10 do
			local axis = buffer.readu16(br, o)
			local e0, e1 = edgeStud(buffer.readu16(br, o + 2)), edgeStud(buffer.readu16(br, o + 4) + 1)
			local f0, f1 = edgeStud(buffer.readu16(br, o + 6)), edgeStud(buffer.readu16(br, o + 8) + 1)
			local len = (e1 - e0) + 4 -- se apoya 2 studs en cada lado
			local wid = f1 - f0
			local am, cm = (e0 + e1) / 2, (f0 + f1) / 2
			local A = axis == 0 and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0) -- a lo largo
			local C = axis == 0 and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1) -- de lado
			local center = Vector3.new(ox, 0, oz) + A * am + C * cm
			local function sz(l, h, w)
				return axis == 0 and Vector3.new(w, h, l) or Vector3.new(l, h, w)
			end
			local bridge = Instance.new("Model")
			bridge.Name = "Puente"
			bridge.Parent = folder
			local deckCf = CFrame.new(center + Vector3.new(0, deckTop - 0.6, 0))
			local deck = part(bridge, sz(len, 1.2, wid), deckCf, Enum.Material.WoodPlanks, WOOD)
			bridge.PrimaryPart = deck
			local railOff = C * (wid / 2 - 0.5)
			part(bridge, sz(len, 3, 1), deckCf + railOff + Vector3.new(0, 2.1, 0), Enum.Material.Wood, WOOD)
			part(bridge, sz(len, 3, 1), deckCf - railOff + Vector3.new(0, 2.1, 0), Enum.Material.Wood, WOOD)
			-- Pilotes bajo el puente
			for _, sgn in { -1, 1 } do
				for _, side in { -1, 1 } do
					local p = center + A * (sgn * (len / 2 - 2.5)) + C * (side * (wid / 2 - 1.5))
					local h = deckTop - (baseY + W - 6)
					part(bridge, Vector3.new(h, 1.4, 1.4), CFrame.new(p + Vector3.new(0, deckTop - 1.2 - h / 2, 0)) * UPRIGHT,
						Enum.Material.Wood, WOOD_DARK, Enum.PartType.Cylinder)
				end
			end
			-- Rampas de la calzada al puente
			if lift > 0.05 then
				for _, sgn in { -1, 1 } do
					local towardDeck = -A * sgn
					local rc = center + A * (sgn * (len / 2 + RAMP / 2)) + Vector3.new(0, roadTop + lift / 2, 0)
					local w = Instance.new("WedgePart")
					w.Anchored = true
					w.Size = Vector3.new(wid, lift, RAMP)
					-- La cara alta de la cuña queda en +Z: apuntamos +Z hacia el puente
					w.CFrame = CFrame.lookAt(rc, rc - towardDeck)
					w.Material = Enum.Material.WoodPlanks
					w.Color = WOOD
					w.CanTouch = false
					w.Parent = bridge
					made += 1
				end
			end
		end
	end

	root.Parent = workspace
	print(string.format("[Terreno] Detalles listos: %d partes y %d modelos clonados", made, planted))
end
