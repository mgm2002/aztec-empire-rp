--!strict
-- SequitoService: sirvientes y guardias NPC que siguen a su dueño y trabajan
-- para él (Max, 14-dic; límites y costos en Config.Sequito).
--
-- Quién: Emperador 3 sirvientes y 4 guardias gratis; Nobles 2 y 1 a 25 cacao
-- por minuto cada uno; Sumos Sacerdotes 1 sirviente a 30; General 1 y 2 a 15 y
-- Élite 2 sirvientes a 10 (cuando salgan esos roles).
--
-- Cómo funciona:
--   * Cada sirviente o guardia es un personaje R15 del servidor (Workspace >
--     Sequito) vestido por OutfitService ("Sirviente" o "Guardia") que camina
--     con Humanoid:MoveTo. No choca con jugadores ni con otros del séquito
--     (grupos de colisión "Sequito" y "Jugadores"), no se puede sentar ni morir.
--   * Siguen al dueño en formación (Config.Sequito.Formation), con espacio:
--     sirvientes detrás, guardias a los lados. La formación gira hacia donde
--     camina el dueño (no hacia donde mira) y cada uno se queda quieto hasta
--     que su lugar se aleja unos studs (Move.FollowSlack). Si se atoran brincan,
--     luego buscan camino (PathfindingService) y al final aparecen donde debían
--     llegar. Si el dueño queda muy lejos (reapareció, entró al palacio)
--     aparecen junto a él.
--   * Agua y canales (Max, 15-dic): si su lugar cae en agua o en un hoyo se
--     forman detrás del dueño, sobre el piso por donde él caminó (cruzan
--     puentes en fila); no caminan derecho hacia un canal (buscan camino por
--     tierra) y si aun así caen al agua, a los 1.5 s salen a la orilla.
--   * Encargos de los sirvientes (cruzan la ciudad por la red de caminos de los
--     NPC de ambiente, NpcService.RoutePoints):
--       comida    va al Granero, compra con el cacao del dueño
--                 (GraneroService.ServantBuy) y se la entrega al volver; lo que
--                 no quepa en la barra se le devuelve en cacao.
--       cosechar  recorre los sembríos listos del dueño, el costal va a su barra
--                 y vuelve a sembrar si el dueño trae semillas
--                 (AgricultureService.HarvestFor).
--       puesto    va al puesto de comida del dueño (si no tiene, le avisa y no
--                 sale), lleva los platillos que el dueño trae y que ese puesto
--                 vende y se queda a atenderlo: cada tanto le vende 1 a la
--                 ciudad (CocinaService).
--       esperar   se queda donde está el dueño.
--     Guardias: escoltar (seguir) o vigilar aquí (quedarse donde está el dueño).
--   * Cobro: el primer minuto al contratar y luego cada minuto del cacao del
--     dueño. Si no le alcanza, ese miembro se va con aviso. Al cambiar de rol
--     se va todo el séquito. No se guarda.
--
-- El cliente (SequitoController) pide con RequestAction("Sequito", datos):
--   { op = "contratar", tipo = "Sirviente" | "Guardia" }
--   { op = "despedir", id = n } / { op = "despedirTodos" }
--   { op = "orden", id = n, orden = "seguir" | "esperar" | "comida" | "cosechar"
--     | "puesto" | "escoltar" | "vigilar", item = Id de comida (solo "comida") }
-- El estado se publica en el atributo "Sequito" del Player (JSON):
--   { { i = id, k = "S" | "G", n = nombre, t = tarea }, ... }
--
-- En Studio: /sequito imprime el séquito de todos.

