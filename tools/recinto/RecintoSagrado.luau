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
	PuertaNS = 80, -- las entradas norte y sur van un poco al este del centro, como en la maqueta
	-- Aspecto
	VariacionColor = 0.05, -- cada pieza sale un poco más clara u oscura (0 = colores parejos)
	-- Mallas: si existe un modelo importado con este nombre (en ServerStorage o Workspace),
	-- los edificios se toman de ese modelo y de las partes solo quedan braseros, estandartes,
	-- spawns, etiquetas y la pelota.
	Mallas = true,
	ModeloMallas = "RecintoMallas",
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
-- Materiales con textura. Plaster es de los materiales nuevos de Roblox; si no existe se usa Limestone.
local function material(name, fallback)
	local ok, m = pcall(function()
		return Enum.Material[name]
	end)
	if ok and m then
		return m
	end
	return fallback
end
local PLASTER = material("Plaster", LIME) -- estuco pintado
local COBBLE = M.Cobblestone -- cuerpos de pirámides y plataformas
local THATCH = M.Grass -- techos de paja (con color de paja)

----------------------------------------------------------------
-- Estado de la construcción
----------------------------------------------------------------
local cfg
local OX, OY, OZ = 0, 0, 0 -- origen local: centro del recinto, a nivel del piso de la plaza
local count = 0
local usarMallas -- se define más abajo
local rng = Random.new(1325)

local function clamp01(v)
	if v < 0 then
		return 0
	elseif v > 1 then
		return 1
	end
	return v
end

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
	local v = cfg.VariacionColor
	if v > 0 and mat ~= M.Neon and mat ~= M.Glass then
		local k = 1 + (rng:NextNumber() * 2 - 1) * v
		color = Color3.new(clamp01(color.R * k), clamp01(color.G * k), clamp01(color.B * k))
	end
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
local function stairs(parent, name, tx, tz, bajo, width, y0, y1, rise, color, mat, tf)
	local h = y1 - y0
	local n = math.max(1, math.ceil(h / rise - 1e-6))
	local r = h / n
	local t = r * (tf or 1) -- tf < 1 = escalera más empinada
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
-- gaps = { N = {centro, ancho}, S = ..., O = ..., E = ... } deja libre la puerta de ese lado
local function banda(parent, name, x0, z0, x1, z1, y0, y1, o, color, mat, gaps)
	gaps = gaps or {}
	local function tiraX(za, zb, gap)
		if gap then
			box(parent, name, x0 - o, y0, za, gap[1] - gap[2] / 2, y1, zb, color, mat)
			box(parent, name, gap[1] + gap[2] / 2, y0, za, x1 + o, y1, zb, color, mat)
		else
			box(parent, name, x0 - o, y0, za, x1 + o, y1, zb, color, mat)
		end
	end
	local function tiraZ(xa, xb, gap)
		if gap then
			box(parent, name, xa, y0, z0, xb, y1, gap[1] - gap[2] / 2, color, mat)
			box(parent, name, xa, y0, gap[1] + gap[2] / 2, xb, y1, z1, color, mat)
		else
			box(parent, name, xa, y0, z0, xb, y1, z1, color, mat)
		end
	end
	tiraX(z0 - o, z0, gaps.N)
	tiraX(z1, z1 + o, gaps.S)
	tiraZ(x0 - o, x0, gaps.O)
	tiraZ(x1, x1 + o, gaps.E)
end

-- Almenas (remates en forma de caracol cortado) alrededor de un techo
local function almenas(parent, x0, z0, x1, z1, y, paso, a, h, color)
	local function fila(ax, az, bx, bz)
		local L = math.max(math.abs(bx - ax), math.abs(bz - az))
		local n = math.max(1, math.floor(L / paso))
		for i = 0, n do
			local t = (i + 0.0) / n
			local x, z = ax + (bx - ax) * t, az + (bz - az) * t
			box(parent, "Almena", x - a / 2, y, z - a / 2, x + a / 2, y + h, z + a / 2, color, PLASTER)
		end
	end
	fila(x0, z0, x1, z0)
	fila(x0, z1, x1, z1)
	fila(x0, z0 + paso, x0, z1 - paso)
	fila(x1, z0 + paso, x1, z1 - paso)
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
		box(parent, "Cuerpo" .. (i + 1), cx - ax, y0 - (i == 0 and 0.6 or 0), cz - az, cx + ax, yb, cz + az, colorCuerpo, COBBLE)
		local o = 0.7
		box(parent, "Tablero" .. (i + 1), cx - ax - o, yb, cz - az - o, cx + ax + o, y0 + tierH, cz, colorFranja(i, -1), PLASTER)
		box(parent, "Tablero" .. (i + 1), cx - ax - o, yb, cz, cx + ax + o, y0 + tierH, cz + az + o, colorFranja(i, 1), PLASTER)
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
	local T, H = 8, 15
	local G = 30 -- mitad de la entrada
	local P = cfg.PuertaNS
	-- (lado, eje fijo, centro de la entrada o nil). Como en la maqueta, el lado este no tiene entrada.
	local sides = {
		{ "N", -W, P },
		{ "S", W - T, P },
		{ "O", -W, 0 },
		{ "E", W - T, nil },
	}
	for _, sd in ipairs(sides) do
		local s, fixed, g = sd[1], sd[2], sd[3]
		local spans = g and { { -W, g - G }, { g + G, W } } or { { -W, W } }
		for _, span in ipairs(spans) do
			local a0, a1 = span[1], span[2]
			if s == "N" or s == "S" then
				box(m, "Zocalo", a0, -0.6, fixed - 0.5, a1, 2, fixed + T + 0.5, C.PiedraOscura, COBBLE)
				box(m, "Muro", a0, 2, fixed, a1, H, fixed + T, C.Estuco, PLASTER)
				box(m, "Cornisa", a0, H - 1.2, fixed - 0.4, a1, H - 0.1, fixed + T + 0.4, C.Rojo, PLASTER)
			else
				box(m, "Zocalo", fixed - 0.5, -0.6, a0, fixed + T + 0.5, 2, a1, C.PiedraOscura, COBBLE)
				box(m, "Muro", fixed, 2, a0, fixed + T, H, a1, C.Estuco, PLASTER)
				box(m, "Cornisa", fixed - 0.4, H - 1.2, a0, fixed + T + 0.4, H - 0.1, a1, C.Rojo, PLASTER)
			end
			local a = a0 + 6
			while a <= a1 - 4 do
				if s == "N" or s == "S" then
					box(m, "Almena", a - 2, H, fixed + 2, a + 2, H + 3.5, fixed + T - 2, C.Estuco, PLASTER)
				else
					box(m, "Almena", fixed + 2, H, a - 2, fixed + T - 2, H + 3.5, a + 2, C.Estuco, PLASTER)
				end
				a = a + 20
			end
			a = a0 + 24
			while a <= a1 - 16 do
				local yHead = 7
				if s == "N" then
					cabeza(m, a, yHead, -W, "N", 1.1)
				elseif s == "S" then
					cabeza(m, a, yHead, W, "S", 1.1)
				elseif s == "O" then
					cabeza(m, -W, yHead, a, "O", 1.1)
				else
					cabeza(m, W, yHead, a, "E", 1.1)
				end
				a = a + 48
			end
		end
		if g then
			for _, sgn in ipairs({ -1, 1 }) do
				local a0, a1 = g + sgn * G, g + sgn * (G + 10)
				if s == "N" or s == "S" then
					box(m, "Pilar", a0, -0.6, fixed - 2, a1, 24, fixed + T + 2, C.Estuco, PLASTER)
					box(m, "Remate", a0 - sgn * 0.5, 24, fixed - 2.5, a1 + sgn * 0.5, 27, fixed + T + 2.5, C.Rojo, PLASTER)
					local inward = (s == "N") and 1 or -1
					local wallIn = (s == "N") and (fixed + T) or fixed
					local wallOut = (s == "N") and fixed or (fixed + T)
					brasero(m, g + sgn * (G + 18), 0, wallIn + inward * 8, 1.2)
					estandarte(m, g + sgn * (G + 5), 0, wallOut - inward * 5, 22, sgn < 0 and C.Verde or C.Rojo, true)
				else
					box(m, "Pilar", fixed - 2, -0.6, a0, fixed + T + 2, 24, a1, C.Estuco, PLASTER)
					box(m, "Remate", fixed - 2.5, 24, a0 - sgn * 0.5, fixed + T + 2.5, 27, a1 + sgn * 0.5, C.Rojo, PLASTER)
					local inward = (s == "O") and 1 or -1
					local wallIn = (s == "O") and (fixed + T) or fixed
					local wallOut = (s == "O") and fixed or (fixed + T)
					brasero(m, wallIn + inward * 8, 0, g + sgn * (G + 18), 1.2)
					estandarte(m, wallOut - inward * 5, 0, g + sgn * (G + 5), 22, sgn < 0 and C.Verde or C.Rojo, false)
				end
			end
		end
	end
