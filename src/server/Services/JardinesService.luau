--!strict
-- JardinesService: los 5 jardines de afuera del recinto (Workspace.Chinampas_v9.Jardines.Jardin_A..E)
-- sin bardas, simétricos, de descanso, cada uno con su fuente de escultura central, y la fuente de
-- Chalchiuhtlicue en el recinto (Workspace.Recinto_Imperial.Recinto_Exterior.Fuentes_v8).
--
-- Solo cambia la copia del mapa que usa el servidor (el lugar guardado no cambia): al apagarlo
-- (Enabled = false) todo vuelve como estaba. Reglas de Max: muros y objetos con colisión para el
-- jugador y para la cámara de 3ra persona (etiqueta "BloqueaCamara" de CameraBlockController).
--
-- Fuentes: tools/fuentes/Fuentes_v3.glb (Blender; lo genera tools/fuentes/exportar_v2.py junto con
-- Util/FuentesData.luau; v3 es una copia de v2 con otro nombre, porque Studio reutilizó la importación
-- vieja de "Fuentes_v2.glb"). Hay que importar el GLB a Studio (queda una importación "Scene" en
-- Workspace). Sin la importación (o con la vieja) los jardines se arman igual, con la plaza vacía.
--
-- Qué hace por jardín: quita Barda, Estanque y Vegetacion (y rellena el estanque de Terrain), pone
-- caminos en cruz y plaza de losa (Parts con colisión), bordillo bajo con 4 entradas, camas simétricas
-- con borde, árboles y flores de ServerStorage.Flora_Plantillas, bancas y braseros.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Data: any = table.clone(require(script.Parent.Parent.Util.FuentesData) :: any)
-- orillas talladas de los estanques (tools/fuentes/orillas.py, Orillas_v1.glb): misma colocación que las fuentes
local Orillas: any = require(script.Parent.Parent.Util.OrillasData)
for name, entry in Orillas do
	Data[name] = entry
end

local JardinesService = {
	Priority = 47,
}

local Enabled = true -- Max aprobó el diseño (18-dic). Sin Fuentes_v3.glb importado en Workspace arma los jardines sin fuentes.
local CAMERA_TAG = "BloqueaCamara"
local FLORA_TAG = "FloraChinampas"
local ROOT_NAME = "Jardines_v10"

local PATH_W = 10
local CURB_H = 1.6
local CURB_W = 1.6
local BED_W = 1.0
local BED_H = 1.0
local STONE = Color3.fromRGB(214, 204, 184)
local PATH_COLOR = Color3.fromRGB(190, 178, 152)
local WARM = Color3.fromRGB(255, 190, 110)

type Garden = { name: string, fountain: string, cx: number, cz: number, w: number, d: number, annex: { x0: number, x1: number, z0: number, z1: number }? }

-- cx, cz = centro (el del estanque viejo); w (en X) y d (en Z) = interior sin las bardas viejas
local GARDENS: { Garden } = {
	{ name = "A", fountain = "Aguila", cx = 1647.5, cz = 1249, w = 293, d = 176 },
	{ name = "B", fountain = "Tlaloc", cx = 854, cz = -146, w = 166, d = 122 },
	{ name = "C", fountain = "Quetzalcoatl", cx = 528, cz = 135.5, w = 122, d = 285 },
	-- D: bloque principal; el anexo (L de abajo) queda como huerto de árboles
	{ name = "D", fountain = "Sol", cx = 528, cz = 1000.5, w = 122, d = 313, annex = { x0 = 467, x1 = 649, z0 = 1159, z1 = 1239 } },
	{ name = "E", fountain = "Ranas", cx = 1939, cz = 936.5, w = 122, d = 251 },
}

local Terrain = Workspace.Terrain
local onlyTerrain = RaycastParams.new()
onlyTerrain.FilterType = Enum.RaycastFilterType.Include
onlyTerrain.FilterDescendantsInstances = { Terrain }
onlyTerrain.IgnoreWater = false

local function log(msg: string)
	print("[Jardines] " .. msg)
end

local function ground(x: number, z: number): (number?, Enum.Material?)
	local hit = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -500, 0), onlyTerrain)
	if hit then
		return hit.Position.Y, hit.Material
	end
	return nil, nil
