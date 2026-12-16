--!strict
-- NpcService: gente de ambiente que camina por Tenochtitlan (Config.Npcs).
--
-- El servidor NO mueve personajes. Hace tres cosas:
--   1. Moldes: viste unos cuantos R15 (OutfitService.DressNpc) y los deja en
--      ReplicatedStorage.NpcMoldes para que cada cliente los copie.
--   2. Red de caminos: al arrancar busca en el mapa las puertas de las casas,
--      los sembríos, el mercado, el recinto, los ídolos, el Granero y las 3
--      calzadas, y los une con tramos (rectos si no hay nada en medio; si no,
--      con PathfindingService, una sola vez).
--   3. Viajes: según la hora decide cuánta gente hay y arma viajes (aparecer,
--      caminar, detenerse, desaparecer). Manda cada viaje una vez a todos; el
--      cliente (NpcController) calcula dónde va cada NPC con NpcTrip.
--
-- En Studio: /rutas dibuja la red (otra vez la quita) y /npc imprime el estado.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local Clock = require(Shared.Clock)
local NpcTrip = require(Shared.NpcTrip)
local Tags = require(Shared.Tags)
local Net = require(script.Parent.Parent.Util.Net)
local OutfitService = require(script.Parent.OutfitService)

local Npcs = Config.Npcs
local NET = Npcs.Network

local NpcService = {}
NpcService.Priority = 150 -- después de los servicios del mapa (FeatureWorldService quita casas primero)

type Edge = { to: number, leg: number, rev: boolean, cost: number }
type Node = {
	id: number,
	pos: Vector3,
	kind: string, -- puerta, sembrio, mercado, granero, recinto, idolo, calzada, entrada, manual
	group: string,
	face: Vector3?, -- a dónde mira cuando se detiene aquí
	edge: number, -- distancia al borde de su zona (mercado: para entrar y salir)
	edges: { Edge },
	comp: number,
}
type Near = { id: number, d: number }
type LegInfo = { id: number, leg: NpcTrip.Leg, kind: string }
type Active = { kind: string, ends: number, group: string?, wire: NpcTrip.Wire }

local nodes: { Node } = {}
local legs: { LegInfo } = {}
local unsentLegs: { number } = {}
local unsentTrips: { NpcTrip.Wire } = {}
local active: { [number]: Active } = {}
local houseUse: { [string]: number } = {}
local nextTripId = 0
local moldNames: { [string]: { string } } = {}
local rng = Random.new()

-- Grupos de nodos por uso.
local groups: { [string]: { door: number?, plots: { number } } } = {}
local groupKeys: { string } = {}
local marketNodes: { number } = {}
local marketEdges: { number } = {}
local graneroNode: number? = nil
local recintoNodes: { number } = {}
local idolNodes: { number } = {}
local causeways: { { nodes: { number }, entry: number } } = {}

local stats = { straight = 0, path = 0, failed = 0, building = true, started = os.clock() }
local prefilled: { [string]: boolean } = {}

---------------------------------------------------------------- utilidades

local function featureOn(name: string?): boolean
	if name == nil then
		return true
	end
	local module = Shared:FindFirstChild("Config") and (Shared :: any).Config:FindFirstChild("Features")
	if not module or not module:IsA("ModuleScript") then
		return false -- sin interruptores en este código: lo que pide uno se queda apagado
	end
	local ok, features = pcall(require, module)
	if ok and type(features) == "table" and type((features :: any).IsOn) == "function" then
		return (features :: any).IsOn(name) == true
	end
	return false
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = true

local debugFolder: Folder? = nil

local function refreshFilter()
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	if debugFolder then
		table.insert(list, debugFolder)
	end
	rayParams.FilterDescendantsInstances = list
end

local function ground(x: number, z: number, fromY: number, depth: number): RaycastResult?
	return Workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -depth, 0), rayParams)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function shuffle<T>(list: { T }): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- Quita puntos que no aportan (rectos y sin cambio de altura).
