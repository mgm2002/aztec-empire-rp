--!strict
-- FishingService: pescar con la red (Maxi 15-dic; reglas en Config.Fishing).
--
-- El cliente (FishingController) solo pide:
--   RequestAction("Pesca", { op = "lanzar", punto = Vector3 })  clic en el agua
--   RequestAction("Pesca", { op = "jalar" })                     al "¡Jala!"
--   RequestAction("Pesca", { op = "recoger" })                   soltar la red
-- El servidor revisa todo (red en la mano, rol, distancia, que sea agua, aguas
-- del Emperador, la ley de pesca libre) y lleva el tiempo: cuándo pican y la
-- ventana para jalar. Así no se puede hacer trampa desde el cliente.
--
-- Lo que ven todos sale de atributos del personaje (los efectos los dibuja
-- FishingController en cada cliente; las poses, ActionAnim):
--   PescaEstado  "lanzar" | "espera" | "pica" | "jalar" | "mostrar" | "soltar" (nil = nada)
--   PescaPunto   Vector3 donde cayó la red (a ras del agua)
--   PescaPez     modelo de lo que sacó (para levantarlo o soltarlo)
--   PescaHasta   hora del servidor (GetServerTimeNow) en que acaba el estado
--
-- También: la pose de revolver la olla mientras alguien cocina (atributo
-- Cocinando que pone CocinaService), para que todo lo de estas mecánicas
-- tenga animación (Maxi 15-dic).
--
-- Comandos de prueba (solo Studio):
--   /pez Ajolote      lo próximo que pique será eso (Charales, Acocil, Pescado_Blanco, Ajolote)
--   /pica             lo que estás esperando pica ya

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clock = require(Shared.Clock)
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local LawState = require(Shared.LawState)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local Placeholders = require(script.Parent.Parent.Util.Placeholders)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

-- Poses que ven todos (sistema común con la minería; si aún no está, no hay pose).
local animModule = Shared:FindFirstChild("ActionAnim")
local ActionAnim: any = if animModule and animModule:IsA("ModuleScript") then require(animModule) :: any else nil

local Fishing = Config.Fishing
local Agriculture = Config.Agriculture

local FishingService = {
	Priority = 55, -- antes de InventoryService (60): las piezas provisionales deben existir en su Init
}

type Phase = "lanzar" | "espera" | "pica" | "jalar" | "fin"
type Cast = {
	token: number,
	phase: Phase,
	point: Vector3,
	origin: Vector3,
	deep: boolean,
	biteAt: number,
	biteNow: boolean, -- /pica en Studio
}

local casts: { [Player]: Cast } = {}
local forced: { [Player]: string } = {}
local tokens = 0

---------------------------------------------------------------- ayudas

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function play(target: Instance, name: string, seconds: number?)
	if ActionAnim then
		ActionAnim.Play(target, name, seconds)
	end
end

-- Para la pose solo si sigue en `name` (o en cualquiera de la pesca).
local function stopPose(target: Instance, name: string?)
	if not ActionAnim then
		return
	end
	if name then
		ActionAnim.Stop(target, name)
	else
		local current = ActionAnim.Current(target)
		if type(current) == "string" and string.sub(current, 1, 5) == "Pesca" then
			ActionAnim.Stop(target)
		end
	end
end

local function itemName(id: string): string
	local item = Agriculture.ItemsById[id]
	return string.lower(if item then Strings.Get(item.Name) else id)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function alive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function holdingNet(player: Player): boolean
	local held = InventoryService.Held(player)
	return held ~= nil and held.Id == Fishing.Tool
end

-- Nadando = el personaje está en el agua, no a la orilla.
-- Revisión 16-dic: la rejilla de 4 studs del Terrain daba falsos "nadando" a
-- quien está parado en un muelle, una calzada o una chinampa con el agua a ras
-- (y en la canoa), que es justo donde se pesca. Ahora: sentado (canoa) o con
-- piso bajo los pies no cuenta; si el Humanoid dice Swimming, sí; y si no hay
-- piso (nada o cae), se revisa el agua a la altura de la cintura (como LifeService).
local function swimming(player: Player, root: BasePart): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if humanoid.SeatPart ~= nil then
			return false
		end
		if humanoid:GetState() == Enum.HumanoidStateType.Swimming then
			return true
		end
		if humanoid.FloorMaterial ~= Enum.Material.Air then
			return false
		end
	end
	local position = root.Position - Vector3.new(0, 2, 0)
	local region = Region3.new(position - Vector3.new(0.1, 0.1, 0.1), position + Vector3.new(0.1, 0.1, 0.1))
		:ExpandToGrid(4)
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

