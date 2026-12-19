--!nocheck
-- CanteraBuilder: construye con Terrain la Gran Cantera de Iztapalapa y ordena
-- Iztapalapa (plaza del muelle, camino real, campamento, arroyo y pozas).
--
-- Solo para usarse en Studio (modo edición, SIN Play), desde la barra de comandos:
--   require(game.ServerScriptService.Server.Util.CanteraBuilder).Build()
-- Opciones: Build({ Fase = "Cantera" | "Iztapalapa" | "Todo", Repaint = true })  (por defecto "Todo")
-- v2 (16-dic): pisos hondos, montones y materiales nuevos: Build({ Fase = "Cantera", Repaint = true })
--
-- Solo reescribe las columnas de terreno que cambian (lee el terreno actual, no lo borra),
-- conserva el agua que ya había y se puede correr dos veces sin dañar nada.
-- Coordenadas del mundo en studs, voxeles de 4 studs, origen del mapa en (-5376, -5376).
-- Plano y fórmulas de referencia en Python: /mnt/project-files/cantera/scripts/design.py

local Workspace = game:GetService("Workspace")

local M = {}

----------------------------------------------------------------------
-- Parámetros
----------------------------------------------------------------------
local F = 52 -- nivel del piso de la cantera (el lago está a 48)
local H = 12 -- alto de cada banco
local P = 34 -- ancho de banco (escalón + pared)
local OX, OZ = 2000, 4220 -- centro del piso
local ANG = math.rad(30) -- eje: de la boca hacia el muro del fondo (el cerro sube al SE)
local A, B = 260, 210 -- semiejes del piso
local COR_LEN, COR_W = 300, 56 -- corredor de entrada
local POND = { u = 60, v = -70, r = 55, depth = 16, water = 49 }
local RAMP_W, RAMP_G, RAMP_K = 24, 0.055, 0.33
local PHI0, PHI1 = math.rad(168), math.rad(-75)
local RAMP_N = 400
local CA, SA = math.cos(ANG), math.sin(ANG)

local STRATA = {
	Enum.Material.Limestone,
	Enum.Material.Sandstone,
	Enum.Material.Basalt,
	Enum.Material.Rock,
	Enum.Material.Slate,
	Enum.Material.Sandstone,
}

-- Iztapalapa (plano v1)
local STREAM = {
	{ 1640, 4205 }, { 1590, 4165 }, { 1545, 4120 }, { 1500, 4070 }, { 1470, 4030 }, { 1452, 3998 },
	{ 1440, 3985 }, { 1420, 3968 }, { 1400, 3951 }, { 1380, 3934 }, { 1352, 3928 }, { 1326, 3926 },
}
local POOLS = { { 1440, 3985 }, { 1420, 3968 }, { 1400, 3951 }, { 1380, 3934 } }
local ROAD = {
	{ 1262, 3990 }, { 1340, 4010 }, { 1470, 4022 }, { 1540, 4005 }, { 1600, 3995 },
	{ 1700, 4050 }, { 1775, 4092 }, { 1830, 4130 },
}
-- Plazas: centro, medio ancho, medio largo, nivel, margen de mezcla
local PLATFORMS = {
	{ name = "Muelle", cx = 1392, cz = 3896, hx = 35, hz = 28, L = 52, margin = 10 },
	{ name = "Campamento", cx = 1650, cz = 4120, hx = 45, hz = 35, L = 64, margin = 12 },
}

----------------------------------------------------------------------
-- Matemáticas
----------------------------------------------------------------------
local function clamp01(t)
	if t < 0 then
		return 0
	elseif t > 1 then
		return 1
	end
	return t
end

local function smooth(t)
	t = clamp01(t)
	return t * t * (3 - 2 * t)
end

local function noise(x, z)
	return (
		math.sin(x * 0.045 + 1.1) * math.cos(z * 0.037 + 0.3)
		+ 0.6 * math.sin(x * 0.11 + z * 0.09 + 2.0)
		+ 0.35 * math.sin(x * 0.23 - z * 0.19)
	) / 1.95
end

local function wob(phi)
	return 1 + 0.10 * math.sin(3 * phi + 1.3) + 0.06 * math.sin(5 * phi + 0.4) + 0.04 * math.sin(8 * phi + 2.1)
end

local function toUV(x, z)
	local dx, dz = x - OX, z - OZ
	return dx * CA + dz * SA, -dx * SA + dz * CA
end