local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Sequito = require(Shared.Config.Sequito)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local AgricultureService = require(script.Parent.AgricultureService)
local CocinaService = require(script.Parent.CocinaService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GraneroService = require(script.Parent.GraneroService)
local InventoryService = require(script.Parent.InventoryService)
local NpcService = require(script.Parent.NpcService)
local OutfitService = require(script.Parent.OutfitService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local Move = Sequito.Move
local Tasks = Sequito.Tasks
local Agriculture = Config.Agriculture

local SequitoService = {
	Priority = 120,
}

local GROUP_NPC = "Sequito"
local GROUP_PLAYERS = "Jugadores"
local ATTRIBUTE = "Sequito"
local WALK_ANIM = "rbxassetid://507777826"
local IDLE_ANIM = "rbxassetid://507766666"
local WALK_ANIM_SPEED = 13 -- a esta velocidad la animación de caminar va a 1x

type Member = {
	id: number,
	owner: Player,
	kind: string, -- "Servant" | "Guard"
	name: string,
	slot: number,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	task: string, -- follow, wait, fetch, carry, harvest, stall, escort, guard, return
	token: number, -- cambia con cada orden: el encargo anterior se detiene
	busy: boolean, -- en un encargo (lo mueve su hilo, no el seguimiento)
	nextCharge: number,
	lastOrder: number,
	hold: Vector3?, -- esperar / vigilar: dónde quedarse
	holdYaw: number?,
	lastPos: Vector3,
	lastMoveAt: number,
	moving: boolean,
	path: { Vector3 }?,
	pathIndex: number,
	pathPending: boolean,
	carry: { id: string, n: number, unit: number }?, -- comida que trae
	stall: boolean, -- atiende el puesto del dueño
	settled: boolean, -- ya llegó a su lugar: no se mueve hasta que se aleje
	wetSince: number?, -- desde cuándo está en el agua
	lineCheckAt: number, -- próxima revisión del camino recto (agua, canales)
}

-- Por dónde ha caminado cada dueño (solo piso seco) y hacia dónde va.
type Trail = { points: { Vector3 }, heading: number?, floorY: number? }

local members: { [Player]: { Member } } = {}
local hiring: { [Player]: boolean } = {}
local lastHire: { [Player]: number } = {}
local lowWarned: { [Player]: number } = {}
local trails: { [Player]: Trail } = {}
local nextId = 0
local folder: Folder

---------------------------------------------------------------- utilidades

local function notify(player: Player, key: string, args: { [string]: any }?)
	if player.Parent then
		Net.Fire(player, "Notify", key, args)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function yawOf(cframe: CFrame): number
	local look = cframe.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function angleDiff(a: number, b: number): number
	local d = (a - b) % (2 * math.pi)
	if d > math.pi then
		d -= 2 * math.pi
	end
	return d
end

local function roleIdOf(player: Player): string?
	local role = RoleSpawnService.RoleOf(player)
	return if role then role.Id else nil
end

local function limitsOf(player: Player): Sequito.RoleLimits?
	return Sequito.LimitsFor(roleIdOf(player))
end

local function ownerRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function listOf(player: Player): { Member }
	local list = members[player]
	if not list then
		list = {}
		members[player] = list
	end
	return list
end

local function countOf(player: Player, kind: string): number
	local n = 0
	for _, m in members[player] or {} do
		if m.kind == kind then
			n += 1
		end
	end
	return n
end

local function freeSlot(player: Player, kind: string): number
	local used: { [number]: boolean } = {}
	for _, m in members[player] or {} do
		if m.kind == kind then
			used[m.slot] = true
		end
	end
	local slot = 1
	while used[slot] do
		slot += 1
	end
	return slot
end

-- Publica el séquito en el atributo del dueño (lo lee SequitoController).
local function publish(player: Player)
	if not player.Parent then
		return
	end
	local out: { { i: number, k: string, n: string, t: string } } = {}
	for _, m in members[player] or {} do
		table.insert(out, { i = m.id, k = if m.kind == "Guard" then "G" else "S", n = m.name, t = m.task })
	end
	table.sort(out, function(a: any, b: any): boolean
		return a.i < b.i
	end)
	player:SetAttribute(ATTRIBUTE, HttpService:JSONEncode(out))
end

local function setTask(m: Member, taskName: string)
	if m.task ~= taskName then
		m.task = taskName
		m.model:SetAttribute("Tarea", taskName)
		publish(m.owner)
	end
end

local function itemName(id: string): string
	local item = Agriculture.ItemsById[id]
	return if item then string.lower(Strings.Get(item.Name)) else id
end

---------------------------------------------------------------- piso y caminos

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local filterAt = -math.huge
local function refreshFilter()
	local now = os.clock()
	if now - filterAt < 0.2 then
		return
	end
	filterAt = now
	local list: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local function groundAt(pos: Vector3): Vector3?
	local hit = Workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), rayParams)
	return if hit then hit.Position else nil
end

-- Piso seco a la altura del piso `refY`: nil si ahí hay agua (canal, lago), un
-- hoyo o algo mucho más alto (muro, techo).
local function dryFloor(pos: Vector3, refY: number): Vector3?
	local origin = Vector3.new(pos.X, refY + Move.MaxClimb, pos.Z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -(Move.MaxClimb + Move.MaxDrop), 0), rayParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

-- La orilla seca más conveniente a la redonda de `from` (hasta
-- Move.ShoreSearch studs): la más cercana a `toward`.
local SHORE_RINGS = { 4, 8, 12, 16, 20, 24, 30, 36 }
local function shoreNear(from: Vector3, toward: Vector3): Vector3?
	refreshFilter()
	local best: Vector3? = nil
	local bestScore = math.huge
	for _, radius in SHORE_RINGS do
		if radius > Move.ShoreSearch then
			break
		end
		for i = 0, 11 do
			local angle = i * math.pi / 6
			local probe = from + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local hit = Workspace:Raycast(probe + Vector3.new(0, 10, 0), Vector3.new(0, -30, 0), rayParams)
			if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y < from.Y + 7 then
				local score = flatDistance(hit.Position, toward) + radius
				if score < bestScore then
					best, bestScore = hit.Position, score
				end
			end
		end
	end
	return best
end

-- ¿Está en el agua? Nadando, o con agua del terreno a la altura de la
-- cintura (como LifeService).
local function inWater(m: Member): boolean
	if m.humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return true
	end
	local position = m.root.Position - Vector3.new(0, 2, 0)
	local region = Region3.new(position - Vector3.new(0.1, 0.1, 0.1), position + Vector3.new(0.1, 0.1, 0.1)):ExpandToGrid(4)
	local materials, occupancies = Workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] >= 0.5 then
					return true
				end
			end
		end
	end
	return false
end

local function floorY(m: Member): number
	return m.root.Position.Y - (m.humanoid.HipHeight + m.root.Size.Y / 2)
end

-- Pone al NPC de pie en `pos` (sobre el piso que haya ahí; si ahí hay agua,
-- en la orilla más cercana).
local function placeAt(m: Member, pos: Vector3, yaw: number?)
	refreshFilter()
	local hit = Workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), rayParams)
	local floor: Vector3 = if hit then hit.Position else pos
	if hit and hit.Material == Enum.Material.Water then
		floor = shoreNear(pos, pos) or floor
	end
	local height = m.humanoid.HipHeight + m.root.Size.Y / 2
	local turn = yaw or yawOf(m.root.CFrame)
	m.model:PivotTo(CFrame.new(floor + Vector3.new(0, height + 0.2, 0)) * CFrame.Angles(0, turn, 0))
	m.root.AssemblyLinearVelocity = Vector3.zero
	m.lastPos = m.root.Position
	m.lastMoveAt = os.clock()
	m.wetSince = nil
	m.settled = false
end

local agentParams = {
	AgentRadius = 2,
	AgentHeight = 5.5,
	AgentCanJump = true,
	AgentCanClimb = false,
	WaypointSpacing = 6,
	Costs = { Water = math.huge }, -- nunca por el agua (canales, lago)
}

