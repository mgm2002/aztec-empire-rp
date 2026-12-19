--!strict
-- MiningPlaceholders: piezas provisionales de la minería para poder probar en
-- Play antes de colocar los modelos de Blender (Config.Mining.Placeholders).
--
-- Cada grupo se pone SOLO si en Workspace no hay nada con su etiqueta:
--   Vetas (Veta) y paredes del tajo, pozas del Arroyo del Oro (PozaOro),
--   Puesto de minerales (PuestoMinerales) y los dos muelles del barquero
--   (MuelleBarquero) con su canoa de comercio quieta y cargada.
-- Cuando se coloquen los modelos de verdad (con las mismas etiquetas), dejan
-- de salir solas. Todo queda en Workspace.Mineria_Provisional.
--
-- La altura se busca con un rayo al terreno (solo Terrain).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Mining = require(Shared.Config.Mining)
local Canoes = require(Shared.Config.Canoes)
local Strings = require(Shared.Strings)

local Spots = Mining.Placeholders

local MiningPlaceholders = {}

local ROCK = Color3.fromRGB(118, 104, 92)
local ROCK_DARK = Color3.fromRGB(86, 76, 68)
local WOOD = Color3.fromRGB(124, 86, 52)
local WOOD_DARK = Color3.fromRGB(88, 58, 34)
local THATCH = Color3.fromRGB(196, 164, 98)
local SAND = Color3.fromRGB(204, 180, 132)
local CLOTH = Color3.fromRGB(214, 198, 160)

local folder: Folder? = nil

