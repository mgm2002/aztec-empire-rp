--!strict
-- FeatureWorldService: quita del mapa lo que todavía no sale (Config.Features).
--
-- Corre al arrancar cada servidor, ANTES que los demás servicios (Priority
-- baja), así que Casas, Agricultura, Puertas y Fuegos ya no lo ven:
--   * Etiqueta "SoloCon" + atributo Funcion = "Crime": se quita mientras
--     Config.Features.Flags.Crime sea false.
--   * Etiqueta "SoloSin" + atributo Funcion = "Crime": solo está mientras sea
--     false (letrero de "Próximamente", algo provisional).
--   * Config.Features.World: casas por CasaId (con sus sembríos) que se quitan
--     y, con Gardens = true, se vuelven jardín: pasto, caminos de losa,
--     estanque con agua de Terrain, árboles y plantas de
--     ServerStorage.Flora_Plantillas (las mismas de las chinampas).
--   * Config.Features.Closed: lugares que se tapan con una pared invisible y
--     un letrero de "Próximamente" (Workspace.Cerrado_Proximamente).
--
-- Solo cambia la copia del mapa que usa el servidor: el lugar guardado no
-- cambia. Al prender el interruptor y publicar, todo vuelve como estaba.
--
-- Casas y sembríos de Features.World (palacios de los Elite): para que ni en
-- modo Edit se vean (Max, 15-dic) están guardados sueltos en ServerStorage (las
-- casas son Models con CasaId; los sembríos, carpetas "Casa_<CasaId>").
-- Apagado: el servidor usa sus medidas para plantar el jardín y no los toca.
-- Prendido: al arrancar los devuelve a Workspace.Casas y Workspace.Sembrios.
-- Si algo de esas casas sigue en Workspace, se destruye en la copia del servidor
-- como antes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Features = Config.Features

local FeatureWorldService = {
	Priority = 10,
}

local PLOT_TAG = Config.Agriculture.Plot.Tag
local FLORA_TAG = "FloraChinampas" -- la misma de los árboles de las chinampas (sombras, LOD)
local GARDEN_FOLDER = "Jardines_Provisionales"

type Rect = { x0: number, x1: number, z0: number, z1: number }
type GardenPlan = {
	name: string,
	rect: Rect,
	door: Vector3?, -- dónde estaba la puerta de la casa (el camino principal sale de ahí)
	inward: Vector3?, -- hacia dónde se entraba
}

local pending: { GardenPlan } = {}

---------------------------------------------------------------- utilidades

local function attributeOf(instance: Instance): string?
	local value = instance:GetAttribute("Funcion")
	return if type(value) == "string" then value else nil
end