local function rayParams(ignoreWater: boolean): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = ignoreWater
	return params
end

-- Si en ese punto hay agua (Terrain), devuelve el punto a ras del agua y su
-- profundidad; si no, nil.
local function waterAt(point: Vector3): (Vector3?, number)
	local hit = Workspace:Raycast(point + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), rayParams(false))
	if not hit or hit.Material ~= Enum.Material.Water then
		return nil, 0
	end
	local surface = hit.Position
	local bottom = Workspace:Raycast(surface, Vector3.new(0, -Fishing.MaxDepthProbe, 0), rayParams(true))
	local depth = if bottom then surface.Y - bottom.Position.Y else Fishing.MaxDepthProbe
	return surface, depth
end

local function isEmperor(player: Player): boolean
	return EconomyService.GetEmperor() == player
end

-- Con la ley "La pesca es libre" prendida pescan todos; apagada hace falta el
-- permiso de la Pescadería. El Emperador no lo necesita: el cacao del permiso
-- es suyo, así que no tiene sentido que se lo pague a sí mismo.
local function mayFish(player: Player): boolean
	return LawState.IsOn("FreeFishing") or isEmperor(player) or player:GetAttribute("PermisoPesca") == true
end

-- Multiplicador de qué tan rápido pican (amanecer, atardecer, lluvia).
local function biteSpeed(): number
	local speed = 1
	local hours = Clock.GetHours()
	for _, span in Fishing.FastHours do
		if hours >= span[1] and hours < span[2] then
			speed *= Fishing.FastMultiplier
			break
		end
	end
	local weather = GameState.Get("Weather")
	if type(weather) == "string" and Config.Weather.Variable.Wet[weather] then
		speed *= Fishing.RainMultiplier
	end
	return speed
end

local function rollCatch(deep: boolean): string
	local list = if deep then Fishing.Catches.Lake else Fishing.Catches.Canal
	local roll = math.random() * 100
	local sum = 0
	for _, entry in list do
		sum += entry.Chance
		if roll < sum then
			return entry.Id
		end
	end
	return list[1].Id
end

---------------------------------------------------------------- estados

local function setState(player: Player, state: string?, seconds: number?, point: Vector3?, fishModel: string?)
	local character = player.Character
	if not character then
		return
	end
	-- Primero los datos y al final el estado: el cliente reacciona al cambio de
	-- PescaEstado y así ya encuentra la hora, el punto y el pez.
	character:SetAttribute("PescaHasta", if seconds then Workspace:GetServerTimeNow() + seconds else nil)
	if point ~= nil or state == nil then
		character:SetAttribute("PescaPunto", point)
	end
	if fishModel ~= nil or state == nil then
		character:SetAttribute("PescaPez", fishModel)
	end
	character:SetAttribute("PescaEstado", state)
end

-- Termina la pesca (sin pez). notice = clave del aviso o nil.
local function finish(player: Player, notice: string?)
	local cast = casts[player]
	casts[player] = nil
	if cast then
		setState(player, nil)
		stopPose(player.Character or player)
		if notice then
			notify(player, notice)
		end
	end
end

-- ¿Sigue pudiendo pescar? (vivo, con la red, sin nadar, junto a donde lanzó)
local function stillThere(player: Player, cast: Cast): (boolean, string?)
	if player.Parent ~= Players or not alive(player) then
		return false, nil
	end
	if not holdingNet(player) then
		return false, "FISH_PUT_AWAY"
	end
	local role = RoleSpawnService.RoleOf(player)
	if role and Fishing.ForbiddenRoles[role.Id] then
		return false, "FISH_ROLE" -- cambió de rol (p. ej. lo volvieron Criminal) con la red echada
	end
	local root = rootOf(player)
	if not root then
		return false, nil
	end
	local flat = Vector3.new(root.Position.X - cast.origin.X, 0, root.Position.Z - cast.origin.Z)
	if flat.Magnitude > Fishing.MoveCancel then
		return false, "FISH_MOVED"
	end
	if swimming(player, root) then
		return false, "FISH_SWIMMING"
	end
	return true, nil