local function root(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Workspace:FindFirstChild("Mineria_Provisional")
	if not (created and created:IsA("Folder")) then
		local new = Instance.new("Folder")
		new.Name = "Mineria_Provisional"
		new.Parent = Workspace
		created = new
	end
	folder = created :: Folder
	return created :: Folder
end

-- Superficie del terreno (o del agua) en x, z: posición y material.
local function ground(x: number, z: number): (Vector3?, Enum.Material?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = false
	local result = Workspace:Raycast(Vector3.new(x, 800, z), Vector3.new(0, -1600, 0), params)
	if result then
		return result.Position, result.Material
	end
	return nil, nil
end

local function groundY(x: number, z: number, fallback: number): number
	local hit = ground(x, z)
	return if hit then hit.Y else fallback
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sign(parent: Instance, name: string, cframe: CFrame, size: Vector3, textKey: string): Part
	local board = part(parent, name, size, cframe, WOOD, Enum.Material.WoodPlanks)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Texto"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.MaxDistance = 200
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(246, 230, 196)
	Strings.Bind(label, "Text", textKey)
	label.Parent = gui
	gui.Parent = board
	return board
end

---------------------------------------------------------------- cantera

local function buildQuarry(names: { [string]: string })
	local center = Spots.QuarryCenter
	local cy = groundY(center.X, center.Z, 55)
	local quarry = Instance.new("Model")
	quarry.Name = "Cantera_Provisional"
	-- Las vetas en un arco abierto hacia el poniente (de donde llega la calzada).
	local count = Spots.QuarryVetas
	local radius = Spots.QuarryRadius
	local from, to = math.rad(-110), math.rad(110)
	for index = 1, count do
		local angle = from + (to - from) * (index - 1) / math.max(1, count - 1)
		-- 0 rad = oriente (+X); el arco rodea el centro por el oriente.
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = center + dir * radius
		local y = groundY(at.X, at.Z, cy)
		local base = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(center.X, y, center.Z))
		local veta = Instance.new("Model")
		veta.Name = "Veta_" .. index
		local rock = part(veta, "Roca", Vector3.new(7, 8, 5), base * CFrame.new(0, 3.2, 0.5), ROCK, Enum.Material.Rock)
		part(
			veta,
			names.mineral,
			Vector3.new(3, 2.6, 1.2),
			base * CFrame.new(0, 3.6, -2.2) * CFrame.Angles(0, 0, math.rad(20)),
			ROCK_DARK,
			Enum.Material.Glass
		)
		local rubble = part(
			veta,
			names.rubble,
			Vector3.new(4, 1, 3),
			base * CFrame.new(0, 0.3, -3.5),
			ROCK_DARK,
			Enum.Material.Slate
		)
		rubble.Transparency = 1
		rubble.CanCollide = false
		veta.PrimaryPart = rock
		CollectionService:AddTag(veta, Mining.Quarry.Tag)
		veta.Parent = quarry
		-- Pared del tajo detrás de la veta.
		local back = center + dir * (radius + 7)
		local by = groundY(back.X, back.Z, y)
		local wallBase = CFrame.lookAt(Vector3.new(back.X, by, back.Z), Vector3.new(center.X, by, center.Z))
		part(quarry, "Pared", Vector3.new(12, 16, 6), wallBase * CFrame.new(0, 6, 0), ROCK, Enum.Material.Slate)
	end
	-- Cobertizo del Cantero (adorno) y letrero.
	local shedAt = center + Vector3.new(-radius - 6, 0, radius * 0.6)
	local sy = groundY(shedAt.X, shedAt.Z, cy)
	local shed = CFrame.lookAt(Vector3.new(shedAt.X, sy, shedAt.Z), Vector3.new(center.X, sy, center.Z))
	for _, offset in { Vector3.new(-4, 0, -3), Vector3.new(4, 0, -3), Vector3.new(-4, 0, 3), Vector3.new(4, 0, 3) } do
		part(
			quarry,
			"Poste",
			Vector3.new(0.8, 8, 0.8),
			shed * CFrame.new(offset + Vector3.new(0, 4, 0)),
			WOOD_DARK,
			Enum.Material.Wood
		)
	end
	part(quarry, "Techo", Vector3.new(11, 0.8, 9), shed * CFrame.new(0, 8.3, 0), THATCH, Enum.Material.Grass)
	part(quarry, "Mesa", Vector3.new(5, 2.6, 2.4), shed * CFrame.new(0, 1.3, 0), WOOD, Enum.Material.WoodPlanks)
	sign(quarry, "Letrero_Cantera", shed * CFrame.new(0, 10.4, -4.6), Vector3.new(10, 2.6, 0.4), names.quarryName)
	quarry.Parent = root()
end

---------------------------------------------------------------- pozas

local function buildPools(names: { [string]: string })
	local pools = Instance.new("Model")
	pools.Name = "Arroyo_Oro_Provisional"
	local size = Spots.PoolSize
	for index, at in Spots.Pools do
		local y = groundY(at.X, at.Z, 55)
		local base = CFrame.new(at.X, y, at.Z)
		local water = part(
			pools,
			"Poza_" .. index,
			size,
			base * CFrame.new(0, 0.4 - size.Y / 2, 0),
			Color3.fromRGB(70, 118, 126),
			Enum.Material.Glass
		)
		water.Transparency = 0.35
		water.CanCollide = false
		CollectionService:AddTag(water, Mining.Placer.Tag)
		part(
			pools,
			"Arena",
			Vector3.new(size.X + 4, 0.4, size.Z + 4),
			base * CFrame.new(0, 0.05, 0),
			SAND,
			Enum.Material.Sand
		).CanCollide =
			false
		-- Piedras de río alrededor.
		for k = 1, 6 do
			local a = k * math.pi / 3
			local offset = Vector3.new(math.cos(a) * (size.X / 2 + 1.2), 0.5, math.sin(a) * (size.Z / 2 + 1.2))
			part(
				pools,
				"Piedra",
				Vector3.new(2, 1.2, 1.6),
				base * CFrame.new(offset) * CFrame.Angles(0, a, 0),
				ROCK,
				Enum.Material.Pebble
			)
		end
	end
	local first = Spots.Pools[1]
	if first then
		local y = groundY(first.X, first.Z, 55)
		sign(
			pools,
			"Letrero_Arroyo",
			CFrame.new(first.X + 6, y + 4, first.Z - 8),
			Vector3.new(9, 2.4, 0.4),
			names.creekName
		)
	end
	pools.Parent = root()
end

---------------------------------------------------------------- puesto

local function buildShop(names: { [string]: string })
	local at = Spots.Shop
	local y = groundY(at.X, at.Z, 61)
	local facing = Spots.ShopFacing
	local base = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(at.X, y, at.Z) + facing)
	local shop = Instance.new("Model")
	shop.Name = "Puesto_Minerales_Provisional"
	-- Más grande que los puestos de comida (Maxi): bodega de 26 x 16 con mostrador.
	local floor = part(
		shop,
		"Estructura",
		Vector3.new(26, 1, 16),
		base * CFrame.new(0, 0.5, 0),
		Color3.fromRGB(150, 128, 104),
		Enum.Material.Slate
	)
	for _, x in { -12.5, 12.5 } do
		for _, z in { -7.5, 7.5 } do
			part(shop, "Poste", Vector3.new(1, 11, 1), base * CFrame.new(x, 6, z), WOOD_DARK, Enum.Material.Wood)
		end
	end
	part(shop, "Techo", Vector3.new(28, 1, 18), base * CFrame.new(0, 11.8, 0), THATCH, Enum.Material.Grass)
	part(
		shop,
		"Muro_Fondo",
		Vector3.new(26, 10, 1),
		base * CFrame.new(0, 6, 7.5),
		Color3.fromRGB(214, 192, 160),
		Enum.Material.Plaster
	)
	local counter = part(
		shop,
		"Mostrador",
		Vector3.new(18, 3.6, 3),
		base * CFrame.new(0, 2.8, -4.5),
		WOOD,
		Enum.Material.WoodPlanks
	)
	-- Muestras en cajetes sobre el mostrador, una por mineral.
	for index, mineral in Mining.Minerals do
		local x = -7 + (index - 1) * 3.5
		-- Cajete: cilindro acostado de lado (su largo va en X) para que quede plano.
		local dish = base * CFrame.new(x, 4.85, -4.5) * CFrame.Angles(0, 0, math.rad(90))
		part(
			shop,
			"Muestras",
			Vector3.new(0.5, 2.4, 2.4),
			dish,
			Color3.fromRGB(168, 92, 60),
			Enum.Material.Slate,
			Enum.PartType.Cylinder
		)
		part(
			shop,
			"Muestras",
			Vector3.new(1.4, 1, 1.4),
			base * CFrame.new(x, 5.4, -4.5),
			mineral.Color,
			mineral.Material
		)
	end
	-- Costales de piedra y una balanza (adorno).
	for index = 1, 4 do
		part(
			shop,
			"Costal",
			Vector3.new(2.4, 2.6, 2.4),
			base * CFrame.new(-11 + index * 2.6, 2.3, 5.5),
			CLOTH,
			Enum.Material.Fabric,
			Enum.PartType.Ball
		)
	end
	part(shop, "Balanza", Vector3.new(0.4, 3, 0.4), base * CFrame.new(8, 6.1, -4.5), WOOD_DARK, Enum.Material.Wood)
	part(shop, "Balanza", Vector3.new(4, 0.3, 0.3), base * CFrame.new(8, 7.6, -4.5), WOOD_DARK, Enum.Material.Wood)
	-- Letrero al frente, arriba (cara -Z hacia la plaza) y lugar del vendedor.
	sign(shop, names.sign, base * CFrame.new(0, 14, -8.4), Vector3.new(18, 4.4, 0.5), "")
	local vendor =
		part(shop, "Vendedor", Vector3.new(2, 0.4, 2), base * CFrame.new(0, 1.2, -1.5), WOOD, Enum.Material.WoodPlanks)
	vendor.Transparency = 1
	vendor.CanCollide = false
	vendor.CFrame = base * CFrame.new(0, 1.2, -1.5) -- mira hacia la plaza
	shop.PrimaryPart = floor
	CollectionService:AddTag(shop, Mining.Shop.Tag)
	shop.Parent = root()
	return counter