end

local function pisos(root)
	local m = folder(root, "Pisos")
	local W = cfg.MitadMuro - 8
	local P = cfg.PuertaNS
	box(m, "PisoRecinto", -W, -0.6, -W, W, 0.2, W, C.Piso, PAVE)
	box(m, "CaminoOeste", -W, 0.2, -12, -228, 0.35, 12, C.Camino, COBBLE)
	box(m, "CaminoNorte", P - 12, 0.2, -W, P + 12, 0.35, -120, C.Camino, COBBLE)
	box(m, "CaminoSur", P - 12, 0.2, 120, P + 12, 0.35, W, C.Camino, COBBLE)
	for _, x in ipairs({ -360, -320, -280, -240 }) do
		brasero(m, x, 0.2, -30, 1)
		brasero(m, x, 0.2, 30, 1)
	end
	-- Cuauhxicalli (recipiente de piedra) frente a la entrada oeste
	cyl(m, "Cuauhxicalli", -300, -0.2, -40, 4, 3.2, C.Basalto, BASALT)
	cyl(m, "CuauhxicalliCentro", -300, 3, -40, 2.6, 0.1, C.Negro, BASALT)
end

local function temploMayor(root)
	local m = folder(root, "TemploMayor")
	local cx, cz = 230, 0
	local NT, TH = 5, 26 -- cuerpos y alto de cada uno
	local function franja(i, mitad)
		return mitad < 0 and C.Azul or C.Rojo
	end
	-- Plataforma baja (como en la maqueta, el templo se levanta sobre un basamento)
	box(m, "Basamento", cx - 116, -0.6, cz - 118, cx + 116, 3, cz + 118, C.Piedra, COBBLE)
	box(m, "BasamentoTablero", cx - 116.5, 2, cz - 118.5, cx + 116.5, 2.9, cz + 118.5, C.Rojo, PLASTER)
	local top, thx = piramide(m, cx, cz, 108, 112, 10, TH, NT, C.Piedra, franja)
	local TOP = top
	local front = cx - thx
	box(m, "PisoCima", front, TOP, cz - (112 - 40), cx + thx, TOP + 0.4, cz + (112 - 40), C.Piedra, SLATE)
	local run = 0
	for _, zc in ipairs({ -38, 38 }) do
		run = stairs(m, "Escalon", front, zc, "O", 44, 0, top, 1.6, C.PiedraOscura, SLATE, 0.72)
	end
	local foot = front - run
	for _, a in ipairs({ { -69, -60 }, { -16, 16 }, { 60, 69 } }) do
		wedge(m, "Alfarda", foot - 2, -0.6, a[1], front, top + 3, a[2], "O", C.Estuco, PLASTER)
		box(m, "Dado", front, top, a[1], front + 7, top + 6, a[2], C.Estuco, PLASTER)
		box(m, "DadoFranja", front - 0.3, top + 2, a[1] - 0.3, front + 7.3, top + 3.2, a[2] + 0.3, C.Rojo, PLASTER)
	end
	for _, z in ipairs({ -64.5, -9, 9, 64.5 }) do
		cabeza(m, foot - 2, 4, z, "O", 1.6)
	end
	-- Escalones con franja a media altura (descanso visual de cada cuerpo)
	cyl(m, "PiedraCoyolxauhqui", foot - 20, -0.2, 30, 12, 1.2, rgb(200, 170, 150), M.Sandstone)
	cyl(m, "PiedraCoyolxauhquiAro", foot - 20, 0.95, 30, 8.5, 0.15, C.Ocre, PLASTER)
	cyl(m, "PiedraRedonda", foot - 14, -0.2, -42, 8, 1.4, C.PiedraOscura, BASALT)

	-- Templos de arriba
	local x0, x1 = front + 30, front + 112
	local WH, RH = 32, 30 -- alto de muros y del techo alto
	local function cella(name, z0, z1, wallColor, doorZ)
		local t = folder(m, name)
		box(t, "Piso", x0 - 6, TOP, z0 - 2, x1 + 2, TOP + 1.5, z1 + 2, C.Piedra, SLATE)
		local y0 = TOP + 1.5
		room(t, "Muro", x0, z0, x1, z1, y0, WH, 3.5, { O = { { doorZ, 16, 19 } } }, wallColor, PLASTER)
		box(t, "Dintel", x0 - 0.8, y0 + 19, doorZ - 10, x0 + 0.3, y0 + 20.5, doorZ + 10, C.Madera, WOOD)
		box(t, "Jamba", x0 - 0.8, y0, doorZ - 10, x0 + 0.3, y0 + 19, doorZ - 8, C.Madera, WOOD)
		box(t, "Jamba", x0 - 0.8, y0, doorZ + 8, x0 + 0.3, y0 + 19, doorZ + 10, C.Madera, WOOD)
		box(t, "Techo", x0 - 2.5, y0 + WH, z0 - 2.5, x1 + 2.5, y0 + WH + 2.5, z1 + 2.5, wallColor, PLASTER)
		box(t, "Viga", x0 - 3.2, y0 + WH - 1.2, z0 - 3.2, x0 - 2.5, y0 + WH, z1 + 3.2, C.Madera, WOOD)
		box(t, "TechoAlto", x0 + 8, y0 + WH + 2.5, z0 + 1, x1, y0 + WH + 2.5 + RH, z1 - 1, wallColor, PLASTER)
		box(t, "Pedestal", x1 - 18, y0, doorZ - 5, x1 - 8, y0 + 6, doorZ + 5, C.PiedraOscura, SLATE)
		box(t, "Idolo", x1 - 16, y0 + 6, doorZ - 3, x1 - 10, y0 + 16, doorZ + 3, C.Oro, PLASTER)
		return t, y0
	end
	local tl, y0 = cella("TemploTlaloc", -66, -8, C.Estuco, -37)
	-- Fachada de Tláloc: franjas azules verticales y celosía en el techo alto
	for _, z in ipairs({ -62, -54, -20, -12 }) do
		box(tl, "FranjaAzul", x0 - 0.4, y0, z - 1.8, x0, y0 + WH, z + 1.8, C.Azul, PLASTER)
	end
	box(tl, "FranjaDintel", x0 - 0.4, y0 + 22, -48, x0, y0 + 25, -26, C.Azul, PLASTER)
	local yr = y0 + WH + 2.5
	for i = 0, 4 do
		local z = -61 + i * 12
		cyl(tl, "RemateNube", x0 + 3, yr, z, 3.4, 11, (i % 2 == 0) and C.Azul or C.Blanco, PLASTER)
		ball(tl, "RemateNubeTope", x0 + 3, yr + 11, z, 3.4, (i % 2 == 0) and C.Azul or C.Blanco, PLASTER)
	end
	-- Huitzilopochtli: rojo con banda blanca, remate con flores blancas
	local hu = cella("TemploHuitzilopochtli", 8, 66, C.Rojo, 37)
	banda(hu, "Banda", x0, 8, x1, 66, y0 + 24, y0 + 26.5, 0.4, C.Blanco, PLASTER)
	box(hu, "Remate", x0 + 1, yr, 10, x0 + 6, yr + 14, 64, C.Rojo, PLASTER)
	for i = 0, 6 do
		ball(hu, "Flor", x0 + 0.8, yr + 7, 13 + i * 8.5, 2.4, C.Blanco, PLASTER)
	end
	-- Braseros, estandartes y figuras portaestandarte
	for _, z in ipairs({ -54, -22, 22, 54 }) do
		brasero(m, front + 18, TOP, z, 1.4)
	end
	for _, z in ipairs({ -76, 76 }) do
		estandarte(m, front + 4, TOP, z, 24, z < 0 and C.Azul or C.Rojo, false)
	end
	for _, z in ipairs({ -22, 22 }) do
		box(m, "Portaestandarte", front + 2, TOP, z - 2.5, front + 7, TOP + 9, z + 2.5, C.Estuco, PLASTER)
		ball(m, "PortaestandarteCabeza", front + 4.5, TOP + 11, z, 2.3, C.Estuco, PLASTER)
	end
	brasero(m, foot - 5, 0.2, -78, 2)
	brasero(m, foot - 5, 0.2, 78, 2)