end

-- Espera mientras el token siga igual y el jugador siga pescando.
local function waitWhile(player: Player, cast: Cast, seconds: number, stopEarly: (() -> boolean)?): boolean
	local untilTime = os.clock() + seconds
	while os.clock() < untilTime do
		task.wait(0.2)
		if casts[player] ~= cast then
			return false
		end
		local ok, why = stillThere(player, cast)
		if not ok then
			finish(player, why)
			return false
		end
		if stopEarly and stopEarly() then
			return true
		end
	end
	return casts[player] == cast
end

local function runCast(player: Player, cast: Cast)
	-- 1. La red vuela y cae.
	if not waitWhile(player, cast, Fishing.CastSeconds) then
		return
	end
	-- 2. Espera con la cuerda en la mano.
	cast.phase = "espera"
	local low, high = Fishing.WaitSeconds[1], Fishing.WaitSeconds[2]
	local wait = (low + math.random() * (high - low)) / biteSpeed()
	setState(player, "espera", wait)
	play(player.Character or player, "PescaEsperar")
	if not waitWhile(player, cast, wait, function()
		return cast.biteNow
	end) then
		return
	end
	-- 3. ¡Pican! Ventana para jalar (más un poco por la conexión).
	cast.phase = "pica"
	cast.biteAt = os.clock()
	setState(player, "pica", Fishing.BiteWindow)
	if
		not waitWhile(player, cast, Fishing.BiteWindow + Fishing.Latency, function()
			return cast.phase ~= "pica"
		end)
	then
		return
	end
	if cast.phase == "pica" then
		finish(player, "FISH_ESCAPED")
	end
end

---------------------------------------------------------------- acciones

local function cast(player: Player, point: any)
	local current = casts[player]
	if current then
		return -- ya está pescando (el "jalar" va por su lado)
	end
	if typeof(point) ~= "Vector3" or point ~= point or point.Magnitude > 1e6 then
		return
	end
	local root = rootOf(player)
	if not root or not alive(player) then
		return
	end
	if not holdingNet(player) then
		return
	end
	local role = RoleSpawnService.RoleOf(player)
	if role and Fishing.ForbiddenRoles[role.Id] then
		notify(player, "FISH_ROLE")
		return
	end
	if swimming(player, root) then
		notify(player, "FISH_SWIMMING")
		return
	end
	if (point - root.Position).Magnitude > Fishing.CastRange + 4 then
		notify(player, "FISH_TOO_FAR", { n = Fishing.CastRange })
		return
	end
	local surface, depth = waterAt(point)
	if not surface then
		notify(player, "FISH_NOT_WATER")
		return
	end
	if Fishing.IsImperial(surface) and not isEmperor(player) then
		notify(player, "FISH_IMPERIAL")
		return
	end
	if not mayFish(player) then
		notify(player, "FISH_NEED_PERMIT")
		return
	end
	-- Hotbar llena de cosas que no se apilan: avisar antes de esperar 10 s para
	-- que luego el pez no quepa.
	local room = 0
	for _, fish in Fishing.Market.Fish do
		room += InventoryService.Room(player, fish.Id)
	end
	if room < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end

	tokens += 1
	local new: Cast = {
		token = tokens,
		phase = "lanzar",
		point = surface,
		origin = root.Position,
		deep = depth >= Fishing.DeepFrom,
		biteAt = 0,
		biteNow = false,
	}
	casts[player] = new
	setState(player, "lanzar", Fishing.CastSeconds, surface)
	play(player.Character or player, "PescaLanzar", Fishing.CastSeconds)
	task.spawn(runCast, player, new)
end