end

---------------------------------------------------------------- muelles y canoa

local function canoe(parent: Instance, cframe: CFrame)
	-- La canoa de comercio ahora es de verdad: CanoaComercioService la pone en
	-- el agua junto al muelle y navega. Aquí ya no se arma la de adorno.
	if Canoes.Ferry.Enabled then
		return
	end
	local template = ServerStorage:FindFirstChild("Canoa_Comercio")
	if template and template:IsA("Model") then
		local copy = template:Clone()
		copy:PivotTo(cframe)
		copy.Parent = parent
		return
	end
	local boat = Instance.new("Model")
	boat.Name = "Canoa_Comercio_Provisional"
	part(boat, "Casco", Vector3.new(7, 2.2, 30), cframe * CFrame.new(0, 0.6, 0), WOOD_DARK, Enum.Material.Wood)
	part(
		boat,
		"Proa",
		Vector3.new(5, 2.2, 4),
		cframe * CFrame.new(0, 0.9, -16) * CFrame.Angles(math.rad(-12), 0, 0),
		WOOD_DARK,
		Enum.Material.Wood
	)
	part(
		boat,
		"Popa",
		Vector3.new(5, 2.2, 4),
		cframe * CFrame.new(0, 0.9, 16) * CFrame.Angles(math.rad(12), 0, 0),
		WOOD_DARK,
		Enum.Material.Wood
	)
	for index = 1, 3 do
		part(
			boat,
			"Asiento",
			Vector3.new(6, 0.4, 1.2),
			cframe * CFrame.new(0, 1.8, -9 + index * 4.5),
			WOOD,
			Enum.Material.WoodPlanks
		)
	end
	for index = 1, 4 do
		local z = 4 + index * 2.4
		part(
			boat,
			"Carga",
			Vector3.new(2.2, 2.2, 2.2),
			cframe * CFrame.new(index % 2 == 0 and -1.4 or 1.4, 2.6, z),
			CLOTH,
			Enum.Material.Fabric,
			Enum.PartType.Ball
		)
	end
	part(
		boat,
		"Toldo",
		Vector3.new(6.6, 0.3, 6),
		cframe * CFrame.new(0, 6, 9),
		Color3.fromRGB(196, 170, 120),
		Enum.Material.Fabric
	)
	for _, x in { -3, 3 } do
		for _, z in { 6.5, 11.5 } do
			part(boat, "Varita", Vector3.new(0.3, 4.4, 0.3), cframe * CFrame.new(x, 3.9, z), WOOD, Enum.Material.Wood)
		end
	end
	for _, item in boat:GetChildren() do
		if item:IsA("BasePart") then
			item.CanCollide = false
		end
	end
	boat.Parent = parent
