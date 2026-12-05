--[[
	RecintoSagrado
	Construye el recinto sagrado de la plaza mayor de Tenochtitlan con Parts.
	Se corre una vez en Studio (no en el juego) y deja todo dentro del modelo
	Workspace.RecintoSagrado. Si ya existe, lo borra y lo vuelve a construir.

	Uso (barra "Ejecutar un comando" de Studio):
	    require(game.ServerStorage.RecintoSagrado)()

	La plaza la genera el script de terreno (tools/terrain). Este script calcula
	dónde quedó la plaza con los mismos números, así que si usaste otra Escala
	o Centro en el terreno, pásalos aquí también:
	    require(game.ServerStorage.RecintoSagrado)({ Escala = 3.5, Centro = Vector3.new(0, 0, 0) })

	Contenido: Templo Mayor, coatepantli (muro de serpientes) con 4 entradas,
	templo redondo de Quetzalcóatl, juego de pelota, Calmécac, altar de ofrendas,
	templos menores, plataformas, braseros, estandartes, palacio del Emperador
	con sala del trono, y las etiquetas del MVP (ThroneSpawn, CitySpawn,
	JobBoard, JobSpot, CityZone).
]]

local CollectionService = game:GetService("CollectionService")

local DEFAULTS = {
	-- Deben coincidir con los del terreno
	Centro = Vector3.new(0, 0, 0),
	Escala = 3.5,
	NivelAgua = 48,
	AlturaChinampas = 4,
	AlturaPlaza = 3,
	-- Qué construir
	Palacio = true,
	JuegoDePelota = true,
	Calmecac = true,
	TemplosMenores = true,
	Braseros = true,
	Luces = true, -- PointLight en los braseros
	Fuego = true, -- Fire en los braseros
	PelotaSuelta = true, -- pelota sin anclar en el juego de pelota
	Etiquetas = true, -- etiquetas de CollectionService del MVP
	-- Tamaño
	MitadMuro = 400, -- distancia del centro al muro de serpientes (studs)
}

-- Celdas de la rejilla de 768 del terreno (ver tools/terrain/generate.py)
local N = 768
local PLAZA_COL0, PLAZA_COL1 = 416, 527
local PLAZA_ROW0, PLAZA_ROW1 = 368, 480
local CALZ_NS_COL0, CALZ_NS_COL1 = 468, 473 -- calzadas norte y sur
local CALZ_O_ROW0, CALZ_O_ROW1 = 421, 426 -- calzada oeste

----------------------------------------------------------------
-- Colores y materiales
----------------------------------------------------------------
local rgb = Color3.fromRGB
local C = {
	Estuco = rgb(232, 224, 204),
	Piedra = rgb(196, 186, 162),
	PiedraOscura = rgb(150, 140, 122),
	Piso = rgb(214, 205, 182),
	Camino = rgb(160, 150, 132),
	Basalto = rgb(72, 68, 66),
	Rojo = rgb(168, 48, 38),
	Azul = rgb(58, 112, 172),
	Turquesa = rgb(38, 150, 150),
	Ocre = rgb(206, 150, 62),
	Oro = rgb(232, 182, 58),
	Verde = rgb(40, 132, 72),
	Negro = rgb(38, 34, 34),
	Madera = rgb(118, 80, 46),
	Paja = rgb(204, 172, 104),
	Flor = rgb(246, 140, 22),
	Rosa = rgb(214, 92, 128),
	Barro = rgb(158, 82, 52),
	Serpiente = rgb(96, 124, 84),
	Blanco = rgb(244, 240, 230),
	Pasto = rgb(84, 140, 60),
	Agua = rgb(40, 120, 150),
}
local M = Enum.Material
local LIME, SLATE, BASALT, PAVE = M.Limestone, M.Slate, M.Basalt, M.Pavement
local SMOOTH, FABRIC, WOOD, PLANKS = M.SmoothPlastic, M.Fabric, M.Wood, M.WoodPlanks

----------------------------------------------------------------
-- Estado de la construcción
----------------------------------------------------------------
local cfg
local OX, OY, OZ = 0, 0, 0 -- origen local: centro del recinto, a nivel del piso de la plaza
local count = 0

local function world(x, y, z)
	return Vector3.new(OX + x, OY + y, OZ + z)
end

