--!strict
-- CanoaComercioService: la canoa de comercio del barquero, que navega de verdad
-- entre el muelle del mercado y el de la cantera (Maxi, 15-dic).
--
--   * Hay UNA canoa que va y viene. El barquero va a bordo (de pie, con su
--     pértiga) y caben 6 pasajeros sentados. Espera en el muelle donde quedó.
--   * Quien pide viajar y la canoa está en el otro muelle, la llama (gratis):
--     la canoa llega sola vacía. Con la canoa en su muelle, paga (BarqueroService)
--     y sube sentado; la canoa sale BoardWait segundos después del primero (o
--     al llenarse) y navega la ruta por el agua. Al llegar, los pasajeros bajan
--     en el muelle (el punto de llegada de BarqueroService).
--   * La ruta se calcula una vez con el agua del Terrain (Util/WaterRoute). Si
--     no hay ruta, Status devuelve "off" y BarqueroService usa la pantalla
--     negra de la v1.
--   * Después de BackHomeSeconds sin uso en la cantera, regresa sola al mercado.
--
-- BarqueroService llama: AddDock, Status, Call, Board.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActionAnim = require(Shared.ActionAnim)
local BoatDrive = require(Shared.BoatDrive)
local Canoes = require(Shared.Config.Canoes)
local Mining = require(Shared.Config.Mining)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local CanoeModels = require(script.Parent.Parent.Util.CanoeModels)
local DressedNpc = require(script.Parent.Parent.Util.DressedNpc)
local Net = require(script.Parent.Parent.Util.Net)
local WaterObstacles = require(script.Parent.Parent.Util.WaterObstacles)
local WaterRoute = require(script.Parent.Parent.Util.WaterRoute)

local Ferry = Canoes.Ferry
local BACK_HOME_SECONDS = 120

local CanoaComercioService = {
	Priority = 80,
}

type Dock = { name: string, spot: BasePart, arrival: CFrame }

type State = {
	built: CanoeModels.Built,
	at: string?, -- muelle donde espera (nil = navegando)
	headingTo: string?,
	etaAt: number, -- os.clock() de la llegada
	boarding: boolean,
	departAt: number,
	passengers: { Player },
	pilot: Model?,
	idleSince: number,
}

local docks: { [string]: Dock } = {}
local routes: { [string]: { Vector3 } } = {}
local lengths: { [string]: number } = {}
local routeState = "waiting" -- waiting | working | ready | failed
local state: State? = nil

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function flat(vector: Vector3): Vector3
	local v = Vector3.new(vector.X, 0, vector.Z)
	return if v.Magnitude > 0.001 then v.Unit else Vector3.new(0, 0, -1)
end

local function otherDock(name: string): string
	for _, dockName in Mining.Barquero.Docks do
		if dockName ~= name then
			return dockName
		end
	end
	return name
end

local function routeFor(from: string, to: string): { Vector3 }?
	local direct = routes[from .. ">" .. to]
	if direct then
		return direct
	end
	local back = routes[to .. ">" .. from]
	if not back then
		return nil
	end
	local reversed: { Vector3 } = {}
	for index = #back, 1, -1 do
		table.insert(reversed, back[index])
	end
	return reversed
end

local function lengthFor(from: string, to: string): number
	return lengths[from .. ">" .. to] or lengths[to .. ">" .. from] or 0
end

-- Segundos de viaje (con la canoa a ~85 % de su velocidad por las curvas).
local function tripSeconds(from: string, to: string): number
	local speed = Ferry.Spec.MaxSpeed * 0.85
	return math.max(Ferry.MinSeconds, lengthFor(from, to) / speed + 4)
end

---------------------------------------------------------------- dónde espera

local berthCache: { [string]: CFrame } = {}

local function findBerthFor(dock: Dock): CFrame?
	local fixed = Ferry.Berths[dock.name]
	if fixed then
		local look = flat(fixed.Look)
		local surface = BoatDrive.WaterY(fixed.Position.X, fixed.Position.Z, Canoes.WaterY)
		if surface then
			local at = Vector3.new(fixed.Position.X, surface, fixed.Position.Z)
			return CFrame.lookAt(at, at + look)
		end
		warn(`[CanoaComercio] El lugar fijo del muelle {dock.name} no tiene agua; busco otro`)
	end
	for _, marker in Tagged.Get(Ferry.BerthTag) do
		if marker:IsA("BasePart") and marker:GetAttribute("Muelle") == dock.name then
			local look = flat(marker.CFrame.LookVector)
			local surface = BoatDrive.WaterY(marker.Position.X, marker.Position.Z, Canoes.WaterY) or Canoes.WaterY
			local at = Vector3.new(marker.Position.X, surface, marker.Position.Z)
			return CFrame.lookAt(at, at + look)
		end
	end
	local water = -flat(dock.spot.CFrame.LookVector)
	return CanoeModels.FindBerth(dock.spot.Position, Ferry.Spec, 3, water)