-- Caja (en X y Z del mundo) de varias cajas orientadas.
local function addBox(rect: Rect?, cf: CFrame, size: Vector3): Rect
	local r: Rect = rect or { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	local h = size / 2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = cf:PointToWorldSpace(Vector3.new(h.X * sx, 0, h.Z * sz))
			r.x0, r.x1 = math.min(r.x0, p.X), math.max(r.x1, p.X)
			r.z0, r.z1 = math.min(r.z0, p.Z), math.max(r.z1, p.Z)
		end
	end
	return r
end

---------------------------------------------------------------- quitar

local function removeTagged()
	local removed = 0
	for _, instance in Tagged.Get(Features.OnlyWithTag) do
		if instance:IsDescendantOf(Workspace) and not Features.IsOn(attributeOf(instance)) then
			instance:Destroy()
			removed += 1
		end
	end
	for _, instance in Tagged.Get(Features.OnlyWithoutTag) do
		local name = attributeOf(instance)
		if instance:IsDescendantOf(Workspace) and name ~= nil and Features.IsOn(name) then
			instance:Destroy()
			removed += 1
		end
	end
	if removed > 0 then
		print(`[Funciones] {removed} piezas del mapa quitadas por etiqueta (SoloCon/SoloSin)`)
	end
end

-- Caja de la casa sin la puerta de su jardín privado (Puerta_Jardin es hija
-- de la casa pero está lejos, en la barda del jardín).
local function houseRect(house: Model): Rect?
	local rect: Rect? = nil
	local gardenDoor = house:FindFirstChild("Puerta_Jardin")
	for _, part in house:GetDescendants() do
		if part:IsA("BasePart") and not (gardenDoor and part:IsDescendantOf(gardenDoor)) then
			rect = addBox(rect, part.CFrame, part.Size)
		end
	end
	return rect
end

-- Lo guardado en ServerStorage (Max, 15-dic): para que ni en modo Edit se vean
-- los palacios de los Elite, sus casas y sus sembríos viven sueltos en
-- ServerStorage (no en _Respaldo_*): las casas son Models con el atributo
-- CasaId y los sembríos son carpetas llamadas "Casa_<CasaId>".
local function storedOf(rule: any): ({ Model }, { Folder })
	local ids: { [number]: boolean } = {}
	for _, id in rule.HouseIds or {} do
		ids[id] = true
	end
	local houses: { Model } = {}
	local plotFolders: { Folder } = {}
	for _, child in ServerStorage:GetChildren() do
		if child:IsA("Model") then
			local id = child:GetAttribute("CasaId")
			if type(id) == "number" and ids[id] then
				table.insert(houses, child)
			end
		elseif child:IsA("Folder") then
			local id = tonumber(string.match(child.Name, "^Casa_(%d+)$"))
			if id and ids[id] then
				table.insert(plotFolders, child)
			end
		end
	end
	return houses, plotFolders
end

local function folderOfWorkspace(name: string): Instance
	local folder = Workspace:FindFirstChild(name)
	if not folder then
		warn(`[Funciones] No existe Workspace.{name}; se crea para devolver lo guardado`)
		local created = Instance.new("Folder")
		created.Name = name
		created.Parent = Workspace
		folder = created
	end
	return folder :: Instance
end

-- Interruptor prendido: lo guardado vuelve a Workspace.Casas y Workspace.Sembrios.
local function restoreStored(feature: string, rule: any)
	local houses, plotFolders = storedOf(rule)
	if #houses == 0 and #plotFolders == 0 then
		return
	end
	if #houses > 0 then
		local casas = folderOfWorkspace("Casas")
		for _, house in houses do
			house.Parent = casas
		end
	end
	if #plotFolders > 0 then
		local sembrios = folderOfWorkspace("Sembrios")
		for _, folder in plotFolders do
			folder.Parent = sembrios
		end
	end
	print(`[Funciones] {feature} prendido: {#houses} casas y {#plotFolders} carpetas de sembríos guardadas vuelven al mapa`)
end

-- Interruptor apagado: las casas y sembríos que siguen en Workspace se destruyen
-- (copia del servidor); los que ya están guardados en ServerStorage no se tocan,
-- solo dan las medidas del jardín.
local function removeHouses(feature: string, rule: any)
	local ids: { [number]: boolean } = {}
	for _, id in rule.HouseIds or {} do
		ids[id] = true
	end
	if next(ids) == nil then
		return
	end

	-- Casas: las que siguen en Workspace.Casas (se destruyen en la copia del
	-- servidor) y las que están guardadas en ServerStorage (no se tocan).
	local candidates: { { house: Instance, stored: boolean } } = {}
	local casas = Workspace:FindFirstChild("Casas")
	if casas then
		for _, house in casas:GetChildren() do
			table.insert(candidates, { house = house, stored = false })
		end
	end
	local storedHouses, storedPlotFolders = storedOf(rule)
	for _, house in storedHouses do
		table.insert(candidates, { house = house, stored = true })
	end

	local houses = 0
	for _, entry in candidates do
		local house = entry.house
		local id = house:GetAttribute("CasaId")
		if type(id) == "number" and ids[id] and house:IsA("Model") then
			local rect = if rule.Gardens then houseRect(house) else nil
			if rect then
				local plan: GardenPlan = { name = `Casa_{id}`, rect = rect }
				local door = house:FindFirstChild("Puerta_Principal")
				local vano = door and door:FindFirstChild("Vano")
				local interior = door and door:GetAttribute("Interior")
				if vano and vano:IsA("BasePart") and typeof(interior) == "Vector3" then
					plan.door = vano.Position
					plan.inward = interior
				end
				table.insert(pending, plan)
			end
			print(`[Funciones] {feature} apagado: {if entry.stored then "guardada" else "se quita"} {house.Name} (CasaId {id}, {house:GetAttribute("Plantilla") or "?"})`)
			if not entry.stored then
				house:Destroy()
			end
			houses += 1
		end
	end
	-- Sembríos de esas casas: también se quitan (y se vuelven jardín).
	local plotParts: { { part: Instance, stored: boolean } } = {}
	for _, part in Tagged.Get(PLOT_TAG) do
		table.insert(plotParts, { part = part, stored = false })
	end
	for _, folder in storedPlotFolders do
		for _, part in folder:GetDescendants() do
			if CollectionService:HasTag(part, PLOT_TAG) then
				table.insert(plotParts, { part = part, stored = true })
			end
		end
	end
	local plotRects: { [number]: Rect } = {}
	local plots = 0
	for _, entry in plotParts do
		local part = entry.part
		local id = part:GetAttribute("CasaId")
		if type(id) == "number" and ids[id] and part:IsA("BasePart") then
			plotRects[id] = addBox(plotRects[id], part.CFrame, part.Size)
			if not entry.stored then
				part:Destroy()
			end
			plots += 1
		end
	end
	if rule.Gardens then
		for id, rect in plotRects do
			table.insert(pending, {
				name = `Sembrios_{id}`,
				rect = { x0 = rect.x0 - 2, x1 = rect.x1 + 2, z0 = rect.z0 - 2, z1 = rect.z1 + 2 },
			})
		end
	end
	if houses < #(rule.HouseIds or {}) then
		warn(`[Funciones] {feature}: solo encontré {houses} de {#(rule.HouseIds or {})} casas (Workspace.Casas o ServerStorage)`)
	end
	print(`[Funciones] {feature} apagado: {houses} casas y {plots} sembríos quitados`)
end

---------------------------------------------------------------- jardines

local Terrain = Workspace.Terrain
local rng = Random.new(20261223)

local onlyTerrain = RaycastParams.new()
onlyTerrain.FilterType = Enum.RaycastFilterType.Include
onlyTerrain.FilterDescendantsInstances = { Terrain }
onlyTerrain.IgnoreWater = false

local function ground(x: number, z: number): (number?, Enum.Material?)
	local hit = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -500, 0), onlyTerrain)
	if hit then
		return hit.Position.Y, hit.Material
	end
	return nil, nil