local function pathPoints(from: Vector3, to: Vector3): { Vector3 }?
	local path = PathfindingService:CreatePath(agentParams)
	local ok = pcall(function()
		path:ComputeAsync(from, to)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local points = {}
	for _, waypoint in path:GetWaypoints() do
		table.insert(points, waypoint.Position)
	end
	return if #points > 0 then points else nil
end

-- Camino de un encargo: corto con PathfindingService; largo por la red de los
-- NPC de ambiente; si nada sirve, en línea recta (y si se atora, aparece allá).
local function routeTo(from: Vector3, to: Vector3): { Vector3 }
	local span = flatDistance(from, to)
	if span > Move.NetworkFrom then
		local routePoints = (NpcService :: any).RoutePoints
		if type(routePoints) == "function" then
			local ok, points = pcall(routePoints, from, to, Move.RouteGap)
			if ok and type(points) == "table" and #points > 0 then
				return points
			end
		end
	end
	if span <= Move.PathMaxStuds then
		local points = pathPoints(from, to)
		if points then
			return points
		end
	end
	return { to }
end

local function alive(m: Member, token: number): boolean
	return m.token == token and m.model.Parent ~= nil and m.owner.Parent ~= nil
end

local function pathLength(from: Vector3, points: { Vector3 }): number
	local total, last = 0, from
	for _, p in points do
		total += (p - last).Magnitude
		last = p
	end
	return total
end

-- Camina por los puntos. Si se atora aparece en el punto; si pasa el tiempo
-- del encargo aparece al final. false si le dieron otra orden.
local function walkPoints(m: Member, points: { Vector3 }, token: number, maxSeconds: number?): boolean
	m.humanoid.WalkSpeed = Move.TripSpeed
	local deadline = os.clock()
		+ (maxSeconds or (pathLength(m.root.Position, points) / Move.TripSpeed * Move.TripSlack + Move.TripExtraSeconds))
	for _, p in points do
		if flatDistance(p, m.root.Position) >= Move.PointReach then
			m.humanoid:MoveTo(p)
			local lastPos, lastMove, issued = m.root.Position, os.clock(), os.clock()
			local wetSince: number? = nil
			local rescues = 0
			while true do
				task.wait(0.2)
				if not alive(m, token) then
					return false
				end
				local now = os.clock()
				local pos = m.root.Position
				if flatDistance(p, pos) < Move.PointReach then
					break
				end
				if now > deadline then
					placeAt(m, points[#points], nil)
					return true
				end
				if (pos - lastPos).Magnitude > 0.75 then
					lastPos, lastMove = pos, now
				end
				-- Se cayó al agua: sale a la orilla que le queda de camino (la
				-- segunda vez, aparece en el punto).
				if inWater(m) then
					wetSince = wetSince or now
					if now - (wetSince :: number) > Move.WaterSeconds then
						wetSince = nil
						rescues += 1
						local shore = if rescues < 2 then shoreNear(pos, p) else nil
						placeAt(m, shore or p, nil)
						if not shore then
							break
						end
						m.humanoid:MoveTo(p)
						lastPos, lastMove, issued = m.root.Position, os.clock(), os.clock()
						continue
					end
				else
					wetSince = nil
				end
				local stuck = now - lastMove
				if stuck > Move.StuckTeleportSeconds then
					placeAt(m, p, nil)
					break
				elseif stuck > Move.StuckJumpSeconds then
					m.humanoid.Jump = true
				end
				if now - issued > 3 then -- MoveTo se rinde a los 8 s
					m.humanoid:MoveTo(p)
					issued = now
				end
			end
		end
	end
	m.humanoid:MoveTo(m.root.Position)
	return alive(m, token)
end

local function walkTo(m: Member, target: Vector3, token: number): boolean
	return walkPoints(m, routeTo(m.root.Position, target), token, nil)
end

local function face(m: Member, yaw: number?)
	if yaw and math.abs(angleDiff(yawOf(m.root.CFrame), yaw)) > math.rad(25) then
		m.root.CFrame = CFrame.new(m.root.Position) * CFrame.Angles(0, yaw, 0)
	end
end

---------------------------------------------------------------- formación

local function slotOffset(m: Member): Vector3
	local list = if m.kind == "Guard" then Sequito.Formation.Guards else Sequito.Formation.Servants
	return list[((m.slot - 1) % #list) + 1] * Sequito.Formation.Scale
end

local TRAIL_STEP = 2 -- studs entre puntos del rastro
local TRAIL_MAX = 45 -- puntos guardados (~90 studs)

local function trailOf(player: Player): Trail
	local trail = trails[player]
	if trail then
		return trail
	end
	local created: Trail = { points = {}, heading = nil, floorY = nil }
	trails[player] = created
	return created
end

-- Cada 0.25 s por dueño con séquito: hacia dónde camina (girar en su lugar no
-- mueve la formación) y el piso seco por donde pasa.
local function updateTrail(player: Player, dt: number)
	local root = ownerRoot(player)
	if not root then
		return
	end
	local trail = trailOf(player)
	local velocity = flat(root.AssemblyLinearVelocity)
	if velocity.Magnitude > Move.HeadingSpeed then
		local want = math.atan2(-velocity.X, -velocity.Z)
		local current = trail.heading
		if current == nil then
			trail.heading = want
		else
			local step = Move.TurnRate * dt
			trail.heading = current + math.clamp(angleDiff(want, current), -step, step)
		end
	elseif trail.heading == nil then
		trail.heading = yawOf(root.CFrame)
	end
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -8, 0), rayParams)
	if hit and hit.Material ~= Enum.Material.Water then
		trail.floorY = hit.Position.Y
		local points = trail.points
		local last = points[#points]
		if last and (hit.Position - last).Magnitude > 25 then
			table.clear(points) -- reapareció o lo teletransportaron
			last = nil
		end
		if not last or (hit.Position - last).Magnitude >= TRAIL_STEP then
			table.insert(points, hit.Position)
			if #points > TRAIL_MAX then
				table.remove(points, 1)
			end
		end
	end
end

-- A dónde va un miembro que sigue a su dueño: su lugar en la formación si ahí
-- hay piso seco; si cae en agua, un canal o un hoyo, detrás del dueño sobre su
-- rastro (a la distancia de su lugar). También la dirección de la formación.
local function followTarget(m: Member, root: BasePart): (Vector3, number)
	refreshFilter()
	local trail = trailOf(m.owner)
	local yaw = trail.heading or yawOf(root.CFrame)
	local refY = trail.floorY or (root.Position.Y - 3)
	local offset = slotOffset(m)
	local spot = (CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)) * offset
	local floor = dryFloor(spot, refY)
	if floor then
		return floor, yaw
	end
	-- En fila: cada uno a otra distancia para no encimarse.
	local want = offset.Magnitude + m.slot * 1.5 + (if m.kind == "Guard" then 0 else 8)
	local points = trail.points
	local walked = 0
	local last = root.Position
	for i = #points, 1, -1 do
		local p = points[i]
		walked += flatDistance(p, last)
		last = p
		if walked >= want then
			return p, yaw
		end
	end
	if #points > 0 then
		return points[1], yaw
	end
	return root.Position, yaw
end

-- ¿El camino recto de `from` a `to` pasa por agua o por un hoyo? Revisa los
-- primeros Move.LineAhead studs cada 3 (bajar escaleras sí se vale). Devuelve
-- a qué distancia está el primer punto malo.
local function waterAhead(from: Vector3, to: Vector3, startY: number): number?
	local delta = flat(to - from)
	local span = math.min(delta.Magnitude, Move.LineAhead)
	if span < 3 then
		return nil
	end
	local dir = delta.Unit
	local y = startY
	local d = 3
	while d <= span do
		local floor = dryFloor(from + dir * d, y)
		if not floor then
			return d
		end
		y = floor.Y
		d += 3
	end
	return nil
end

-- Pide un camino por tierra (en otro hilo). Si no hay, aparece en su lugar.
local function requestPath(m: Member, from: Vector3, target: Vector3, yaw: number?, placeIfNone: boolean)
	if m.pathPending then
		return
	end
	m.pathPending = true
	local token = m.token
	task.spawn(function()
		local points = pathPoints(from, target)
		m.pathPending = false
		if m.token ~= token or m.busy or m.model.Parent == nil then
			return
		end
		if points then
			m.path = points
			m.pathIndex = 1
		elseif placeIfNone then
			placeAt(m, target, yaw)
		end
	end)
end

-- Un paso del seguimiento (cada 0.25 s): camina a su lugar, corre si se quedó
-- atrás, rodea el agua, brinca, busca camino o aparece si se atoró o se cayó
-- a un canal.
local function steer(m: Member, target: Vector3, yaw: number?, now: number)
	local pos = m.root.Position
	if (target - pos).Magnitude > Move.TeleportFrom then
		placeAt(m, target, yaw)
		m.path = nil
		return
	end
	-- En el agua: a los pocos segundos sale a su lugar (que siempre es seco).
	if inWater(m) then
		m.wetSince = m.wetSince or now
		if now - (m.wetSince :: number) > Move.WaterSeconds then
			placeAt(m, target, yaw)
			m.path = nil
			return
		end
	else
		m.wetSince = nil
	end
	if (pos - m.lastPos).Magnitude > 0.75 then
		m.lastPos = pos
		m.lastMoveAt = now
	end
	local d = flatDistance(target, pos)
	if d <= Move.CloseEnough then
		m.settled = true
	end
	-- Ya en su lugar: no se mueve hasta que el lugar se aleje (sin zigzag).
	if m.settled and d <= Move.FollowSlack then
		if m.moving then
			m.humanoid:MoveTo(pos)
			m.moving = false
		end
		m.path = nil
		m.lastMoveAt = now
		face(m, yaw)
		return
	end
	m.settled = false
	m.humanoid.WalkSpeed = if d > Move.RunFrom then Move.RunSpeed else Move.WalkSpeed
	-- Derecho hacia un canal no: pide camino por tierra y, si el agua está
	-- cerca, espera ahí a que llegue.
	if not m.path and now >= m.lineCheckAt then
		m.lineCheckAt = now + Move.LineCheckEvery
		local bad = waterAhead(pos, target, floorY(m))
		if bad then
			requestPath(m, pos, target, yaw, true)
			if bad <= 6 then
				if m.moving then
					m.humanoid:MoveTo(pos)
					m.moving = false
				end
				m.lastMoveAt = now
				return
			end
		end
	end
	local stuck = now - m.lastMoveAt
	if stuck > Move.StuckTeleportSeconds then
		placeAt(m, target, yaw)
		m.path = nil
		return
	end
	if stuck > Move.StuckJumpSeconds then
		m.humanoid.Jump = true
	end
	if stuck > Move.StuckPathSeconds and not m.path then
		requestPath(m, pos, target, yaw, false)
	end
	local goal = target
	local path = m.path
	if path then
		if flatDistance(path[#path], target) > 20 then
			m.path = nil -- el dueño ya se fue a otro lado
		else
			local point = path[m.pathIndex]
			while point and flatDistance(point, pos) < Move.PointReach do
				m.pathIndex += 1
				point = path[m.pathIndex]
			end
			if point then
				goal = point
			else
				m.path = nil
			end
		end
	end
	m.humanoid:MoveTo(goal)
	m.moving = true
end

local function followStep(m: Member, now: number)
	if m.busy then
		return
	end
	local root = ownerRoot(m.owner)
	if m.hold then
		steer(m, m.hold, m.holdYaw, now)
		return
	end
	if not root then
		if m.moving then
			m.humanoid:MoveTo(m.root.Position)
			m.moving = false
		end
		return
	end
	local target, yaw = followTarget(m, root)
	steer(m, target, yaw, now)
end

---------------------------------------------------------------- cuerpo

local animations: { [string]: Animation } = {}
local function animation(id: string): Animation
	local anim = animations[id]
	if not anim then
		anim = Instance.new("Animation")
		anim.AnimationId = id
		animations[id] = anim
	end
	return anim
end

local function setupCollisionGroups()
	for _, name in { GROUP_NPC, GROUP_PLAYERS } do
		pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(name) then
				PhysicsService:RegisterCollisionGroup(name)
			end
		end)
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(GROUP_NPC, GROUP_NPC, false)
		PhysicsService:CollisionGroupSetCollidable(GROUP_NPC, GROUP_PLAYERS, false)
	end)
end

local function playerPart(instance: Instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = GROUP_PLAYERS
	end
end

local function watchCharacter(character: Model)
	for _, d in character:GetDescendants() do
		playerPart(d)
	end
	character.DescendantAdded:Connect(playerPart)
end

local function newBody(kind: string, seed: number): Model?
	local players: any = Players
	local ok, created = pcall(function()
		return players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok or not created then
		ok, created = pcall(function()
			return players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
	end
	if not ok or not created then
		warn("[Sequito] No se pudo crear el personaje:", created)
		return nil
	end
	local model = created :: Model
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	-- ApplyDescription (al vestirlo) pide que esté en Workspace: lo arma lejos.
	model:PivotTo(CFrame.new(seed % 50 * 8, 3200, 0))
	model.Parent = folder
	local outfit = if kind == "Guard" then Sequito.Outfit.Guard else Sequito.Outfit.Servant
	local dressed = pcall(OutfitService.DressNpc, model, outfit, seed)
	if not dressed then
		warn("[Sequito] No se pudo vestir a un", outfit)
	end
	return model
end

local function pickName(gender: string, seed: number): string
	local list = (Sequito.Names :: any)[gender] or Sequito.Names.H
	return list[(seed % #list) + 1]
end

local function animate(humanoid: Humanoid)
	local found = humanoid:FindFirstChildOfClass("Animator")
	local animator: Animator = if found then found else Instance.new("Animator")
	animator.Parent = humanoid
	local okWalk, walk = pcall(function()
		return animator:LoadAnimation(animation(WALK_ANIM))
	end)
	local okIdle, idle = pcall(function()
		return animator:LoadAnimation(animation(IDLE_ANIM))
	end)
	if not (okWalk and okIdle) then
		return
	end
	walk.Looped = true
	walk.Priority = Enum.AnimationPriority.Movement
	idle.Looped = true
	idle.Priority = Enum.AnimationPriority.Idle
	idle:Play()
	local walking = false
	humanoid.Running:Connect(function(speed: number)
		if speed > 0.5 then
			if not walking then
				walking = true
				walk:Play(0.15)
			end
			walk:AdjustSpeed(math.max(speed, 4) / WALK_ANIM_SPEED)
		elseif walking then
			walking = false
			walk:Stop(0.2)
		end
	end)
end

---------------------------------------------------------------- despedir

local function deliver(m: Member)
	local carry = m.carry
	if not carry then
		return
	end
	m.carry = nil
	local owner = m.owner
	if not owner.Parent then
		return
	end
	local added = InventoryService.Add(owner, carry.id, carry.n)
	if added > 0 then
		notify(owner, "SEQ_FOOD_DELIVERED", { name = m.name, n = added, item = itemName(carry.id) })
	end
	local left = carry.n - added
	if left > 0 and carry.unit > 0 then
		-- No cupo en la barra: el cacao no se pierde.
		DataService.AddCacao(owner, left * carry.unit, "Devolución del Granero")
		task.delay(1.5, notify, owner, "SEQ_FOOD_NO_ROOM", { amount = left * carry.unit })
	end
end

-- Detiene el encargo que tenga (entrega lo que trae y deja el puesto).
local function stopJob(m: Member)
	m.token += 1
	m.busy = false
	m.path = nil
	deliver(m)
	if m.stall then
		m.stall = false
		CocinaService.SetHelper(m.owner, nil)
	end
end

local function dismiss(m: Member, noticeKey: string?)
	stopJob(m)
	local list = members[m.owner]
	if list then
		local index = table.find(list, m)
		if index then
			table.remove(list, index)
		end
	end
	m.model:Destroy()
	if noticeKey then
		notify(m.owner, noticeKey, { name = m.name })
	end
	publish(m.owner)
end

local function dismissAll(player: Player, noticeKey: string?)
	local list = members[player]
	if not list or #list == 0 then
		return
	end
	for _, m in table.clone(list) do
		dismiss(m, nil)
	end
	if noticeKey then
		notify(player, noticeKey)
	end
end

---------------------------------------------------------------- contratar

local function hire(player: Player, kind: string)
	if not Sequito.Enabled then
		return
	end
	local limits = limitsOf(player)
	if not limits then
		notify(player, "SEQ_ROLE_NONE")
		return
	end
	local max = if kind == "Guard" then limits.Guards else limits.Servants
	if max <= 0 then
		notify(player, if kind == "Guard" then "SEQ_NO_GUARDS" else "SEQ_NO_SERVANTS")
		return
	end
	if countOf(player, kind) >= max then
		notify(player, if kind == "Guard" then "SEQ_FULL_GUARDS" else "SEQ_FULL_SERVANTS", { max = max })
		return
	end
	if hiring[player] or os.clock() - (lastHire[player] or -math.huge) < 1.5 then
		return -- ya viene uno en camino
	end
	local root = ownerRoot(player)
	if not root then
		notify(player, "SEQ_NEED_BODY")
		return
	end
	local spawnAt = root.Position
	local roleId = roleIdOf(player)
	local cost = limits.CostPerMinute
	if cost > 0 and not DataService.SpendCacao(player, cost, "Séquito") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end

	hiring[player] = true
	lastHire[player] = os.clock()
	nextId += 1
	local id = nextId
	local seed = (player.UserId % 100000) * 37 + id * 7919
	local created = newBody(kind, seed)
	hiring[player] = nil

	local function refundCost()
		if cost > 0 and player.Parent then
			DataService.AddCacao(player, cost, "Séquito (devolución)")
		end
	end
	if not created then
		refundCost()
		notify(player, "SEQ_HIRE_FAILED")
		return
	end
	local model: Model = created
	-- Mientras se vestía pudo irse, cambiar de rol o llenarse el cupo.
	if not player.Parent or roleIdOf(player) ~= roleId or countOf(player, kind) >= max then
		model:Destroy()
		refundCost()
		return
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local body = model:FindFirstChild("HumanoidRootPart")
	if not (humanoid and body and body:IsA("BasePart")) then
		model:Destroy()
		refundCost()
		notify(player, "SEQ_HIRE_FAILED")
		return
	end

	local gender = model:GetAttribute("NpcGender")
	local name = pickName(if type(gender) == "string" then gender else "H", seed)
	model.Name = `{if kind == "Guard" then "Guardia" else "Sirviente"}_{player.Name}_{id}`
	model:SetAttribute("Dueno", player.UserId)
	model:SetAttribute("Tipo", if kind == "Guard" then "Guardia" else "Sirviente")
	model:SetAttribute("Nombre", name)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.CollisionGroup = GROUP_NPC
			if d:FindFirstAncestorOfClass("Accessory") then
				d.Massless = true -- la lanza o el tocado no lo desequilibran
			end
		end
	end
	model.PrimaryPart = body
	humanoid.DisplayName = Strings.Get("SEQ_NPC_LABEL", { name = name, owner = player.DisplayName })
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.NameDisplayDistance = 35
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.AutoRotate = true
	humanoid.WalkSpeed = Move.WalkSpeed
	for _, state in { Enum.HumanoidStateType.Dead, Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.FallingDown } do
		humanoid:SetStateEnabled(state, false)
	end
	humanoid.HealthChanged:Connect(function()
		if humanoid.Health < humanoid.MaxHealth then
			humanoid.Health = humanoid.MaxHealth -- nadie lastima al séquito
		end
	end)

	local m: Member = {
		id = id,
		owner = player,
		kind = kind,
		name = name,
		slot = freeSlot(player, kind),
		model = model,
		humanoid = humanoid,
		root = body,
		task = if kind == "Guard" then "escort" else "follow",
		token = 0,
		busy = false,
		nextCharge = os.clock() + Sequito.ChargeEverySeconds,
		lastOrder = 0,
		hold = nil,
		holdYaw = nil,
		lastPos = body.Position,
		lastMoveAt = os.clock(),
		moving = false,
		path = nil,
		pathIndex = 1,
		pathPending = false,
		carry = nil,
		stall = false,
		settled = false,
		wetSince = nil,
		lineCheckAt = 0,
	}
	model:SetAttribute("Tarea", m.task)
	table.insert(listOf(player), m)

	-- Aparece junto al dueño (o donde esté su lugar).
	local here = ownerRoot(player)
	if here then
		local spot, yaw = followTarget(m, here)
		placeAt(m, spot, yaw)
	else
		placeAt(m, spawnAt, nil)
	end
	pcall(function()
		body:SetNetworkOwner(nil) -- lo mueve el servidor: nadie lo puede aventar
	end)
	animate(humanoid)
	publish(player)
	notify(player, if kind == "Guard" then "SEQ_HIRED_GUARD" else "SEQ_HIRED_SERVANT", { name = name })
end

---------------------------------------------------------------- encargos

-- Regresa con el dueño por el camino; si tarda mucho, aparece junto a él.
local function returnToOwner(m: Member, token: number): boolean
	setTask(m, if m.carry then "carry" else "return")
	local root = ownerRoot(m.owner)
	if root then
		if not walkPoints(m, routeTo(m.root.Position, root.Position), token, Move.ReturnMaxSeconds) then
			return false
		end
		-- El dueño pudo moverse: lo alcanza unos segundos y si no, aparece junto a él.
		local deadline = os.clock() + 15
		while alive(m, token) do
			local now = ownerRoot(m.owner)
			if not now or flatDistance(now.Position, m.root.Position) < 10 then
				break
			end
			if os.clock() > deadline or inWater(m) then
				local spot, yaw = followTarget(m, now)
				placeAt(m, spot, yaw)
				break
			end
			m.humanoid.WalkSpeed = Move.RunSpeed
			m.humanoid:MoveTo(now.Position)
			task.wait(0.3)
		end
	end
	if not alive(m, token) then
		return false
	end
	deliver(m)
	m.busy = false
	m.hold = nil
	m.path = nil
	m.settled = false
	m.lastMoveAt = os.clock()
	setTask(m, "follow")
	return true
end

local function fetchFood(m: Member, token: number, itemId: string)
	local owner = m.owner
	local counter = GraneroService.CounterPart()
	if not counter then
		notify(owner, "SEQ_NO_GRANERO")
		returnToOwner(m, token)
		return
	end
	setTask(m, "fetch")
	notify(owner, "SEQ_FOOD_GOING", { name = m.name, item = itemName(itemId) })
	if not walkTo(m, counter.Position, token) then
		return
	end
	task.wait(Tasks.Fetch.ShopSeconds)
	if not alive(m, token) then
		return
	end
	local want = math.min(Tasks.Fetch.Amount, InventoryService.Room(owner, itemId))
	if want < 1 then
		notify(owner, "INVENTORY_FULL")
	else
		local bought, total, key = GraneroService.ServantBuy(owner, itemId, want)
		if bought > 0 then
			m.carry = { id = itemId, n = bought, unit = math.floor(total / bought) }
		elseif key == "GRANERO_NO_STOCK" then
			notify(owner, "SEQ_FOOD_NO_STOCK", { name = m.name, item = itemName(itemId) })
		else
			notify(owner, "SEQ_FOOD_NO_CACAO", { name = m.name })
		end
	end
	returnToOwner(m, token)
end

local function harvest(m: Member, token: number)
	local owner = m.owner
	local plots = AgricultureService.ReadyPlotsOf(owner.UserId)
	if #plots == 0 then
		notify(owner, "SEQ_HARVEST_NONE")
		m.busy = false
		setTask(m, "follow")
		return
	end
	setTask(m, "harvest")
	notify(owner, "SEQ_HARVEST_GOING", { name = m.name, n = math.min(#plots, Tasks.Harvest.MaxPlots) })
	local done, replanted = 0, 0
	local visited = 0
	while #plots > 0 and visited < Tasks.Harvest.MaxPlots do
		-- El más cercano al sirviente.
		local here = m.root.Position
		local bestIndex, bestD = 1, math.huge
		for index, part in plots do
			local d = flatDistance(part.Position, here)
			if d < bestD then
				bestIndex, bestD = index, d
			end
		end
		local part = table.remove(plots, bestIndex) :: BasePart
		visited += 1
		if part.Parent then
			if not walkTo(m, part.Position, token) then
				return
			end
			task.wait(Tasks.Harvest.Seconds)
			if not alive(m, token) then
				return
			end
			local crop, key, again = AgricultureService.HarvestFor(owner, part, Tasks.Harvest.Replant)
			if key == "INVENTORY_FULL" then
				notify(owner, "SEQ_HARVEST_FULL", { name = m.name })
				break
			end
			if crop then
				done += 1
				if again then
					replanted += 1
				end
			end
		end
	end
	if done > 0 then
		if replanted > 0 then
			notify(owner, "SEQ_HARVEST_DONE_REPLANT", { name = m.name, n = done, replanted = replanted })
		else
			notify(owner, "SEQ_HARVEST_DONE", { name = m.name, n = done })
		end
	end
	returnToOwner(m, token)
end

-- Dónde se para a atender: a un lado del mostrador, sobre piso.
local function stallSpot(part: BasePart): Vector3
	refreshFilter()
	local half = part.Size.Z / 2 + 2.5
	for _, side in { -1, 1 } do
		local spot = part.Position + part.CFrame.LookVector * half * side
		local floor = groundAt(spot)
		if floor and math.abs(floor.Y - part.Position.Y) < 8 then
			return floor
		end
	end
	return part.Position + part.CFrame.LookVector * -half
end

local function tendStall(m: Member, token: number)
	local owner = m.owner
	for _, other in members[owner] or {} do
		if other ~= m and other.stall then
			notify(owner, "SEQ_STALL_BUSY", { name = other.name })
			m.busy = false
			setTask(m, "follow")
			return
		end
	end
	local number, part = CocinaService.StallOf(owner)
	if not number or not part then
		notify(owner, "SEQ_STALL_NONE", { name = m.name })
		m.busy = false
		setTask(m, "follow")
		return
	end
	local moved = CocinaService.SupplyFor(owner)
	if moved > 0 then
		notify(owner, "SEQ_STALL_GOING", { name = m.name, n = moved })
	elseif CocinaService.StockOf(owner) > 0 then
		notify(owner, "SEQ_STALL_GOING_STOCK", { name = m.name })
	else
		notify(owner, "SEQ_STALL_EMPTY", { name = m.name })
	end
	m.stall = true
	setTask(m, "stall")
	CocinaService.SetHelper(owner, m.name)
	if not walkTo(m, stallSpot(part), token) then
		return
	end
	-- Mira hacia el mostrador (los clientes llegan del otro lado).
	local counterFlat = Vector3.new(part.Position.X, m.root.Position.Y, part.Position.Z)
	if flatDistance(counterFlat, m.root.Position) > 0.5 then
		face(m, yawOf(CFrame.lookAt(m.root.Position, counterFlat)))
	end
	local warnedEmpty = false
	while alive(m, token) do
		task.wait(Tasks.Stall.SellEverySeconds)
		if not alive(m, token) then
			return
		end
		local current = CocinaService.StallOf(owner)
		if current ~= number then
			notify(owner, "SEQ_STALL_LOST", { name = m.name })
			break
		end
		if CocinaService.StockOf(owner) > 0 then
			warnedEmpty = false
			CocinaService.SellToCity(owner)
			if CocinaService.StockOf(owner) <= 0 then
				notify(owner, "SEQ_STALL_SOLD_OUT", { name = m.name })
				warnedEmpty = true
			end
		elseif not warnedEmpty then
			notify(owner, "SEQ_STALL_SOLD_OUT", { name = m.name })
			warnedEmpty = true
		end
	end
	if m.stall then
		m.stall = false
		CocinaService.SetHelper(owner, nil)
	end
	if alive(m, token) then
		returnToOwner(m, token)
	end
end

---------------------------------------------------------------- órdenes

local SERVANT_ORDERS = { seguir = true, esperar = true, comida = true, cosechar = true, puesto = true }
local GUARD_ORDERS = { escoltar = true, vigilar = true }

local function isGraneroFood(id: any): boolean
	local item = type(id) == "string" and Agriculture.ItemsById[id]
	return item ~= nil and item ~= false and item.Kind == "Food" and item.Crop ~= nil
end

local function order(m: Member, what: string, data: any)
	local owner = m.owner
	local allowed = if m.kind == "Guard" then GUARD_ORDERS else SERVANT_ORDERS
	if not allowed[what] then
		return
	end
	local now = os.clock()
	if now - m.lastOrder < Sequito.OrderCooldown then
		return
	end
	m.lastOrder = now

	if what == "comida" then
		if not isGraneroFood(data.item) then
			return
		end
		if InventoryService.Room(owner, data.item) < 1 then
			notify(owner, "INVENTORY_FULL")
			return
		end
		-- Que no vaya en balde: sin existencias o sin cacao ni sale.
		local item = Agriculture.ItemsById[data.item]
		local crop = Agriculture.CropsById[item.Crop :: string]
		if crop and GraneroService.GetStock(crop) < 1 then
			notify(owner, "SEQ_FOOD_NO_STOCK_NOW", { item = itemName(data.item) })
			return
		end
		if crop and DataService.GetCacao(owner) < EconomyService.Price(crop.PortionPrice) then
			notify(owner, "NOT_ENOUGH_CACAO")
			return
		end
	end

	-- Sin puesto propio ni sale (Max, 15-dic): solo atiende el del dueño.
	if what == "puesto" and not CocinaService.StallOf(owner) then
		notify(owner, "SEQ_STALL_NONE", { name = m.name })
		return
	end

	stopJob(m)
	local token = m.token
	m.hold = nil
	m.holdYaw = nil
	m.path = nil
	m.settled = false

	if what == "seguir" or what == "escoltar" then
		setTask(m, if m.kind == "Guard" then "escort" else "follow")
	elseif what == "esperar" or what == "vigilar" then
		local root = ownerRoot(owner)
		if root then
			local spot, yaw = followTarget(m, root)
			m.hold = spot
			m.holdYaw = yaw
		else
			m.hold = m.root.Position
			m.holdYaw = yawOf(m.root.CFrame)
		end
		setTask(m, if m.kind == "Guard" then "guard" else "wait")
	elseif what == "comida" then
		m.busy = true
		task.spawn(fetchFood, m, token, data.item)
	elseif what == "cosechar" then
		m.busy = true
		task.spawn(harvest, m, token)
	elseif what == "puesto" then
		m.busy = true
		task.spawn(tendStall, m, token)
	end
end

local function findMember(player: Player, id: any): Member?
	if type(id) ~= "number" then
		return nil
	end
	for _, m in members[player] or {} do
		if m.id == id then
			return m
		end
	end
	return nil
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or type(data.op) ~= "string" then
		return
	end
	local op = data.op
	if op == "contratar" then
		if data.tipo == "Sirviente" then
			task.spawn(hire, player, "Servant")
		elseif data.tipo == "Guardia" then
			task.spawn(hire, player, "Guard")
		end
	elseif op == "despedir" then
		local m = findMember(player, data.id)
		if m then
			dismiss(m, "SEQ_FIRED")
		end
	elseif op == "despedirTodos" then
		dismissAll(player, "SEQ_FIRED_ALL")
	elseif op == "orden" and type(data.orden) == "string" then
		local m = findMember(player, data.id)
		if m then
			order(m, data.orden, data)
		end
	end
end

---------------------------------------------------------------- cobro

local function charge(now: number)
	for player, list in members do
		if #list == 0 then
			continue
		end
		local limits = limitsOf(player)
		if not limits then
			dismissAll(player, "SEQ_LEFT_ROLE")
			continue
		end
		local cost = limits.CostPerMinute
		local charged = false
		for _, m in table.clone(list) do
			if now >= m.nextCharge then
				if cost <= 0 or DataService.SpendCacao(player, cost, "Séquito") then
					m.nextCharge += Sequito.ChargeEverySeconds
					charged = true
				else
					dismiss(m, "SEQ_LEFT_UNPAID")
				end
			end
		end
		-- Aviso (una vez por minuto) si ya no alcanza para el siguiente minuto.
		if charged and cost > 0 then
			local total = cost * #list
			if DataService.GetCacao(player) < total and now - (lowWarned[player] or -math.huge) > 55 then
				lowWarned[player] = now
				notify(player, "SEQ_LOW_CACAO", { cost = total })
			end
		end
	end
end

---------------------------------------------------------------- Studio

local function printStatus()
	local lines = { "[Sequito] Séquitos:" }
	for player, list in members do
		for _, m in list do
			table.insert(
				lines,
				`  {player.Name}: {m.kind} {m.name} (#{m.id}) tarea={m.task} ocupado={m.busy} en {math.floor(m.root.Position.X)},{math.floor(m.root.Position.Y)},{math.floor(m.root.Position.Z)}`
			)
		end
	end
	print(table.concat(lines, "\n"))
end

---------------------------------------------------------------- ciclo de vida

function SequitoService.Init()
	local existing = Workspace:FindFirstChild("Sequito")
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		local newFolder = Instance.new("Folder")
		newFolder.Name = "Sequito"
		newFolder.Parent = Workspace
		folder = newFolder
	end
	setupCollisionGroups()
	Net.OnAction("Sequito", onRequest)
end

function SequitoService.Start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(watchCharacter)
		if player.Character then
			watchCharacter(player.Character)
		end
		player:GetPropertyChangedSignal("Team"):Connect(function()
			-- Al cambiar de rol se va todo el séquito (Max, 14-dic: límites por rol).
			dismissAll(player, "SEQ_LEFT_ROLE")
		end)
		publish(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		dismissAll(player, nil)
		members[player] = nil
		hiring[player] = nil
		lastHire[player] = nil
		lowWarned[player] = nil
		trails[player] = nil
	end)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				if string.lower(message) == "/sequito" then
					printStatus()
				end
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end

	-- Cobro cada segundo (cada miembro paga su minuto cuando le toca).
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(charge, os.clock())
			if not ok then
				warn("[Sequito] Error al cobrar:", err)
			end
		end
	end)

	-- Seguimiento: cada 0.25 s.
	while true do
		task.wait(0.25)
		local now = os.clock()
		refreshFilter()
		for player, list in members do
			if #list > 0 then
				local ok, err = pcall(updateTrail, player, 0.25)
				if not ok then
					warn("[Sequito] Error en el rastro:", err)
				end
			end
			for _, m in list do
				if m.model.Parent then
					local ok, err = pcall(followStep, m, now)
					if not ok then
						warn("[Sequito] Error al seguir:", err)
					end
					-- Se cayó del mundo: vuelve con su dueño.
					if m.root.Position.Y < -50 then
						local root = ownerRoot(m.owner)
						if root then
							placeAt(m, root.Position, nil)
						end
					end
				end
			end
		end
	end
end

return SequitoService
