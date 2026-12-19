--!strict
-- MiningService: minería de placer y de cantera (Maxi, 15-dic; diseño en
-- pesca-mineria/MECANICA.md v3, secciones 4, 5 y 8).
--
-- Placer (Arroyo del Oro): parado dentro de una poza (pieza con la etiqueta
-- PozaOro) con la batea en la mano, el cliente pide RequestAction("Mineria",
-- { op = "lavar" }) con [E], clic o tocando. El personaje se hinca y lava 6 s
-- (pose "Batea"). Sale 64 % nada, 30 % oro, 6 % jade. Si sale algo: "¡Brilla
-- algo!" y hay 1.5 s para tocar ({ op = "tomar" }); si no, se lo lleva el agua.
-- El servidor lleva los tiempos.
--
-- Cantera (Iztapalapa): cada veta (Model o pieza con la etiqueta Veta) tiene un
-- [E] que se mantiene 8 s con el pico en la mano (pose "Picar", golpes con
-- astillas). La veta sortea qué trae al aparecer (70 % obsidiana, 22 % cobre,
-- 8 % turquesa) y lo muestra; al romperse da ese mineral, queda escombro y
-- vuelve en 90 s. Mientras tiembla no se puede picar.
--
-- Pueden minar todos menos los Criminales. Lo que sacas va a la barra
-- (InventoryService) y se pierde al morir.
--
-- Comandos de prueba (solo Studio):
--   /mina tp cantera | pozas | puesto | mercado   te lleva ahí
--   /mina batea | pico                            te da la herramienta
--   /mina Oro 5                                   te da minerales
--   /mina temblor                                 tiembla ahora

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local ActionAnim = require(Shared.ActionAnim)
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Mining = require(Shared.Config.Mining)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local Placeholders = require(script.Parent.Parent.Util.MiningPlaceholders)
local InventoryService = require(script.Parent.InventoryService)
local LifeService = require(script.Parent.LifeService)

local Placer = Mining.Placer
local Quarry = Mining.Quarry
local CRIMINAL_TEAM = Config.Roles.ById.Criminal.Team

local MiningService = {
	-- Init antes que InventoryService (60): pone las piezas de los minerales
	-- antes de que se copien a ReplicatedStorage.ObjetosVista.
	Priority = 56,
}

---------------------------------------------------------------- ayudas

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function isCriminal(player: Player): boolean
	return player.Team ~= nil and player.Team.Name == CRIMINAL_TEAM
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function holds(player: Player, toolId: string): boolean
	local held = InventoryService.Held(player)
	return held ~= nil and held.Id == toolId
end