end

-- Se calcula una vez por muelle (después, las otras canoas ya cuentan como ocupado).
local function berthFor(dock: Dock): CFrame?
	local cached = berthCache[dock.name]
	if cached then
		return cached
	end
	local found = findBerthFor(dock)
	if found then
		berthCache[dock.name] = found
	end
	return found
end

-- Para el aviso cuando no hay lugar: dónde está el muelle y si hay agua a 8, 16 y 32 studs.
local function describeDock(dock: Dock): string
	local position = dock.spot.Position
	local parts: { string } = {}
	for _, direction in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local row: { string } = {}
		for _, distance in { 8, 16, 32 } do
			local at = position + direction * distance
			table.insert(row, if BoatDrive.WaterY(at.X, at.Z, Canoes.WaterY) then "agua" else "no")
		end
		table.insert(parts, `({direction.X}, {direction.Z}): {table.concat(row, "/")}`)
	end
	return `[CanoaComercio] Muelle {dock.name} en {position}, mira {dock.spot.CFrame.LookVector}; agua a 8/16/32 studs: {table.concat(
		parts,
		"; "
	)}`
end

---------------------------------------------------------------- barquero a bordo

local function givePole(npc: Model)
	local hand = npc:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local pole = Instance.new("Part")
	pole.Name = "Pertiga"
	pole.Shape = Enum.PartType.Cylinder
	pole.Size = Vector3.new(16, 0.35, 0.35)
	pole.Color = Color3.fromRGB(112, 80, 48)
	pole.Material = Enum.Material.Wood
	pole.CanCollide = false
	pole.CanQuery = false
	pole.CanTouch = false
	pole.Massless = true
	pole.CFrame = hand.CFrame * CFrame.new(0, -2, 0) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = pole
	weld.Parent = pole
	pole.Parent = npc
end

-- El barquero de pie en la popa, soldado a la canoa.
local function spawnPilot(built: CanoeModels.Built): Model?
	local marker = Instance.new("Part")
	marker.Name = "PilotoMarca"
	marker.Size = Vector3.new(1, 0.2, 1)
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanQuery = false
	marker.Anchored = true
	marker.CFrame = built.root.CFrame * CFrame.new(Ferry.PilotPos + Vector3.new(0, 0.1, 0))
	marker.Parent = Workspace
	local npc = DressedNpc.Spawn(marker, "Barquero_Canoa", "Cargador", built.model, Strings.Get("BARQ_TITLE"))
	marker:Destroy()
	if not npc then
		return nil
	end
	local root = npc:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = built.root
		weld.Part1 = root
		weld.Parent = root
	end
	givePole(npc)
	return npc
end

---------------------------------------------------------------- navegar

local function freeSeats(current: State): { Seat }
	local list: { Seat } = {}
	for _, seat in current.built.seats do
		if not seat.Occupant then
			table.insert(list, seat)
		end
	end
	return list
end

local function snapToBerth(current: State, name: string)
	local dock = docks[name]
	local berth = dock and berthFor(dock)
	local built = current.built
	if berth then
		built.model:PivotTo(berth)
	end
	built.hull.AssemblyLinearVelocity = Vector3.zero
	built.hull.AssemblyAngularVelocity = Vector3.zero
end

local function unload(current: State, name: string)
	local dock = docks[name]
	for _, player in current.passengers do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.SeatPart and humanoid.SeatPart:IsDescendantOf(current.built.model) then
			humanoid.Sit = false
			task.delay(0.4, function()
				local char = player.Character
				if char and dock then
					char:PivotTo(dock.arrival)
				end
				notify(player, "BARQ_ARRIVED", { dock = Strings.Get("BARQ_DOCK_" .. string.upper(name)) })
			end)
		end
	end
	current.passengers = {}
end

