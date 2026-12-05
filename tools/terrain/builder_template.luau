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
	      Arboles = true,         -- ahuejotes delgados en los bordes de las chinampas
	      EspacioArboles = 32,    -- studs entre árboles (más chico = más partes)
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
	Arboles = true, -- ahuejotes delgados en hilera en los bordes de las chinampas
	EspacioArboles = 32, -- studs entre árboles (más chico = más partes)
	MaterialPlaza = Enum.Material.Pavement, -- piso de piedra de la plaza mayor
	BorrarTerrenoAntes = true,
	ChunkCeldas = 32, -- celdas de 4 studs por bloque
}

local N = 768 -- celdas de clase (4 studs)
local NH = 384 -- muestras de altura (8 studs)

local LAKE, LAND, CHINAMPA, PLAZA, RIVER, CAUSEWAY = 0, 1, 2, 3, 4, 5

local CLS_DATA = "__CLS_DATA__"
local H_DATA = "__H_DATA__"
local SEG_DATA = "__SEG_DATA__" -- bordes de chinampa: dir, linea, a0, a1 (uint16)
local BR_DATA = "__BR_DATA__" -- puentes: eje, a0, a1, c0, c1 (uint16)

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
	local t0 = os.clock()
	print("[Terreno] Decodificando datos...")
	local cls = decodeClasses()
	local hb = b64decode(H_DATA)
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
			return top, cfg.MaterialPlaza, nil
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
	-- Detalles: estacas de madera y puentes
	----------------------------------------------------------------
	local old = workspace:FindFirstChild("TenochtitlanDetalles")
	if old then
		old:Destroy()
	end
	if not (cfg.Estacas or cfg.Arboles or (cfg.Puentes and cfg.Calzadas)) then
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

	if cfg.Estacas or cfg.Arboles then
		print("[Terreno] Poniendo estacas y árboles en las chinampas...")
		local folder = Instance.new("Model")
		folder.Name = "Estacas"
		folder.Parent = root
		local trees = Instance.new("Model")
		trees.Name = "Arboles"
		trees.Parent = root
		local rng = Random.new(1521)
		local trunkColor = Color3.fromRGB(92, 78, 62)
		local leafColors = { Color3.fromRGB(78, 112, 52), Color3.fromRGB(92, 124, 60), Color3.fromRGB(70, 100, 48) }
		local groundY = baseY + top
		local treeSpacing = math.max(8, cfg.EspacioArboles)
		-- Ahuejote: tronco delgado y alto con copa angosta en columna (3 partes)
		local function tree(x: number, z: number)
			local hgt = rng:NextNumber(30, 44)
			local tw = rng:NextNumber(1.1, 1.6)
			part(trees, Vector3.new(hgt, tw, tw), CFrame.new(x, groundY + hgt / 2 - 0.5, z) * CFrame.Angles(0, 0, math.rad(90)),
				Enum.Material.Wood, trunkColor, Enum.PartType.Cylinder)
			local leaf = leafColors[rng:NextInteger(1, #leafColors)]
			local crownH = hgt * rng:NextNumber(0.55, 0.7)
			local cw = rng:NextNumber(4.5, 6.5)
			local cy = groundY + hgt - crownH / 2 - 1
			part(trees, Vector3.new(crownH, cw, cw), CFrame.new(x, cy, z) * CFrame.Angles(0, 0, math.rad(90)),
				Enum.Material.LeafyGrass, leaf, Enum.PartType.Cylinder)
			part(trees, Vector3.new(crownH * 0.45, cw * 0.7, cw * 0.7), CFrame.new(x, cy + crownH * 0.5, z) * CFrame.Angles(0, 0, math.rad(90)),
				Enum.Material.LeafyGrass, leaf, Enum.PartType.Cylinder)
		end
		local segs = b64decode(SEG_DATA)
		local wallColor = Color3.fromRGB(110, 82, 52)
		local postColor = Color3.fromRGB(128, 96, 62)
		local y0 = baseY + W - 1.5
		local y1 = baseY + top + 0.4
		local wallH = y1 - y0
		local postH = wallH + 0.8
		local d = 1.3
		local spacing = math.max(1.5, cfg.EspacioEstacas)
		local upright = CFrame.Angles(0, 0, math.rad(90)) -- cilindro de pie
		for o = 0, buffer.len(segs) - 8, 8 do
			local dir = buffer.readu16(segs, o)
			local line = buffer.readu16(segs, o + 2)
			local a0 = buffer.readu16(segs, o + 4)
			local a1 = buffer.readu16(segs, o + 6) + 1
			local s0, s1 = edgeStud(a0), edgeStud(a1)
			local len = s1 - s0
			local mid = (s0 + s1) / 2
			local out = (dir == 0 or dir == 2) and 1 or -1
			local edge = edgeStud(line) + out * 0.5
			local cx, cz, alongX
			if dir <= 1 then
				cx, cz, alongX = ox + mid, oz + edge, true
			else
				cx, cz, alongX = ox + edge, oz + mid, false
			end
			if cfg.Arboles and len >= 12 then
				-- hilera de árboles 2.5 studs adentro del borde
				local nt = math.max(1, math.floor(len / treeSpacing))
				for k = 0, nt - 1 do
					local t = -len / 2 + (k + 0.5) * (len / nt) + rng:NextNumber(-2, 2)
					local inX, inZ = cx, cz
					if alongX then
						inX += t
						inZ -= out * 3
					else
						inZ += t
						inX -= out * 3
					end
					tree(inX, inZ)
				end
			end
			if not cfg.Estacas then
				continue
			end
			local size = alongX and Vector3.new(len + 1, wallH, 1) or Vector3.new(1, wallH, len + 1)
			part(folder, size, CFrame.new(cx, y0 + wallH / 2, cz), Enum.Material.WoodPlanks, wallColor)
			local n = math.max(1, math.floor(len / spacing))
			for k = 0, n do
				local t = -len / 2 + k * (len / n)
				local px, pz = cx, cz
				if alongX then
					px += t
					pz += out * 0.4
				else
					pz += t
					px += out * 0.4
				end
				part(folder, Vector3.new(postH, d, d), CFrame.new(px, y0 + postH / 2, pz) * upright,
					Enum.Material.Wood, postColor, Enum.PartType.Cylinder)
			end
		end
	end

	if cfg.Puentes and cfg.Calzadas then
		print("[Terreno] Poniendo puentes...")
		local folder = Instance.new("Model")
		folder.Name = "Puentes"
		folder.Parent = root
		local br = b64decode(BR_DATA)
		local deckColor = Color3.fromRGB(120, 88, 56)
		local deckTop = baseY + W + cfg.AlturaCalzadas
		for o = 0, buffer.len(br) - 10, 10 do
			local axis = buffer.readu16(br, o)
			local a0 = buffer.readu16(br, o + 2)
			local a1 = buffer.readu16(br, o + 4) + 1
			local c0 = buffer.readu16(br, o + 6)
			local c1 = buffer.readu16(br, o + 8) + 1
			local len = edgeStud(a1) - edgeStud(a0) + 2 * cs -- se apoya una celda en cada lado
			local wid = edgeStud(c1) - edgeStud(c0)
			local am, cm = (edgeStud(a0) + edgeStud(a1)) / 2, (edgeStud(c0) + edgeStud(c1)) / 2
			local bridge = Instance.new("Model")
			bridge.Name = "Puente"
			bridge.Parent = folder
			local cx, cz, sizeDeck, railOff
			if axis == 0 then -- norte-sur: a = fila (z), c = columna (x)
				cx, cz = ox + cm, oz + am
				sizeDeck = Vector3.new(wid, 1.2, len)
				railOff = Vector3.new(wid / 2 - 0.5, 0, 0)
			else
				cx, cz = ox + am, oz + cm
				sizeDeck = Vector3.new(len, 1.2, wid)
				railOff = Vector3.new(0, 0, wid / 2 - 0.5)
			end
			local deckCf = CFrame.new(cx, deckTop - 0.6, cz)
			local deck = part(bridge, sizeDeck, deckCf, Enum.Material.WoodPlanks, deckColor)
			bridge.PrimaryPart = deck
			local railSize = axis == 0 and Vector3.new(1, 3, len) or Vector3.new(len, 3, 1)
			part(bridge, railSize, deckCf + railOff + Vector3.new(0, 2.1, 0), Enum.Material.Wood, deckColor)
			part(bridge, railSize, deckCf - railOff + Vector3.new(0, 2.1, 0), Enum.Material.Wood, deckColor)
		end
	end

	root.Parent = workspace
	print(string.format("[Terreno] Detalles listos: %d partes", made))
end