local function roll(odds: { { Id: string, Weight: number } }): string
	local total = 0
	for _, entry in odds do
		total += entry.Weight
	end
	local pick = math.random() * total
	for _, entry in odds do
		pick -= entry.Weight
		if pick <= 0 then
			return entry.Id
		end
	end
	return odds[#odds].Id
end

local function mineralText(id: string): string
	local mineral = Mining.MineralsById[id]
	return if mineral then string.lower(Strings.Get(mineral.Name)) else id
end

-- true si en la barra cabe al menos 1 de alguno de esos minerales (sin "" ).
local function hasRoomForAny(player: Player, odds: { { Id: string, Weight: number } }): boolean
	for _, entry in odds do
		if entry.Id ~= "" and InventoryService.Room(player, entry.Id) >= 1 then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- piezas de los minerales

-- Pieza provisional de cada mineral (si el modelo de Blender aún no está en
-- ServerStorage.Agricultura.Objetos), para la mano y el ícono de la barra.
local function ensureMineralPieces()
	local root = ServerStorage:FindFirstChild("Agricultura")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Agricultura"
		root.Parent = ServerStorage
	end
	assert(root)
	local objects = root:FindFirstChild("Objetos")
	if not objects then
		objects = Instance.new("Folder")
		objects.Name = "Objetos"
		objects.Parent = root
	end
	assert(objects)
	for _, mineral in Mining.Minerals do
		if not objects:FindFirstChild(mineral.Model) then
			local piece = Instance.new("Part")
			piece.Name = mineral.Model
			piece.Color = mineral.Color
			piece.Material = mineral.Material
			piece.Anchored = true
			piece.CanCollide = false
			if mineral.Id == "Oro" or mineral.Id == "Jade" then
				piece.Shape = Enum.PartType.Ball
				piece.Size = Vector3.new(0.7, 0.7, 0.7)
			else
				piece.Size = Vector3.new(0.9, 0.6, 0.7)
			end
			piece.Parent = objects
		end
	end
end

---------------------------------------------------------------- placer

type Wash = {
	token: number,
	start: Vector3,
	phase: string, -- "lavando" | "brilla"
	mineral: string,
	deadline: number,
}

local pools: { BasePart } = {}
local washes: { [Player]: Wash } = {}
local washToken = 0

local function addPool(instance: Instance)
	if instance:IsA("BasePart") and not table.find(pools, instance) then
		table.insert(pools, instance)
		instance.Destroying:Connect(function()
			local index = table.find(pools, instance)
			if index then
				table.remove(pools, index)
			end
		end)
	end
end

-- La poza donde está ese punto (con tolerancia), o nil.
local function poolAt(position: Vector3, margin: number): BasePart?
	for _, pool in pools do
		if pool.Parent then
			local p = pool.CFrame:PointToObjectSpace(position)
			local half = pool.Size / 2
			if
				math.abs(p.X) <= half.X + margin
				and math.abs(p.Z) <= half.Z + margin
				and p.Y >= -half.Y - 6
				and p.Y <= half.Y + 8
			then
				return pool
			end
		end
	end
	return nil
end

local function clearShine(player: Player)
	player:SetAttribute("Brilla", nil)
	player:SetAttribute("BrillaHasta", nil)
end

local function endWash(player: Player)
	if washes[player] then
		washes[player] = nil
		clearShine(player)
	end
end

local function finishWash(player: Player, token: number)
	local wash = washes[player]
	if not wash or wash.token ~= token or player.Parent == nil then
		return
	end
	local root = rootOf(player)
	if not root or not holds(player, Placer.Tool) or (root.Position - wash.start).Magnitude > Placer.MoveCancel then
		endWash(player)
		ActionAnim.Stop(player, "Batea")
		notify(player, "MINE_WASH_CANCEL")
		return
	end
	local found = roll(Placer.Odds :: any)
	if found == "" then
		endWash(player)
		notify(player, "MINE_PLACER_NOTHING")
		return
	end
	-- Sin lugar en la barra no tiene caso decir "¡Brilla algo!": se perdería.
	if InventoryService.Room(player, found) < 1 then
		endWash(player)
		notify(player, "INVENTORY_FULL")
		return
	end
	wash.phase = "brilla"
	wash.mineral = found
	wash.deadline = os.clock() + Placer.GrabSeconds
	player:SetAttribute("BrillaHasta", Workspace:GetServerTimeNow() + Placer.GrabSeconds)
	player:SetAttribute("Brilla", found)
	ActionAnim.Play(player, "BateaAlzar", Placer.GrabSeconds + 0.3)
	task.delay(Placer.GrabSeconds + Placer.GrabGrace, function()
		if washes[player] == wash and wash.phase == "brilla" then
			endWash(player)
			notify(player, "MINE_PLACER_LOST")
		end
	end)
end

local function onWash(player: Player)
	if washes[player] then
		return
	end
	if isCriminal(player) then
		notify(player, "MINE_CRIMINAL")
		return
	end
	if not holds(player, Placer.Tool) then
		notify(player, "MINE_NEED_BATEA")
		return
	end
	local root = rootOf(player)
	if not root then
		return
	end
	if not poolAt(root.Position, Placer.Margin) then
		notify(player, "MINE_NOT_IN_POOL")
		return
	end
	-- Barra llena: no se gasta una lavada de 6 s para perder lo que salga.
	if not hasRoomForAny(player, Placer.Odds :: any) then
		notify(player, "INVENTORY_FULL")
		return
	end
	washToken += 1
	local token = washToken
	washes[player] = { token = token, start = root.Position, phase = "lavando", mineral = "", deadline = 0 }
	ActionAnim.Play(player, "Batea", Placer.Seconds)
	task.delay(Placer.Seconds, finishWash, player, token)
end

local function onGrab(player: Player)
	local wash = washes[player]
	if not wash or wash.phase ~= "brilla" then
		return
	end
	if os.clock() > wash.deadline + Placer.GrabGrace then
		return -- se lo llevó el agua (lo avisa el task.delay)
	end
	endWash(player)
	local id = wash.mineral
	if InventoryService.Room(player, id) < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	InventoryService.Add(player, id, 1)
	notify(player, "MINE_GOT", { mineral = mineralText(id) })
	ActionAnim.Play(player, "MineralMostrar", 1.1)
end

---------------------------------------------------------------- cantera

type Vein = {
	model: Instance,
	anchor: BasePart,
	prompt: ProximityPrompt,
	mineral: string,
	broken: boolean,
}

type Hold = { vein: Vein, at: number }

local veins: { [Instance]: Vein } = {}
local holding: { [Player]: Hold } = {}

-- Dónde está el [E] de la veta (el centro de la veta, no la pieza que sirvió de
-- ancla, que en un modelo grande puede quedar lejos del centro).
local function veinPosition(vein: Vein): Vector3
	local holder = vein.prompt.Parent
	if holder and holder:IsA("Attachment") then
		return (holder :: Attachment).WorldPosition
	end
	return vein.anchor.Position
end

local function piecesOf(model: Instance): { BasePart }
	local list: { BasePart } = {}
	if model:IsA("BasePart") then
		table.insert(list, model)
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

local function remember(part: BasePart)
	if part:GetAttribute("MinaAlfa") == nil then
		part:SetAttribute("MinaAlfa", part.Transparency)
		part:SetAttribute("MinaChoca", part.CanCollide)
	end
end

local function setShown(part: BasePart, shown: boolean)
	remember(part)
	local alpha = part:GetAttribute("MinaAlfa")
	local collide = part:GetAttribute("MinaChoca")
	part.Transparency = if shown then (if type(alpha) == "number" then alpha else 0) else 1
	part.CanCollide = if shown then collide == true else false
end

-- Muestra la veta con su mineral (o rota, con escombro).
local function paintVein(vein: Vein)
	local specific = false
	for _, piece in piecesOf(vein.model) do
		if string.find(piece.Name, Quarry.MineralWord .. "_", 1, true) then
			specific = true
		end
	end
	local mineral = Mining.MineralsById[vein.mineral]
	for _, piece in piecesOf(vein.model) do
		if piece ~= vein.model then
			local name = piece.Name
			if string.find(name, Quarry.RubbleWord, 1, true) then
				setShown(piece, vein.broken)
			elseif string.find(name, Quarry.MineralWord, 1, true) then
				if specific then
					setShown(piece, not vein.broken and name == Quarry.MineralWord .. "_" .. vein.mineral)
				else
					setShown(piece, not vein.broken)
					if mineral and not vein.broken then
						piece.Color = mineral.Color
						piece.Material = mineral.Material
					end
				end
			end
		end
	end
	vein.model:SetAttribute("Mineral", vein.mineral)
	vein.model:SetAttribute("Rota", vein.broken)
	vein.prompt.Enabled = not vein.broken
	vein.prompt.ObjectText = Strings.Get("MINE_VEIN_OF", { mineral = mineralText(vein.mineral) })
end

local function regrow(vein: Vein)
	vein.broken = false
	vein.mineral = roll(Quarry.Odds :: any)
	paintVein(vein)
end

local function onHoldBegan(player: Player, vein: Vein)
	if vein.broken then
		return
	end
	if isCriminal(player) then
		notify(player, "MINE_CRIMINAL")
		return
	end
	if GameState.Get("Quake") then
		notify(player, "MINE_QUAKE")
		return
	end
	if not holds(player, Quarry.Tool) then
		notify(player, "MINE_NEED_PICO")
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - veinPosition(vein)).Magnitude > Quarry.PromptDistance + 6 then
		return
	end
	-- La veta ya dice qué trae: si no cabe en la barra, no se gastan 8 s.
	if InventoryService.Room(player, vein.mineral) < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	holding[player] = { vein = vein, at = os.clock() }
	-- De frente a la veta, para que el pico y las astillas caigan en ella.
	local target = veinPosition(vein)
	local flat = Vector3.new(target.X, root.Position.Y, target.Z)
	if (flat - root.Position).Magnitude > 0.5 then
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
	-- Con tope de tiempo: si por algo no llega el "soltó el botón", el golpeteo
	-- no se queda para siempre.
	ActionAnim.Play(player, "Picar", Quarry.HoldSeconds + 1.5)