end

local function temploQuetzalcoatl(root)
	local m = folder(root, "TemploQuetzalcoatl")
	local cx, cz = -147, -45
	box(m, "Plataforma", cx - 38, -0.6, cz - 38, cx + 38, 9, cz + 38, C.Piedra, COBBLE)
	box(m, "Tablero", cx - 38.6, 7, cz - 38.6, cx + 38.6, 8.9, cz + 38.6, C.Ocre, PLASTER)
	cyl(m, "Base", cx, 9, cz, 31, 7, C.Piedra, COBBLE)
	cyl(m, "BaseBanda", cx, 14.4, cz, 31.4, 1.5, C.Rojo, PLASTER)
	cyl(m, "Base2", cx, 16, cz, 25, 6, C.Piedra, COBBLE)
	cyl(m, "Base2Banda", cx, 20.4, cz, 25.4, 1.5, C.Rojo, PLASTER)
	local TOPQ = 22
	local run = stairs(m, "Escalon", cx + 25, cz, "E", 22, 0, TOPQ, 1.5, C.PiedraOscura, SLATE, 0.8)
	wedge(m, "Alfarda", cx + 25, -0.6, cz - 15, cx + 25 + run + 1, TOPQ + 1.5, cz - 11, "E", C.Estuco, PLASTER)
	wedge(m, "Alfarda", cx + 25, -0.6, cz + 11, cx + 25 + run + 1, TOPQ + 1.5, cz + 15, "E", C.Estuco, PLASTER)
	cabeza(m, cx + 25 + run, 2.5, cz - 13, "E", 0.7)
	cabeza(m, cx + 25 + run, 2.5, cz + 13, "E", 0.7)
	cyl(m, "Templo", cx, TOPQ, cz, 16, 28, C.Estuco, PLASTER)
	cyl(m, "Banda", cx, TOPQ + 23, cz, 16.3, 2.5, C.Rojo, PLASTER)
	cyl(m, "BandaBaja", cx, TOPQ, cz, 16.3, 2, C.Rojo, PLASTER)
	local doorX = cx + 16
	box(m, "Puerta", doorX - 1.1, TOPQ, cz - 5.5, doorX + 0.15, TOPQ + 15, cz + 5.5, C.Negro, SMOOTH)
	box(m, "Mandibula", doorX - 0.5, TOPQ + 15, cz - 8, doorX + 2.5, TOPQ + 18, cz + 8, C.Rojo, PLASTER)
	box(m, "MandibulaBaja", doorX - 0.5, TOPQ, cz - 8, doorX + 2.5, TOPQ + 1.2, cz + 8, C.Rojo, PLASTER)
	for _, z in ipairs({ -5, -1.7, 1.7, 5 }) do
		wedge(m, "Colmillo", doorX + 0.8, TOPQ + 12.5, cz + z - 0.8, doorX + 2, TOPQ + 15, cz + z + 0.8, "N", C.Blanco, SMOOTH)
	end
	box(m, "Ojo", doorX + 0.5, TOPQ + 19, cz - 7, doorX + 1.2, TOPQ + 21.5, cz - 4, C.Blanco, SMOOTH)
	box(m, "Ojo", doorX + 0.5, TOPQ + 19, cz + 4, doorX + 1.2, TOPQ + 21.5, cz + 7, C.Blanco, SMOOTH)
	-- Techo cónico de paja, más alto
	local y = TOPQ + 28
	local r = 20
	while r > 1.5 do
		cyl(m, "Techo", cx, y, cz, r, 3, C.Paja, THATCH)
		y = y + 3
		r = r - 1.8
	end
	ball(m, "Remate", cx, y + 1.5, cz, 2.2, C.Verde, PLASTER)
	brasero(m, cx + 21, TOPQ, cz - 14, 1)
	brasero(m, cx + 21, TOPQ, cz + 14, 1)