end

local function region(x0: number, z0: number, x1: number, z1: number, y0: number, y1: number): Region3
	return Region3.new(Vector3.new(math.min(x0, x1), y0, math.min(z0, z1)), Vector3.new(math.max(x0, x1), y1, math.max(z0, z1)))
		:ExpandToGrid(4)
end

-- Plantas: ServerStorage.Flora_Plantillas tiene MeshParts "<Especie>_<n>".
type Species = { radius: number?, scale: { number }, box: Vector3 }
local SPECIES: { [string]: Species } = {
	Ahuejote = { radius = 1.1, scale = { 0.8, 1.1 }, box = Vector3.new(4, 8, 4) },
	Ahuehuete = { radius = 3.2, scale = { 0.6, 0.75 }, box = Vector3.new(4, 8, 4) },
	Capulin = { radius = 0.8, scale = { 0.95, 1.3 }, box = Vector3.new(4, 8, 4) },
	Cacaloxochitl = { radius = 0.7, scale = { 1.0, 1.4 }, box = Vector3.new(4, 8, 4) },
	Yoloxochitl = { radius = 1.0, scale = { 0.85, 1.15 }, box = Vector3.new(4, 8, 4) },
	Maguey = { scale = { 0.8, 1.15 }, box = Vector3.new(8, 4, 8) },
	Nopal = { scale = { 0.8, 1.15 }, box = Vector3.new(5, 6, 5) },
	Tule = { scale = { 0.85, 1.2 }, box = Vector3.new(4, 5, 4) },
}
local BORDER_TREES = { "Ahuejote", "Ahuehuete", "Capulin", "Ahuejote", "Capulin" }
local FLOWER_TREES = { "Cacaloxochitl", "Yoloxochitl" }
local SMALL_PLANTS = { "Maguey", "Maguey", "Nopal" }