end

local function onHoldEnded(player: Player)
	ActionAnim.Stop(player, "Picar")
end

local function onPick(player: Player, vein: Vein)
	local hold = holding[player]
	holding[player] = nil
	if not hold or hold.vein ~= vein or os.clock() - hold.at < Quarry.HoldSeconds * 0.8 then
		return
	end
	ActionAnim.Stop(player, "Picar")
	if vein.broken then
		notify(player, "MINE_VEIN_EMPTY")
		return
	end
	if GameState.Get("Quake") then
		notify(player, "MINE_QUAKE")
		return
	end
	if isCriminal(player) or not holds(player, Quarry.Tool) then
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - veinPosition(vein)).Magnitude > Quarry.PromptDistance + 6 then
		return
	end
	local id = vein.mineral
	if InventoryService.Room(player, id) < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	vein.broken = true
	paintVein(vein)
	InventoryService.Add(player, id, 1)
	-- Escombro (Maxi, 17-dic): cada golpe deja también 4, que se apilan en 1 casilla
	-- y se venden al local de Cerámica. Si no caben, simplemente no se llevan.
	if Config.Crafts.Enabled then
		InventoryService.Add(player, Config.Crafts.Rubble.Id, Config.Crafts.Rubble.PerStrike)
	end
	notify(player, "MINE_GOT_VEIN", { mineral = mineralText(id) })
	ActionAnim.Play(player, "Recoger", 1.2)
	task.delay(Quarry.RegrowSeconds, function()
		if veins[vein.model] == vein then
			regrow(vein)
		end
	end)