local function pull(player: Player)
	local current = casts[player]
	if not current or current.phase ~= "pica" then
		return
	end
	if os.clock() - current.biteAt > Fishing.BiteWindow + Fishing.Latency then
		return -- ya se escapó (runCast lo avisa)
	end
	current.phase = "jalar"
	local id = forced[player] or rollCatch(current.deep)
	forced[player] = nil
	local character = player.Character or player
	setState(player, "jalar", Fishing.PullSeconds)
	play(character, "PescaJalar", Fishing.PullSeconds)

	task.spawn(function()
		task.wait(Fishing.PullSeconds)
		if casts[player] ~= current then
			return
		end
		-- Murió o salió mientras jalaba: nada se agrega (el inventario de la vida
		-- nueva no debe recibir el pez de la anterior).
		if player.Parent ~= Players or not alive(player) then
			finish(player, nil)
			return
		end
		if id == Fishing.Axolotl.Id then
			-- Ajolote: se regresa al agua y los dioses se alegran.
			setState(player, "soltar", Fishing.ReleaseSeconds, nil, Fishing.Axolotl.Model)
			play(character, "PescaSoltar", Fishing.ReleaseSeconds)
			local joy = GameState.Get("GodsJoy")
			GameState.Set(
				"GodsJoy",
				math.clamp((if type(joy) == "number" then joy else 0) + Fishing.Axolotl.GodsJoy, 0, 100)
			)
			notify(player, "FISH_AXOLOTL")
			task.wait(Fishing.ReleaseSeconds)
		else
			local item = Agriculture.ItemsById[id]
			if InventoryService.Room(player, id) < 1 then
				notify(player, "FISH_NO_ROOM", { item = itemName(id) })
			else
				InventoryService.Add(player, id, 1)
				-- Agregar a la barra vuelve a poner la red en la mano: el pez se
				-- ve un momento en la otra mano (efecto del cliente).
				setState(player, "mostrar", Fishing.ShowSeconds, nil, if item then item.Model else nil)
				play(character, "PescaMostrar", Fishing.ShowSeconds)
				notify(player, "FISH_CAUGHT", { item = itemName(id) })
				task.wait(Fishing.ShowSeconds)
			end
		end
		if casts[player] == current then
			current.phase = "fin"
			finish(player, nil)
		end
	end)
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	if data.op == "lanzar" then
		cast(player, data.punto)
	elseif data.op == "jalar" then
		pull(player)
	elseif data.op == "recoger" then
		local current = casts[player]
		if current and current.phase ~= "jalar" and current.phase ~= "fin" then
			finish(player, nil)
		end
	end
end

---------------------------------------------------------------- cocinar

-- Revolver la olla mientras el fogón trabaja (CocinaService pone Cocinando y
-- CocinandoHasta en el jugador).
local function watchCooking(player: Player)
	player:GetAttributeChangedSignal("Cocinando"):Connect(function()
		local character = player.Character
		if not character then
			return
		end
		if player:GetAttribute("Cocinando") then
			local untilTime = player:GetAttribute("CocinandoHasta")
			local seconds = if type(untilTime) == "number"
				then math.max(0.5, untilTime - Workspace:GetServerTimeNow())
				else nil
			play(character, "Revolver", seconds)
		else
			stopPose(character, "Revolver")
		end
	end)
end

---------------------------------------------------------------- Studio

local function onDevChat(player: Player, message: string)
	local id = string.match(message, "^/pez%s+([%w_]+)$")
	if id then
		local known = id == Fishing.Axolotl.Id or Agriculture.ItemsById[id] ~= nil
		if known then
			forced[player] = id
			print(`[Dev] Lo próximo que pique a {player.Name}: {id}`)
		else
			print("[Dev] /pez: usa Charales, Acocil, Pescado_Blanco o Ajolote")
		end
	elseif message == "/pica" then
		local current = casts[player]
		if current then
			current.biteNow = true
		end
	end
end

---------------------------------------------------------------- ciclo

function FishingService.Init()
	-- Piezas provisionales (red, batea, pico, pescados...) si no han llegado
	-- los modelos de Blender. Antes de InventoryService.Init, que las copia
	-- a ObjetosVista para los iconos de la barra.
	for name, look in Fishing.Placeholders do
		Placeholders.Ensure(name, look.Size, look.Color, look.Material)
	end
end

function FishingService.Start()
	Net.OnAction("Pesca", onRequest)

	local function onPlayer(player: Player)
		watchCooking(player)
		player.CharacterAdded:Connect(function()
			casts[player] = nil
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		casts[player] = nil
		forced[player] = nil
	end)
	-- Vida nueva: se pierde el permiso de pesca (dura la vida).
	LifeService.NewLife:Connect(function(player: Player)
		casts[player] = nil
		player:SetAttribute("PermisoPesca", nil)
	end)

	if RunService:IsStudio() then
		local function hook(player: Player)
			player.Chatted:Connect(function(message)
				onDevChat(player, message)
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, player in Players:GetPlayers() do
			hook(player)
		end
	end
end

return FishingService