-- distancia radial (studs) desde el borde del piso; negativa adentro
local function pitDist(u, v)
	local rho = math.sqrt((u / A) ^ 2 + (v / B) ^ 2)
	local phi = math.atan2(v / B, u / A)
	local w = wob(phi)
	rho = rho / w
	local rl = A * B / math.sqrt((B * math.cos(phi)) ^ 2 + (A * math.sin(phi)) ^ 2) * w
	return (rho - 1) * rl
end

local function corridorDist(u, v)
	local du = math.max(math.max(-A - COR_LEN - u, u - (-A + 30)), 0)
	local dv = math.max(math.abs(v) - COR_W / 2, 0)
	return math.sqrt(du * du + dv * dv)
end

local function terraces(d)
	local q = math.max(d, 0) / P
	local k = math.floor(q)
	local fr = q - k
	return F + H * (k + smooth((fr - 0.80) / 0.20))
end

-- Rampa de acarreo en espiral (tabla de puntos en coordenadas u,v)
local RAMP_U, RAMP_V, RAMP_Z = table.create(RAMP_N), table.create(RAMP_N), table.create(RAMP_N)
do
	local s = 0
	local pu, pv
	for i = 1, RAMP_N do
		local ph = PHI0 + (PHI1 - PHI0) * (i - 1) / (RAMP_N - 1)
		local z = F + RAMP_G * s
		local dr = (z - F) / RAMP_K
		local w = wob(ph)
		local bx, by = A * math.cos(ph) * w, B * math.sin(ph) * w
		local nx, ny = A * math.cos(ph), B * math.sin(ph)
		local nl = math.sqrt(nx * nx + ny * ny)
		local pu2, pv2 = bx + nx / nl * dr, by + ny / nl * dr
		if pu then
			s += math.sqrt((pu2 - pu) ^ 2 + (pv2 - pv) ^ 2)
		end
		pu, pv = pu2, pv2
		RAMP_U[i], RAMP_V[i], RAMP_Z[i] = pu2, pv2, F + RAMP_G * s
	end
end

local function rampNearest(u, v)
	local best, bi = math.huge, 1
	for i = 1, RAMP_N do
		local du, dv = u - RAMP_U[i], v - RAMP_V[i]
		local d2 = du * du + dv * dv
		if d2 < best then
			best, bi = d2, i
		end
	end
	return math.sqrt(best), bi
end