end

local function setupVein(instance: Instance)
	if veins[instance] or not (instance:IsA("Model") or instance:IsA("BasePart")) then
		return
	end
	local anchor: BasePart? = nil
	local center: Vector3
	if instance:IsA("Model") then
		local model = instance :: Model
		anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		center = model:GetBoundingBox().Position
	else
		anchor = instance :: BasePart
		center = (instance :: BasePart).Position
	end
	if not anchor then
		warn(`[Mineria] La veta {instance:GetFullName()} no tiene piezas`)
		return
	end
	local holder: BasePart = anchor
	local attachment = Instance.new("Attachment")
	attachment.Name = "VetaAviso"
	attachment.Parent = holder
	attachment.WorldPosition = center

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "VetaPrompt"
	prompt.ActionText = Strings.Get("MINE_PICK")
	prompt.HoldDuration = Quarry.HoldSeconds
	prompt.MaxActivationDistance = Quarry.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = attachment

	local vein: Vein = {
		model = instance,
		anchor = holder,
		prompt = prompt,
		mineral = roll(Quarry.Odds :: any),
		broken = false,
	}
	veins[instance] = vein
	paintVein(vein)
	prompt.PromptButtonHoldBegan:Connect(function(player)
		onHoldBegan(player, vein)
	end)
	prompt.PromptButtonHoldEnded:Connect(onHoldEnded)
	prompt.Triggered:Connect(function(player)
		onPick(player, vein)
	end)
	instance.Destroying:Connect(function()
		veins[instance] = nil
	end)