local variants: { [string]: { MeshPart } } = {}
local centers: { [string]: Vector3 } = {}

local function loadTemplates(): boolean
	local folder = ServerStorage:FindFirstChild("Flora_Plantillas")
	if not folder then
		warn("[Funciones] Falta ServerStorage.Flora_Plantillas: los jardines quedan solo con pasto y caminos")
		return false
	end
	for _, plant in folder:GetChildren() do
		local species = string.match(plant.Name, "^(%a+)_%d+$")
		if species and SPECIES[species] and plant:IsA("MeshPart") then
			variants[species] = variants[species] or {}
			table.insert(variants[species], plant)
		end
	end
	-- Centro de cada variante respecto a la base del tronco, medido de un
	-- árbol ya puesto en el mapa (como tools/casas/ColocarV9.luau).
	for _, tag in { "FloraNueva", "FloraPlantas", FLORA_TAG } do
		for _, model in Tagged.Get(tag) do
			local name = model:GetAttribute("Variante")
			if type(name) ~= "string" or centers[name] or not model:IsA("Model") or not model.PrimaryPart then
				continue
			end
			local trunk = model:FindFirstChild("Colision_Tronco")
			local template = folder:FindFirstChild(name)
			if not (trunk and trunk:IsA("BasePart") and template and template:IsA("BasePart")) then
				continue
			end
			local primary = model.PrimaryPart :: BasePart
			local s = primary.Size.Y / template.Size.Y
			local base = trunk.Position - Vector3.new(0, trunk.Size.Y / 2 - 0.5, 0)
			local turn = CFrame.new(base) * primary.CFrame.Rotation
			centers[name] = turn:PointToObjectSpace(primary.Position) / s
		end
	end
	return next(variants) ~= nil
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = { Terrain }

local function blocked(base: Vector3, box: Vector3): boolean
	for _, part in Workspace:GetPartBoundsInBox(CFrame.new(base + Vector3.new(0, box.Y / 2 + 0.6, 0)), box, overlap) do
		if (part.CanCollide or part.Transparency < 1) and math.max(part.Size.X, part.Size.Y, part.Size.Z) < 600 then
			return true
		end
	end
	return false
end

local function plant(species: string, x: number, z: number, parent: Instance, inWater: boolean?): boolean
	local list = variants[species]
	if not list then
		return false
	end
	local y, material = ground(x, z)
	if not y or (material == Enum.Material.Water and not inWater) then
		return false
	end
	local info = SPECIES[species]
	local base = Vector3.new(x, y - (if species == "Tule" then 1.2 else 0.3), z)
	if blocked(base, info.box) then
		return false
	end
	local template = list[rng:NextInteger(1, #list)]
	local s = rng:NextNumber(info.scale[1], info.scale[2])
	local model = Instance.new("Model")
	model.Name = species
	local mesh = template:Clone()
	mesh.Size = template.Size * s
	local center = centers[template.Name] or Vector3.new(0, template.Size.Y / 2, 0)
	local turn = CFrame.new(base) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	mesh.CFrame = turn * CFrame.new(center * s)
	mesh.Anchored = true
	mesh.Parent = model
	if info.radius then
		local trunk = Instance.new("Part")
		trunk.Name = "Colision_Tronco"
		trunk.Anchored = true
		trunk.Transparency = 1
		trunk.CastShadow = false
		trunk.CanTouch = false
		local h = math.min(14, template.Size.Y * 0.45) * s
		trunk.Size = Vector3.new(info.radius * 2 * s, h, info.radius * 2 * s)
		trunk.CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 0.5, 0))
		trunk.Parent = model
	end
	model.PrimaryPart = mesh
	model:SetAttribute("Variante", template.Name)
	CollectionService:AddTag(model, FLORA_TAG)
	model.Parent = parent
	return true