end

-- Pone la pieza del barquero (MuelleBarquero) con su punto de llegada.
local function dockSpot(parent: Instance, dockName: string, top: Vector3, faceTo: Vector3, arrival: Vector3): Part
	local spot = part(
		parent,
		"Barquero_" .. dockName,
		Vector3.new(2, 1, 2),
		CFrame.lookAt(top + Vector3.new(0, 0.5, 0), Vector3.new(faceTo.X, top.Y + 0.5, faceTo.Z)),
		WOOD
	)
	spot.Transparency = 1
	spot.CanCollide = false
	spot.CanQuery = false
	spot:SetAttribute("Muelle", dockName)
	local landing = part(spot, "Llegada", Vector3.new(2, 1, 2), CFrame.new(arrival + Vector3.new(0, 0.5, 0)), WOOD)
	landing.Transparency = 1
	landing.CanCollide = false
	landing.CanQuery = false
	CollectionService:AddTag(spot, Mining.Barquero.Tag)
	return spot
end

-- Muelle de tablas desde la orilla hacia el agua (si no hay embarcadero).
local function buildPier(parent: Instance, dockName: string, shore: Vector3, water: Vector3)
	local dir = Vector3.new(water.X, 0, water.Z)
	dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(-1, 0, 0)
	local shoreY = groundY(shore.X, shore.Z, 55)
	local out = shore + dir * 16
	local waterHit = ground(out.X, out.Z)
	local waterY = if waterHit then waterHit.Y else shoreY - 6
	local deckY = math.max(waterY + 1, math.min(shoreY, waterY + 4))
	local mid = Vector3.new(shore.X, deckY, shore.Z) + dir * 9
	local deck = CFrame.lookAt(mid, mid + dir)
	part(parent, "Muelle_Tablas", Vector3.new(7, 1, 20), deck * CFrame.new(0, -0.5, 0), WOOD, Enum.Material.WoodPlanks)
	for _, z in { -8, 0, 8 } do
		for _, x in { -3, 3 } do
			part(parent, "Pilote", Vector3.new(1, 8, 1), deck * CFrame.new(x, -4, z), WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- Rampa de la orilla al muelle, por si la orilla está más alta.
	if shoreY > deckY + 0.5 then
		local from = Vector3.new(shore.X, shoreY, shore.Z) - dir * 4
		local to = Vector3.new(shore.X, deckY, shore.Z) + dir * 1
		local length = (to - from).Magnitude
		part(
			parent,
			"Rampa",
			Vector3.new(7, 1, length),
			CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, -0.5, 0),
			WOOD,
			Enum.Material.WoodPlanks
		)
	end
	local npcAt = Vector3.new(mid.X, deckY, mid.Z) + dir * 6
	dockSpot(parent, dockName, npcAt, Vector3.new(shore.X, deckY, shore.Z), Vector3.new(mid.X, deckY, mid.Z) - dir * 4)
	local side = dir:Cross(Vector3.yAxis)
	-- Canoa junto al muelle, paralela a él; se aleja de la orilla hasta que las
	-- dos puntas queden en el agua.
	local boatAt = Vector3.new(mid.X, waterY - 0.6, mid.Z) + side * 7.5
	for step = 0, 8 do
		local center = Vector3.new(mid.X, waterY - 0.6, mid.Z) + side * 7.5 + dir * (step * 3)
		local _, a = ground(center.X + dir.X * 14, center.Z + dir.Z * 14)
		local _, b = ground(center.X - dir.X * 14, center.Z - dir.Z * 14)
		if a == Enum.Material.Water and b == Enum.Material.Water then
			boatAt = center
			break
		end
	end
	canoe(parent, CFrame.lookAt(boatAt, boatAt + dir))
	sign(
		parent,
		"Letrero_Barquero",
		CFrame.lookAt(
			Vector3.new(shore.X, shoreY + 5, shore.Z) - side * 5,
			Vector3.new(shore.X, shoreY + 5, shore.Z) - side * 5 - dir
		),
		Vector3.new(8, 2.4, 0.4),
		"BARQ_TITLE"
	)