local function simplify(points: { Vector3 }): { Vector3 }
	if #points <= 2 then
		return points
	end
	local out = { points[1] }
	for i = 2, #points - 1 do
		local a, b, c = out[#out], points[i], points[i + 1]
		local ab, bc = flat(b - a), flat(c - b)
		local turn = ab.Magnitude > 0.05 and bc.Magnitude > 0.05 and ab.Unit:Dot(bc.Unit) < 0.996
		local lab, lbc = (b - a).Magnitude, (c - b).Magnitude
		local t = if lab + lbc > 0 then lab / (lab + lbc) else 0
		local yLine = a.Y + (c.Y - a.Y) * t
		if turn or math.abs(b.Y - yLine) > 0.3 then
			table.insert(out, b)
		end
	end
	table.insert(out, points[#points])
	return out
end

---------------------------------------------------------------- red: nodos y tramos

local function addNode(pos: Vector3, kind: string, group: string, face: Vector3?): number
	local id = #nodes + 1
	nodes[id] = { id = id, pos = pos, kind = kind, group = group, face = face, edge = 0, edges = {}, comp = id }
	return id
end

local function addLeg(points: { Vector3 }, wide: boolean, blend: boolean, kind: string): number
	local id = #legs + 1
	legs[id] = { id = id, leg = NpcTrip.MakeLeg(points, wide, blend), kind = kind }
	table.insert(unsentLegs, id)
	return id
end

local function linked(a: number, b: number): boolean
	for _, edge in nodes[a].edges do
		if edge.to == b then
			return true
		end
	end
	return false
end

local function connect(a: number, b: number, legId: number)
	local cost = legs[legId].leg.length
	table.insert(nodes[a].edges, { to = b, leg = legId, rev = false, cost = cost })
	table.insert(nodes[b].edges, { to = a, leg = legId, rev = true, cost = cost })
end

-- Tramo recto si nada estorba y el piso no da brincos. nil si no se puede.
local function straightPoints(a: Vector3, b: Vector3, maxStuds: number): { Vector3 }?
	local span = flatDistance(a, b)
	if span > maxStuds then
		return nil
	end
	for _, height in { 1.5, 4.5 } do
		local from = a + Vector3.new(0, height, 0)
		local to = b + Vector3.new(0, height, 0)
		if Workspace:Raycast(from, to - from, rayParams) then
			return nil
		end
	end
	local steps = math.max(1, math.ceil(span / NET.SampleStuds))
	local points = {}
	local lastY = a.Y
	for i = 0, steps do
		local p = a:Lerp(b, i / steps)
		local hit = ground(p.X, p.Z, math.max(p.Y, lastY) + 4, 12)
		if not hit or math.abs(hit.Position.Y - lastY) > NET.MaxStepStuds or hit.Position.Y < NET.WaterLevel then
			return nil
		end
		lastY = hit.Position.Y
		table.insert(points, Vector3.new(p.X, lastY, p.Z))
	end
	return simplify(points)
end

local agentParams = table.clone(NET.Agent) :: { [string]: any }
agentParams.Costs = { Water = math.huge }

local function pathPoints(a: Vector3, b: Vector3): { Vector3 }?
	local path = PathfindingService:CreatePath(agentParams)
	local ok = pcall(function()
		path:ComputeAsync(a + Vector3.new(0, 3, 0), b + Vector3.new(0, 3, 0))
	end)
	task.wait(NET.PathfindingPause)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local points = { a }
	for _, waypoint in path:GetWaypoints() do
		local p = waypoint.Position
		local hit = ground(p.X, p.Z, p.Y + 4, 10)
		local y = if hit then hit.Position.Y else p.Y
		if y < NET.WaterLevel then
			return nil
		end
		table.insert(points, Vector3.new(p.X, y, p.Z))
	end
	table.insert(points, b)
	return simplify(points)
end

-- Une dos nodos (recto o con Pathfinding). true si quedaron unidos.
local function link(a: number, b: number, kind: string, maxStraight: number?): boolean
	if a == b or linked(a, b) then
		return true
	end
	local pa, pb = nodes[a].pos, nodes[b].pos
	local points = straightPoints(pa, pb, maxStraight or NET.StraightMaxStuds)
	if points then
		stats.straight += 1
	else
		points = pathPoints(pa, pb)
		if points then
			stats.path += 1
		end
	end
	if not points then
		stats.failed += 1
		return false
	end
	connect(a, b, addLeg(points, false, false, kind))
	return true
end

-- Une cada nodo con sus vecinos más cercanos de la lista.
local function linkNeighbors(list: { number }, kind: string, neighbors: number, maxStuds: number)
	for _, a in list do
		local near: { Near } = {}
		for _, b in list do
			if b ~= a then
				local d = flatDistance(nodes[a].pos, nodes[b].pos)
				if d <= maxStuds then
					table.insert(near, { id = b, d = d })
				end
			end
		end
		table.sort(near, function(x: Near, y: Near)
			return x.d < y.d
		end)
		for i = 1, math.min(neighbors, #near) do
			link(a, near[i].id, kind)
		end
	end
end

-- Componentes conectados (para saber a dónde se puede llegar desde dónde).
local function computeComponents()
	for _, node in nodes do
		node.comp = 0
	end
	local comp = 0
	for _, start in nodes do
		if start.comp == 0 then
			comp += 1
			start.comp = comp
			local stack = { start.id }
			while #stack > 0 do
				local id = table.remove(stack) :: number
				for _, edge in nodes[id].edges do
					if nodes[edge.to].comp == 0 then
						nodes[edge.to].comp = comp
						table.insert(stack, edge.to)
					end
				end
			end
		end
	end
end

---------------------------------------------------------------- red: lo que hay en el mapa

-- Caja de un modelo en ejes del mundo.
local function worldBox(model: Model): (Vector3, Vector3)
	local cf, size = model:GetBoundingBox()
	local half = size / 2
	local r = cf.Rotation
	local ex = math.abs(r.XVector.X) * half.X + math.abs(r.YVector.X) * half.Y + math.abs(r.ZVector.X) * half.Z
	local ey = math.abs(r.XVector.Y) * half.X + math.abs(r.YVector.Y) * half.Y + math.abs(r.ZVector.Y) * half.Z
	local ez = math.abs(r.XVector.Z) * half.X + math.abs(r.YVector.Z) * half.Y + math.abs(r.ZVector.Z) * half.Z
	local e = Vector3.new(ex, ey, ez)
	return cf.Position - e, cf.Position + e
end

local function inBox2D(p: Vector3, box: { Vector3 }): boolean
	return p.X >= box[1].X and p.X <= box[2].X and p.Z >= box[1].Z and p.Z <= box[2].Z
end

-- El Model más grande con ese nombre dentro de Workspace.
local function findZone(name: string): Model?
	local best: Model? = nil
	local bestArea = 0
	for _, d in Workspace:GetDescendants() do
		if d.Name == name and d:IsA("Model") then
			local lo, hi = worldBox(d)
			local area = (hi.X - lo.X) * (hi.Z - lo.Z)
			if area > bestArea then
				best, bestArea = d, area
			end
		end
	end
	return best
end

-- Puntos del piso de una zona donde una persona cabe parada.
local function sampleFloor(lo: Vector3, hi: Vector3, avoid: { { Vector3 } }): { Vector3 }
	-- Nunca fuera de la isla: la caja del Coatepantli llega hasta las calzadas.
	local island = NET.Island
	lo = Vector3.new(math.max(lo.X, island.Min.X), lo.Y, math.max(lo.Z, island.Min.Z))
	hi = Vector3.new(math.min(hi.X, island.Max.X), hi.Y, math.min(hi.Z, island.Max.Z))
	if lo.X >= hi.X or lo.Z >= hi.Z then
		return {}
	end
	local step = NET.SampleStep
	local hits: { Vector3 } = {}
	local counts: { [number]: number } = {}
	local depth = (hi.Y - lo.Y) + 40
	local n = 0
	for x = lo.X + step / 2, hi.X, step do
		for z = lo.Z + step / 2, hi.Z, step do
			local hit = ground(x, z, hi.Y + 5, depth)
			if hit and hit.Normal.Y > 0.9 and hit.Position.Y > NET.WaterLevel + 0.5 then
				table.insert(hits, hit.Position)
				local key = math.floor(hit.Position.Y + 0.5)
				counts[key] = (counts[key] or 0) + 1
			end
			n += 1
			if n % 300 == 0 then
				task.wait()
			end
		end
	end
	-- El piso es la altura que más se repite.
	local floorY, best = 0, 0
	for key, count in counts do
		if count > best then
			floorY, best = key, count
		end
	end
	local out = {}
	for _, p in hits do
		if math.abs(p.Y - floorY) > 2.5 then
			continue
		end
		local skip = false
		for _, box in avoid do
			if inBox2D(p, box) then
				skip = true
				break
			end
		end
		if skip then
			continue
		end
		-- Cabe parado: nada encima a menos de 7 studs ni paredes a 3.
		if Workspace:Raycast(p + Vector3.new(0, 0.3, 0), Vector3.new(0, 7, 0), rayParams) then
			continue
		end
		local origin = p + Vector3.new(0, 2.5, 0)
		for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			if Workspace:Raycast(origin, dir * 3, rayParams) then
				skip = true
				break
			end
		end
		if not skip then
			table.insert(out, p)
		end
	end
	return out
end

-- true si hacia los 4 lados hay algo (muro, columna) antes de salir de la caja
-- del edificio: el punto está en su patio y no en la calle de afuera.
local function enclosed(p: Vector3, lo: Vector3, hi: Vector3): boolean
	local origin = p + Vector3.new(0, 3, 0)
	local rays = {
		Vector3.xAxis * (hi.X - p.X + 2),
		-Vector3.xAxis * (p.X - lo.X + 2),
		Vector3.zAxis * (hi.Z - p.Z + 2),
		-Vector3.zAxis * (p.Z - lo.Z + 2),
	}
	for _, ray in rays do
		if not Workspace:Raycast(origin, ray, rayParams) then
			return false
		end
	end
	return true
end

-- Escoge k puntos bien repartidos (el siguiente siempre es el más lejano a los ya escogidos).
local function spread(points: { Vector3 }, k: number): { Vector3 }
	if #points <= k then
		return points
	end
	local chosen = { points[rng:NextInteger(1, #points)] }
	local best: { number } = {}
	for i, p in points do
		best[i] = flatDistance(p, chosen[1])
	end
	while #chosen < k do
		local far, farD = 1, -1
		for i, d in best do
			if d > farD then
				far, farD = i, d
			end
		end
		local p = points[far]
		table.insert(chosen, p)
		for i, q in points do
			best[i] = math.min(best[i], flatDistance(p, q))
		end
	end
	return chosen
end

local function houseBoxes(): { { Vector3 } }
	local boxes = {}
	local casas = Workspace:FindFirstChild("Casas")
	if casas then
		for _, house in casas:GetChildren() do
			if house:IsA("Model") then
				local lo, hi = worldBox(house)
				table.insert(boxes, { lo, hi })
			end
		end
	end
	return boxes
end

-- Afuera de la puerta principal de una casa (igual que HouseService).
local function doorOutside(door: Instance): Vector3?
	local aviso = door:FindFirstChild("Aviso")
	local interior = door:GetAttribute("Interior")
	local spot: Vector3
	if aviso and aviso:IsA("BasePart") and typeof(interior) == "Vector3" and interior.Magnitude > 0 then
		local inward = Vector3.new(interior.X, 0, interior.Z).Unit
		spot = aviso.Position - inward * 7
	elseif door:IsA("Model") then
		spot = door:GetPivot().Position
	else
		return nil
	end
	local hit = ground(spot.X, spot.Z, spot.Y + 8, 20)
	return if hit then hit.Position else nil
end

local function buildCauseways()
	for _, info in NET.Causeways do
		local from, to = info.From, info.To
		local span = flatDistance(from, to)
		local steps = math.max(1, math.ceil(span / NET.SampleStuds))
		local points = {}
		local wet = 0
		local lastY: number? = nil
		for i = 0, steps do
			local p = from:Lerp(to, i / steps)
			local hit = ground(p.X, p.Z, 400, 500)
			local y: number? = if hit and hit.Position.Y >= NET.WaterLevel + 1 then hit.Position.Y else nil
			if not y then
				wet += 1
				y = lastY
			end
			if y then
				lastY = y
				table.insert(points, Vector3.new(p.X, y, p.Z))
			end
			if i % 200 == 0 then
				task.wait()
			end
		end
		if #points < 2 or wet > steps * 0.15 then
			warn(`[NPC] Calzada {info.Name}: no encontré el piso ({wet} de {steps} puntos sobre agua); se omite`)
			continue
		end
		-- Tramos de ~800 studs: en cada corte hay un nodo donde un cargador puede aparecer.
		local chunk = math.max(2, math.floor(800 / NET.SampleStuds))
		local list = { addNode(points[1], "calzada", "calzada:" .. info.Name) }
		local i = 1
		while i < #points do
			local j = math.min(#points, i + chunk)
			local piece = table.move(points, i, j, 1, {})
			local last = j == #points
			local id = addNode(points[j], if last then "entrada" else "calzada", "calzada:" .. info.Name)
			connect(list[#list], id, addLeg(simplify(piece), true, last, "calzada"))
			table.insert(list, id)
			i = j
		end
		table.insert(causeways, { nodes = list, entry = list[#list] })
	end
end

local function buildIsland()
	local avoidHouses = houseBoxes()
	-- Mercado
	local market = findZone(NET.Zones.Mercado)
	local marketBox: { Vector3 }? = nil
	if market then
		local lo, hi = worldBox(market)
		marketBox = { lo, hi }
		-- Solo el patio: puntos rodeados por las galerías (no la calle de afuera).
		local floor = sampleFloor(lo, hi, {})
		local inside = {}
		for _, p in floor do
			if enclosed(p, lo, hi) then
				table.insert(inside, p)
			end
		end
		if #inside >= 6 then
			floor = inside
		else
			warn(`[NPC] Mercado: solo {#inside} puntos dentro del patio; uso todo el piso de su caja`)
		end
		for _, p in spread(floor, NET.MarketPoints) do
			local id = addNode(p, "mercado", "mercado")
			nodes[id].edge = math.min(p.X - lo.X, hi.X - p.X, p.Z - lo.Z, hi.Z - p.Z)
			table.insert(marketNodes, id)
		end
	else
		warn(`[NPC] No encontré el mercado (Model "{NET.Zones.Mercado}")`)
	end
	-- Granero: el punto del mercado más cercano a él (ahí descargan los cargadores).
	local graneroTag = Config.Agriculture.Granero.Tag
	local granero: Instance? = Workspace:FindFirstChild("Granero")
	for _, tagged in Tagged.Get(graneroTag) do
		if tagged:IsDescendantOf(Workspace) then
			granero = tagged
			break
		end
	end
	if granero and (granero:IsA("Model") or granero:IsA("BasePart")) and #marketNodes > 0 then
		local center = if granero:IsA("Model") then granero:GetPivot().Position else (granero :: BasePart).Position
		local best, bestD = marketNodes[1], math.huge
		for _, id in marketNodes do
			local d = flatDistance(nodes[id].pos, center)
			if d < bestD then
				best, bestD = id, d
			end
		end
		if bestD < 80 then
			nodes[best].kind = "granero"
			nodes[best].face = center
			graneroNode = best
		end
	end
	-- Recinto: plaza abierta (sin el mercado ni las casas).
	local recinto = findZone(NET.Zones.Recinto)
	if recinto then
		local lo, hi = worldBox(recinto)
		local avoid = table.clone(avoidHouses)
		if marketBox then
			table.insert(avoid, marketBox)
		end
		for _, p in spread(sampleFloor(lo, hi, avoid), NET.RecintoPoints) do
			table.insert(recintoNodes, addNode(p, "recinto", "recinto"))
		end
	else
		warn(`[NPC] No encontré el recinto (Model "{NET.Zones.Recinto}")`)
	end
	-- Ídolos (etiqueta Idolo): un lugar parado enfrente, sin pared en medio.
	for _, idol in Tagged.Get("Idolo") do
		local base: Vector3? = nil
		local aviso = idol:FindFirstChild("Aviso", true)
		if aviso and aviso:IsA("Attachment") then
			base = aviso.WorldPosition
		elseif idol:IsA("BasePart") then
			base = idol.Position
		elseif idol:IsA("Model") then
			base = idol:GetPivot().Position
		end
		if not base or not idol:IsDescendantOf(Workspace) then
			continue
		end
		local spot: Vector3? = nil
		for _, radius in { 6, 9 } do
			for k = 0, 7 do
				local angle = k * math.pi / 4
				local p = base + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
				local hit = ground(p.X, p.Z, base.Y + 6, 20)
				if hit and math.abs(hit.Position.Y - base.Y) < 12 then
					local eye = hit.Position + Vector3.new(0, 2.5, 0)
					local blocker = Workspace:Raycast(eye, flat(base - eye) * 0.8, rayParams)
					if not blocker then
						spot = hit.Position
						break
					end
				end
			end
			if spot then
				break
			end
		end
		if spot then
			table.insert(idolNodes, addNode(spot, "idolo", "recinto", base))
		end
	end
	-- Puntos puestos a mano en Studio.
	for _, part in Tagged.Get(NET.PointTag) do
		if part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
			local zone = part:GetAttribute("Zona")
			local hit = ground(part.Position.X, part.Position.Z, part.Position.Y + 5, 30)
			if hit then
				local id = addNode(hit.Position, if zone == "Mercado" then "mercado" else "recinto", "manual")
				table.insert(if zone == "Mercado" then marketNodes else recintoNodes, id)
			end
		end
	end
	-- Unir todo lo de la isla y las entradas de las calzadas.
	local island = {}
	for _, list in { marketNodes, recintoNodes, idolNodes } do
		table.move(list, 1, #list, #island + 1, island)
	end
	linkNeighbors(island, "isla", NET.Neighbors, NET.MaxLinkStuds)
	for _, causeway in causeways do
		local entry = causeway.entry
		local near: { Near } = {}
		for _, id in island do
			table.insert(near, { id = id, d = flatDistance(nodes[entry].pos, nodes[id].pos) })
		end
		table.sort(near, function(x: Near, y: Near)
			return x.d < y.d
		end)
		local made = 0
		for _, item in near do
			if made >= NET.EntryLinks then
				break
			end
			if link(entry, item.id, "isla", 0) then
				made += 1
			end
		end
	end
	-- Entradas del mercado: los puntos más cerca de su orilla.
	local sorted = table.clone(marketNodes)
	table.sort(sorted, function(a, b)
		return nodes[a].edge < nodes[b].edge
	end)
	for i = 1, math.max(1, math.floor(#sorted * 0.35)) do
		if sorted[i] and nodes[sorted[i]].kind == "mercado" then
			table.insert(marketEdges, sorted[i])
		end
	end
end

local function buildChinampas()
	local plotTag = Config.Agriculture.Plot.Tag
	local plotsByGroup: { [string]: { BasePart } } = {}
	for _, part in Tagged.Get(plotTag) do
		if not part:IsA("BasePart") or not part:IsDescendantOf(Workspace) then
			continue
		end
		local key: string? = nil
		if part:GetAttribute("Campesino") ~= nil then
			key = "campo"
		elseif part:GetAttribute("CasaId") ~= nil then
			key = "casa:" .. tostring(part:GetAttribute("CasaId"))
		elseif part:GetAttribute("Comunal") ~= nil and part.Parent then
			key = "comunal:" .. part.Parent.Name
		end
		if key then
			plotsByGroup[key] = plotsByGroup[key] or {}
			table.insert(plotsByGroup[key], part)
		end
	end
	-- Puertas (una por casa).
	local doors: { [string]: Vector3 } = {}
	local loose: { Vector3 } = {}
	for _, door in Tagged.Get(Tags.HouseDoor) do
		local house = door.Parent
		if not house or not door:IsDescendantOf(Workspace) then
			continue
		end
		local casaId = house:GetAttribute("CasaId")
		local key = if casaId ~= nil then "casa:" .. tostring(casaId) else nil
		if key and doors[key] and door.Name ~= "Puerta_Principal" then
			continue
		end
		local spot = doorOutside(door)
		if spot then
			if key then
				doors[key] = spot
			else
				table.insert(loose, spot)
			end
		end
	end
	local count = 0
	for key, parts in plotsByGroup do
		local doorPos = doors[key]
		if key == "campo" then
			-- La chinampa de los campesinos usa la puerta más cercana (la del capataz).
			local center = parts[1].Position
			for _, spot in loose do
				if flatDistance(spot, center) < 400 and (not doorPos or flatDistance(spot, center) < flatDistance(doorPos, center)) then
					doorPos = spot
				end
			end
		end
		local limit = if key == "campo"
			then NET.PeasantFieldPlots
			elseif string.sub(key, 1, 5) == "casa:" then NET.PlotsPerHouse
			else NET.PlotsPerCommunal
		local chosen: { BasePart } = {}
		if doorPos then
			local sorted = table.clone(parts)
			table.sort(sorted, function(a, b)
				return flatDistance(a.Position, doorPos :: Vector3) < flatDistance(b.Position, doorPos :: Vector3)
			end)
			chosen = table.move(sorted, 1, math.min(limit, #sorted), 1, {})
		else
			chosen = table.move(shuffle(parts), 1, math.min(limit, #parts), 1, {})
		end
		local group = { door = nil :: number?, plots = {} :: { number } }
		for _, part in chosen do
			local top = part.Position + Vector3.new(0, part.Size.Y / 2, 0)
			table.insert(group.plots, addNode(top, "sembrio", key))
		end
		linkNeighbors(group.plots, "chinampa", 2, 90)
		if doorPos then
			local doorId = addNode(doorPos, "puerta", key)
			-- Con el sembrío más cercano al que se llegue.
			local sorted = table.clone(group.plots)
			table.sort(sorted, function(a, b)
				return flatDistance(nodes[a].pos, doorPos :: Vector3) < flatDistance(nodes[b].pos, doorPos :: Vector3)
			end)
			for i = 1, math.min(3, #sorted) do
				if link(doorId, sorted[i], "chinampa") then
					group.door = doorId
					break
				end
			end
		end
		if #group.plots > 0 then
			groups[key] = group
			table.insert(groupKeys, key)
		end
		count += 1
		if count % 5 == 0 then
			task.wait()
		end
	end
end

---------------------------------------------------------------- rutas

-- Camino más corto en la red (Dijkstra). Devuelve los tramos con signo.
local function route(a: number, b: number): { number }?
	if a == b then
		return {}
	end
	if nodes[a].comp ~= nodes[b].comp then
		return nil
	end
	local dist: { [number]: number } = { [a] = 0 }
	local via: { [number]: Edge } = {}
	local from: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	local open = { a }
	while #open > 0 do
		local bestI, bestD = 1, math.huge
		for i, id in open do
			if dist[id] < bestD then
				bestI, bestD = i, dist[id]
			end
		end
		local current = table.remove(open, bestI) :: number
		if current == b then
			break
		end
		done[current] = true
		for _, edge in nodes[current].edges do
			if not done[edge.to] then
				local d = bestD + edge.cost
				if dist[edge.to] == nil then
					table.insert(open, edge.to)
				end
				if dist[edge.to] == nil or d < dist[edge.to] then
					dist[edge.to] = d
					via[edge.to] = edge
					from[edge.to] = current
				end
			end
		end
	end
	if dist[b] == nil then
		return nil
	end
	local out = {}
	local id = b
	while id ~= a do
		local edge = via[id]
		table.insert(out, 1, if edge.rev then -edge.leg else edge.leg)
		id = from[id]
	end
	return out
end

type Plan = {
	phases: { any },
	duration: number,
	speed: number,
	at: number, -- nodo donde va
}

local function newPlan(start: number, speed: number): Plan
	return { phases = {}, duration = 0, speed = speed, at = start }
end

local function walkTo(plan: Plan, target: number): boolean
	local steps = route(plan.at, target)
	if not steps then
		return false
	end
	for _, signed in steps do
		table.insert(plan.phases, signed)
		plan.duration += legs[math.abs(signed)].leg.length / plan.speed
	end
	plan.at = target
	return true
end

local function stay(plan: Plan, range: { number }, face: Vector3?)
	local seconds = between(range)
	local node = nodes[plan.at]
	table.insert(plan.phases, { d = seconds, x = node.pos, f = face or node.face })
	plan.duration += seconds
end

local function playerSpots(): { Vector3 }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	return list
end

local function seen(pos: Vector3, spots: { Vector3 }): boolean
	for _, spot in spots do
		if flatDistance(pos, spot) < Npcs.HiddenDistance then
			return true
		end
	end
	return false
end

-- Prefiere un nodo lejos de los jugadores.
local function pickHidden(list: { number }, spots: { Vector3 }, comp: number?): number?
	local fallback: number? = nil
	for _, id in shuffle(list) do
		if #nodes[id].edges == 0 or (comp and nodes[id].comp ~= comp) then
			continue
		end
		if not seen(nodes[id].pos, spots) then
			return id
		end
		fallback = fallback or id
	end
	return fallback
end

local function speedFor(kind: string): number
	return between((Npcs.Speed :: any)[kind] or Npcs.Speed.Default)
end

local function pickMold(kind: string): string?
	local list = moldNames[kind]
	if not list or #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

-- Cada función arma un viaje: (plan, molde, aparece con desvanecido, se va con desvanecido, grupo)
type Built = { plan: Plan, mold: string, fadeIn: boolean, fadeOut: boolean, group: string? }

local function planCampesino(): Built?
	local mold = pickMold("Campesino")
	if not mold or #groupKeys == 0 then
		return nil
	end
	for _ = 1, 8 do
		local key = groupKeys[rng:NextInteger(1, #groupKeys)]
		local group = groups[key]
		if (houseUse[key] or 0) >= Npcs.MaxPerHouse then
			continue
		end
		local start = group.door or group.plots[rng:NextInteger(1, #group.plots)]
		local plan = newPlan(start, speedFor("Campesino"))
		local visits = rng:NextInteger(Npcs.Visits.Campesino[1], Npcs.Visits.Campesino[2])
		local stops = 0
		for _, plot in shuffle(group.plots) do
			if stops >= visits then
				break
			end
			if walkTo(plan, plot) then
				stay(plan, Npcs.Stops.Work)
				stops += 1
			end
		end
		if stops == 0 then
			continue
		end
		if group.door then
			walkTo(plan, group.door)
		end
		return { plan = plan, mold = mold, fadeIn = true, fadeOut = true, group = key }
	end
	return nil
end

local function planComerciante(spots: { Vector3 }): Built?
	local kind = if rng:NextNumber() < Npcs.ShopperPeasantShare then "Campesino" else "Comerciante"
	local mold = pickMold(kind) or pickMold("Comerciante")
	if not mold or #marketNodes < 2 then
		return nil
	end
	local start = pickHidden(if #marketEdges > 0 then marketEdges else marketNodes, spots, nil)
	if not start then
		return nil
	end
	local plan = newPlan(start, speedFor(kind))
	local visits = rng:NextInteger(Npcs.Visits.Comerciante[1], Npcs.Visits.Comerciante[2])
	local stops = 0
	for _, id in shuffle(marketNodes) do
		if stops >= visits then
			break
		end
		if id ~= plan.at and walkTo(plan, id) then
			stay(plan, Npcs.Stops.Shop)
			stops += 1
		end
	end
	if stops == 0 then
		return nil
	end
	local exit = pickHidden(if #marketEdges > 0 then marketEdges else marketNodes, spots, nodes[start].comp)
	if exit then
		walkTo(plan, exit)
	end
	return { plan = plan, mold = mold, fadeIn = true, fadeOut = true }
end

local function planCargador(spots: { Vector3 }): Built?
	-- Algunos son viajeros: campesinos o comerciantes que van y vienen por la calzada.
	local mold = pickMold("Cargador")
	if rng:NextNumber() < Npcs.TravelerShare then
		mold = pickMold(if rng:NextNumber() < 0.5 then "Campesino" else "Comerciante") or mold
	end
	if not mold or #causeways == 0 then
		return nil
	end
	local causeway = causeways[rng:NextInteger(1, #causeways)]
	local entry = causeway.entry
	local comp = nodes[entry].comp
	local dest: number? = nil
	if graneroNode and nodes[graneroNode].comp == comp and rng:NextNumber() < 0.6 then
		dest = graneroNode
	else
		dest = pickHidden(marketNodes, {}, comp) or entry
	end
	assert(dest)
	-- Mitad entra (aparece en la calzada y se queda en el mercado), mitad sale.
	local inbound = rng:NextNumber() < 0.5
	local outer = table.move(causeway.nodes, 1, #causeway.nodes - 1, 1, {})
	local far = pickHidden(outer, spots, comp) or causeway.nodes[1]
	local plan: Plan
	if inbound then
		plan = newPlan(far, speedFor("Cargador"))
		if not walkTo(plan, dest) then
			return nil
		end
		stay(plan, Npcs.Stops.Unload)
	else
		plan = newPlan(dest, speedFor("Cargador"))
		stay(plan, Npcs.Stops.Unload)
		if not walkTo(plan, far) then
			return nil
		end
	end
	return { plan = plan, mold = mold, fadeIn = true, fadeOut = true }
end

local function planRecinto(kind: string, spots: { Vector3 }): Built?
	local mold = pickMold(kind)
	if not mold or #recintoNodes < 2 then
		return nil
	end
	local start = pickHidden(recintoNodes, spots, nil)
	if not start then
		return nil
	end
	local comp = nodes[start].comp
	local plan = newPlan(start, speedFor(kind))
	local visits = rng:NextInteger((Npcs.Visits :: any)[kind][1], (Npcs.Visits :: any)[kind][2])
	local stops = 0
	for _ = 1, visits * 3 do
		if stops >= visits then
			break
		end
		local goIdol = kind == "Sacerdote" and #idolNodes > 0 and rng:NextNumber() < 0.6
		local list = if goIdol then idolNodes else recintoNodes
		local target = list[rng:NextInteger(1, #list)]
		if target ~= plan.at and nodes[target].comp == comp and walkTo(plan, target) then
			local stop = if kind == "Guardia" then Npcs.Stops.Guard elseif goIdol then Npcs.Stops.Pray else Npcs.Stops.Look
			stay(plan, stop)
			stops += 1
		end
	end
	if stops == 0 then
		return nil
	end
	local exit = pickHidden(recintoNodes, spots, comp)
	if exit then
		walkTo(plan, exit)
	end
	return { plan = plan, mold = mold, fadeIn = true, fadeOut = true }
end

local function planFor(kind: string, spots: { Vector3 }): Built?
	if kind == "Campesino" then
		return planCampesino()
	elseif kind == "Comerciante" then
		return planComerciante(spots)
	elseif kind == "Cargador" then
		return planCargador(spots)
	elseif kind == "Sacerdote" or kind == "Guardia" then
		return planRecinto(kind, spots)
	end
	return nil
end

---------------------------------------------------------------- viajes

local function densityAt(kind: string, hour: number): number
	local curve = (Npcs.DensityByType :: any)[kind] or Npcs.Density
	for i = 1, #curve - 1 do
		local a, b = curve[i], curve[i + 1]
		if hour >= a[1] and hour <= b[1] then
			local span = b[1] - a[1]
			local t = if span > 0 then (hour - a[1]) / span else 0
			return a[2] + (b[2] - a[2]) * t
		end
	end
	return curve[#curve][2]
end

local function targetFor(kind: string): number
	if not featureOn((Npcs.Feature :: any)[kind]) then
		return 0
	end
	return math.floor((Npcs.Population :: any)[kind] * densityAt(kind, Clock.GetHours()) + 0.5)
end

local function startTrip(kind: string, built: Built, now: number, prefill: boolean)
	nextTripId += 1
	local plan = built.plan
	local t0 = now
	if prefill then
		t0 = now - rng:NextNumber(0, plan.duration * 0.85)
	end
	local wire: NpcTrip.Wire = {
		i = nextTripId,
		m = built.mold,
		t = t0,
		s = plan.speed,
		l = between(NET.CausewayLane),
		j = rng:NextNumber(-1.6, 1.6),
		a = built.fadeIn,
		b = built.fadeOut,
		p = plan.phases,
	}
	active[nextTripId] = { kind = kind, ends = t0 + plan.duration, group = built.group, wire = wire }
	if built.group then
		houseUse[built.group] = (houseUse[built.group] or 0) + 1
	end
	table.insert(unsentTrips, wire)
end

local function sweep(now: number)
	for id, trip in active do
		if trip.ends < now then
			active[id] = nil
			if trip.group then
				houseUse[trip.group] = math.max(0, (houseUse[trip.group] or 1) - 1)
			end
		end
	end
end

local function countOf(kind: string): number
	local n = 0
	for _, trip in active do
		if trip.kind == kind then
			n += 1
		end
	end
	return n
end

local function tick()
	local now = Workspace:GetServerTimeNow()
	sweep(now)
	local spots = playerSpots()
	local budget = Npcs.SpawnPerSecond
	for kind in Npcs.Population :: { [string]: number } do
		local target = targetFor(kind)
		local missing = target - countOf(kind)
		if missing <= 0 then
			continue
		end
		-- La primera vez que un tipo tiene a dónde ir, la ciudad se llena de golpe
		-- con viajes que ya van a medias.
		local prefill = not prefilled[kind]
		local allowed = if prefill then missing else math.min(missing, budget)
		local made = 0
		for _ = 1, allowed do
			local built = planFor(kind, spots)
			if built then
				startTrip(kind, built, now, prefill)
				made += 1
			end
		end
		if made > 0 then
			prefilled[kind] = true
		end
		if not prefill then
			budget -= made
		end
	end
end

---------------------------------------------------------------- red de jugadores

local function legWires(ids: { number }): { NpcTrip.LegWire }
	local out = {}
	for _, id in ids do
		table.insert(out, NpcTrip.LegToWire(id, legs[id].leg))
	end
	return out
end

local function sendLegs(target: Player?, ids: { number })
	-- En paquetes para no mandar un mensaje enorme.
	for i = 1, #ids, 150 do
		local chunk = legWires(table.move(ids, i, math.min(#ids, i + 149), 1, {}))
		if target then
			Net.Fire(target, "NpcSync", "legs", chunk)
		else
			Net.FireAll("NpcSync", "legs", chunk)
		end
	end
end

local function flush()
	if #unsentLegs > 0 then
		local ids = unsentLegs
		unsentLegs = {}
		sendLegs(nil, ids)
	end
	if #unsentTrips > 0 then
		local list = unsentTrips
		unsentTrips = {}
		Net.FireAll("NpcSync", "trips", list)
	end
end

local function sendAll(player: Player)
	local ids = {}
	for id in legs do
		table.insert(ids, id)
	end
	-- Los tramos que aún no salen se mandan con todos en el siguiente flush.
	local pending: { [number]: boolean } = {}
	for _, id in unsentLegs do
		pending[id] = true
	end
	local ready = {}
	for _, id in ids do
		if not pending[id] then
			table.insert(ready, id)
		end
	end
	Net.Fire(player, "NpcSync", "reset")
	sendLegs(player, ready)
	local list = {}
	local pendingTrips: { [number]: boolean } = {}
	for _, wire in unsentTrips do
		pendingTrips[wire.i] = true
	end
	for id, trip in active do
		if not pendingTrips[id] then
			table.insert(list, trip.wire)
		end
	end
	for i = 1, #list, 200 do
		Net.Fire(player, "NpcSync", "trips", table.move(list, i, math.min(#list, i + 199), 1, {}))
	end
end

---------------------------------------------------------------- moldes

local function prepareMold(model: Model, kind: string)
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false -- las sombras son lo más caro de este mapa
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.BreakJointsOnDeath = false
		humanoid.EvaluateStateMachine = false -- no camina solo: solo se mueve su raíz anclada
		if not humanoid:FindFirstChildOfClass("Animator") then
			Instance.new("Animator").Parent = humanoid
		end
		if root and root:IsA("BasePart") then
			-- Altura de la cadera sobre el piso: así el cliente pone los pies en el suelo.
			model:SetAttribute("AlturaPies", humanoid.HipHeight + root.Size.Y / 2)
		end
	end
	model:SetAttribute("NpcType", kind)
end

local function buildMolds()
	local folder = Instance.new("Folder")
	folder.Name = "NpcMoldes"
	local staging = Instance.new("Folder")
	staging.Name = "_NpcMoldes_Armando"
	staging.Parent = Workspace
	local slot = 0
	for kind, count in Npcs.Molds :: { [string]: number } do
		moldNames[kind] = {}
		if not featureOn((Npcs.Feature :: any)[kind]) or ((Npcs.Population :: any)[kind] or 0) <= 0 then
			continue
		end
		for i = 1, count do
			local players: any = Players
			local ok, created = pcall(function()
				return players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
			end)
			if not ok then
				ok, created = pcall(function()
					return players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
				end)
			end
			if not ok or not created then
				warn(`[NPC] No se pudo crear el molde {kind}_{i}:`, created)
				continue
			end
			local model = created :: Model
			model.Name = `{kind}_{i}`
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			slot += 1
			model:PivotTo(CFrame.new(8 * slot, 3000, 0))
			model.Parent = staging -- ApplyDescription pide que esté en Workspace
			OutfitService.DressNpc(model, kind, 7919 * i + #kind * 131)
			prepareMold(model, kind)
			model.Parent = folder
			table.insert(moldNames[kind], model.Name)
		end
	end
	folder.Parent = ReplicatedStorage
	staging:Destroy()
end

---------------------------------------------------------------- Studio

local function drawNetwork()
	if debugFolder then
		debugFolder:Destroy()
		debugFolder = nil
		refreshFilter()
		print("[NPC] Rutas ocultas")
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "_NpcRutas"
	local colors = {
		calzada = Color3.fromRGB(255, 140, 0),
		isla = Color3.fromRGB(255, 230, 60),
		chinampa = Color3.fromRGB(80, 220, 90),
	}
	local nodeColors = {
		puerta = Color3.fromRGB(60, 120, 255),
		sembrio = Color3.fromRGB(120, 80, 40),
		mercado = Color3.fromRGB(255, 80, 200),
		granero = Color3.fromRGB(255, 255, 255),
		recinto = Color3.fromRGB(200, 60, 60),
		idolo = Color3.fromRGB(160, 60, 255),
		calzada = Color3.fromRGB(255, 140, 0),
		entrada = Color3.fromRGB(0, 255, 255),
	}
	local function part(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Size = size
		if shape then
			p.Shape = shape
		end
		p.CFrame = cf
		p.Parent = folder
	end
	for _, info in legs do
		local points = info.leg.points
		for i = 1, #points - 1 do
			local a = points[i] + Vector3.new(0, 0.6, 0)
			local b = points[i + 1] + Vector3.new(0, 0.6, 0)
			local length = (b - a).Magnitude
			if length > 0.05 then
				part(Vector3.new(0.4, 0.4, length), CFrame.lookAt((a + b) / 2, b), colors[info.kind] or Color3.new(1, 1, 1))
			end
		end
	end
	for _, node in nodes do
		local color = nodeColors[node.kind] or Color3.new(1, 1, 1)
		if #node.edges == 0 then
			color = Color3.fromRGB(40, 40, 40) -- suelto: no se pudo unir
		end
		part(Vector3.new(2, 2, 2), CFrame.new(node.pos + Vector3.new(0, 1.5, 0)), color, Enum.PartType.Ball)
	end
	folder.Parent = Workspace
	debugFolder = folder
	refreshFilter()
	print(`[NPC] Rutas visibles: {#legs} tramos, {#nodes} puntos (gris = punto que no se pudo unir)`)
end

local function printStatus(): string
	local loose = 0
	for _, node in nodes do
		if #node.edges == 0 then
			loose += 1
		end
	end
	local lines = {
		`[NPC] Red: {#nodes} puntos ({loose} sueltos), {#legs} tramos ({stats.straight} rectos, {stats.path} con Pathfinding, {stats.failed} fallidos)`,
		`[NPC] Calzadas {#causeways}, mercado {#marketNodes} (granero {if graneroNode then "sí" else "no"}), recinto {#recintoNodes}, ídolos {#idolNodes}, casas/sembríos {#groupKeys}`,
		`[NPC] Hora {Clock.Format()} | {if stats.building then "armando la red..." else "red lista"}`,
	}
	for kind in Npcs.Population :: { [string]: number } do
		table.insert(lines, `[NPC]   {kind}: {countOf(kind)} de {targetFor(kind)} (moldes {#(moldNames[kind] or {})})`)
	end
	local text = table.concat(lines, "\n")
	print(text)
	return text
end

---------------------------------------------------------------- para otros servicios

-- Camino a pie por la red de los NPC de ambiente (lo usa SequitoService para
-- que los sirvientes crucen la ciudad sin calcular caminos largos). Devuelve
-- los puntos sobre el piso desde `from` hasta `to`, pasando por los puntos de
-- la red más cercanos (a menos de maxGap studs de cada extremo), o nil si la
-- red no llega o todavía se está armando.
function NpcService.RoutePoints(from: Vector3, to: Vector3, maxGap: number?): { Vector3 }?
	local gap = maxGap or 120
	local function nearest(p: Vector3, comp: number?): number?
		local best, bestD = nil, gap
		for _, node in nodes do
			if #node.edges > 0 and (comp == nil or node.comp == comp) then
				local d = flatDistance(node.pos, p) + math.abs(node.pos.Y - p.Y) * 2
				if d < bestD then
					best, bestD = node.id, d
				end
			end
		end
		return best
	end
	local b = nearest(to, nil)
	if not b then
		return nil
	end
	local a = nearest(from, nodes[b].comp)
	if not a then
		return nil
	end
	local steps = route(a, b)
	if not steps then
		return nil
	end
	local points = { from }
	for _, signed in steps do
		local legPoints = legs[math.abs(signed)].leg.points
		if signed > 0 then
			for i = 1, #legPoints do
				table.insert(points, legPoints[i])
			end
		else
			for i = #legPoints, 1, -1 do
				table.insert(points, legPoints[i])
			end
		end
	end
	if #steps == 0 then
		table.insert(points, nodes[a].pos)
	end
	table.insert(points, to)
	return points
end

---------------------------------------------------------------- ciclo de vida

function NpcService.Init()
	Net.On("NpcSync", function(player: Player, kind: any)
		if kind == "hello" then
			sendAll(player)
		end
	end)
end

function NpcService.Start()
	if not Npcs.Enabled then
		return
	end
	-- Deja que el mapa termine de acomodarse (casas quitadas por interruptor, etc.).
	task.wait(3)
	refreshFilter()
	buildMolds()

	task.spawn(function()
		while true do
			local ok, err = pcall(tick)
			if not ok then
				warn("[NPC] Error al repartir viajes:", err)
			end
			flush()
			task.wait(1)
		end
	end)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				local text = string.lower(message)
				if text == "/rutas" or text == "rutas" then
					drawNetwork()
				elseif text == "/npc" or text == "npc" then
					printStatus()
				end
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
		-- Desde la barra de comandos del servidor (sin chat):
		--   game.ServerStorage._NpcDebug:Invoke("npc")  /  :Invoke("rutas")
		local bindable = Instance.new("BindableFunction")
		bindable.Name = "_NpcDebug"
		bindable.OnInvoke = function(command: string): string?
			if command == "rutas" then
				drawNetwork()
				return if debugFolder then "rutas visibles" else "rutas ocultas"
			end
			return printStatus()
		end
		bindable.Parent = game:GetService("ServerStorage")
	end

	-- La red se arma por partes; cada parte ya sirve en cuanto termina.
	local steps: { { name: string, build: () -> () } } = {
		{ name = "calzadas", build = buildCauseways },
		{ name = "isla", build = buildIsland },
		{ name = "chinampas", build = buildChinampas },
	}
	for _, step in steps do
		local ok, err = pcall(step.build)
		if not ok then
			warn(`[NPC] Error armando {step.name}:`, err)
		end
		computeComponents()
	end
	stats.building = false
	print(`[NPC] Red lista en {math.floor(os.clock() - stats.started)} s: {#nodes} puntos, {#legs} tramos ({stats.failed} sin camino). En Studio: /npc y /rutas`)
end

return NpcService