local function folder(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function tag(inst, name)
	if cfg.Etiquetas then
		CollectionService:AddTag(inst, name)
	end
end

local function finish(p, parent, name, color, mat)
	p.Name = name
	p.Anchored = true
	p.Color = color
	p.Material = mat or LIME
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	count = count + 1
	return p
end

-- Caja alineada a los ejes, de (x0, y0, z0) a (x1, y1, z1) en coordenadas locales
local function box(parent, name, x0, y0, z0, x1, y1, z1, color, mat)
	if x0 > x1 then x0, x1 = x1, x0 end
	if y0 > y1 then y0, y1 = y1, y0 end
	if z0 > z1 then z0, z1 = z1, z0 end
	local p = Instance.new("Part")
	p.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
	p.CFrame = CFrame.new(world((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
	return finish(p, parent, name, color, mat)
end

-- Pieza con CFrame local libre
local function piece(parent, name, class, size, localCf, color, mat, shape)
	local p = Instance.new(class)
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.CFrame = CFrame.new(world(0, 0, 0)) * localCf
	return finish(p, parent, name, color, mat)
end

-- Cuña que llena la caja y baja hacia "bajo" ("N" = -z, "S" = +z, "O" = -x, "E" = +x)
local WEDGE_ROT = { N = 0, S = math.pi, O = math.pi / 2, E = -math.pi / 2 }
local function wedge(parent, name, x0, y0, z0, x1, y1, z1, bajo, color, mat)
	if x0 > x1 then x0, x1 = x1, x0 end
	if y0 > y1 then y0, y1 = y1, y0 end
	if z0 > z1 then z0, z1 = z1, z0 end
	local sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
	local size
	if bajo == "N" or bajo == "S" then
		size = Vector3.new(sx, sy, sz)
	else
		size = Vector3.new(sz, sy, sx)
	end
	local cf = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) * CFrame.Angles(0, WEDGE_ROT[bajo], 0)
	return piece(parent, name, "WedgePart", size, cf, color, mat)
end

-- Cilindro vertical con la base en y0
local function cyl(parent, name, x, y0, z, r, h, color, mat)
	local cf = CFrame.new(x, y0 + h / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	return piece(parent, name, "Part", Vector3.new(h, 2 * r, 2 * r), cf, color, mat, Enum.PartType.Cylinder)
end

local function ball(parent, name, x, y, z, r, color, mat)
	return piece(parent, name, "Part", Vector3.new(2 * r, 2 * r, 2 * r), CFrame.new(x, y, z), color, mat, Enum.PartType.Ball)
end

-- Escalera. (tx, tz) = centro del borde de arriba; baja hacia "bajo".
-- Cada escalón es una columna desde y0 (no flota). Devuelve el largo.
local DIRS = { N = { 0, -1 }, S = { 0, 1 }, O = { -1, 0 }, E = { 1, 0 } }
local function stairs(parent, name, tx, tz, bajo, width, y0, y1, rise, color, mat)
	local h = y1 - y0
	local n = math.max(1, math.ceil(h / rise - 1e-6))
	local r = h / n
	local t = r
	local d = DIRS[bajo]
	local hw = width / 2
	for k = 1, n do
		local top = y1 - (k - 1) * r
		local a0, a1 = (k - 1) * t, k * t
		if d[1] ~= 0 then
			box(parent, name, tx + d[1] * a0, y0 - 0.5, tz - hw, tx + d[1] * a1, top, tz + hw, color, mat)
		else
			box(parent, name, tx - hw, y0 - 0.5, tz + d[2] * a0, tx + hw, top, tz + d[2] * a1, color, mat)
		end
	end
	return n * t
end

-- Muro de un lado de un cuarto con puertas. doors = { {centro, ancho, alto}, ... } (centro absoluto en x o z)
local function wallSide(parent, name, side, x0, z0, x1, z1, y0, h, t, doors, color, mat)
	local a0, a1
	if side == "N" or side == "S" then
		a0, a1 = x0, x1
	else
		a0, a1 = z0 + t, z1 - t
	end
	local function seg(s0, s1, yb, yt)
		if s1 - s0 < 0.05 or yt - yb < 0.05 then
			return
		end
		if side == "N" then
			box(parent, name, s0, yb, z0, s1, yt, z0 + t, color, mat)
		elseif side == "S" then
			box(parent, name, s0, yb, z1 - t, s1, yt, z1, color, mat)
		elseif side == "O" then
			box(parent, name, x0, yb, s0, x0 + t, yt, s1, color, mat)
		else
			box(parent, name, x1 - t, yb, s0, x1, yt, s1, color, mat)
		end
	end
	local list = {}
	for _, d in ipairs(doors or {}) do
		table.insert(list, d)
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	local cur = a0
	for _, d in ipairs(list) do
		local c, w, dh = d[1], d[2], d[3]
		seg(cur, c - w / 2, y0, y0 + h)
		seg(c - w / 2, c + w / 2, y0 + dh, y0 + h)
		cur = c + w / 2
	end
	seg(cur, a1, y0, y0 + h)
end

-- Cuatro muros. doors = { N = {...}, S = {...}, O = {...}, E = {...} }
local function room(parent, name, x0, z0, x1, z1, y0, h, t, doors, color, mat)
	doors = doors or {}
	for _, s in ipairs({ "N", "S", "O", "E" }) do
		wallSide(parent, name, s, x0, z0, x1, z1, y0, h, t, doors[s], color, mat)
	end
end

-- Franja pintada alrededor de un edificio (4 tiras por fuera). gapN/gapS = {centro, ancho} de una puerta
local function banda(parent, name, x0, z0, x1, z1, y0, y1, o, color, mat, gapN, gapS)
	local function tira(za, zb, gap)
		if gap then
			box(parent, name, x0 - o, y0, za, gap[1] - gap[2] / 2, y1, zb, color, mat)
			box(parent, name, gap[1] + gap[2] / 2, y0, za, x1 + o, y1, zb, color, mat)
		else
			box(parent, name, x0 - o, y0, za, x1 + o, y1, zb, color, mat)
		end
	end
	tira(z0 - o, z0, gapN)
	tira(z1, z1 + o, gapS)
	box(parent, name, x0 - o, y0, z0, x0, y1, z1, color, mat)
	box(parent, name, x1, y0, z0, x1 + o, y1, z1, color, mat)
end

----------------------------------------------------------------
-- Adornos
----------------------------------------------------------------
local function brasero(parent, x, y, z, s)
	if not cfg.Braseros then
		return
	end
	s = s or 1
	local m = folder(parent, "Brasero")
	cyl(m, "Base", x, y - 0.3, z, 1.4 * s, 3.3 * s, C.Basalto, BASALT)
	cyl(m, "Cuenco", x, y + 3 * s, z, 2.6 * s, 1.5 * s, C.Barro, SLATE)
	local brasa = cyl(m, "Brasas", x, y + 4.4 * s, z, 2.2 * s, 0.3, rgb(255, 120, 30), M.Neon)
	if cfg.Fuego then
		local f = Instance.new("Fire")
		f.Size = 5 * s
		f.Heat = 9
		f.Color = rgb(255, 150, 40)
		f.SecondaryColor = rgb(255, 60, 20)
		f.Parent = brasa
	end
	if cfg.Luces then
		local l = Instance.new("PointLight")
		l.Range = 22 * s
		l.Brightness = 1.4
		l.Color = rgb(255, 170, 90)
		l.Shadows = false
		l.Parent = brasa
	end
end

-- Estandarte: asta, travesaño, tela y penacho. alongX = la tela se ve desde el norte y el sur
local function estandarte(parent, x, y, z, h, color, alongX)
	local m = folder(parent, "Estandarte")
	cyl(m, "Asta", x, y - 0.5, z, 0.35, h + 0.5, C.Madera, WOOD)
	local w = 5
	if alongX then
		box(m, "Travesano", x - w / 2 - 0.5, y + h - 1.6, z - 0.25, x + w / 2 + 0.5, y + h - 1.1, z + 0.25, C.Madera, WOOD)
		box(m, "Tela", x - w / 2, y + h - 9.6, z - 0.12, x + w / 2, y + h - 1.6, z + 0.12, color, FABRIC)
		box(m, "Franja", x - w / 2, y + h - 10.4, z - 0.13, x + w / 2, y + h - 9.6, z + 0.13, C.Oro, FABRIC)
	else
		box(m, "Travesano", x - 0.25, y + h - 1.6, z - w / 2 - 0.5, x + 0.25, y + h - 1.1, z + w / 2 + 0.5, C.Madera, WOOD)
		box(m, "Tela", x - 0.12, y + h - 9.6, z - w / 2, x + 0.12, y + h - 1.6, z + w / 2, color, FABRIC)
		box(m, "Franja", x - 0.13, y + h - 10.4, z - w / 2, x + 0.13, y + h - 9.6, z + w / 2, C.Oro, FABRIC)
	end
	ball(m, "Penacho", x, y + h + 0.9, z, 1.2, C.Verde, FABRIC)
end

-- Cabeza de serpiente que mira hacia "dir" (N, S, O, E). (x, y, z) = centro de la nuca, sobre el muro
local function cabeza(parent, x, y, z, dir, s, color)
	s = s or 1
	color = color or C.Serpiente
	local m = folder(parent, "CabezaSerpiente")
	local d = DIRS[dir]
	local L, W, H = 8 * s, 6 * s, 5 * s
	local function at(f, side, up, sf, ss, su, name, col, mat)
		-- f: hacia adelante, side: de lado, up: arriba (centro); sf, ss, su: tamaños
		local cx = x + d[1] * f + (d[2] ~= 0 and side or 0)
		local cz = z + d[2] * f + (d[1] ~= 0 and side or 0)
		local sx = d[1] ~= 0 and sf or ss
		local sz = d[1] ~= 0 and ss or sf
		box(m, name, cx - sx / 2, y + up - su / 2, cz - sz / 2, cx + sx / 2, y + up + su / 2, cz + sz / 2, col, mat)
	end
	at(L / 2, 0, 0, L, W, H, "Cabeza", color, SLATE)
	at(L - 0.4 * s, 0, -0.6 * s, 1.0 * s, W * 0.8, 1.0 * s, "Boca", C.Rojo, SMOOTH)
	at(L * 0.62, W / 2, H * 0.22, 1.4 * s, 0.3, 1.4 * s, "Ojo", C.Blanco, SMOOTH)
	at(L * 0.62, -W / 2, H * 0.22, 1.4 * s, 0.3, 1.4 * s, "Ojo", C.Blanco, SMOOTH)
	at(L * 0.62, W / 2 + 0.1, H * 0.22, 0.6 * s, 0.3, 0.6 * s, "Pupila", C.Negro, SMOOTH)
	at(L * 0.62, -W / 2 - 0.1, H * 0.22, 0.6 * s, 0.3, 0.6 * s, "Pupila", C.Negro, SMOOTH)
	at(L * 0.3, 0, H / 2 + 0.6 * s, L * 0.5, W * 0.7, 1.2 * s, "Cresta", C.Verde, FABRIC)
end

-- Pirámide escalonada con talud-tablero. Devuelve la altura de arriba y las mitades del último cuerpo.
-- colorFranja(i, mitad) -> color de la franja del cuerpo i (mitad = -1 norte o +1 sur)
local function piramide(parent, cx, cz, hx, hz, inset, tierH, n, colorCuerpo, colorFranja)
	for i = 0, n - 1 do
		local ax, az = hx - i * inset, hz - i * inset
		local y0 = i * tierH
		local yb = y0 + tierH * 0.74
		box(parent, "Cuerpo" .. (i + 1), cx - ax, y0 - (i == 0 and 0.6 or 0), cz - az, cx + ax, yb, cz + az, colorCuerpo, LIME)
		local o = 0.7
		box(parent, "Tablero" .. (i + 1), cx - ax - o, yb, cz - az - o, cx + ax + o, y0 + tierH, cz, colorFranja(i, -1), SLATE)
		box(parent, "Tablero" .. (i + 1), cx - ax - o, yb, cz, cx + ax + o, y0 + tierH, cz + az + o, colorFranja(i, 1), SLATE)
	end
	return n * tierH, hx - (n - 1) * inset, hz - (n - 1) * inset
end

-- Convierte coordenadas (adelante f, lado s) de un edificio que mira hacia "dir" a (x, z)
local function fs(cx, cz, dir, f, s)
	if dir == "N" then
		return cx + s, cz - f
	elseif dir == "S" then
		return cx - s, cz + f
	elseif dir == "E" then
		return cx + f, cz + s
	else
		return cx - f, cz - s
	end
end

local function boxFS(parent, name, cx, cz, dir, f0, s0, f1, s1, y0, y1, color, mat)
	local xa, za = fs(cx, cz, dir, f0, s0)
	local xb, zb = fs(cx, cz, dir, f1, s1)
	return box(parent, name, xa, y0, za, xb, y1, zb, color, mat)
end

----------------------------------------------------------------
-- Edificios
----------------------------------------------------------------
local function coatepantli(root)
	local m = folder(root, "Coatepantli")
	local W = cfg.MitadMuro
	local T, H = 8, 10
	local G = 30 -- mitad de la entrada
	-- (lado, eje fijo, dirección hacia afuera)
	local sides = {
		{ "N", -W, "N" },
		{ "S", W - T, "S" },
		{ "O", -W, "O" },
		{ "E", W - T, "E" },
	}
	for _, sd in ipairs(sides) do
		local s, fixed, out = sd[1], sd[2], sd[3]
		for _, span in ipairs({ { -W, -G }, { G, W } }) do
			local a0, a1 = span[1], span[2]
			if s == "N" or s == "S" then
				box(m, "Muro", a0, -0.6, fixed, a1, H, fixed + T, C.Estuco, LIME)
				box(m, "Cornisa", a0, H - 1.2, fixed - 0.4, a1, H - 0.1, fixed + T + 0.4, C.Rojo, SLATE)
			else
				box(m, "Muro", fixed, -0.6, a0, fixed + T, H, a1, C.Estuco, LIME)
				box(m, "Cornisa", fixed - 0.4, H - 1.2, a0, fixed + T + 0.4, H - 0.1, a1, C.Rojo, SLATE)
			end
			-- Almenas cada 20 studs
			local a = a0 + 6
			while a <= a1 - 4 do
				if s == "N" or s == "S" then
					box(m, "Almena", a - 2, H, fixed + 2, a + 2, H + 3.5, fixed + T - 2, C.Estuco, LIME)
				else
					box(m, "Almena", fixed + 2, H, a - 2, fixed + T - 2, H + 3.5, a + 2, C.Estuco, LIME)
				end
				a = a + 20
			end
			-- Cabezas de serpiente por fuera cada 48 studs
			a = a0 + 24
			while a <= a1 - 16 do
				local yHead = 4.5
				if s == "N" then
					cabeza(m, a, yHead, -W, "N", 0.8)
				elseif s == "S" then
					cabeza(m, a, yHead, W, "S", 0.8)
				elseif s == "O" then
					cabeza(m, -W, yHead, a, "O", 0.8)
				else
					cabeza(m, W, yHead, a, "E", 0.8)
				end
				a = a + 48
			end
		end
		-- Pilares de la entrada, braseros y estandartes
		for _, sgn in ipairs({ -1, 1 }) do
			local a0, a1 = sgn * G, sgn * (G + 10)
			local px, pz, bx, bz, ex, ez
			if s == "N" or s == "S" then
				box(m, "Pilar", a0, -0.6, fixed - 2, a1, 16, fixed + T + 2, C.Estuco, LIME)
				box(m, "Remate", a0 - sgn * 0.5, 16, fixed - 2.5, a1 + sgn * 0.5, 18, fixed + T + 2.5, C.Rojo, SLATE)
				local inward = (s == "N") and 1 or -1
				local outward = -inward
				local wallIn = (s == "N") and (fixed + T) or fixed
				local wallOut = (s == "N") and fixed or (fixed + T)
				bx, bz = sgn * (G + 18), wallIn + inward * 8
				ex, ez = sgn * (G + 5), wallOut + outward * 5
				brasero(m, bx, 0, bz, 1.2)
				estandarte(m, ex, 0, ez, 22, sgn < 0 and C.Verde or C.Rojo, true)
			else
				box(m, "Pilar", fixed - 2, -0.6, a0, fixed + T + 2, 16, a1, C.Estuco, LIME)
				box(m, "Remate", fixed - 2.5, 16, a0 - sgn * 0.5, fixed + T + 2.5, 18, a1 + sgn * 0.5, C.Rojo, SLATE)
				local inward = (s == "O") and 1 or -1
				local outward = -inward
				local wallIn = (s == "O") and (fixed + T) or fixed
				local wallOut = (s == "O") and fixed or (fixed + T)
				bx, bz = wallIn + inward * 8, sgn * (G + 18)
				ex, ez = wallOut + outward * 5, sgn * (G + 5)
				brasero(m, bx, 0, bz, 1.2)
				estandarte(m, ex, 0, ez, 22, sgn < 0 and C.Verde or C.Rojo, false)
			end
		end
	end
end

local function pisos(root)
	local m = folder(root, "Pisos")
	local W = cfg.MitadMuro - 8
	box(m, "PisoRecinto", -W, -0.6, -W, W, 0.2, W, C.Piso, LIME)
	-- Caminos de cada entrada hacia el centro
	box(m, "CaminoOeste", -W, 0.2, -20, -80, 0.35, 20, C.Camino, SLATE)
	box(m, "CaminoNorte", -12, 0.2, -W, 12, 0.35, -40, C.Camino, SLATE)
	box(m, "CaminoSur", -12, 0.2, 40, 12, 0.35, W, C.Camino, SLATE)
	box(m, "CaminoEste", 320, 0.2, -12, W, 0.35, 12, C.Camino, SLATE)
	-- Braseros a lo largo del camino principal
	for i = 0, 5 do
		local x = -340 + 46 * i
		brasero(m, x, 0.2, -46, 1)
		brasero(m, x, 0.2, 46, 1)
	end
end

local function temploMayor(root)
	local m = folder(root, "TemploMayor")
	local cx, cz = 220, 0
	local TOP = 85
	local function franja(i, mitad)
		return mitad < 0 and C.Azul or C.Rojo
	end
	local top, thx, thz = piramide(m, cx, cz, 100, 115, 10, 17, 5, C.Piedra, franja)
	local front = cx - thx -- borde oeste de la plataforma de arriba (x = 160)
	-- Dos escaleras (Tláloc al norte, Huitzilopochtli al sur)
	local run = 0
	for _, zc in ipairs({ -38, 38 }) do
		run = stairs(m, "Escalon", front, zc, "O", 44, 0, top, 1.7, C.PiedraOscura, SLATE)
	end
	local foot = front - run -- x = 75
	-- Alfardas (barandales) y cabezas de serpiente al pie
	local alf = { { -68, -60 }, { -16, 16 }, { 60, 68 } }
	for _, a in ipairs(alf) do
		wedge(m, "Alfarda", foot - 2, -0.6, a[1], front, top + 2.5, a[2], "O", C.Estuco, LIME)
		box(m, "Dado", front, top, a[1], front + 6, top + 3, a[2], C.Estuco, LIME)
	end
	for _, z in ipairs({ -64, -9, 9, 64 }) do
		cabeza(m, foot - 2, 3, z, "O", 1.2)
	end
	-- Piedra de Coyolxauhqui al pie de la escalera sur
	cyl(m, "PiedraCoyolxauhqui", foot - 16, -0.2, 38, 10, 1, rgb(200, 170, 150), M.Sandstone)
	cyl(m, "PiedraCoyolxauhquiAro", foot - 16, 0.75, 38, 7, 0.15, C.Ocre, SMOOTH)

	-- Templos de arriba
	local x0, x1 = front + 36, front + 102
	local function cella(name, z0, z1, wallColor, doorZ)
		local t = folder(m, name)
		box(t, "Piso", x0, TOP, z0, x1, TOP + 0.3, z1, C.Piedra, SLATE)
		room(t, "Muro", x0, z0, x1, z1, TOP, 24, 3, { O = { { doorZ, 14, 15 } } }, wallColor, LIME)
		box(t, "Techo", x0 - 2, TOP + 24, z0 - 2, x1 + 2, TOP + 26, z1 + 2, wallColor, LIME)
		box(t, "Pedestal", x1 - 14, TOP, doorZ - 4, x1 - 6, TOP + 5, doorZ + 4, C.PiedraOscura, SLATE)
		return t
	end
	-- Tláloc: blanco con franjas azules y remate de nubes
	local tl = cella("TemploTlaloc", -68, -8, C.Estuco, -38)
	for _, z in ipairs({ -64, -56, -20, -12 }) do
		box(tl, "FranjaAzul", x0 - 0.4, TOP, z - 1.6, x0, TOP + 24, z + 1.6, C.Azul, SMOOTH)
	end
	box(tl, "FranjaDintel", x0 - 0.4, TOP + 16, -46, x0, TOP + 19, -30, C.Azul, SMOOTH)
	for i = 0, 4 do
		local z = -63 + i * 12.5
		cyl(tl, "RemateNube", x0 + 2, TOP + 26, z, 3, 9, (i % 2 == 0) and C.Azul or C.Blanco, SMOOTH)
		ball(tl, "RemateNubeTope", x0 + 2, TOP + 35, z, 3, (i % 2 == 0) and C.Azul or C.Blanco, SMOOTH)
	end
	-- Huitzilopochtli: rojo con banda blanca y remate con flores blancas
	local hu = cella("TemploHuitzilopochtli", 8, 68, C.Rojo, 38)
	banda(hu, "Banda", x0, 8, x1, 68, TOP + 19, TOP + 21, 0.4, C.Blanco, SMOOTH)
	box(hu, "Remate", x0 + 1, TOP + 26, 10, x0 + 5, TOP + 37, 66, C.Rojo, LIME)
	for i = 0, 5 do
		ball(hu, "Flor", x0 + 0.8, TOP + 31.5, 14 + i * 9.6, 2.2, C.Blanco, SMOOTH)
	end
	-- Braseros y estandartes de la plataforma
	for _, z in ipairs({ -54, -22, 22, 54 }) do
		brasero(m, front + 22, TOP, z, 1.2)
	end
	estandarte(m, front + 4, TOP, -72, 18, C.Azul, false)
	estandarte(m, front + 4, TOP, 72, 18, C.Rojo, false)
	brasero(m, foot - 4, 0.2, -76, 1.6)
	brasero(m, foot - 4, 0.2, 76, 1.6)
end

local function temploQuetzalcoatl(root)
	local m = folder(root, "TemploQuetzalcoatl")
	local cx, cz = -40, 0
	box(m, "Plataforma", cx - 36, -0.6, cz - 36, cx + 36, 6, cz + 36, C.Piedra, LIME)
	box(m, "Tablero", cx - 36.6, 4.5, cz - 36.6, cx + 36.6, 5.9, cz + 36.6, C.Ocre, SLATE)
	cyl(m, "Base", cx, 6, cz, 30, 8, C.Piedra, LIME)
	cyl(m, "BaseBanda", cx, 12.4, cz, 30.4, 1.5, C.Rojo, SLATE)
	-- Escalera al este, mirando al Templo Mayor
	local run = stairs(m, "Escalon", cx + 30, cz, "E", 24, 0, 14, 1.4, C.PiedraOscura, SLATE)
	wedge(m, "Alfarda", cx + 30, -0.6, cz - 16, cx + 30 + run + 1, 15.5, cz - 12, "E", C.Estuco, LIME)
	wedge(m, "Alfarda", cx + 30, -0.6, cz + 12, cx + 30 + run + 1, 15.5, cz + 16, "E", C.Estuco, LIME)
	-- Templo redondo
	cyl(m, "Templo", cx, 14, cz, 16, 20, C.Estuco, LIME)
	cyl(m, "Banda", cx, 30, cz, 16.3, 2, C.Rojo, SMOOTH)
	local doorX = cx + 16
	box(m, "Puerta", doorX - 1.1, 14, cz - 5, doorX + 0.15, 27, cz + 5, C.Negro, SMOOTH)
	box(m, "Mandibula", doorX - 0.5, 27, cz - 7, doorX + 2, 29.5, cz + 7, C.Rojo, SLATE)
	box(m, "MandibulaBaja", doorX - 0.5, 14, cz - 7, doorX + 2, 15, cz + 7, C.Rojo, SLATE)
	for _, z in ipairs({ -4, 0, 4 }) do
		wedge(m, "Colmillo", doorX + 0.6, 25, z - 0.8, doorX + 1.6, 27, z + 0.8, "N", C.Blanco, SMOOTH)
	end
	-- Techo cónico de paja
	local radii = { 19, 16, 13, 10, 7, 4 }
	for i, r in ipairs(radii) do
		cyl(m, "Techo", cx, 34 + (i - 1) * 3.5, cz, r, 3.5, C.Paja, FABRIC)
	end
	ball(m, "Remate", cx, 34 + #radii * 3.5 + 1, cz, 2, C.Verde, FABRIC)
	brasero(m, cx + 23, 14, cz - 16, 1)
	brasero(m, cx + 23, 14, cz + 16, 1)
end

local function altarOfrendas(root)
	local m = folder(root, "AltarOfrendas")
	local cx, cz = -60, 140
	box(m, "Base", cx - 32, -0.6, cz - 14, cx + 32, 3, cz + 14, C.Piedra, LIME)
	box(m, "Tablero", cx - 32.5, 2, cz - 14.5, cx + 32.5, 2.9, cz + 14.5, C.Turquesa, SLATE)
	box(m, "Altar", cx - 24, 3, cz - 10, cx + 24, 5.5, cz + 10, C.Estuco, LIME)
	stairs(m, "Escalon", cx, cz - 10, "N", 18, 0, 5.5, 1.4, C.PiedraOscura, SLATE)
	-- Piedra de ofrendas (disco) y ofrendas
	local rotDisco = CFrame.Angles(0, math.pi / 2, 0)
	piece(m, "PiedraOfrendas", "Part", Vector3.new(1.2, 12, 12), CFrame.new(cx, 11.5, cz + 6) * rotDisco, C.Piedra, LIME, Enum.PartType.Cylinder)
	piece(m, "PiedraOfrendasAro", "Part", Vector3.new(1.3, 8, 8), CFrame.new(cx, 11.5, cz + 5.9) * rotDisco, C.Turquesa, SMOOTH, Enum.PartType.Cylinder)
	box(m, "Soporte", cx - 3, 5.5, cz + 5, cx + 3, 6.5, cz + 7, C.PiedraOscura, SLATE)
	local colores = { C.Flor, C.Oro, C.Rojo, C.Rosa, C.Flor }
	for i = -4, 4 do
		local x = cx + i * 5
		if math.abs(i) >= 1 then
			cyl(m, "Canasta", x, 5.5, cz - 4, 1.8, 1.4, C.Paja, FABRIC)
			for k = 0, 2 do
				ball(m, "Ofrenda", x - 0.8 + k * 0.8, 7.3, cz - 4 + (k == 1 and 0.6 or -0.3), 0.8, colores[(math.abs(i) + k) % #colores + 1], SMOOTH)
			end
		end
	end
	-- Guirnalda de cempasúchil al frente
	for i = 0, 20 do
		ball(m, "Cempasuchil", cx - 30 + i * 3, 3.6, cz - 14.6, 0.9, (i % 2 == 0) and C.Flor or C.Oro, SMOOTH)
	end
	brasero(m, cx - 36, 0.2, cz - 12, 1)
	brasero(m, cx + 36, 0.2, cz - 12, 1)
	return m
end

local function juegoDePelota(root)
	if not cfg.JuegoDePelota then
		return
	end
	local m = folder(root, "JuegoDePelota")
	local cx, cz = -250, 260
	local L = 65 -- mitad del largo del pasillo
	-- Masas laterales con bancas inclinadas
	box(m, "LadoNorte", cx - L, -0.6, cz - 41, cx + L, 12, cz - 15, C.Estuco, LIME)
	box(m, "LadoSur", cx - L, -0.6, cz + 15, cx + L, 12, cz + 41, C.Estuco, LIME)
	box(m, "FranjaNorte", cx - L, 10.5, cz - 15.3, cx + L, 12, cz - 15, C.Rojo, SMOOTH)
	box(m, "FranjaSur", cx - L, 10.5, cz + 15, cx + L, 12, cz + 15.3, C.Rojo, SMOOTH)
	wedge(m, "Banca", cx - L, -0.6, cz - 15, cx + L, 4, cz - 9, "S", C.Piedra, LIME)
	wedge(m, "Banca", cx - L, -0.6, cz + 9, cx + L, 4, cz + 15, "N", C.Piedra, LIME)
	box(m, "Cancha", cx - L - 30, 0.2, cz - 40, cx + L + 30, 0.4, cz + 40, rgb(190, 160, 120), M.Sand)
	box(m, "LineaCentro", cx - 0.6, 0.4, cz - 9, cx + 0.6, 0.45, cz + 9, C.Rojo, SMOOTH)
	-- Cabezales (la I): muros bajos con una entrada en el eje
	for _, sgn in ipairs({ -1, 1 }) do
		local xe = cx + sgn * (L + 30)
		local xin = cx + sgn * L
		local wx0, wx1 = xe, xe + sgn * 4
		box(m, "MuroCabezal", wx0, -0.6, cz - 44, wx1, 6, cz - 7, C.Estuco, LIME)
		box(m, "MuroCabezal", wx0, -0.6, cz + 7, wx1, 6, cz + 44, C.Estuco, LIME)
		box(m, "MuroCabezal", xin, -0.6, cz - 44, xe + sgn * 4, 6, cz - 40, C.Estuco, LIME)
		box(m, "MuroCabezal", xin, -0.6, cz + 40, xe + sgn * 4, 6, cz + 44, C.Estuco, LIME)
	end
	-- Aros de piedra en el centro de cada lado
	for _, side in ipairs({ -1, 1 }) do
		local zf = cz + side * 15 - side * 0.7
		for k = 0, 9 do
			local a = k * math.pi / 5
			local cf = CFrame.new(cx + math.cos(a) * 2.6, 9 + math.sin(a) * 2.6, zf) * CFrame.Angles(0, 0, a + math.pi / 2)
			piece(m, "Aro", "Part", Vector3.new(1.7, 1.1, 1.4), cf, C.Piedra, LIME)
		end
		box(m, "SoporteAro", cx - 0.8, 5, zf - 0.7, cx + 0.8, 6.6, zf + 0.7, C.Piedra, LIME)
	end
	-- Escaleras para los espectadores en los extremos de las masas
	for _, side in ipairs({ -1, 1 }) do
		stairs(m, "Grada", cx + L, cz + side * 28, "E", 10, 0, 12, 1.5, C.PiedraOscura, SLATE)
	end
	brasero(m, cx - L + 8, 12, cz - 28, 1)
	brasero(m, cx - L + 8, 12, cz + 28, 1)
	if cfg.PelotaSuelta then
		local p = Instance.new("Part")
		p.Name = "Pelota"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(3, 3, 3)
		p.Color = rgb(44, 32, 26)
		p.Material = SMOOTH
		p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.3, 0.8)
		p.CFrame = CFrame.new(world(cx, 2.5, cz))
		p.Anchored = false
		p.Parent = m
		count = count + 1
	end
end

local function calmecac(root)
	if not cfg.Calmecac then
		return
	end
	local m = folder(root, "Calmecac")
	local cx, cz = -260, -270
	local y0 = 2
	box(m, "Plataforma", cx - 80, -0.6, cz - 60, cx + 80, y0, cz + 60, C.Piedra, LIME)
	stairs(m, "Escalon", cx, cz + 60, "S", 30, 0, y0, 1, C.PiedraOscura, SLATE)
	local x0, x1, z0, z1 = cx - 75, cx + 75, cz - 55, cz + 55
	local H = 14
	room(m, "Muro", x0, z0, x1, z1, y0, H, 3, { S = { { cx, 16, 12 } } }, C.Estuco, LIME)
	banda(m, "Zocalo", x0, z0, x1, z1, y0, y0 + 2.5, 0.3, C.Rojo, SMOOTH, nil, { cx, 16 })
	banda(m, "Friso", x0, z0, x1, z1, y0 + H - 2, y0 + H, 0.3, C.Ocre, SMOOTH)
	-- Patio central con columnas y techo alrededor
	local px0, px1, pz0, pz1 = cx - 35, cx + 35, cz - 20, cz + 20
	local ty = y0 + H
	box(m, "Techo", x0, ty, z0, x1, ty + 1.5, pz0, C.Estuco, LIME)
	box(m, "Techo", x0, ty, pz1, x1, ty + 1.5, z1, C.Estuco, LIME)
	box(m, "Techo", x0, ty, pz0, px0, ty + 1.5, pz1, C.Estuco, LIME)
	box(m, "Techo", px1, ty, pz0, x1, ty + 1.5, pz1, C.Estuco, LIME)
	for x = px0, px1, 14 do
		cyl(m, "Columna", x, y0, pz0, 1.4, H, C.Estuco, LIME)
		cyl(m, "Columna", x, y0, pz1, 1.4, H, C.Estuco, LIME)
	end
	for z = pz0 + 13.3, pz1 - 13, 13.3 do
		cyl(m, "Columna", px0, y0, z, 1.4, H, C.Estuco, LIME)
		cyl(m, "Columna", px1, y0, z, 1.4, H, C.Estuco, LIME)
	end
	box(m, "Patio", px0, y0, pz0, px1, y0 + 0.2, pz1, C.Pasto, M.LeafyGrass)
	-- Salones al norte (aulas) con petates
	for _, x in ipairs({ cx - 37.5, cx, cx + 37.5 }) do
		box(m, "Pared", x - 1, y0, z0 + 3, x + 1, y0 + H, pz0 - 4, C.Estuco, LIME)
	end
	for _, x in ipairs({ cx - 56, cx - 19, cx + 19, cx + 56 }) do
		for k = 0, 1 do
			box(m, "Petate", x - 6 + k * 7, y0, z0 + 10, x - 1 + k * 7, y0 + 0.2, z0 + 22, C.Paja, FABRIC)
		end
	end
	brasero(m, cx - 30, y0 + 0.2, cz, 0.8)
	brasero(m, cx + 30, y0 + 0.2, cz, 0.8)
	estandarte(m, cx - 14, y0, z1 + 4, 18, C.Negro, true)
	estandarte(m, cx + 14, y0, z1 + 4, 18, C.Negro, true)
end

local function temploMenor(root, name, cx, cz, dir, colorFranja, colorTemplo, colorRemate)
	local m = folder(root, name)
	local top, h = 27, 26
	-- cuerpos cuadrados
	for i = 0, 2 do
		local a = 38 - i * 6
		local y0 = i * 9
		box(m, "Cuerpo" .. (i + 1), cx - a, y0 - (i == 0 and 0.6 or 0), cz - a, cx + a, y0 + 6.6, cz + a, C.Piedra, LIME)
		box(m, "Tablero" .. (i + 1), cx - a - 0.6, y0 + 6.6, cz - a - 0.6, cx + a + 0.6, y0 + 9, cz + a + 0.6, colorFranja, SLATE)
	end
	local tx, tz = fs(cx, cz, dir, h, 0)
	local run = stairs(m, "Escalon", tx, tz, dir, 16, 0, top, 1.5, C.PiedraOscura, SLATE)
	for _, s in ipairs({ -10, 10 }) do
		local ax, az = fs(cx, cz, dir, h, s - 2)
		local bx, bz = fs(cx, cz, dir, h + run + 1, s + 2)
		wedge(m, "Alfarda", ax, -0.6, az, bx, top + 1.5, bz, dir, C.Estuco, LIME)
	end
	-- Templo arriba
	local t = folder(m, "Templo")
	local xa, za = fs(cx, cz, dir, 10, -16)
	local xb, zb = fs(cx, cz, dir, -22, 16)
	local x0, x1 = math.min(xa, xb), math.max(xa, xb)
	local z0, z1 = math.min(za, zb), math.max(za, zb)
	local doors = {}
	doors[dir] = { { (dir == "N" or dir == "S") and cx or cz, 8, 10 } }
	room(t, "Muro", x0, z0, x1, z1, top, 14, 2, doors, colorTemplo, LIME)
	box(t, "Techo", x0 - 1.5, top + 14, z0 - 1.5, x1 + 1.5, top + 15.5, z1 + 1.5, colorTemplo, LIME)
	for s = -12, 12, 6 do
		local bx2, bz2 = fs(cx, cz, dir, 9, s)
		box(t, "Remate", bx2 - 1.5, top + 15.5, bz2 - 1.5, bx2 + 1.5, top + 20, bz2 + 1.5, colorRemate, SMOOTH)
	end
	local b1x, b1z = fs(cx, cz, dir, 18, -12)
	local b2x, b2z = fs(cx, cz, dir, 18, 12)
	brasero(m, b1x, top, b1z, 0.9)
	brasero(m, b2x, top, b2z, 0.9)
end

local function plataforma(root, cx, cz, color)
	local m = folder(root, "Plataforma")
	box(m, "Base", cx - 20, -0.6, cz - 20, cx + 20, 4, cz + 20, C.Piedra, LIME)
	box(m, "Tablero", cx - 20.5, 3, cz - 20.5, cx + 20.5, 3.9, cz + 20.5, color, SLATE)
	stairs(m, "Escalon", cx, cz - 20, "N", 14, 0, 4, 1.4, C.PiedraOscura, SLATE)
	stairs(m, "Escalon", cx, cz + 20, "S", 14, 0, 4, 1.4, C.PiedraOscura, SLATE)
	estandarte(m, cx - 16, 4, cz - 16, 16, color, true)
	estandarte(m, cx + 16, 4, cz + 16, 16, color, true)
end

local function palacio(root)
	if not cfg.Palacio then
		return
	end
	local m = folder(root, "PalacioEmperador")
	local X0, X1, Z0, Z1 = 422, 572, 60, 420
	local Y = 3
	local H = 18
	local mid = (X0 + X1) / 2
	box(m, "Plataforma", X0 - 8, -0.6, Z0 - 20, X1 + 8, Y, Z1 + 8, C.Piedra, LIME)
	box(m, "Tablero", X0 - 8.4, Y - 1, Z0 - 20.4, X1 + 8.4, Y - 0.1, Z1 + 8.4, C.Rojo, SLATE)
	stairs(m, "Escalon", mid, Z0 - 20, "N", 40, 0, Y, 1, C.PiedraOscura, SLATE)
	-- Muros exteriores
	room(m, "MuroExterior", X0, Z0, X1, Z1, Y, H, 4, { N = { { mid, 20, 14 } } }, C.Estuco, LIME)
	banda(m, "Zocalo", X0, Z0, X1, Z1, Y, Y + 3, 0.4, C.Rojo, SMOOTH, { mid, 20 }, nil)
	banda(m, "Friso", X0, Z0, X1, Z1, Y + H - 3, Y + H - 1, 0.4, C.Verde, SMOOTH)
	-- Pórtico de la entrada
	for _, x in ipairs({ mid - 26, mid - 14, mid + 14, mid + 26 }) do
		cyl(m, "Columna", x, Y, Z0 - 12, 1.8, H, C.Estuco, LIME)
	end
	box(m, "TechoPortico", mid - 32, Y + H, Z0 - 18, mid + 32, Y + H + 1.5, Z0, C.Estuco, LIME)
	box(m, "FrisoPortico", mid - 32.3, Y + H - 2, Z0 - 18.3, mid + 32.3, Y + H, Z0 - 17.9, C.Oro, SMOOTH)
	estandarte(m, mid - 20, Y, Z0 - 6, 22, C.Verde, true)
	estandarte(m, mid + 20, Y, Z0 - 6, 22, C.Verde, true)
	-- Muros interiores
	local CX0, CX1, CZ0, CZ1 = X0 + 44, X1 - 44, 116, 270 -- patio
	wallSide(m, "MuroInterior", "S", X0 + 4, Z0, X1 - 4, CZ0, Y, H, 4, { { mid, 20, 14 } }, C.Estuco, LIME) -- vestíbulo
	-- Muros de las alas, con dos puertas al patio cada uno
	for _, wx in ipairs({ CX0 - 4, CX1 }) do
		wallSide(m, "MuroInterior", "O", wx, CZ0 - 4, wx + 4, CZ1 + 4, Y, H, 4, { { 160, 10, 12 }, { 230, 10, 12 } }, C.Estuco, LIME)
	end
	box(m, "MuroInterior", X0 + 4, Y, 191, CX0 - 4, Y + H, 195, C.Estuco, LIME)
	box(m, "MuroInterior", CX1 + 4, Y, 191, X1 - 4, Y + H, 195, C.Estuco, LIME)
	-- Muro entre el patio y la sala del trono, con tres puertas
	wallSide(m, "MuroInterior", "N", X0 + 4, CZ1, X1 - 4, CZ1 + 4, Y, H, 4, { { mid - 22, 10, 12 }, { mid, 16, 16 }, { mid + 22, 10, 12 } }, C.Estuco, LIME)
	-- Techos (el patio queda abierto)
	local ty = Y + H
	box(m, "Techo", X0 - 1, ty, Z0 - 1, X1 + 1, ty + 1.5, CZ0, C.Estuco, LIME)
	box(m, "Techo", X0 - 1, ty, CZ0, CX0, ty + 1.5, CZ1, C.Estuco, LIME)
	box(m, "Techo", CX1, ty, CZ0, X1 + 1, ty + 1.5, CZ1, C.Estuco, LIME)
	box(m, "Techo", X0 - 1, ty, CZ1, X1 + 1, ty + 1.5, Z1 + 1, C.Estuco, LIME)
	-- Almenas
	for x = X0 + 4, X1 - 4, 12 do
		box(m, "Almena", x - 1.5, ty + 1.5, Z0 - 1, x + 1.5, ty + 4.5, Z0 + 1, C.Estuco, LIME)
		box(m, "Almena", x - 1.5, ty + 1.5, Z1 - 1, x + 1.5, ty + 4.5, Z1 + 1, C.Estuco, LIME)
	end
	for z = Z0 + 16, Z1 - 4, 12 do
		box(m, "Almena", X0 - 1, ty + 1.5, z - 1.5, X0 + 1, ty + 4.5, z + 1.5, C.Estuco, LIME)
		box(m, "Almena", X1 - 1, ty + 1.5, z - 1.5, X1 + 1, ty + 4.5, z + 1.5, C.Estuco, LIME)
	end
	-- Patio con jardín y estanque
	box(m, "Jardin", CX0, Y, CZ0, CX1, Y + 0.3, CZ1, C.Pasto, M.LeafyGrass)
	banda(m, "BordeEstanque", mid - 15, 182, mid + 15, 204, Y, Y + 1.2, 2, C.Piedra, LIME)
	local agua = box(m, "Estanque", mid - 15, Y + 0.4, 182, mid + 15, Y + 1, 204, C.Agua, M.Glass)
	agua.Transparency = 0.35
	agua.CanCollide = false
	for _, p in ipairs({ { CX0 + 9, 135 }, { CX1 - 9, 135 }, { CX0 + 9, 255 }, { CX1 - 9, 255 } }) do
		cyl(m, "Tronco", p[1], Y, p[2], 0.9, 9, C.Madera, WOOD)
		ball(m, "Copa", p[1], Y + 12, p[2], 5, C.Verde, M.LeafyGrass)
	end
	for _, p in ipairs({ { mid - 22, 170 }, { mid + 22, 170 }, { mid - 22, 215 }, { mid + 22, 215 }, { mid - 18, 240 }, { mid + 18, 150 } }) do
		ball(m, "Arbusto", p[1], Y + 1.5, p[2], 2.4, rgb(60, 120, 50), M.LeafyGrass)
		ball(m, "Flores", p[1] + 0.8, Y + 3.4, p[2] + 0.6, 0.9, C.Flor, SMOOTH)
	end
	-- Sala del trono
	local s = folder(m, "SalaTrono")
	local HZ0, HZ1 = CZ1 + 4, Z1 - 4
	for _, x in ipairs({ mid - 42, mid + 42 }) do
		for z = HZ0 + 18, HZ1 - 40, 22 do
			cyl(s, "Columna", x, Y, z, 2.2, H, C.Rojo, LIME)
		end
	end
	box(s, "Alfombra", mid - 10, Y, HZ0, mid + 10, Y + 0.15, HZ1 - 36, C.Paja, FABRIC)
	box(s, "AlfombraBorde", mid - 11, Y, HZ0, mid + 11, Y + 0.12, HZ1 - 36, C.Rojo, FABRIC)
	-- Estrado de tres escalones
	local dz = HZ1
	box(s, "Estrado", mid - 30, Y, dz - 34, mid + 30, Y + 1.5, dz, C.PiedraOscura, SLATE)
	box(s, "Estrado", mid - 22, Y + 1.5, dz - 26, mid + 22, Y + 3, dz, C.Piedra, SLATE)
	box(s, "Estrado", mid - 14, Y + 3, dz - 18, mid + 14, Y + 4.5, dz, C.Oro, SLATE)
	local ty2 = Y + 4.5
	local t = folder(s, "Trono")
	box(t, "Asiento", mid - 4, ty2, dz - 11, mid + 4, ty2 + 3, dz - 5, C.Verde, FABRIC)
	box(t, "Base", mid - 4.5, ty2, dz - 11.5, mid + 4.5, ty2 + 1, dz - 4.5, C.Oro, SLATE)
	box(t, "Respaldo", mid - 4.5, ty2, dz - 5, mid + 4.5, ty2 + 11, dz - 3.5, C.Oro, SLATE)
	box(t, "RespaldoTela", mid - 3.5, ty2 + 3, dz - 5.2, mid + 3.5, ty2 + 10, dz - 5, C.Verde, FABRIC)
	-- Penacho de plumas detrás del trono
	local plumas = { C.Verde, C.Azul, C.Verde, C.Oro, C.Rojo, C.Oro, C.Verde, C.Azul, C.Verde }
	for i, col in ipairs(plumas) do
		local a = (i - 5) * 0.2
		local cf = CFrame.new(mid, ty2 + 4, dz - 2.6) * CFrame.Angles(0, 0, a) * CFrame.new(0, 5, 0)
		piece(t, "Pluma", "Part", Vector3.new(2, 8, 0.4), cf, col, FABRIC)
	end
	-- Tapiz detrás
	box(s, "Tapiz", mid - 28, Y + 2, dz - 0.6, mid + 28, Y + 16, dz, C.Verde, FABRIC)
	box(s, "TapizBorde", mid - 29, Y + 1.5, dz - 0.5, mid + 29, Y + 16.5, dz - 0.1, C.Oro, FABRIC)
	estandarte(s, mid - 34, Y, dz - 8, 16, C.Verde, true)
	estandarte(s, mid + 34, Y, dz - 8, 16, C.Verde, true)
	for _, p in ipairs({ { mid - 18, HZ0 + 30 }, { mid + 18, HZ0 + 30 }, { mid - 18, HZ0 + 80 }, { mid + 18, HZ0 + 80 } }) do
		brasero(s, p[1], Y, p[2], 1)
	end
	-- Petates para los nobles a los lados
	for k = 0, 3 do
		box(s, "Petate", mid - 36, Y, HZ0 + 20 + k * 18, mid - 27, Y + 0.2, HZ0 + 30 + k * 18, C.Paja, FABRIC)
		box(s, "Petate", mid + 27, Y, HZ0 + 20 + k * 18, mid + 36, Y + 0.2, HZ0 + 30 + k * 18, C.Paja, FABRIC)
	end
	-- ThroneSpawn: donde aparece el Emperador, frente al estrado
	local sp = Instance.new("SpawnLocation")
	sp.Name = "ThroneSpawn"
	sp.Size = Vector3.new(8, 0.3, 8)
	sp.CFrame = CFrame.new(world(mid, Y + 0.3, dz - 42))
	sp.Anchored = true
	sp.Color = C.Rojo
	sp.Material = FABRIC
	sp.Neutral = false
	sp.TeamColor = BrickColor.new(rgb(239, 184, 56))
	sp.AllowTeamChangeOnTouch = false
	sp.Duration = 0
	sp.Parent = s
	count = count + 1
	tag(sp, "ThroneSpawn")
end

local function tableroTrabajos(root, x, z)
	local m = folder(root, "TableroTrabajos")
	cyl(m, "Poste", x - 13, -0.5, z, 0.7, 13.5, C.Madera, WOOD)
	cyl(m, "Poste", x + 13, -0.5, z, 0.7, 13.5, C.Madera, WOOD)
	local panel = box(m, "Tablero", x - 14, 4, z - 0.5, x + 14, 11.5, z + 0.5, rgb(150, 105, 60), PLANKS)
	panel:SetAttribute("Zone", "City")
	tag(panel, "JobBoard")
	wedge(m, "Techo", x - 16, 13, z - 3, x + 16, 15.5, z, "N", C.Paja, FABRIC)
	wedge(m, "Techo", x - 16, 13, z, x + 16, 15.5, z + 3, "S", C.Paja, FABRIC)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(560, 150)
	gui.Parent = panel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = "TRABAJOS"
	label.TextScaled = true
	label.Font = Enum.Font.Fantasy
	label.TextColor3 = rgb(250, 230, 180)
	label.Parent = gui
end

local function spawnsYZonas(root, plaza)
	local m = folder(root, "Etiquetas")
	for _, p in ipairs({ { -480, 70 }, { 60, -480 }, { 60, 480 } }) do
		local sp = Instance.new("SpawnLocation")
		sp.Name = "CitySpawn"
		sp.Size = Vector3.new(12, 1, 12)
		sp.CFrame = CFrame.new(world(p[1], 0, p[2]))
		sp.Anchored = true
		sp.Color = C.Camino
		sp.Material = SLATE
		sp.Neutral = true
		sp.Duration = 0
		sp.Parent = m
		count = count + 1
		tag(sp, "CitySpawn")
	end
	-- Lugares de trabajo del templo (barrer, ofrendas). Invisibles.
	local spots = { { 60, -95 }, { 60, 95 }, { -95, -50 }, { -95, 50 }, { -60, 115 }, { -300, -70 } }
	for _, p in ipairs(spots) do
		local j = box(m, "JobSpot", p[1] - 3, 0.2, p[2] - 3, p[1] + 3, 1.2, p[2] + 3, C.Oro, SMOOTH)
		j.Transparency = 1
		j.CanCollide = false
		j:SetAttribute("Job", "Templo")
		tag(j, "JobSpot")
	end
	-- Zona de ciudad sobre toda la isla de la plaza
	local z = Instance.new("Part")
	z.Name = "CityZone"
	z.Anchored = true
	z.CanCollide = false
	z.CanTouch = false
	z.CanQuery = false
	z.Transparency = 1
	z.Size = Vector3.new(plaza.x1 - plaza.x0, 300, plaza.z1 - plaza.z0)
	z.CFrame = CFrame.new((plaza.x0 + plaza.x1) / 2, OY + 140, (plaza.z0 + plaza.z1) / 2)
	z.Parent = m
	count = count + 1
	tag(z, "CityZone")
end

----------------------------------------------------------------
-- Principal
----------------------------------------------------------------
return function(opts)
	cfg = {}
	for k, v in pairs(DEFAULTS) do
		cfg[k] = v
	end
	for k, v in pairs(opts or {}) do
		cfg[k] = v
	end
	count = 0
	local t0 = os.clock()

	-- Misma cuenta que el terreno: celdas de 4 studs, múltiplo de 32
	local NC = math.floor(N * cfg.Escala / 32) * 32
	local size = NC * 4
	local ox, oz = cfg.Centro.X - size / 2, cfg.Centro.Z - size / 2
	local function edge(k)
		return math.ceil(k * NC / N - 0.5) * 4
	end
	local plaza = {
		x0 = ox + edge(PLAZA_COL0),
		x1 = ox + edge(PLAZA_COL1 + 1),
		z0 = oz + edge(PLAZA_ROW0),
		z1 = oz + edge(PLAZA_ROW1 + 1),
	}
	OX = ox + (edge(CALZ_NS_COL0) + edge(CALZ_NS_COL1 + 1)) / 2
	OZ = oz + (edge(CALZ_O_ROW0) + edge(CALZ_O_ROW1 + 1)) / 2
	OY = cfg.Centro.Y + cfg.NivelAgua + cfg.AlturaChinampas + cfg.AlturaPlaza
	print(string.format("[Recinto] Plaza de %.0f x %.0f studs; centro del recinto en (%.0f, %.0f, %.0f)", plaza.x1 - plaza.x0, plaza.z1 - plaza.z0, OX, OY, OZ))
	local need = 790
	if OX - plaza.x0 < need - 30 or plaza.x1 - OX < need or OZ - plaza.z0 < need - 30 or plaza.z1 - OZ < need then
		warn("[Recinto] La plaza es más chica que el recinto con esta Escala. Prueba MitadMuro más chico o PalacioEmperador = false.")
	end

	local old = workspace:FindFirstChild("RecintoSagrado")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "RecintoSagrado"

	pisos(root)
	coatepantli(root)
	temploMayor(root)
	temploQuetzalcoatl(root)
	altarOfrendas(root)
	juegoDePelota(root)
	calmecac(root)
	if cfg.TemplosMenores then
		temploMenor(root, "TemploTezcatlipoca", 140, -320, "S", C.Negro, C.Negro, C.Rojo)
		temploMenor(root, "TemploTonatiuh", 140, 320, "N", C.Ocre, C.Ocre, C.Rojo)
		temploMenor(root, "TemploXochiquetzal", -110, -340, "S", C.Rosa, C.Estuco, C.Rosa)
		temploMenor(root, "TemploChalchiuhtlicue", -110, 340, "N", C.Turquesa, C.Estuco, C.Turquesa)
		plataforma(root, 350, -300, C.Ocre)
		plataforma(root, 350, 300, C.Turquesa)
		plataforma(root, -360, -170, C.Rojo)
		plataforma(root, -360, 170, C.Verde)
	end
	palacio(root)
	tableroTrabajos(root, -470, -70)
	spawnsYZonas(root, plaza)

	root.WorldPivot = CFrame.new(world(0, 0, 0))
	root.Parent = workspace
	print(string.format("[Recinto] Listo: %d partes en %.1f s", count, os.clock() - t0))
	return root
end