end

-- Altar de ofrendas, largo de norte a sur, con escalera al oeste (en el lugar del tzompantli de la maqueta)
local function altarOfrendas(root)
	local m = folder(root, "AltarOfrendas")
	local cx, cz = -40, 20
	box(m, "Base", cx - 14, -0.6, cz - 32, cx + 14, 3, cz + 32, C.Piedra, COBBLE)
	box(m, "Tablero", cx - 14.5, 2, cz - 32.5, cx + 14.5, 2.9, cz + 32.5, C.Turquesa, PLASTER)
	box(m, "Altar", cx - 10, 3, cz - 24, cx + 10, 5.5, cz + 24, C.Estuco, PLASTER)
	stairs(m, "Escalon", cx - 10, cz, "O", 18, 0, 5.5, 1.4, C.PiedraOscura, SLATE)
	piece(m, "PiedraOfrendas", "Part", Vector3.new(1.2, 12, 12), CFrame.new(cx + 6, 11.5, cz), C.Piedra, LIME, Enum.PartType.Cylinder)
	piece(m, "PiedraOfrendasAro", "Part", Vector3.new(1.3, 8, 8), CFrame.new(cx + 5.9, 11.5, cz), C.Turquesa, PLASTER, Enum.PartType.Cylinder)
	box(m, "Soporte", cx + 5, 5.5, cz - 3, cx + 7, 6.5, cz + 3, C.PiedraOscura, SLATE)
	local colores = { C.Flor, C.Oro, C.Rojo, C.Rosa, C.Flor }
	for i = -4, 4 do
		if math.abs(i) >= 1 then
			local z = cz + i * 5
			cyl(m, "Canasta", cx - 4, 5.5, z, 1.8, 1.4, C.Paja, FABRIC)
			for k = 0, 2 do
				ball(m, "Ofrenda", cx - 4 + (k == 1 and -0.6 or 0.3), 7.3, z - 0.8 + k * 0.8, 0.8, colores[(math.abs(i) + k) % #colores + 1], SMOOTH)
			end
		end
	end
	for i = 0, 20 do
		ball(m, "Cempasuchil", cx - 14.6, 3.6, cz - 30 + i * 3, 0.9, (i % 2 == 0) and C.Flor or C.Oro, SMOOTH)
	end
	brasero(m, cx - 12, 0.2, cz - 38, 1)
	brasero(m, cx - 12, 0.2, cz + 38, 1)
end

local function juegoDePelota(root)
	if not cfg.JuegoDePelota then
		return
	end
	local m = folder(root, "JuegoDePelota")
	local cx, cz = -150, 42
	local L, EZ, HW = 50, 20, 36 -- mitad del pasillo, largo de cada cabezal, mitad del ancho
	box(m, "LadoNorte", cx - L, -0.6, cz - HW, cx + L, 12, cz - 15, C.Estuco, PLASTER)
	box(m, "LadoSur", cx - L, -0.6, cz + 15, cx + L, 12, cz + HW, C.Estuco, PLASTER)
	box(m, "FranjaNorte", cx - L, 10.5, cz - 15.3, cx + L, 12, cz - 15, C.Rojo, PLASTER)
	box(m, "FranjaSur", cx - L, 10.5, cz + 15, cx + L, 12, cz + 15.3, C.Rojo, PLASTER)
	wedge(m, "Banca", cx - L, -0.6, cz - 15, cx + L, 4, cz - 9, "S", C.Piedra, COBBLE)
	wedge(m, "Banca", cx - L, -0.6, cz + 9, cx + L, 4, cz + 15, "N", C.Piedra, COBBLE)
	box(m, "Cancha", cx - L - EZ, 0.2, cz - HW, cx + L + EZ, 0.4, cz + HW, rgb(190, 160, 120), M.Sand)
	box(m, "LineaCentro", cx - 0.6, 0.4, cz - 9, cx + 0.6, 0.45, cz + 9, C.Rojo, SMOOTH)
	for _, sgn in ipairs({ -1, 1 }) do
		local xe = cx + sgn * (L + EZ)
		local xin = cx + sgn * L
		box(m, "MuroCabezal", xe, -0.6, cz - HW - 4, xe + sgn * 4, 6, cz - 7, C.Estuco, PLASTER)
		box(m, "MuroCabezal", xe, -0.6, cz + 7, xe + sgn * 4, 6, cz + HW + 4, C.Estuco, PLASTER)
		box(m, "MuroCabezal", xin, -0.6, cz - HW - 4, xe + sgn * 4, 6, cz - HW, C.Estuco, PLASTER)
		box(m, "MuroCabezal", xin, -0.6, cz + HW, xe + sgn * 4, 6, cz + HW + 4, C.Estuco, PLASTER)
	end
	for _, side in ipairs({ -1, 1 }) do
		local zf = cz + side * 15 - side * 0.7
		for k = 0, 9 do
			local a = k * math.pi / 5
			local cf = CFrame.new(cx + math.cos(a) * 2.6, 9 + math.sin(a) * 2.6, zf) * CFrame.Angles(0, 0, a + math.pi / 2)
			piece(m, "Aro", "Part", Vector3.new(1.7, 1.1, 1.4), cf, C.Piedra, COBBLE)
		end
		box(m, "SoporteAro", cx - 0.8, 5, zf - 0.7, cx + 0.8, 6.6, zf + 0.7, C.Piedra, COBBLE)
		stairs(m, "Grada", cx + L, cz + side * 26, "E", 8, 0, 12, 1.5, C.PiedraOscura, SLATE)
	end
	brasero(m, cx - L + 8, 12, cz - 26, 1)
	brasero(m, cx - L + 8, 12, cz + 26, 1)
	if cfg.PelotaSuelta then
		local p = Instance.new("Part")
		p.Name = "Pelota"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(3, 3, 3)
		p.Color = rgb(44, 32, 26)
		p.Material = material("Rubber", SMOOTH)
		p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.3, 0.8)
		p.CFrame = CFrame.new(world(cx, 2.5, cz))
		p.Anchored = false
		p.Parent = m
		count = count + 1
	end
end

-- Calmécac: escuela con patio, puerta al este
local function calmecac(root)
	if not cfg.Calmecac then
		return
	end
	local m = folder(root, "Calmecac")
	local cx, cz, hx, hz = -175, -215, 105, 90
	local y0 = 2
	box(m, "Plataforma", cx - hx - 5, -0.6, cz - hz - 5, cx + hx + 5, y0, cz + hz + 5, C.Piedra, COBBLE)
	stairs(m, "Escalon", cx + hx + 5, cz, "E", 30, 0, y0, 1, C.PiedraOscura, SLATE)
	local x0, x1, z0, z1 = cx - hx, cx + hx, cz - hz, cz + hz
	local H = 14
	room(m, "Muro", x0, z0, x1, z1, y0, H, 3, { E = { { cz, 16, 12 } } }, C.Estuco, PLASTER)
	banda(m, "Zocalo", x0, z0, x1, z1, y0, y0 + 2.5, 0.3, C.Rojo, PLASTER, { E = { cz, 16 } })
	banda(m, "Friso", x0, z0, x1, z1, y0 + H - 2, y0 + H, 0.3, C.Ocre, PLASTER)
	local px0, px1, pz0, pz1 = cx - 50, cx + 50, cz - 32, cz + 32
	local ty = y0 + H
	box(m, "Techo", x0, ty, z0, x1, ty + 1.5, pz0, C.Estuco, PLASTER)
	almenas(m, x0 + 1, z0 + 1, x1 - 1, z1 - 1, ty + 1.5, 6, 1.6, 2.6, C.Estuco)
	box(m, "Techo", x0, ty, pz1, x1, ty + 1.5, z1, C.Estuco, PLASTER)
	box(m, "Techo", x0, ty, pz0, px0, ty + 1.5, pz1, C.Estuco, PLASTER)
	box(m, "Techo", px1, ty, pz0, x1, ty + 1.5, pz1, C.Estuco, PLASTER)
	for x = px0, px1 + 0.1, 12.5 do
		cyl(m, "Columna", x, y0, pz0, 1.4, H, C.Estuco, PLASTER)
		cyl(m, "Columna", x, y0, pz1, 1.4, H, C.Estuco, PLASTER)
	end
	for z = pz0 + 12.8, pz1 - 12, 12.8 do
		cyl(m, "Columna", px0, y0, z, 1.4, H, C.Estuco, PLASTER)
		cyl(m, "Columna", px1, y0, z, 1.4, H, C.Estuco, PLASTER)
	end
	box(m, "Patio", px0, y0, pz0, px1, y0 + 0.2, pz1, C.Pasto, M.LeafyGrass)
	-- Aulas al norte y al sur, con petates
	for _, zz in ipairs({ { z0 + 3, pz0 - 4 }, { pz1 + 4, z1 - 3 } }) do
		for _, x in ipairs({ cx - 52, cx, cx + 52 }) do
			box(m, "Pared", x - 1, y0, zz[1], x + 1, y0 + H, zz[2], C.Estuco, PLASTER)
		end
		for _, x in ipairs({ cx - 78, cx - 26, cx + 26, cx + 78 }) do
			for k = 0, 1 do
				box(m, "Petate", x - 8 + k * 9, y0, zz[1] + 8, x - 2 + k * 9, y0 + 0.2, zz[1] + 22, C.Paja, FABRIC)
			end
		end
	end
	brasero(m, cx - 30, y0 + 0.2, cz, 0.8)
	brasero(m, cx + 30, y0 + 0.2, cz, 0.8)
	estandarte(m, x1 + 9, 0, cz - 14, 18, C.Negro, false)
	estandarte(m, x1 + 9, 0, cz + 14, 18, C.Negro, false)
end

-- Templo menor: pirámide de 3 cuerpos con templo arriba. a0 = mitad de la base, tierH = alto de cada cuerpo
local function temploMenor(root, name, cx, cz, dir, colorFranja, colorTemplo, colorRemate, a0, tierH, yb)
	local m = folder(root, name)
	a0, tierH, yb = a0 or 38, tierH or 9, yb or 0
	local inset = a0 * 0.16
	local top = yb + 3 * tierH
	local h = a0 - 2 * inset
	local k = a0 / 38
	for i = 0, 2 do
		local a = a0 - i * inset
		local y0 = yb + i * tierH
		box(m, "Cuerpo" .. (i + 1), cx - a, y0 - (i == 0 and 0.6 or 0), cz - a, cx + a, y0 + tierH * 0.73, cz + a, C.Piedra, COBBLE)
		box(m, "Tablero" .. (i + 1), cx - a - 0.6, y0 + tierH * 0.73, cz - a - 0.6, cx + a + 0.6, y0 + tierH, cz + a + 0.6, colorFranja, PLASTER)
	end
	local tx, tz = fs(cx, cz, dir, h, 0)
	local sw = 16 * k
	local run = stairs(m, "Escalon", tx, tz, dir, sw, yb, top, 1.5, C.PiedraOscura, SLATE, 0.8)
	for _, s in ipairs({ -sw / 2 - 1.2, sw / 2 + 1.2 }) do
		local ax, az = fs(cx, cz, dir, h, s - 1.2)
		local bx, bz = fs(cx, cz, dir, h + run + 1, s + 1.2)
		wedge(m, "Alfarda", ax, yb - 0.6, az, bx, top + 1.5, bz, dir, C.Estuco, PLASTER)
	end
	local t = folder(m, "Templo")
	local f0, f1, sh = -(h - 4 * k), h - 16 * k, h - 10 * k
	local xa, za = fs(cx, cz, dir, f1, -sh)
	local xb, zb = fs(cx, cz, dir, f0, sh)
	local x0, x1 = math.min(xa, xb), math.max(xa, xb)
	local z0, z1 = math.min(za, zb), math.max(za, zb)
	local wh = 14 * k
	local doors = {}
	doors[dir] = { { (dir == "N" or dir == "S") and cx or cz, 8 * k, 10 * k } }
	room(t, "Muro", x0, z0, x1, z1, top, wh, 2, doors, colorTemplo, PLASTER)
	box(t, "Techo", x0 - 1.5, top + wh, z0 - 1.5, x1 + 1.5, top + wh + 1.5, z1 + 1.5, colorTemplo, PLASTER)
	almenas(t, x0 - 0.5, z0 - 0.5, x1 + 0.5, z1 + 0.5, top + wh + 1.5, 3.2 * k, 1.4 * k, 2.2 * k, colorTemplo)
	local step = sh / 2
	for s = -sh + 2, sh - 1.9, step do
		local bx2, bz2 = fs(cx, cz, dir, f1 - 1, s)
		box(t, "Remate", bx2 - 1.5, top + wh + 1.5, bz2 - 1.5, bx2 + 1.5, top + wh + 6 * k, bz2 + 1.5, colorRemate, PLASTER)
	end
	local b1x, b1z = fs(cx, cz, dir, h - 8 * k, -(h - 14 * k))
	local b2x, b2z = fs(cx, cz, dir, h - 8 * k, h - 14 * k)
	brasero(m, b1x, top, b1z, 0.9 * k)
	brasero(m, b2x, top, b2z, 0.9 * k)
	return m
end

local function plataforma(root, name, cx, cz, hx, hz, color)
	local m = folder(root, name)
	box(m, "Base", cx - hx, -0.6, cz - hz, cx + hx, 4, cz + hz, C.Piedra, COBBLE)
	box(m, "Tablero", cx - hx - 0.5, 3, cz - hz - 0.5, cx + hx + 0.5, 3.9, cz + hz + 0.5, color, PLASTER)
	stairs(m, "Escalon", cx - hx, cz, "O", 14, 0, 4, 1.4, C.PiedraOscura, SLATE)
	stairs(m, "Escalon", cx + hx, cz, "E", 14, 0, 4, 1.4, C.PiedraOscura, SLATE)
	estandarte(m, cx - hx + 4, 4, cz - hz + 4, 16, color, true)
	estandarte(m, cx + hx - 4, 4, cz + hz - 4, 16, color, true)
	return m
end

-- Adoratorio redondo pequeño con techo de paja
local function adoratorio(root, name, cx, cz, r, color)
	local m = folder(root, name)
	cyl(m, "Base", cx, -0.6, cz, r, 4.6, C.Piedra, COBBLE)
	cyl(m, "Banda", cx, 3, cz, r + 0.3, 0.9, color, PLASTER)
	cyl(m, "Base2", cx, 4, cz, r * 0.75, 3, C.Piedra, COBBLE)
	stairs(m, "Escalon", cx - r * 0.75, cz, "O", 8, 0, 7, 1.4, C.PiedraOscura, SLATE)
	cyl(m, "Templo", cx, 7, cz, r * 0.48, 9, C.Estuco, PLASTER)
	box(m, "Puerta", cx - r * 0.48 - 0.15, 7, cz - 2, cx - r * 0.48 + 1, 13, cz + 2, C.Negro, SMOOTH)
	local rr = r * 0.62
	local y = 16
	while rr > 1 do
		cyl(m, "Techo", cx, y, cz, rr, 2.2, C.Paja, THATCH)
		y = y + 2.2
		rr = rr - r * 0.12
	end
	return m
end

-- Casa de los guerreros (Águilas o Jaguares): plataforma en L con sala de columnas arriba. sgn = -1 norte, +1 sur
local function casaGuerreros(root, name, sgn, colorBandera, colorFigura)
	local m = folder(root, name)
	local X0, X1, XN = 124, 248, 190
	local zIn, zMid, zOut = sgn * 119, sgn * 165, sgn * 217
	local Y = 6
	local function zz(a, b)
		return math.min(a, b), math.max(a, b)
	end
	-- Pieza A (larga, junto al muro de fuera) y pieza B (el brazo hacia el Templo Mayor)
	local aZ0, aZ1 = zz(zMid, zOut)
	local bZ0, bZ1 = zz(zIn, zMid)
	local pieces = { { X0, aZ0, X1, aZ1 }, { XN, bZ0, X1, bZ1 } }
	for _, p in ipairs(pieces) do
		box(m, "Plataforma", p[1], -0.6, p[2], p[3], Y, p[4], C.Piedra, COBBLE)
		banda(m, "Tablero", p[1], p[2], p[3], p[4], Y - 1.6, Y - 0.1, 0.5, colorBandera, PLASTER)
	end
	stairs(m, "Escalon", X0, (aZ0 + aZ1) / 2, "O", 24, 0, Y, 1.5, C.PiedraOscura, SLATE)
	stairs(m, "Escalon", XN, (bZ0 + bZ1) / 2, "O", 20, 0, Y, 1.5, C.PiedraOscura, SLATE)
	-- Muros del fondo (este y lado de fuera) y techo sobre columnas
	local H = 14
	box(m, "Muro", X1 - 3, Y, math.min(aZ0, bZ0), X1, Y + H, math.max(aZ1, bZ1), C.Estuco, PLASTER)
	local zo0, zo1 = zz(zOut, zOut - sgn * 3)
	box(m, "Muro", X0, Y, zo0, X1, Y + H, zo1, C.Estuco, PLASTER)
	for _, p in ipairs(pieces) do
		box(m, "Techo", p[1] - 1, Y + H, p[2] - 1, p[3] + 1, Y + H + 1.5, p[4] + 1, C.Estuco, PLASTER)
		almenas(m, p[1], p[2], p[3], p[4], Y + H + 1.5, 6, 1.6, 2.6, C.Estuco)
		box(m, "Viga", p[1] - 1.6, Y + H - 1, p[2] - 1.6, p[1] - 1, Y + H, p[4] + 1.6, C.Madera, WOOD)
	end
	for x = X0 + 6, X1 - 10, 16 do
		local zc = sgn * (165 + 6)
		cyl(m, "Columna", x, Y, zc, 1.6, H, C.Estuco, PLASTER)
		cyl(m, "Columna", x, Y, sgn * 165 + sgn * 22, 1.6, H, C.Estuco, PLASTER)
	end
	for z = math.min(zIn, zMid) + 6, math.max(zIn, zMid) - 4, 14 do
		cyl(m, "Columna", XN + 6, Y, z, 1.6, H, C.Estuco, PLASTER)
	end
	-- Banca con relieves de guerreros
	box(m, "Banca", X1 - 9, Y, math.min(aZ0, bZ0) + 6, X1 - 3, Y + 2.5, math.max(aZ1, bZ1) - 6, colorBandera, PLASTER)
	-- Figuras al pie de las escaleras
	for _, z in ipairs({ (aZ0 + aZ1) / 2 - 18, (aZ0 + aZ1) / 2 + 18 }) do
		box(m, "Pedestal", X0 - 10, -0.6, z - 3, X0 - 4, 4, z + 3, C.PiedraOscura, BASALT)
		box(m, "Figura", X0 - 9.5, 4, z - 2.5, X0 - 4.5, 10, z + 2.5, colorFigura, PLASTER)
		ball(m, "Cabeza", X0 - 7, 12, z, 2.4, colorFigura, PLASTER)
		box(m, "Ala", X0 - 8, 6, z - 5.5, X0 - 6, 10, z - 2.5, colorFigura, PLASTER)
		box(m, "Ala", X0 - 8, 6, z + 2.5, X0 - 6, 10, z + 5.5, colorFigura, PLASTER)
	end
	estandarte(m, X0 - 6, 0, (bZ0 + bZ1) / 2 + sgn * 10, 20, colorBandera, false)
	return m
end

-- Patio de ceremonias con la Piedra del Sol y cuauhxicallis
local function patioCeremonias(root)
	local m = folder(root, "PatioCeremonias")
	local x0, x1, z0, z1 = -171, -93, 98, 203
	box(m, "Piso", x0, 0.2, z0, x1, 0.45, z1, C.PiedraOscura, PAVE)
	room(m, "Pretil", x0, z0, x1, z1, 0.2, 2.2, 2, { O = { { (z0 + z1) / 2, 14, 3 } }, N = { { (x0 + x1) / 2, 14, 3 } } }, C.Estuco, PLASTER)
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	box(m, "BasePiedraSol", cx - 12, 0.45, cz - 12, cx + 12, 2, cz + 12, C.Piedra, COBBLE)
	cyl(m, "PiedraSol", cx, 2, cz, 10, 1.2, rgb(120, 112, 100), BASALT)
	cyl(m, "PiedraSolAro", cx, 3.15, cz, 7.5, 0.1, rgb(150, 140, 120), BASALT)
	cyl(m, "PiedraSolCentro", cx, 3.2, cz, 3, 0.15, C.Ocre, BASALT)
	for _, p in ipairs({ { x0 + 12, z0 + 14 }, { x1 - 12, z0 + 14 }, { x0 + 12, z1 - 14 }, { x1 - 12, z1 - 14 } }) do
		cyl(m, "Cuauhxicalli", p[1], 0.45, p[2], 3, 2.6, C.Basalto, BASALT)
		cyl(m, "CuauhxicalliCentro", p[1], 3, p[2], 2, 0.1, C.Negro, BASALT)
	end
	return m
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
	box(m, "Plataforma", X0 - 8, -0.6, Z0 - 20, X1 + 8, Y, Z1 + 8, C.Piedra, COBBLE)
	box(m, "Tablero", X0 - 8.4, Y - 1, Z0 - 20.4, X1 + 8.4, Y - 0.1, Z1 + 8.4, C.Rojo, SLATE)
	stairs(m, "Escalon", mid, Z0 - 20, "N", 40, 0, Y, 1, C.PiedraOscura, SLATE)
	-- Muros exteriores
	room(m, "MuroExterior", X0, Z0, X1, Z1, Y, H, 4, { N = { { mid, 20, 14 } } }, C.Estuco, PLASTER)
	banda(m, "Zocalo", X0, Z0, X1, Z1, Y, Y + 3, 0.4, C.Rojo, PLASTER, { N = { mid, 20 } })
	banda(m, "Friso", X0, Z0, X1, Z1, Y + H - 3, Y + H - 1, 0.4, C.Verde, PLASTER)
	-- Pórtico de la entrada
	for _, x in ipairs({ mid - 26, mid - 14, mid + 14, mid + 26 }) do
		cyl(m, "Columna", x, Y, Z0 - 12, 1.8, H, C.Estuco, PLASTER)
	end
	box(m, "TechoPortico", mid - 32, Y + H, Z0 - 18, mid + 32, Y + H + 1.5, Z0, C.Estuco, PLASTER)
	box(m, "FrisoPortico", mid - 32.3, Y + H - 2, Z0 - 18.3, mid + 32.3, Y + H, Z0 - 17.9, C.Oro, SMOOTH)
	estandarte(m, mid - 20, Y, Z0 - 6, 22, C.Verde, true)
	estandarte(m, mid + 20, Y, Z0 - 6, 22, C.Verde, true)
	-- Muros interiores
	local CX0, CX1, CZ0, CZ1 = X0 + 44, X1 - 44, 116, 270 -- patio
	wallSide(m, "MuroInterior", "S", X0 + 4, Z0, X1 - 4, CZ0, Y, H, 4, { { mid, 20, 14 } }, C.Estuco, PLASTER) -- vestíbulo
	-- Muros de las alas, con dos puertas al patio cada uno
	for _, wx in ipairs({ CX0 - 4, CX1 }) do
		wallSide(m, "MuroInterior", "O", wx, CZ0 - 4, wx + 4, CZ1 + 4, Y, H, 4, { { 160, 10, 12 }, { 230, 10, 12 } }, C.Estuco, PLASTER)
	end
	box(m, "MuroInterior", X0 + 4, Y, 191, CX0 - 4, Y + H, 195, C.Estuco, PLASTER)
	box(m, "MuroInterior", CX1 + 4, Y, 191, X1 - 4, Y + H, 195, C.Estuco, PLASTER)
	-- Muro entre el patio y la sala del trono, con tres puertas
	wallSide(m, "MuroInterior", "N", X0 + 4, CZ1, X1 - 4, CZ1 + 4, Y, H, 4, { { mid - 22, 10, 12 }, { mid, 16, 16 }, { mid + 22, 10, 12 } }, C.Estuco, PLASTER)
	-- Techos (el patio queda abierto)
	local ty = Y + H
	box(m, "Techo", X0 - 1, ty, Z0 - 1, X1 + 1, ty + 1.5, CZ0, C.Estuco, PLASTER)
	box(m, "Techo", X0 - 1, ty, CZ0, CX0, ty + 1.5, CZ1, C.Estuco, PLASTER)
	box(m, "Techo", CX1, ty, CZ0, X1 + 1, ty + 1.5, CZ1, C.Estuco, PLASTER)
	box(m, "Techo", X0 - 1, ty, CZ1, X1 + 1, ty + 1.5, Z1 + 1, C.Estuco, PLASTER)
	-- Almenas
	for x = X0 + 4, X1 - 4, 12 do
		box(m, "Almena", x - 1.5, ty + 1.5, Z0 - 1, x + 1.5, ty + 4.5, Z0 + 1, C.Estuco, PLASTER)
		box(m, "Almena", x - 1.5, ty + 1.5, Z1 - 1, x + 1.5, ty + 4.5, Z1 + 1, C.Estuco, PLASTER)
	end
	for z = Z0 + 16, Z1 - 4, 12 do
		box(m, "Almena", X0 - 1, ty + 1.5, z - 1.5, X0 + 1, ty + 4.5, z + 1.5, C.Estuco, PLASTER)
		box(m, "Almena", X1 - 1, ty + 1.5, z - 1.5, X1 + 1, ty + 4.5, z + 1.5, C.Estuco, PLASTER)
	end
	-- Patio con jardín y estanque
	box(m, "Jardin", CX0, Y, CZ0, CX1, Y + 0.3, CZ1, C.Pasto, M.LeafyGrass)
	banda(m, "BordeEstanque", mid - 15, 182, mid + 15, 204, Y, Y + 1.2, 2, C.Piedra, COBBLE)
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
			cyl(s, "Columna", x, Y, z, 2.2, H, C.Rojo, PLASTER)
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
	for _, p in ipairs({ { -480, 70 }, { 110, -480 }, { 110, 480 } }) do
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
	local spots = { { 70, -100 }, { 70, 100 }, { -75, -20 }, { -40, 70 }, { -300, -70 }, { -120, 150 } }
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
-- Mallas importadas
----------------------------------------------------------------
-- Piezas que se quedan como partes aunque haya mallas (fuego, luces, telas, etiquetas, física)
local PROP_FOLDERS = { Brasero = true, Estandarte = true }
local PROP_NAMES = { Pelota = true, Estanque = true }
local function esProp(inst, root)
	if inst:IsA("SpawnLocation") or PROP_NAMES[inst.Name] then
		return true
	end
	if #CollectionService:GetTags(inst) > 0 then
		return true
	end
	local p = inst.Parent
	while p and p ~= root do
		if PROP_FOLDERS[p.Name] then
			return true
		end
		p = p.Parent
	end
	return false
end

usarMallas = function(root)
	local fuente = game:GetService("ServerStorage"):FindFirstChild(cfg.ModeloMallas) or workspace:FindFirstChild(cfg.ModeloMallas)
	if not fuente then
		print("[Recinto] No encontré el modelo " .. cfg.ModeloMallas .. "; se queda la versión de partes.")
		return
	end
	-- Caja que ocupan las partes que se van a reemplazar (las mallas se hicieron con estas mismas partes)
	local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), -Vector3.new(math.huge, math.huge, math.huge)
	local quitar = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and not esProp(d, root) then
			local cf, sz = d.CFrame, d.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz2 in ipairs({ -1, 1 }) do
						local w = cf * Vector3.new(sx * sz.X, sy * sz.Y, sz2 * sz.Z)
						minV = Vector3.new(math.min(minV.X, w.X), math.min(minV.Y, w.Y), math.min(minV.Z, w.Z))
						maxV = Vector3.new(math.max(maxV.X, w.X), math.max(maxV.Y, w.Y), math.max(maxV.Z, w.Z))
					end
				end
			end
			table.insert(quitar, d)
		end
	end
	for _, d in ipairs(quitar) do
		d:Destroy()
		count = count - 1
	end
	local mallas = fuente:Clone()
	mallas.Name = "Mallas"
	if not mallas:IsA("Model") then
		local m = Instance.new("Model")
		mallas.Parent = m
		mallas = m
		m.Name = "Mallas"
	end
	-- Ajustar tamaño y posición a la caja
	local want = maxV - minV
	local _, size = mallas:GetBoundingBox()
	local k = want.X / size.X
	if math.abs(k - 1) > 0.01 then
		mallas:ScaleTo(mallas:GetScale() * k)
	end
	local cf, size2 = mallas:GetBoundingBox()
	if math.abs(size2.Z - want.Z) > want.Z * 0.05 then
		warn("[Recinto] Las mallas no tienen la forma esperada (¿quedaron giradas?). Revisa la orientación al importar.")
	end
	mallas:PivotTo(CFrame.new((minV + maxV) / 2 - cf.Position) * mallas:GetPivot())
	local n = 0
	for _, d in ipairs(mallas:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			pcall(function()
				d.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
			end)
			n = n + 1
		end
	end
	mallas.Parent = root
	count = count + n
	print(string.format("[Recinto] Mallas colocadas: %d piezas", n))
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
	casaGuerreros(root, "CasaAguilas", -1, C.Ocre, rgb(150, 100, 60))
	casaGuerreros(root, "CasaJaguares", 1, C.Verde, rgb(214, 170, 70))
	patioCeremonias(root)
	if cfg.TemplosMenores then
		temploMenor(root, "TemploTonatiuh", 200, -290, "O", C.Ocre, C.Ocre, C.Rojo, 50, 15)
		temploMenor(root, "TemploChalchiuhtlicue", 212, 290, "O", C.Azul, C.Estuco, C.Azul, 48, 15)
		temploMenor(root, "TemploXiuhtecuhtli", -15, 255, "O", C.Turquesa, C.Turquesa, C.Rojo, 45, 13)
		local g = folder(root, "TemplosGemelos")
		box(g, "Plataforma", -25, -0.6, -325, 70, 3, -165, C.Piedra, COBBLE)
		box(g, "Tablero", -25.5, 2, -325.5, 70.5, 2.9, -164.5, C.Rojo, PLASTER)
		stairs(g, "Escalon", -25, -245, "O", 24, 0, 3, 1.5, C.PiedraOscura, SLATE)
		temploMenor(g, "TemploGemeloNorte", 30, -285, "O", C.Rojo, C.Negro, C.Rojo, 27, 9, 3)
		temploMenor(g, "TemploGemeloSur", 30, -205, "O", C.Rojo, C.Negro, C.Rojo, 27, 9, 3)
		plataforma(root, "PlataformaSur", -132, 259, 39, 21, C.Turquesa)
		adoratorio(root, "AdoratorioRedondo", -46, 133, 15, C.Verde)
		adoratorio(root, "AdoratorioRedondoSur", -217, 262, 15, C.Turquesa)
	end
	palacio(root)
	tableroTrabajos(root, -470, -70)
	spawnsYZonas(root, plaza)

	if cfg.Mallas then
		usarMallas(root)
	end
	root.WorldPivot = CFrame.new(world(0, 0, 0))
	root.Parent = workspace
	print(string.format("[Recinto] Listo: %d partes en %.1f s", count, os.clock() - t0))
	return root
end