end

-- El embarcadero (Model "Embarcadero" del terreno) más cercano al mercado.
local function nearestEmbarcadero(point: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDistance = 1500
	local details = Workspace:FindFirstChild("TenochtitlanDetalles")
	local list = if details then details:GetDescendants() else {}
	for _, item in list do
		if item.Name == "Embarcadero" then
			local deck: BasePart? = nil
			if item:IsA("Model") then
				deck = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart")
			elseif item:IsA("BasePart") then
				deck = item
			end
			if deck and math.abs(deck.Position.Y - Canoes.WaterY) < 4 then
				local flat = Vector3.new(deck.Position.X - point.X, 0, deck.Position.Z - point.Z)
				if flat.Magnitude < bestDistance then
					best = deck
					bestDistance = flat.Magnitude
				end
			end
		end
	end
	return best
end

local function waterDirection(center: Vector3): Vector3?
	for _, distance in { 10, 16, 24 } do
		for k = 0, 7 do
			local a = k * math.pi / 4
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local at = center + dir * distance
			local _, material = ground(at.X, at.Z)
			if material == Enum.Material.Water then
				return dir
			end
		end
	end
	return nil
end

local function buildDocks()
	local docks = Instance.new("Model")
	docks.Name = "Muelles_Barquero_Provisional"
	-- Cantera: muelle de tablas en la orilla del final de la calzada sur.
	buildPier(docks, "Cantera", Spots.QuarryDock, Spots.QuarryDockWater)
	-- Mercado: en el muelle del mercado (Spots.MarketDock, medido en el mapa). Si
	-- no está configurado, sobre el embarcadero más cercano; si no hay, muelle de tablas.
	local market = Spots.MarketDock
	local deck = if market then nil else nearestEmbarcadero(Spots.MarketPoint)
	local water = if deck then waterDirection(deck.Position) else nil
	if market then
		local facing = Vector3.new(market.Facing.X, 0, market.Facing.Z).Unit
		dockSpot(docks, "Mercado", market.Spot, market.Spot + facing * 10, market.Arrival)
	elseif deck and water then
		local top = deck.Position + Vector3.new(0, deck.Size.Y / 2, 0)
		local _, waterMaterial = ground(top.X + water.X * 12, top.Z + water.Z * 12)
		local waterHit = ground(top.X + water.X * 12, top.Z + water.Z * 12)
		local waterY = if waterHit and waterMaterial == Enum.Material.Water then waterHit.Y else top.Y - 1
		dockSpot(docks, "Mercado", top + water * 1.5, top - water * 10, top - water * 1.5)
		local side = water:Cross(Vector3.yAxis)
		local boatAt = Vector3.new(top.X, waterY - 0.6, top.Z) + water * 8
		canoe(docks, CFrame.lookAt(boatAt, boatAt + side))
	else
		local point = Spots.MarketPoint
		buildPier(docks, "Mercado", point, waterDirection(point) or Vector3.new(0, 0, 1))
	end
	docks.Parent = root()
end

---------------------------------------------------------------- API

-- names: textos ya traducidos que van en los letreros.
function MiningPlaceholders.Build(names: { [string]: string })
	if not Spots.Enabled then
		return
	end
	if #Tagged.Get(Mining.Quarry.Tag) == 0 then
		buildQuarry(names)
	end
	if #Tagged.Get(Mining.Placer.Tag) == 0 then
		buildPools(names)
	end
	if #Tagged.Get(Mining.Shop.Tag) == 0 then
		buildShop(names)
	end
	if #Tagged.Get(Mining.Barquero.Tag) == 0 then
		buildDocks()
	end
end

-- Para los comandos de prueba: dónde aparecer.
function MiningPlaceholders.Point(which: string): Vector3?
	local at: Vector3? = nil
	if which == "cantera" then
		at = Spots.QuarryEntry
	elseif which == "pozas" then
		at = Spots.Pools[1]
	elseif which == "puesto" then
		at = Spots.Shop + Spots.ShopFacing * 14
	elseif which == "mercado" or which == "muelle" then
		at = Spots.MarketPoint
	end
	if not at then
		return nil
	end
	return Vector3.new(at.X, groundY(at.X, at.Z, 80) + 4, at.Z)
end

return MiningPlaceholders