-- Lleva la canoa por la ruta de `from` a `to`. Cede el turno hasta llegar.
-- Para el aviso de "atorada": qué piezas tocan el casco (el agua no cuenta) y
-- un mapa del terreno alrededor (w agua, # tierra, . aire, * donde está la canoa).
local function describeBlockers(current: State): string
	local hull = current.built.hull
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { current.built.model }
	for _, player in current.passengers do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local names: { string } = {}
	for _, part in Workspace:GetPartBoundsInBox(hull.CFrame, hull.Size + Vector3.new(3, 6, 3), params) do
		if part.CanCollide and #names < 6 then
			table.insert(names, part:GetFullName())
		end
	end
	return if #names > 0 then "toca: " .. table.concat(names, ", ") else "no toca piezas"
end

local function describeTerrain(position: Vector3): string
	local cell = 4
	local low = Vector3.new(position.X - 24, Canoes.WaterY - 8, position.Z - 24)
	local region = Region3.new(low, low + Vector3.new(48, 16, 48)):ExpandToGrid(cell)
	local ok, materials, occupancies = pcall(Workspace.Terrain.ReadVoxels, Workspace.Terrain, region, cell)
	if not ok then
		return "(sin mapa de terreno)"
	end
	local size = materials.Size
	local corner = region.CFrame.Position - region.Size / 2
	local lines: { string } = {}
	for y = size.Y, 1, -1 do
		table.insert(lines, `capa y {corner.Y + (y - 1) * cell} a {corner.Y + y * cell}:`)
		for z = 1, size.Z do
			local row = {}
			for x = 1, size.X do
				local material = materials[x][y][z]
				local char = "#"
				if material == Enum.Material.Air then
					char = "."
				elseif material == Enum.Material.Water then
					char = if occupancies[x][y][z] >= 0.5 then "w" else "~"
				end
				local cx = corner.X + (x - 0.5) * cell
				local cz = corner.Z + (z - 0.5) * cell
				if math.abs(cx - position.X) <= cell / 2 and math.abs(cz - position.Z) <= cell / 2 then
					char = "*"
				end
				table.insert(row, char)
			end
			table.insert(lines, "  " .. table.concat(row))
		end
	end
	return table.concat(lines, "\n")
end

local function sail(current: State, from: string, to: string)
	local route = routeFor(from, to)
	if not route then
		return
	end
	current.at = nil
	current.headingTo = to
	current.boarding = false
	current.etaAt = os.clock() + tripSeconds(from, to)
	local boat = current.built.boat
	local root = current.built.root
	if current.pilot then
		ActionAnim.Play(current.pilot, "Pertiga")
	end

	local index = 2
	local startedAt = os.clock()
	local limit = tripSeconds(from, to) * 2.5 + 30
	local bestDistance = math.huge
	local progressAt = startedAt
	local samples: { string } = {}
	local sampleAt = 0
	while true do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		local position = root.Position
		local target = route[index]
		local delta = Vector3.new(target.X - position.X, 0, target.Z - position.Z)
		local distance = delta.Magnitude
		local last = index == #route
		if distance < (if last then 6 else Ferry.Route.Reach) then
			if last then
				break
			end
			index += 1
			bestDistance = math.huge
			progressAt = now
		else
			local look = flat(root.CFrame.LookVector)
			local direction = delta.Unit
			local err = math.atan2(look.X * direction.Z - look.Z * direction.X, look:Dot(direction))
			local steer = math.clamp(err * 1.6, -1, 1)
			local throttle = 1 - math.clamp(math.abs(err) / 1.2, 0, 0.75)
			if last then
				throttle = math.min(throttle, math.clamp(distance / 30, 0.15, 1))
			end
			BoatDrive.Step(boat, dt, throttle, steer, false)
			if now - sampleAt >= 0.5 then
				sampleAt = now
				table.insert(
					samples,
					string.format(
						"t%.1f p(%.0f,%.0f) v%.1f err%.2f thr%.2f d%.0f i%d",
						now - startedAt,
						position.X,
						position.Z,
						current.built.hull.AssemblyLinearVelocity.Magnitude,
						err,
						throttle,
						distance,
						index
					)
				)
				if #samples > 14 then
					table.remove(samples, 1)
				end
			end
			-- Si lleva rato sin acercarse al punto (atorada), se acaba el viaje.
			if distance < bestDistance - 1 then
				bestDistance = distance
				progressAt = now
			end
			if now - progressAt > 14 or now - startedAt > limit then
				local hullY = current.built.hull.Position.Y
				warn(
					`[CanoaComercio] La canoa se atoró cerca de {position} (punto {index} de {#route}, rumbo {target}, casco Y {hullY}); {describeBlockers(
						current
					)}; llega por la buena\nÚltimas muestras:\n{table.concat(samples, "\n")}\n{describeTerrain(
						position
					)}`
				)
				break
			end
		end
	end
	BoatDrive.Idle(boat)
	snapToBerth(current, to)
	if current.pilot then
		ActionAnim.Stop(current.pilot)
	end
	current.at = to
	current.headingTo = nil
	current.idleSince = os.clock()
	if #current.passengers > 0 then
		task.wait(Ferry.UnloadSeconds)
		unload(current, to)
	end
end

local function depart(current: State)
	local from = current.at
	if not from then
		return
	end
	-- Solo los que siguen sentados en la canoa.
	local seated: { Player } = {}
	for _, player in current.passengers do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.SeatPart and humanoid.SeatPart:IsDescendantOf(current.built.model) then
			table.insert(seated, player)
		end
	end
	current.passengers = seated
	local to = otherDock(from)
	for _, player in seated do
		notify(player, "BARQ_FERRY_SAILING", { dock = Strings.Get("BARQ_DOCK_" .. string.upper(to)) })
	end
	task.spawn(sail, current, from, to)
end

---------------------------------------------------------------- preparar la ruta

local function prepare()
	if routeState ~= "waiting" then
		return
	end
	local first, second = docks[Mining.Barquero.Docks[1]], docks[Mining.Barquero.Docks[2]]
	if not (first and second) then
		return
	end
	routeState = "working"
	task.wait(3) -- que el terreno y los muelles ya estén
	local berthA = berthFor(first)
	local berthB = berthFor(second)
	-- Que las canoas personales no se estacionen donde llega la de comercio.
	for _, berth in { berthA, berthB } do
		if berth then
			CanoeModels.Reserve(berth, Ferry.Spec)
		end
	end
	if not (berthA and berthB) then
		for _, dock in { first, second } do
			if not berthFor(dock) then
				warn(describeDock(dock))
			end
		end
		warn("[CanoaComercio] No encuentro agua libre junto a los muelles; el barquero usa la pantalla negra")
		routeState = "failed"
		return
	end
	-- Las piezas sólidas a ras del agua (pilotes de puentes, muelles) también estorban.
	local margin = Ferry.Route.Margin
	local excluded: { Instance } = {}
	for _, name in { "Canoa_Comercio_Barquero", "Canoas_Personales" } do
		local item = Workspace:FindFirstChild(name)
		if item then
			table.insert(excluded, item)
		end
	end
	local scanStarted = os.clock()
	local blocked = WaterObstacles.Scan(
		Vector3.new(
			math.max(math.min(berthA.Position.X, berthB.Position.X) - margin, -5400),
			0,
			math.max(math.min(berthA.Position.Z, berthB.Position.Z) - margin, -5400)
		),
		Vector3.new(
			math.min(math.max(berthA.Position.X, berthB.Position.X) + margin, 5400),
			0,
			math.min(math.max(berthA.Position.Z, berthB.Position.Z) + margin, 5400)
		),
		Canoes.WaterY,
		excluded
	)
	print(
		`[CanoaComercio] {#blocked} celdas con piezas sólidas a ras del agua ({math.floor(
			(os.clock() - scanStarted) * 10
		) / 10} s)`
	)
	local function findRoute(withPieces: boolean): ({ Vector3 }?, number?)
		return WaterRoute.Find(berthA.Position, berthB.Position, {
			waterY = Canoes.WaterY,
			margin = margin,
			clearances = Ferry.Route.Clearances,
			every = Ferry.Route.WaypointEvery,
			blocked = if withPieces then blocked else nil,
		})
	end
	local function bestRoute(): ({ Vector3 }?, number?)
		local withPoints, withLength = findRoute(true)
		if withPoints and withLength then
			return withPoints, withLength
		end
		warn("[CanoaComercio] Con las piezas sólidas no hay ruta; pruebo solo con el terreno")
		return findRoute(false)
	end
	local points, length = bestRoute()
	if not points or not length then
		warn("[CanoaComercio] No hay ruta por el agua entre los muelles; el barquero usa la pantalla negra")
		routeState = "failed"
		return
	end
	routes[first.name .. ">" .. second.name] = points
	lengths[first.name .. ">" .. second.name] = length
	print(`[CanoaComercio] Ruta lista: {#points} puntos, {math.floor(length)} studs`)

	local folder = Instance.new("Folder")
	folder.Name = "Canoa_Comercio_Barquero"
	folder.Parent = Workspace
	local built = CanoeModels.Build("Comercio", berthA, folder)
	pcall(function()
		built.hull:SetNetworkOwner(nil)
	end)
	BoatDrive.Idle(built.boat)
	state = {
		built = built,
		at = first.name,
		headingTo = nil,
		etaAt = 0,
		boarding = false,
		departAt = 0,
		passengers = {},
		pilot = nil,
		idleSince = os.clock(),
	}
	routeState = "ready"
	local current = state :: State
	task.spawn(function()
		current.pilot = spawnPilot(built)
	end)
end

---------------------------------------------------------------- API

-- BarqueroService registra cada muelle: nombre, la pieza del barquero y el
-- punto donde bajan los pasajeros.
function CanoaComercioService.AddDock(name: string, spot: BasePart, arrival: CFrame)
	docks[name] = { name = name, spot = spot, arrival = arrival }
	if Ferry.Enabled and docks[Mining.Barquero.Docks[1]] and docks[Mining.Barquero.Docks[2]] then
		task.spawn(prepare)
	end
end

-- "off": sin canoa (v1, pantalla negra) | "ready": aquí y con lugar |
-- "full": aquí pero llena | "away": navegando (segundos que faltan) |
-- "far": en el otro muelle (hay que llamarla)
function CanoaComercioService.Status(dockName: string): (string, number?)
	local current = state
	if not current or routeState ~= "ready" then
		return "off", nil
	end
	if not current.at then
		return "away", math.max(1, math.ceil(current.etaAt - os.clock()))
	end
	if current.at ~= dockName then
		return "far", nil
	end
	if #freeSeats(current) == 0 then
		return "full", nil
	end
	return "ready", nil
end

-- Manda la canoa vacía a este muelle. Devuelve los segundos que tarda.
function CanoaComercioService.Call(dockName: string): number
	local current = state
	if not current or not current.at or current.at == dockName then
		return 0
	end
	local seconds = math.ceil(tripSeconds(current.at, dockName))
	task.spawn(sail, current, current.at, dockName)
	return seconds
end

-- Sienta al pasajero (ya pagó). false si no se pudo (que use la v1).
function CanoaComercioService.Board(player: Player, dockName: string): boolean
	local current = state
	if not current or current.at ~= dockName then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return false
	end
	local seats = freeSeats(current)
	if #seats == 0 then
		return false
	end
	CanoeModels.Sit(seats[1], humanoid)
	current.idleSince = os.clock()
	table.insert(current.passengers, player)
	if #seats == 1 then
		current.departAt = os.clock() + 2
	elseif not current.boarding then
		current.departAt = os.clock() + Ferry.BoardWait
	end
	current.boarding = true
	notify(player, "BARQ_FERRY_BOARDED", { seconds = math.max(1, math.ceil(current.departAt - os.clock())) })
	return true
end

function CanoaComercioService.Start()
	if RunService:IsStudio() then
		-- Prueba: /muelle mercado | cantera te lleva junto al barquero.
		local function hook(player: Player)
			player.Chatted:Connect(function(message: string)
				local name = string.match(string.lower(message), "^/muelle%s+(%a+)")
				local dock = if name == "mercado" then docks.Mercado elseif name == "cantera" then docks.Cantera else nil
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if dock and root and root:IsA("BasePart") then
					root.CFrame = dock.arrival + Vector3.new(0, 3, 0)
					print(`[CanoaComercio] Te llevé al muelle {name} ({dock.spot.Position})`)
				end
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			local current = state
			if current and current.at then
				local now = os.clock()
				if current.boarding and now >= current.departAt then
					current.boarding = false
					depart(current)
				elseif
					not current.boarding
					and current.at ~= Mining.Barquero.Docks[1]
					and now - current.idleSince > BACK_HOME_SECONDS
					and #current.passengers == 0
				then
					task.spawn(sail, current, current.at, Mining.Barquero.Docks[1])
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local current = state
		if current then
			local index = table.find(current.passengers, player)
			if index then
				table.remove(current.passengers, index)
			end
		end
	end)
end

return CanoaComercioService