end

local function groundY(g: Garden): number
	local ys = {}
	for _, fx in { -0.4, -0.2, 0.2, 0.4 } do
		for _, fz in { -0.4, -0.2, 0.2, 0.4 } do
			local y, m = ground(g.cx + g.w * fx, g.cz + g.d * fz)
			if y and m ~= Enum.Material.Water then
				table.insert(ys, y)
			end
		end
	end
	if #ys == 0 then
		return 57
	end
	table.sort(ys)
	return ys[math.ceil(#ys / 2)]
end

---------------------------------------------------------------- piezas

local function part(name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function folderIn(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- caja de colisión invisible que también frena a la cámara (alto >= 2)
local function invisibleWall(name: string, cf: CFrame, size: Vector3, parent: Instance, round: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = true
	p.CanTouch = false
	p.CastShadow = false
	if round then
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(size.Y, size.X, size.Z) -- el cilindro de Roblox va a lo largo de X
		p.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
	else
		p.Size = size
		p.CFrame = cf
	end
	p.Parent = parent
	if size.Y >= 2 then
		CollectionService:AddTag(p, CAMERA_TAG)
	end
	return p
end

---------------------------------------------------------------- plantas

type Species = { radius: number?, scale: { number } }
local SPECIES: { [string]: Species } = {
	Ahuejote = { radius = 1.1, scale = { 0.8, 1.1 } },
	Ahuehuete = { radius = 3.2, scale = { 0.6, 0.75 } },
	Capulin = { radius = 0.8, scale = { 0.95, 1.3 } },
	Cacaloxochitl = { radius = 0.7, scale = { 1.0, 1.4 } },
	Yoloxochitl = { radius = 1.0, scale = { 0.85, 1.15 } },
	Maguey = { scale = { 0.8, 1.15 } },
	Nopal = { scale = { 0.8, 1.15 } },
}
local variants: { [string]: { MeshPart } } = {}
local centers: { [string]: Vector3 } = {}
local rng = Random.new(20261218)

local function loadTemplates(): boolean
	local folder = ServerStorage:FindFirstChild("Flora_Plantillas")
	if not folder then
		warn("[Jardines] Falta ServerStorage.Flora_Plantillas: los jardines quedan sin árboles")
		return false
	end
	for _, plant in folder:GetChildren() do
		local species = string.match(plant.Name, "^(%a+)_%d+$")
		if species and SPECIES[species] and plant:IsA("MeshPart") then
			variants[species] = variants[species] or {}
			table.insert(variants[species], plant)
		end
	end
	-- centro de cada variante respecto a la base del tronco, medido de un árbol ya puesto en el mapa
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

local function plant(species: string, x: number, z: number, parent: Instance, yaw: number?): boolean
	local list = variants[species]
	if not list then
		return false
	end
	local y, material = ground(x, z)
	if not y or material == Enum.Material.Water then
		return false
	end
	local info = SPECIES[species]
	local base = Vector3.new(x, y - 0.3, z)
	local template = list[1 + (math.floor(x * 7 + z * 13) % #list)] -- variante fija por posición
	local s = (info.scale[1] + info.scale[2]) / 2
	local model = Instance.new("Model")
	model.Name = species
	local mesh = template:Clone()
	mesh.Size = template.Size * s
	local center = centers[template.Name] or Vector3.new(0, template.Size.Y / 2, 0)
	local turn = CFrame.new(base) * CFrame.Angles(0, yaw or 0, 0)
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
		if h >= 2 then
			CollectionService:AddTag(trunk, CAMERA_TAG)
		end
	end
	model.PrimaryPart = mesh
	model:SetAttribute("Variante", template.Name)
	CollectionService:AddTag(model, FLORA_TAG)
	model.Parent = parent
	return true
end

---------------------------------------------------------------- mobiliario

-- banca de piedra y madera; el frente mira hacia 'mira'
local function bench(pos: Vector3, mira: Vector3, parent: Instance)
	local cf = CFrame.lookAt(pos, Vector3.new(mira.X, pos.Y, mira.Z))
	local model = Instance.new("Model")
	model.Name = "Banca"
	local wood = Color3.fromRGB(122, 84, 52)
	part("Asiento", cf * CFrame.new(0, 1.65, 0), Vector3.new(6.4, 0.5, 2.4), wood, Enum.Material.Wood, model)
	part("Respaldo", cf * CFrame.new(0, 2.7, 1.0), Vector3.new(6.4, 1.5, 0.4), wood, Enum.Material.Wood, model)
	part("Pata_1", cf * CFrame.new(-2.4, 0.7, 0), Vector3.new(1.0, 1.4, 2.2), STONE, Enum.Material.Limestone, model)
	part("Pata_2", cf * CFrame.new(2.4, 0.7, 0), Vector3.new(1.0, 1.4, 2.2), STONE, Enum.Material.Limestone, model)
	model.Parent = parent
end

-- brasero de piedra con brasa y luz cálida
local function brazier(pos: Vector3, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Brasero"
	part("Pilar", CFrame.new(pos + Vector3.new(0, 2.2, 0)), Vector3.new(1.5, 4.4, 1.5), STONE, Enum.Material.Limestone, model)
	part("Cuenco", CFrame.new(pos + Vector3.new(0, 4.7, 0)), Vector3.new(2.6, 0.7, 2.6), Color3.fromRGB(70, 58, 50), Enum.Material.Slate, model)
	local ember = part("Brasa", CFrame.new(pos + Vector3.new(0, 5.2, 0)), Vector3.new(1.6, 0.5, 1.6), WARM, Enum.Material.Neon, model)
	ember.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Brightness = 1.3
	light.Range = 26
	light.Parent = ember
	model.Parent = parent
end

---------------------------------------------------------------- fuentes importadas

local importRoots: { Instance } = {}

local function findImportRoots()
	table.clear(importRoots)
	for _, child in Workspace:GetChildren() do
		if child:IsA("Terrain") or child:IsA("Camera") or child.Name == ROOT_NAME then
			continue
		end
		for name in Data do
			if child:FindFirstChild("FN_" .. name .. "_Centro", true) then
				table.insert(importRoots, child)
				break
			end
		end
	end
end

type Piece = { part: BasePart, size: Vector3, offset: Vector3 }

-- Piezas de la fuente 'name' dentro de una importación, o nil si esa importación no es la de ahora
-- (falta una pieza o las medidas no cuadran: es la vieja). No usa las posiciones importadas: con
-- Anchored apagado la física las mueve antes de que corra este servicio.
local function piecesIn(root: Instance, name: string, entry: any): { Piece }?
	local pieces: { Piece } = {}
	local ratios: { number } = {}
	for material, data in entry.partes do
		local p = root:FindFirstChild("FN_" .. name .. "_" .. material, true)
		if not (p and p:IsA("BasePart")) then
			return nil
		end
		-- marco de Blender (x, y, z arriba) a Roblox (-x, z, y)
		local size = Vector3.new(data.s[1], data.s[3], data.s[2])
		table.insert(pieces, { part = p, size = size, offset = Vector3.new(-data.c[1], data.c[3], data.c[2]) })
		table.insert(ratios, math.max(size.X, size.Y, size.Z) / math.max(p.Size.X, p.Size.Y, p.Size.Z))
	end
	if #ratios == 0 then
		return nil
	end
	local sorted = table.clone(ratios)
	table.sort(sorted)
	local median = sorted[math.ceil(#sorted / 2)]
	for _, r in ratios do
		if math.abs(r / median - 1) > 0.08 then
			return nil
		end
	end
	return pieces
end

local function makeWater(entry: any, T: CFrame, parent: Instance)
	for _, w in entry.aguas do
		local c = Vector3.new(-w.c[1], w.c[3], w.c[2])
		local p: Part
		if w.t == "disco" then
			p = part("Agua", T * CFrame.new(c) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.3, w.r * 2, w.r * 2), Color3.fromRGB(64, 168, 196), Enum.Material.Glass, parent)
			p.Shape = Enum.PartType.Cylinder
		else
			p = part("Agua", T * CFrame.new(c), Vector3.new(w.s[1], 0.3, w.s[2]), Color3.fromRGB(64, 168, 196), Enum.Material.Glass, parent)
		end
		p.Transparency = 0.4
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
end

local function makeJets(entry: any, T: CFrame, parent: Instance)
	local g = Workspace.Gravity
	local emitterPart = Instance.new("Part")
	emitterPart.Name = "Chorros"
	emitterPart.Anchored = true
	emitterPart.Transparency = 1
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Size = Vector3.new(1, 1, 1)
	emitterPart.CFrame = T
	emitterPart.Parent = parent
	local waterZ = entry.aguaZ or 1.8
	if entry.aguas[1] then
		waterZ = entry.aguas[1].c[3]
	end
	for _, j in entry.chorros do
		local localPos = Vector3.new(-j.p[1], j.p[3], j.p[2])
		local vel = Vector3.new(-j.v[1], j.v[3], j.v[2])
		local worldPos = T:PointToWorldSpace(localPos)
		local worldVel = T:VectorToWorldSpace(vel)
		local att = Instance.new("Attachment")
		att.Parent = emitterPart
		att.WorldCFrame = CFrame.lookAt(worldPos, worldPos + worldVel) * CFrame.Angles(-math.pi / 2, 0, 0)
		local speed = vel.Magnitude
		local dz = math.max(localPos.Y - waterZ, 0)
		local t = (vel.Y + math.sqrt(vel.Y * vel.Y + 2 * g * dz)) / g
		t = math.clamp(t, 0.35, 3)
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(Color3.fromRGB(214, 240, 250))
		e.LightEmission = 0.25
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.3) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(t * 0.92, t)
		e.Speed = NumberRange.new(speed * 0.97, speed * 1.03)
		e.SpreadAngle = Vector2.new(2.5, 2.5)
		e.Acceleration = Vector3.new(0, -g, 0)
		e.Rate = math.clamp(j.rate, 10, 160)
		e.RotSpeed = NumberRange.new(0)
		e.LockedToPart = false
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = att
	end
end

-- Coloca la fuente 'name' con su centro en T (Vector3) y la deja en 'parent'. Devuelve true si estaba.
local function placeFountain(name: string, pos: Vector3, parent: Instance): boolean
	local entry = Data[name]
	if not entry then
		return false
	end
	local pieces: { Piece }? = nil
	for _, root in importRoots do
		pieces = piecesIn(root, name, entry)
		if pieces then
			break
		end
	end
	if not pieces then
		return false
	end
	local T = CFrame.new(pos)
	local model = Instance.new("Model")
	model.Name = "Fuente_" .. name
	for _, piece in pieces do
		local p = piece.part
		p.Anchored = true
		p.AssemblyLinearVelocity = Vector3.zero
		p.AssemblyAngularVelocity = Vector3.zero
		p.Size = piece.size
		p.CFrame = T * CFrame.new(piece.offset)
		p.CanCollide = false
		p.CanTouch = false
		if p:IsA("MeshPart") and p.TextureID == "" and not p:FindFirstChildOfClass("SurfaceAppearance") then
			-- sin textura (importador sin colores): una piedra clara
			p.Color = STONE
			p.Material = Enum.Material.Limestone
		end
		p.Parent = model
	end
	-- colisión (invisible, con etiqueta de cámara): el estanque y la escultura no se cruzan
	if entry.cajas then
		-- orillas: una caja por tramo y poste (el estanque queda abierto)
		for _, box in entry.cajas do
			local offset = Vector3.new(-box.c[1], box.c[3], box.c[2])
			invisibleWall("Colision_Orilla", T * CFrame.new(offset), Vector3.new(box.s[1], box.s[3], box.s[2]), model)
		end
	else
		local r = entry.radio
		local height = 12
		local cf = T * CFrame.new(0, height / 2, 0)
		invisibleWall("Colision_Fuente", cf, Vector3.new(r * 2, height, r * 2), model, entry.forma == "circ")
	end
	makeWater(entry, T, model)
	makeJets(entry, T, model)
	model.Parent = parent
	return true
end

---------------------------------------------------------------- jardín

local function buildGarden(g: Garden, root: Folder)
	local old = Workspace:FindFirstChild("Chinampas_v9")
	local jardines = old and old:FindFirstChild("Jardines")
	local oldGarden = jardines and jardines:FindFirstChild("Jardin_" .. g.name)
	local y0 = groundY(g)

	-- 1. quitar lo viejo y rellenar el estanque de Terrain (50x34 + margen)
	if oldGarden then
		for _, n in { "Barda", "Estanque", "Vegetacion" } do
			local c = oldGarden:FindFirstChild(n)
			if c then
				c:Destroy()
			end
		end
	end
	-- (vaciar primero quita el agua vieja; FillBlock deja la superficie ~2 studs arriba de la caja, medido en Play:
	-- con la caja hasta y0 quedaba un montículo que enterraba la banqueta)
	Terrain:FillBlock(CFrame.new(g.cx, y0, g.cz), Vector3.new(56, 24, 40), Enum.Material.Air)
	Terrain:FillBlock(CFrame.new(g.cx, y0 - 8, g.cz), Vector3.new(56, 12, 40), Enum.Material.Grass)

	local folder = folderIn(root, "Jardin_" .. g.name)
	folder:SetAttribute("SueloY", y0)
	local paths = folderIn(folder, "Caminos")
	local curbs = folderIn(folder, "Bordillos")
	local beds = folderIn(folder, "Camas")
	local furniture = folderIn(folder, "Mobiliario")
	local plants = folderIn(folder, "Plantas")
	local fountains = folderIn(folder, "Fuente")

	local entry = Data[g.fountain]
	local Rf = if entry then entry.radio else 18
	local Rp = Rf + 6 -- medio lado de la banqueta cuadrada que rodea la fuente (siempre completa, 6 studs desde el estanque)
	local hw, hd = g.w / 2, g.d / 2
	local function at(u: number, v: number, y: number?): Vector3
		return Vector3.new(g.cx + u, y or y0, g.cz + v)
	end

	-- 2. fuente
	if not placeFountain(g.fountain, at(0, 0, y0), fountains) then
		log(`Jardín {g.name}: no hay fuente {g.fountain} importada, la plaza queda vacía`)
	end

	-- 3. caminos en cruz y plaza (Parts con colisión)
	local pathTop = 0.5
	local function slab(name: string, cf: CFrame, size: Vector3)
		part(name, cf, size, PATH_COLOR, Enum.Material.Cobblestone, paths)
	end
	slab("Camino_X", CFrame.new(at(0, 0, y0 + pathTop / 2 - 0.1)), Vector3.new(g.w - 2 * CURB_W, pathTop + 0.2, PATH_W))
	slab("Camino_Z", CFrame.new(at(0, 0, y0 + pathTop / 2 - 0.1)), Vector3.new(PATH_W, pathTop + 0.2, g.d - 2 * CURB_W))
	-- plaza cuadrada (como el estanque): losa de caliza con un marco de adoquín
	part("Plaza", CFrame.new(at(0, 0, y0 + 0.4 - 0.1)), Vector3.new(Rp * 2, 0.7, Rp * 2), STONE, Enum.Material.Limestone, paths)
	part("Plaza_Anillo", CFrame.new(at(0, 0, y0 + 0.65 - 0.1)), Vector3.new(Rp * 2 - 2, 0.7, Rp * 2 - 2), PATH_COLOR, Enum.Material.Cobblestone, paths)

	-- 4. bordillo bajo con 4 entradas (colisiona; la cámara lo ve por encima)
	local gap = PATH_W + 2
	local function curb(name: string, cx: number, cz: number, sx: number, sz: number)
		if sx > 0.5 and sz > 0.5 then
			part(name, CFrame.new(Vector3.new(cx, y0 + CURB_H / 2 - 0.1, cz)), Vector3.new(sx, CURB_H, sz), STONE, Enum.Material.Limestone, curbs)
		end
	end
	local halfSeg = (g.w - gap) / 4
	for _, sz in { -1, 1 } do
		local z = g.cz + sz * (hd - CURB_W / 2)
		curb("Bordillo_Largo", g.cx - (gap / 2 + halfSeg), z, g.w / 2 - gap / 2, CURB_W)
		curb("Bordillo_Largo", g.cx + (gap / 2 + halfSeg), z, g.w / 2 - gap / 2, CURB_W)
	end
	local halfSegZ = (g.d - gap) / 4
	for _, sx in { -1, 1 } do
		local x = g.cx + sx * (hw - CURB_W / 2)
		curb("Bordillo_Corto", x, g.cz - (gap / 2 + halfSegZ), CURB_W, g.d / 2 - gap / 2)
		curb("Bordillo_Corto", x, g.cz + (gap / 2 + halfSegZ), CURB_W, g.d / 2 - gap / 2)
	end

	-- 5. camas simétricas: cada cuadrante es igual al espejo del primero
	local TREE_CYCLE = { "Capulin", "Ahuejote", "Ahuehuete", "Ahuejote" }
	local FLOWER_CYCLE = { "Cacaloxochitl", "Yoloxochitl" }
	-- Camas chicas (18x12) con mucho pasto libre entre ellas, junto a los caminos, a la plaza y al bordillo:
	-- el pasto es para caminar, las camas son adorno.
	local BED_U, BED_V = 18, 12
	local PITCH_U, PITCH_V = 42, 34
	local GRASS_EDGE = 9 -- pasto libre entre cama y camino / bordillo
	local startU, startV = PATH_W / 2 + GRASS_EDGE, PATH_W / 2 + GRASS_EDGE
	local maxU, maxV = hw - CURB_W - GRASS_EDGE, hd - CURB_W - GRASS_EDGE
	local tileU, tileV = BED_U, BED_V
	local nu = math.max(1, math.floor((maxU - startU + (PITCH_U - BED_U)) / PITCH_U))
	local nv = math.max(1, math.floor((maxV - startV + (PITCH_V - BED_V)) / PITCH_V))
	for i = 0, nu - 1 do
		for j = 0, nv - 1 do
			local u0 = startU + i * PITCH_U
			local v0 = startV + j * PITCH_V
			local u1, v1 = u0 + tileU, v0 + tileV
			local mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
			local nearest = math.max(u0, v0) -- plaza cuadrada
			if u1 > maxU or v1 > maxV then
				nearest = -1 -- no cabe: sin cama ni árbol, queda pasto
			end
			local k = (i + j) % #TREE_CYCLE + 1
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					if nearest >= Rp + 8 then -- 8 studs de pasto entre la banqueta de la fuente y la cama
						-- borde de la cama (4 piezas bajas con colisión)
						local function edge(n: string, cu: number, cv: number, su: number, sv: number)
							part(n, CFrame.new(at(sx * cu, sy * cv, y0 + BED_H / 2 - 0.1)), Vector3.new(su, BED_H, sv), STONE, Enum.Material.Limestone, beds)
						end
						edge("Cama_N", mu, v0 + BED_W / 2, tileU, BED_W)
						edge("Cama_S", mu, v1 - BED_W / 2, tileU, BED_W)
						edge("Cama_O", u0 + BED_W / 2, mv, BED_W, tileV - 2 * BED_W)
						edge("Cama_E", u1 - BED_W / 2, mv, BED_W, tileV - 2 * BED_W)
						-- contenido: árbol al centro, flores en las esquinas, magueyes en medio de los lados largos
						local fl = FLOWER_CYCLE[(i + j) % 2 + 1]
						for _, cu in { u0 + 4, u1 - 4 } do
							for _, cv in { v0 + 4, v1 - 4 } do
								local p = at(sx * cu, sy * cv)
								plant(fl, p.X, p.Z, plants, (sx + sy) * 0.6)
							end
						end
						if tileU > 26 then
							for _, cv in { v0 + 3.5, v1 - 3.5 } do
								local p = at(sx * mu, sy * cv)
								plant("Maguey", p.X, p.Z, plants, 0)
							end
						end
						local c = at(sx * mu, sy * mv)
						plant(TREE_CYCLE[k], c.X, c.Z, plants, 0)
					elseif nearest >= 0 and math.max(mu, mv) > Rp + 8 then
						-- celda pegada a la plaza: solo un árbol de sombra (sin borde)
						local c = at(sx * mu, sy * mv)
						plant(TREE_CYCLE[k], c.X, c.Z, plants, 0)
					end
				end
			end
		end
	end

	-- 6. bancas (a los lados de los 4 caminos, mirando al camino) y braseros
	local t = Rp + 7
	local off = PATH_W / 2 + 2.6
	for _, s in { -1, 1 } do
		for _, side in { -1, 1 } do
			bench(at(s * t, side * off), at(s * t, 0), furniture) -- camino X
			bench(at(side * off, s * t), at(0, s * t), furniture) -- camino Z
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local a = Rp + 1.5
			brazier(at(sx * a, sz * a), furniture) -- esquinas de la plaza cuadrada
			-- en las 4 entradas, a los lados del camino
			brazier(at(sx * (hw - 3), sz * (PATH_W / 2 + 2)), furniture)
			brazier(at(sx * (PATH_W / 2 + 2), sz * (hd - 3)), furniture)
		end
	end

	-- 7. anexo de D: huerto de árboles en hileras simétricas
	if g.annex then
		local a = g.annex
		local ax = (a.x0 + a.x1) / 2
		local nx = math.floor((a.x1 - a.x0 - 16) / 22)
		for ix = 0, nx do
			local x = ax - (nx * 22) / 2 + ix * 22
			for _, z in { a.z0 + 22, a.z1 - 22 } do
				plant(TREE_CYCLE[(ix % 2) * 2 + 1], x, z, plants, 0)
			end
		end
	end
	log(`Jardín {g.name} listo (suelo y={string.format("%.1f", y0)})`)
end

---------------------------------------------------------------- Chalchiuhtlicue en el recinto

local function buildChalchi(root: Folder)
	local exterior = Workspace:FindFirstChild("Recinto_Imperial")
	exterior = exterior and exterior:FindFirstChild("Recinto_Exterior")
	local fuentes = exterior and exterior:FindFirstChild("Fuentes_v8")
	local base = fuentes and fuentes:FindFirstChild("Base_Fuente")
	if not (base and base:IsA("BasePart")) then
		warn("[Jardines] No encontré Recinto_Exterior.Fuentes_v8.Base_Fuente: sin Chalchiuhtlicue")
		return
	end
	local ok = placeFountain("Chalchiuhtlicue", Vector3.new(base.Position.X, base.Position.Y + base.Size.Y / 2, base.Position.Z), root)
	if ok then
		-- el bloque blanco queda de primer escalón, ahora de piedra
		base.Material = Enum.Material.Limestone
		base.Color = STONE
	else
		log("Chalchiuhtlicue: no hay importación, el bloque blanco queda como estaba")
	end
end

---------------------------------------------------------------- orillas de los estanques

local function buildOrillas(root: Folder)
	local recinto = Workspace:FindFirstChild("Recinto_Imperial")
	if not recinto then
		return
	end
	local folder = folderIn(root, "Orillas")
	local missing = 0
	for name, entry in Orillas do
		local m = entry.mundo
		if not placeFountain(name, Vector3.new(m[1], m[2], m[3]), folder) then
			missing += 1
		end
	end
	if missing > 0 then
		log(`Orillas: faltan {missing}; importa tools/fuentes/Orillas_v1.glb`)
	end
end

---------------------------------------------------------------- ciclo

function JardinesService.Start()
	if not Enabled then
		return
	end
	local old = Workspace:FindFirstChild(ROOT_NAME)
	if old then
		old:Destroy()
	end
	findImportRoots()
	if #importRoots == 0 then
		warn("[Jardines] No hay importación de Fuentes_v3.glb en Workspace: los jardines se arman sin fuentes")
	end
	loadTemplates() -- antes de destruir la vegetación vieja (mide los centros de los árboles)
	local root = folderIn(Workspace, ROOT_NAME)
	for _, g in GARDENS do
		local ok, err = pcall(buildGarden, g, root)
		if not ok then
			warn(`[Jardines] Error en el jardín {g.name}: {err}`)
		end
		task.wait()
	end
	local ok, err = pcall(buildChalchi, root)
	if not ok then
		warn(`[Jardines] Error en Chalchiuhtlicue: {err}`)
	end
	local okOrillas, errOrillas = pcall(buildOrillas, root)
	if not okOrillas then
		warn(`[Jardines] Error en las orillas: {errOrillas}`)
	end
	-- ya movió las piezas buenas a sus fuentes; lo que queda (cubitos, importaciones viejas) se quita
	for _, imp in importRoots do
		for _, d in imp:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 3) == "FN_" then
				d:Destroy()
			end
		end
		if not imp:FindFirstChildWhichIsA("BasePart", true) then
			imp:Destroy()
		end
	end
end

return JardinesService