end

local function onQuake()
	if not GameState.Get("Quake") then
		return
	end
	for player in holding do
		holding[player] = nil
		ActionAnim.Stop(player, "Picar")
		notify(player, "MINE_QUAKE")
	end
end

---------------------------------------------------------------- pedidos

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	if data.op == "lavar" then
		onWash(player)
	elseif data.op == "tomar" then
		onGrab(player)
	end
end

local function forget(player: Player)
	endWash(player)
	holding[player] = nil
end

---------------------------------------------------------------- pruebas en Studio

local function teleport(player: Player, where: string)
	local root = rootOf(player)
	local at = Placeholders.Point(where)
	if root and at then
		root.CFrame = CFrame.new(at)
	end
end

local function onDevChat(player: Player, message: string)
	local args = string.split(message, " ")
	if args[1] ~= "/mina" then
		return
	end
	local what = args[2] or ""
	if what == "tp" then
		teleport(player, args[3] or "cantera")
	elseif what == "batea" or what == "pico" then
		local id = if what == "batea" then Placer.Tool else Quarry.Tool
		if Config.Agriculture.ItemsById[id] then
			InventoryService.Add(player, id, 1)
		else
			print(`[Dev] Aún no existe el objeto {id} (lo agrega el sistema de pesca en Config.Agriculture.Items)`)
		end
	elseif what == "temblor" then
		local module = script.Parent:FindFirstChild("WeatherService")
		local ok, weather: any = pcall(require, module :: any)
		if ok and type(weather) == "table" and type(weather.Quake) == "function" then
			(weather :: any).Quake()
		end
	elseif Mining.MineralsById[what] then
		InventoryService.Add(player, what, tonumber(args[3]) or 1)
	else
		print("[Dev] /mina tp cantera|pozas|puesto|mercado, /mina batea, /mina pico, /mina temblor, /mina Oro 5")
	end
end

---------------------------------------------------------------- ciclo

function MiningService.Init()
	ensureMineralPieces()
	-- Los minerales deben existir como objetos (los agrega el parche de Agriculture).
	for _, mineral in Mining.Minerals do
		if not Config.Agriculture.ItemsById[mineral.Id] then
			warn(`[Mineria] Falta el objeto {mineral.Id} en Config.Agriculture.Items`)
		end
	end
end

function MiningService.Start()
	Placeholders.Build({
		mineral = Quarry.MineralWord,
		rubble = Quarry.RubbleWord,
		sign = "Letrero_Minerales",
		quarryName = Strings.Get("MINE_QUARRY_NAME"),
		creekName = Strings.Get("MINE_CREEK_NAME"),
	})
	Tagged.Each(Placer.Tag, addPool)
	Tagged.Each(Quarry.Tag, setupVein)
	Net.OnAction("Mineria", onRequest)
	GameState.Changed("Quake"):Connect(onQuake)

	LifeService.NewLife:Connect(forget)
	Players.PlayerRemoving:Connect(forget)
	local function hookCharacter(player: Player)
		player.CharacterRemoving:Connect(function()
			forget(player)
		end)
		if RunService:IsStudio() then
			player.Chatted:Connect(function(message)
				onDevChat(player, message)
			end)
		end
	end
	Players.PlayerAdded:Connect(hookCharacter)
	for _, player in Players:GetPlayers() do
		hookCharacter(player)
	end
end

return MiningService