end

local STONE = Color3.fromRGB(214, 204, 184)
local function stone(name: string, cf: CFrame, size: Vector3, parent: Instance)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Material = Enum.Material.Limestone
	part.Color = STONE
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
end

local GROUND_MATERIALS = {
	Enum.Material.Pavement, Enum.Material.Basalt, Enum.Material.Ground, Enum.Material.Sand,
	Enum.Material.LeafyGrass, Enum.Material.Limestone, Enum.Material.Cobblestone, Enum.Material.Slate,
	Enum.Material.Concrete, Enum.Material.Mud, Enum.Material.Rock, Enum.Material.Brick,
}

-- Distancia de un punto a un rectángulo (0 si está adentro).
local function distanceTo(r: Rect, x: number, z: number): number
	local dx = math.max(r.x0 - x, 0, x - r.x1)
	local dz = math.max(r.z0 - z, 0, z - r.z1)
	return math.sqrt(dx * dx + dz * dz)
end

local function snap(value: number): number
	return math.round(value / 2) * 2
end

local function buildGarden(plan: GardenPlan, root: Folder)
	local r = plan.rect
	local inset = 2
	r = { x0 = r.x0 + inset, x1 = r.x1 - inset, z0 = r.z0 + inset, z1 = r.z1 - inset }
	local width, depth = r.x1 - r.x0, r.z1 - r.z0
	if width < 24 or depth < 24 then
		return
	end

	-- Suelo: la mediana de 9 puntos que no sean agua.
	local heights = {}
	for _, fx in { 0.15, 0.5, 0.85 } do
		for _, fz in { 0.15, 0.5, 0.85 } do
			local y, material = ground(r.x0 + width * fx, r.z0 + depth * fz)
			if y and material ~= Enum.Material.Water then
				table.insert(heights, y)
			end
		end
	end
	if #heights == 0 then
		warn(`[Funciones] Jardín {plan.name}: no encontré suelo`)
		return
	end
	table.sort(heights)
	local y0 = heights[math.ceil(#heights / 2)]

	local folder = Instance.new("Folder")
	folder.Name = plan.name
	folder:SetAttribute("SueloY", y0)
	folder.Parent = root

	-- Eje del camino principal: el de la puerta (o el lado largo).
	local alongX: boolean
	if plan.inward then
		alongX = math.abs(plan.inward.X) >= math.abs(plan.inward.Z)
	else
		alongX = width >= depth
	end
	local u0, u1 = if alongX then r.x0 else r.z0, if alongX then r.x1 else r.z1
	local v0, v1 = if alongX then r.z0 else r.x0, if alongX then r.z1 else r.x1
	local function rect(ua: number, ub: number, va: number, vb: number): Rect
		local a0, a1 = math.min(ua, ub), math.max(ua, ub)
		local b0, b1 = math.min(va, vb), math.max(va, vb)
		return if alongX then { x0 = a0, x1 = a1, z0 = b0, z1 = b1 } else { x0 = b0, x1 = b1, z0 = a0, z1 = a1 }
	end
	local function point(u: number, v: number): (number, number)
		if alongX then
			return u, v
		end
		return v, u
	end

	-- Línea del camino: frente a la puerta si queda en el centro del terreno.
	local vc = (v0 + v1) / 2
	if plan.door then
		local dv = if alongX then plan.door.Z else plan.door.X
		if dv > v0 + (v1 - v0) * 0.25 and dv < v1 - (v1 - v0) * 0.25 then
			vc = dv
		end
	end
	vc = snap(vc)
	local uc = snap((u0 + u1) / 2)
	local length, span = u1 - u0, math.min(vc - v0, v1 - vc) * 2

	-- Estanque (si cabe) con anillo de losa alrededor.
	local pondU = math.clamp(math.floor(length * 0.22 / 4) * 4, 16, 44)
	local pondV = math.clamp(math.floor(span * 0.3 / 4) * 4, 12, 32)
	local hasPond = length >= 70 and span >= 56
	local PATH, GAP = 6, 4
	local paths: { Rect } = {}
	local pondRect: Rect? = nil
	if hasPond then
		pondRect = rect(uc - pondU / 2, uc + pondU / 2, vc - pondV / 2, vc + pondV / 2)
		local ringU, ringV = pondU / 2 + GAP, pondV / 2 + GAP
		table.insert(paths, rect(uc - ringU - PATH, uc + ringU + PATH, vc - ringV - PATH, vc - ringV))
		table.insert(paths, rect(uc - ringU - PATH, uc + ringU + PATH, vc + ringV, vc + ringV + PATH))
		table.insert(paths, rect(uc - ringU - PATH, uc - ringU, vc - ringV, vc + ringV))
		table.insert(paths, rect(uc + ringU, uc + ringU + PATH, vc - ringV, vc + ringV))
		table.insert(paths, rect(u0, uc - ringU - PATH, vc - PATH / 2, vc + PATH / 2))
		table.insert(paths, rect(uc + ringU + PATH, u1, vc - PATH / 2, vc + PATH / 2))
		table.insert(paths, rect(uc - PATH / 2, uc + PATH / 2, v0, vc - ringV - PATH))
		table.insert(paths, rect(uc - PATH / 2, uc + PATH / 2, vc + ringV + PATH, v1))
	else
		table.insert(paths, rect(u0, u1, vc - PATH / 2, vc + PATH / 2))
	end

	-- Terrain: pasto en todo el terreno, losa en los caminos.
	local all = region(r.x0, r.z0, r.x1, r.z1, y0 - 6, y0 + 4)
	for _, material in GROUND_MATERIALS do
		Terrain:ReplaceMaterial(all, 4, material, Enum.Material.Grass)
	end
	for _, p in paths do
		Terrain:ReplaceMaterial(region(p.x0, p.z0, p.x1, p.z1, y0 - 6, y0 + 4), 4, Enum.Material.Grass, Enum.Material.Pavement)
	end

	-- Agua de Terrain con fondo de piedra y orilla de Parts (como los
	-- jardines privados de las chinampas).
	if pondRect then
		local cx, cz = (pondRect.x0 + pondRect.x1) / 2, (pondRect.z0 + pondRect.z1) / 2
		local w, d = pondRect.x1 - pondRect.x0, pondRect.z1 - pondRect.z0
		Terrain:FillBlock(CFrame.new(cx, y0 - 1.5, cz), Vector3.new(w + 4, 9, d + 4), Enum.Material.Air)
		Terrain:FillBlock(CFrame.new(cx, y0 - 7, cz), Vector3.new(w + 4, 3, d + 4), Enum.Material.Limestone)
		Terrain:FillBlock(CFrame.new(cx, y0 - 3.3, cz), Vector3.new(w, 4.4, d), Enum.Material.Water)
		local edge = Instance.new("Folder")
		edge.Name = "Estanque"
		edge.Parent = folder
		local tall = 6.2
		local cy = y0 - 5 + tall / 2
		stone("Orilla_N", CFrame.new(cx, cy, pondRect.z0 - 1), Vector3.new(w + 4, tall, 2), edge)
		stone("Orilla_S", CFrame.new(cx, cy, pondRect.z1 + 1), Vector3.new(w + 4, tall, 2), edge)
		stone("Orilla_O", CFrame.new(pondRect.x0 - 1, cy, cz), Vector3.new(2, tall, d), edge)
		stone("Orilla_E", CFrame.new(pondRect.x1 + 1, cy, cz), Vector3.new(2, tall, d), edge)
	end

	if next(variants) == nil then
		return
	end
	local plants = Instance.new("Folder")
	plants.Name = "Plantas"
	plants.Parent = folder
	local spots: { Vector3 } = {}
	local function free(x: number, z: number, fromPaths: number, fromOthers: number): boolean
		for _, p in paths do
			if distanceTo(p, x, z) < fromPaths then
				return false
			end
		end
		if pondRect and distanceTo(pondRect, x, z) < fromPaths + 2 then
			return false
		end
		for _, s in spots do
			if (s.X - x) ^ 2 + (s.Z - z) ^ 2 < fromOthers * fromOthers then
				return false
			end
		end
		return true
	end
	local count = 0
	local function put(species: string, x: number, z: number, fromPaths: number, fromOthers: number)
		if free(x, z, fromPaths, fromOthers) and plant(species, x, z, plants) then
			table.insert(spots, Vector3.new(x, 0, z))
			count += 1
		end
	end

	-- Árboles de orilla cada 22 studs, a 8 de la orilla.
	local ROW = 8
	local sides: { { fixed: number, isU: boolean } } = {
		{ fixed = u0 + ROW, isU = true },
		{ fixed = u1 - ROW, isU = true },
		{ fixed = v0 + ROW, isU = false },
		{ fixed = v1 - ROW, isU = false },
	}
	for _, side in sides do
		local from = if side.isU then v0 + ROW else u0 + ROW
		local to = if side.isU then v1 - ROW else u1 - ROW
		local step = (to - from) / math.max(1, math.floor((to - from) / 22))
		local t = from
		while t <= to + 0.1 do
			local x, z
			if side.isU then
				x, z = point(side.fixed, t)
			else
				x, z = point(t, side.fixed)
			end
			put(BORDER_TREES[rng:NextInteger(1, #BORDER_TREES)], x, z, 6, 9)
			t += step
		end
	end
	-- Árboles de flor a los dos lados del camino principal.
	local t = u0 + 14
	local flower = 1
	while t <= u1 - 14 do
		for _, sideV in { vc - 10, vc + 10 } do
			local x, z = point(t, sideV)
			put(FLOWER_TREES[flower], x, z, 5, 9)
		end
		flower = 3 - flower
		t += 18
	end
	-- Magueyes y nopales sueltos.
	local area = (u1 - u0) * (v1 - v0)
	for _ = 1, math.floor(area / 650) do
		local u = rng:NextNumber(u0 + 6, u1 - 6)
		local v = rng:NextNumber(v0 + 6, v1 - 6)
		local x, z = point(u, v)
		put(SMALL_PLANTS[rng:NextInteger(1, #SMALL_PLANTS)], x, z, 5, 7)
	end
	-- Tule dentro del estanque.
	if pondRect then
		local tule = 0
		for x = pondRect.x0 + 2, pondRect.x1 - 2, 7 do
			for _, z in { pondRect.z0 + 2, pondRect.z1 - 2 } do
				if rng:NextNumber() < 0.7 and plant("Tule", x, z, plants, true) then
					tule += 1
				end
			end
		end
		count += tule
	end
	print(`[Funciones] Jardín {plan.name}: {count} árboles y plantas, estanque {if pondRect then "sí" else "no"}`)
end

---------------------------------------------------------------- cerrados

local SIGN_WOOD = Color3.fromRGB(105, 70, 42)
local SIGN_PAPER = Color3.fromRGB(238, 226, 198)
local SIGN_INK = Color3.fromRGB(60, 30, 18)
local SIGN_RED = Color3.fromRGB(150, 45, 35)

local function signPart(name: string, cf: CFrame, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Material = Enum.Material.Wood
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

local function buildClosed(place: any, root: Folder)
	local min, max, out = place.Min :: Vector3, place.Max :: Vector3, (place.Out :: Vector3).Unit
	local folder = Instance.new("Folder")
	folder.Name = place.Name
	folder.Parent = root

	-- Pared invisible que tapa toda la caja.
	local wall = Instance.new("Part")
	wall.Name = "Pared_Invisible"
	wall.Anchored = true
	wall.Transparency = 1
	wall.CastShadow = false
	wall.CanTouch = false
	wall.Size = max - min
	wall.CFrame = CFrame.new((min + max) / 2)
	wall.Parent = folder

	-- Letrero a 5 studs afuera del centro de la orilla de afuera, mirando hacia afuera.
	local center = (min + max) / 2
	local half = (max - min) / 2
	local edge = center + Vector3.new(out.X * (half.X + 5), 0, out.Z * (half.Z + 5))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(Vector3.new(edge.X, max.Y, edge.Z), Vector3.new(0, -(max.Y - min.Y) - 20, 0), params)
	local floorY = if hit then hit.Position.Y else min.Y + 3
	local base = CFrame.lookAt(Vector3.new(edge.X, floorY, edge.Z), Vector3.new(edge.X, floorY, edge.Z) + out)
	for _, side in { -1, 1 } do
		signPart("Poste", base * CFrame.new(side * 6, 4.5, 0), Vector3.new(0.8, 9, 0.8), SIGN_WOOD, folder)
	end
	local board = signPart("Letrero", base * CFrame.new(0, 7, 0), Vector3.new(14, 4.2, 0.5), SIGN_WOOD, folder)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Texto"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.MaxDistance = 150
	gui.Parent = board
	local paper = Instance.new("Frame")
	paper.Size = UDim2.new(1, -24, 1, -24)
	paper.Position = UDim2.fromOffset(12, 12)
	paper.BackgroundColor3 = SIGN_PAPER
	paper.BorderSizePixel = 0
	paper.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = SIGN_RED
	stroke.Thickness = 6
	stroke.Parent = paper
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Fantasy
	label.TextScaled = true
	label.TextColor3 = SIGN_INK
	Strings.Bind(label, "Text", "COMING_SOON")
	label.Parent = paper
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.15, 0)
	padding.PaddingBottom = UDim.new(0.15, 0)
	padding.PaddingLeft = UDim.new(0.1, 0)
	padding.PaddingRight = UDim.new(0.1, 0)
	padding.Parent = paper
end

local function closePlaces()
	local root: Folder? = nil
	for feature, places in Features.Closed do
		if Features.IsOn(feature) then
			continue
		end
		if not root then
			local folder = Instance.new("Folder")
			folder.Name = "Cerrado_Proximamente"
			folder.Parent = Workspace
			root = folder
		end
		for _, place in places do
			local ok, err = pcall(buildClosed, place, root :: Folder)
			if not ok then
				warn(`[Funciones] Error al cerrar {place.Name}: {err}`)
			end
		end
		print(`[Funciones] {feature} apagado: {#places} entradas cerradas con letrero de "Próximamente"`)
	end
end

---------------------------------------------------------------- ciclo

function FeatureWorldService.Init()
	removeTagged()
	for feature, rule in Features.World do
		if Features.IsOn(feature) then
			restoreStored(feature, rule)
		else
			removeHouses(feature, rule)
		end
	end
end

function FeatureWorldService.Start()
	closePlaces()
	if #pending == 0 then
		return
	end
	loadTemplates()
	local root = Instance.new("Folder")
	root.Name = GARDEN_FOLDER
	root.Parent = Workspace
	for _, plan in pending do
		local ok, err = pcall(buildGarden, plan, root)
		if not ok then
			warn(`[Funciones] Error al hacer el jardín {plan.name}: {err}`)
		end
		task.wait()
	end
end

return FeatureWorldService