local function distSeg(px, pz, ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local t = 0
	if l2 > 0 then
		t = clamp01(((px - ax) * dx + (pz - az) * dz) / l2)
	end
	local qx, qz = ax + t * dx, az + t * dz
	return math.sqrt((px - qx) ^ 2 + (pz - qz) ^ 2)
end

local function distPoly(px, pz, poly)
	local best = math.huge
	for i = 1, #poly - 1 do
		local d = distSeg(px, pz, poly[i][1], poly[i][2], poly[i + 1][1], poly[i + 1][2])
		if d < best then
			best = d
		end
	end
	return best
end

----------------------------------------------------------------------
-- Editores: dicen cómo cambia cada columna
--   height(x, z, yold) -> Y nuevo, etiqueta   (etiqueta nil = no tocar)
--   mat(tag, y, depth, slope, x, z) -> Enum.Material
--   water(tag, Y, x, z, yold) -> tope del agua o nil  (opcional; por defecto conserva el agua vieja)
----------------------------------------------------------------------
local Pit = {}

-- v2: pisos hondos (dos tajos con escalones hacia abajo), rampas, montones de escombro
local REPAINT = false -- true: vuelve a pintar columnas ya cortadas (cambio de materiales)
local TAJO_A = { u = 110, v = 70, a = 130, b = 95, step = 30, levels = 3 } -- pisos a Y 40, 28 y 16
local TAJO_B = { u = -115, v = -85, r = 75, step = 30, levels = 1 } -- un piso a Y 40
local INNER_RAMPS = {
	-- ruta en (u,v), cota inicial, pendiente de bajada, cota mínima
	{ path = { { -45, 98 }, { 60, 98 }, { 150, 104 }, { 235, 80 } }, z0 = 52, g = 0.15, zmin = 16 },
	{ path = { { -205, -85 }, { -140, -85 }, { -100, -85 } }, z0 = 52, g = 0.15, zmin = 40 },
}
local MOUNDS = { -- u, v, radio, alto
	{ -150, 110, 34, 9 }, { -60, 170, 28, 7 }, { 30, 160, 24, 6 }, { 210, -40, 30, 8 },
	{ 170, -140, 36, 10 }, { 90, -170, 26, 7 }, { -40, -150, 28, 7 }, { -200, 10, 26, 6 },
	{ 245, 150, 22, 6 }, { -220, -150, 24, 6 },
}
do
	for _, r in ipairs(INNER_RAMPS) do
		local cum, tot = { 0 }, 0
		for i = 1, #r.path - 1 do
			local du, dv = r.path[i + 1][1] - r.path[i][1], r.path[i + 1][2] - r.path[i][2]
			tot += math.sqrt(du * du + dv * dv)
			cum[i + 1] = tot
		end
		r.cum = cum
	end
end

local function stepFn(q) -- escalón con pared casi vertical al final de cada tramo
	local k = math.floor(q)
	local fr = q - k
	return k + smooth((fr - 0.80) / 0.20)
end

local function innerRamp(r, u, v)
	local best, bs = math.huge, 0
	for i = 1, #r.path - 1 do
		local ax, ay, bx, by = r.path[i][1], r.path[i][2], r.path[i + 1][1], r.path[i + 1][2]
		local dx, dy = bx - ax, by - ay
		local l2 = dx * dx + dy * dy
		local t = clamp01(((u - ax) * dx + (v - ay) * dy) / l2)
		local qx, qy = ax + t * dx, ay + t * dy
		local d = math.sqrt((u - qx) ^ 2 + (v - qy) ^ 2)
		if d < best then
			best, bs = d, r.cum[i] + t * math.sqrt(l2)
		end
	end
	return best, math.max(r.z0 - r.g * bs, r.zmin)
end

function Pit.height(x, z, yold)
	local u, v = toUV(x, z)
	local d1 = pitDist(u, v)
	local d2 = corridorDist(u, v)
	local d = math.min(d1, d2)
	local fl = F
	if u < -A then
		fl = F + math.min((-A - u) * 0.06, 20)
	end
	local T
	local tag
	if d <= 0 then
		T = fl
		tag = "floor"
	else
		T = terraces(d) + noise(x, z) * 1.2
		tag = "bench"
	end
	local sA, sB = -1, -1
	local mound = 0
	if d <= 0 then
		-- laguna
		local pd = math.sqrt((u - POND.u) ^ 2 + (v - POND.v) ^ 2)
		if pd < POND.r then
			local pond = F - POND.depth * smooth(1 - pd / POND.r)
			if pond < T then
				T = pond
			end
		end
		-- tajo A (elíptico, 3 pisos hacia abajo)
		local ra = math.sqrt(((u - TAJO_A.u) / TAJO_A.a) ^ 2 + ((v - TAJO_A.v) / TAJO_A.b) ^ 2)
		local pha = math.atan2((v - TAJO_A.v) / TAJO_A.b, (u - TAJO_A.u) / TAJO_A.a)
		ra = ra / (1 + 0.07 * math.sin(4 * pha + 0.5))
		sA = (1 - ra) * 0.5 * (TAJO_A.a + TAJO_A.b)
		if sA > 0 then
			local TA = F - H * math.min(TAJO_A.levels, stepFn(sA / TAJO_A.step))
			if TA < T then
				T, tag = TA, "tajo"
			end
		end
		-- tajo B (redondo, 1 piso)
		local rb = math.sqrt((u - TAJO_B.u) ^ 2 + (v - TAJO_B.v) ^ 2)
		sB = TAJO_B.r - rb
		if sB > 0 then
			local TB = F - H * math.min(TAJO_B.levels, stepFn(sB / TAJO_B.step))
			if TB < T then
				T, tag = TB, "tajo"
			end
		end
		-- rampas interiores hacia los pisos hondos
		for _, r in ipairs(INNER_RAMPS) do
			local dm, zr = innerRamp(r, u, v)
			local w = 1 - smooth((dm - 11) / 8)
			if w > 0 then
				T = T + (zr - T) * w
				if w > 0.6 then
					tag = "ramp"
				end
			end
		end
		-- montones de escombro (se suman sobre el piso)
		if tag == "floor" and pd > POND.r + 8 and sA < -8 and sB < -8 then
			for _, m in ipairs(MOUNDS) do
				local dm = math.sqrt((u - m[1]) ^ 2 + (v - m[2]) ^ 2)
				if dm < m[3] then
					local h = m[4] * smooth(1 - dm / m[3]) ^ 0.8 * (0.85 + 0.15 * noise(x * 3, z * 3))
					if h > mound then
						mound = h
					end
				end
			end
		end
	end
	local Y = math.min(yold, T)
	-- rampa de acarreo en espiral (solo cerca del hoyo)
	if d < 270 then
		local dm, idx = rampNearest(u, v)
		local w = 1 - smooth((dm - RAMP_W / 2) / 9)
		if w > 0 then
			Y = math.min(yold, w * RAMP_Z[idx] + (1 - w) * T)
			if w > 0.6 then
				tag = "ramp"
			end
		end
	end
	if mound > 0.3 and tag == "floor" then
		Y = Y + mound
		tag = "mound"
	end
	local changed = Y < yold - 0.4 or (REPAINT and (T - yold) <= 0.6 and Y <= yold + 0.4)
	if mound > 0.3 and Y > yold + 0.4 then
		changed = true
	end
	if not changed then
		return yold, nil
	end
	if tag == "floor" and Y < POND.water then
		tag = "pond"
	end
	return Y, tag
end

function Pit.mat(tag, y, depth, slope, x, z)
	local strata = STRATA[(math.floor((y - F) / H + 0.3) % 6) + 1]
	if tag == "ramp" then
		if depth < 6 then
			return Enum.Material.Cobblestone
		end
		return strata
	elseif tag == "pond" then
		if depth < 8 then
			return Enum.Material.Mud
		end
		return Enum.Material.Rock
	elseif tag == "mound" then
		if depth < 5 then
			return (noise(x * 2, z * 2) > 0.1) and Enum.Material.Rock or Enum.Material.Slate
		end
		return Enum.Material.Ground
	elseif tag == "floor" or tag == "tajo" then
		if depth < 6 then
			local n = noise(x, z)
			local n2 = math.sin(x * 0.31) * math.cos(z * 0.27) + 0.5 * math.sin(x * 0.7 + z * 0.55)
			if n2 > 1.0 then
				return Enum.Material.Slate
			elseif n > 0.5 then
				return Enum.Material.Mud
			elseif n < -0.45 then
				return Enum.Material.Rock
			end
			return Enum.Material.Ground
		end
		return strata
	else -- bench
		if depth < 4 and slope < 0.45 then
			return Enum.Material.Ground
		end
		return strata
	end
end

function Pit.water(tag, Y)
	if tag == "pond" and Y < POND.water then
		return POND.water
	end
	return nil
end

-- Plazas, camino y campamento
local Town = {}

function Town.height(x, z, yold)
	local bestY, tag = yold, nil
	for _, p in ipairs(PLATFORMS) do
		local dx = math.abs(x - p.cx) - p.hx
		local dz = math.abs(z - p.cz) - p.hz
		local dist = math.sqrt(math.max(dx, 0) ^ 2 + math.max(dz, 0) ^ 2)
		if dist < p.margin then
			local w = 1 - smooth(dist / p.margin)
			local Y = yold + (p.L - yold) * w
			if dist <= 0 then
				tag = "plaza_" .. p.name
				bestY = p.L
			elseif tag == nil then
				tag = "apron"
				bestY = Y
			end
		end
	end
	if tag == nil or tag == "apron" then
		local dr = distPoly(x, z, ROAD)
		if dr < 7.5 then
			tag = "road"
		end
	end
	return bestY, tag
end

function Town.mat(tag, y, depth, slope, x, z)
	if tag == "plaza_Muelle" then
		if depth < 3 then
			if (math.floor(x / 8) + math.floor(z / 8)) % 5 == 0 then
				return Enum.Material.Pavement
			end
			return Enum.Material.Cobblestone
		end
		return Enum.Material.Ground
	elseif tag == "plaza_Campamento" then
		if depth < 3 then
			local dx, dz = x - 1650, z - 4120
			if dx * dx + dz * dz < 100 then
				return Enum.Material.Pavement
			end
			return Enum.Material.Ground
		end
		return Enum.Material.Ground
	elseif tag == "road" then
		if depth < 3 then
			return Enum.Material.Cobblestone
		end
		return Enum.Material.Ground
	end
	return Enum.Material.Ground
end

-- Arroyo del Oro y pozas
local Water = {}

function Water.height(x, z, yold)
	local Y, tag = yold, nil
	local ds = distPoly(x, z, STREAM)
	if ds < 8 then
		local w = 1 - smooth((ds - 3) / 5)
		local y2 = yold - 4 * w
		if y2 < Y then
			Y = y2
			tag = ds < 4 and "stream" or "streambank"
		end
	end
	for _, c in ipairs(POOLS) do
		local d = math.sqrt((x - c[1]) ^ 2 + (z - c[2]) ^ 2)
		if d < 19 then
			local w = 1 - smooth((d - 9) / 10)
			local y2 = yold - 6 * w
			if y2 < Y then
				Y = y2
				tag = d < 10 and "pool" or "streambank"
			end
		end
	end
	return Y, tag
end

function Water.mat(tag, y, depth, slope, x, z)
	if tag == "pool" or tag == "stream" then
		if depth < 3 then
			return Enum.Material.Sand
		end
		return Enum.Material.Mud
	end
	return Enum.Material.Ground
end

function Water.water(tag, Y, x, z, yold)
	if tag == "pool" or tag == "stream" then
		return yold - 1.5
	end
	return nil
end

----------------------------------------------------------------------
-- Motor: recorre una zona por bloques y reescribe solo las columnas editadas
----------------------------------------------------------------------
local AIR, WATER = Enum.Material.Air, Enum.Material.Water
local NY = 64 -- 256 studs de alto
local CH = 32 -- celdas por bloque (128 studs)

local function runRegion(label, minX, minZ, maxX, maxZ, editor)
	local terrain = Workspace.Terrain
	local nxTotal = math.ceil((maxX - minX) / 4)
	local nzTotal = math.ceil((maxZ - minZ) / 4)
	local edited, chunksWritten = 0, 0
	local total = math.ceil(nxTotal / CH) * math.ceil(nzTotal / CH)
	local done = 0
	for cj = 0, nzTotal - 1, CH do
		for ci = 0, nxTotal - 1, CH do
			local nx = math.min(CH, nxTotal - ci)
			local nz = math.min(CH, nzTotal - cj)
			-- región con 1 celda extra por lado para calcular pendientes
			local rx0 = minX + (ci - 1) * 4
			local rz0 = minZ + (cj - 1) * 4
			local rnx, rnz = nx + 2, nz + 2
			local region = Region3.new(
				Vector3.new(rx0, 0, rz0),
				Vector3.new(rx0 + rnx * 4, NY * 4, rz0 + rnz * 4)
			)
			local mats, occs = terrain:ReadVoxels(region, 4)
			-- alturas viejas y nuevas
			local Yn, Tag, Yold, Wold = {}, {}, {}, {}
			for ix = 1, rnx do
				local yn, tg, yo, wo = {}, {}, {}, {}
				for iz = 1, rnz do
					local x = rx0 + (ix - 1) * 4 + 2
					local z = rz0 + (iz - 1) * 4 + 2
					local ytop, wtop = 0, nil
					for k = NY, 1, -1 do
						local m = mats[ix][k][iz]
						if m ~= AIR then
							local o = occs[ix][k][iz]
							if m == WATER then
								if wtop == nil then
									wtop = (k - 1) * 4 + o * 4
								end
							else
								ytop = (k - 1) * 4 + o * 4
								break
							end
						end
					end
					yo[iz], wo[iz] = ytop, wtop
					local Y, t = editor.height(x, z, ytop)
					yn[iz], tg[iz] = Y, t
				end
				Yn[ix], Tag[ix], Yold[ix], Wold[ix] = yn, tg, yo, wo
			end
			-- reescribir columnas
			local any = false
			for ix = 2, nx + 1 do
				for iz = 2, nz + 1 do
					local tag = Tag[ix][iz]
					if tag then
						any = true
						edited += 1
						local Y = Yn[ix][iz]
						local x = rx0 + (ix - 1) * 4 + 2
						local z = rz0 + (iz - 1) * 4 + 2
						local sx = (Yn[ix + 1][iz] - Yn[ix - 1][iz]) / 8
						local sz = (Yn[ix][iz + 1] - Yn[ix][iz - 1]) / 8
						local slope = math.sqrt(sx * sx + sz * sz)
						local wt
						if editor.water then
							wt = editor.water(tag, Y, x, z, Yold[ix][iz])
						end
						if wt == nil and Wold[ix][iz] and Wold[ix][iz] > Y then
							wt = Wold[ix][iz]
						end
						for k = 1, NY do
							local ybot = (k - 1) * 4
							local occ = (Y - ybot) / 4
							local m, o
							if occ >= 1 then
								m, o = editor.mat(tag, ybot + 2, Y - (ybot + 2), slope, x, z), 1
							elseif occ > 0 then
								if wt and wt > Y + 1 and occ < 0.5 then
									m, o = WATER, math.min(1, (wt - ybot) / 4)
								else
									m, o = editor.mat(tag, Y, 0, slope, x, z), occ
								end
							elseif wt and wt > ybot then
								m, o = WATER, math.min(1, (wt - ybot) / 4)
							else
								m, o = AIR, 0
							end
							mats[ix][k][iz], occs[ix][k][iz] = m, o
						end
					end
				end
			end
			if any then
				-- escribir solo el bloque interior
				local wm, wo = table.create(nx), table.create(nx)
				for ix = 1, nx do
					local mx, ox = table.create(NY), table.create(NY)
					for k = 1, NY do
						local my, oy = table.create(nz), table.create(nz)
						for iz = 1, nz do
							my[iz] = mats[ix + 1][k][iz + 1]
							oy[iz] = occs[ix + 1][k][iz + 1]
						end
						mx[k], ox[k] = my, oy
					end
					wm[ix], wo[ix] = mx, ox
				end
				local wreg = Region3.new(
					Vector3.new(minX + ci * 4, 0, minZ + cj * 4),
					Vector3.new(minX + (ci + nx) * 4, NY * 4, minZ + (cj + nz) * 4)
				)
				terrain:WriteVoxels(wreg, 4, wm, wo)
				chunksWritten += 1
			end
			done += 1
			if done % 5 == 0 then
				print(string.format("[Cantera] %s: %d/%d bloques", label, done, total))
			end
			task.wait()
		end
	end
	print(string.format("[Cantera] %s listo: %d columnas editadas en %d bloques", label, edited, chunksWritten))
	return edited
end

-- Avisa si hay piezas encima de la zona que se va a cortar (podrían quedar flotando)
local function warnParts(minX, minZ, maxX, maxZ, label)
	local cf = CFrame.new((minX + maxX) / 2, 120, (minZ + maxZ) / 2)
	local size = Vector3.new(maxX - minX, 260, maxZ - minZ)
	local parts = Workspace:GetPartBoundsInBox(cf, size)
	local n, names = 0, {}
	for _, p in ipairs(parts) do
		if not p:IsA("Terrain") then
			n += 1
			if #names < 8 then
				table.insert(names, p:GetFullName())
			end
		end
	end
	if n > 0 then
		warn(string.format("[Cantera] %s: hay %d piezas dentro de la zona (revisa que no queden flotando): %s", label, n, table.concat(names, " | ")))
	end
end

----------------------------------------------------------------------
-- API
----------------------------------------------------------------------
function M.Build(opts)
	opts = opts or {}
	local fase = opts.Fase or "Todo"
	local t0 = os.clock()
	REPAINT = opts.Repaint == true
	if fase == "Cantera" or fase == "Todo" then
		warnParts(1480, 3860, 2760, 4720, "Cantera")
		runRegion("Cantera", 1480, 3860, 2760, 4720, Pit)
	end
	if fase == "Iztapalapa" or fase == "Todo" then
		warnParts(1250, 3840, 1860, 4240, "Iztapalapa")
		runRegion("Plazas y camino", 1240, 3840, 1860, 4240, Town)
		runRegion("Arroyo y pozas", 1300, 3900, 1680, 4240, Water)
	end
	print(string.format("[Cantera] Terminado en %.1f s. Guarda el lugar.", os.clock() - t0))
end

-- Altura y etiqueta en un punto (para pruebas): require(...).Probe(2000, 4220)
function M.Probe(x, z)
	local terrain = Workspace.Terrain
	local region = Region3.new(Vector3.new(x - 2, 0, z - 2), Vector3.new(x + 2, NY * 4, z + 2)):ExpandToGrid(4)
	local mats, occs = terrain:ReadVoxels(region, 4)
	local ytop = 0
	for k = NY, 1, -1 do
		if mats[1][k][1] ~= AIR and mats[1][k][1] ~= WATER then
			ytop = (k - 1) * 4 + occs[1][k][1] * 4
			break
		end
	end
	local Y, tag = Pit.height(x, z, ytop)
	print(string.format("[Cantera] (%d,%d) terreno actual %.1f; la cantera lo dejaría en %.1f (%s)", x, z, ytop, Y, tostring(tag)))
end

return M
