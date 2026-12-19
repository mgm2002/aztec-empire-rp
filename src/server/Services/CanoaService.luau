--!strict
-- CanoaService: la canoa personal (Maxi, 15-dic: "50 cacao en los embarcaderos").
--
--   * Cada Model "Embarcadero" del terreno (TenochtitlanDetalles) tiene un [E]
--     "Canoa personal". El menú (CanoaMenuController) deja comprarla por
--     Config.Canoes.Personal.Price cacao, una sola vez en el servidor (el
--     cacao va al Emperador, como el del barquero), y traerla gratis a
--     cualquier otro embarcadero.
--   * La canoa sale en el agua junto al muelle y el dueño queda sentado de
--     remero. Cabe 1 pasajero, que sube con su [E] "Subir". Solo el dueño
--     rema (asiento "Remero"); el cliente del remero lleva la física
--     (CanoaController + Shared.BoatDrive) y el servidor le da el control
--     de la red.
--   * Solo hay una por jugador. Se guarda sola si el dueño se va, muere o no
--     hay nadie a bordo durante Personal.IdleSeconds. Una canoa que queda
--     fuera del agua vuelve al último lugar bueno.
--
-- El cliente pide RequestAction("Canoa", { op = "obtener", dock = <la pieza del embarcadero> }).
-- Atributo del jugador: CanoaPropia (true si ya la compró).
--
-- Comandos de prueba (solo Studio): /canoa  (te da una canoa donde estás, si hay agua)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ActionAnim = require(Shared.ActionAnim)
local BoatDrive = require(Shared.BoatDrive)
local Canoes = require(Shared.Config.Canoes)
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local CanoeModels = require(script.Parent.Parent.Util.CanoeModels)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local Personal = Canoes.Personal

local CanoaService = {
	Priority = 70,
}

type Entry = {
	owner: Player,
	built: CanoeModels.Built,
	driver: Player?,
	rowing: boolean,
	lastUsed: number,
	lastGood: CFrame,
	badSince: number?,
}

type Dock = { deck: BasePart, inner: number }

local owned: { [Player]: boolean } = {}
local entries: { [Player]: Entry } = {}
local docks: { [BasePart]: Dock } = {}
local folder: Folder? = nil

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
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

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

local function canoeFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = "Canoas_Personales"
	created.Parent = Workspace
	folder = created
	return created
end

-- Aguas del Emperador (Canal Imperial y jardín): ahí no se ofrecen canoas.
local function isImperial(position: Vector3): boolean
	local fishing = (Config :: any).Fishing
	local boxes = if fishing then fishing.ImperialWaters else nil
	if type(boxes) ~= "table" then
		return false
	end
	for _, box in boxes do
		local low, high = box.Min, box.Max
		if
			position.X >= low.X
			and position.X <= high.X
			and position.Y >= low.Y
			and position.Y <= high.Y
			and position.Z >= low.Z
			and position.Z <= high.Z
		then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- canoa en el agua

local function stopRowing(entry: Entry)
	if entry.rowing and entry.driver then
		ActionAnim.Stop(entry.driver, "Remar")
	end
	entry.rowing = false
end

local function destroyCanoe(player: Player)
	local entry = entries[player]
	if not entry then
		return
	end
	entries[player] = nil
	stopRowing(entry)
	for _, seat in entry.built.seats do
		local occupant = seat.Occupant
		if occupant then
			occupant.Sit = false
		end
	end
	entry.built.model:Destroy()
end

local function setupSeat(entry: Entry, seat: Seat)
	local role = seat:GetAttribute("Rol")
	local attachment = Instance.new("Attachment")
	attachment.Name = "CanoaAviso"
	attachment.Position = Vector3.new(0, 2, 0)
	attachment.Parent = seat
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CanoaAsiento"
	Strings.Bind(prompt, "ActionText", if role == "Remero" then "CANOA_ROW" else "CANOA_RIDE")
	Strings.Bind(prompt, "ObjectText", "CANOA_OBJECT", { owner = entry.owner.DisplayName })
	prompt.MaxActivationDistance = Personal.SeatDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = attachment

	prompt.Triggered:Connect(function(player: Player)
		if seat.Occupant then
			return
		end
		local humanoid = humanoidOf(player)
		local root = rootOf(player)
		if not humanoid or not root or humanoid.SeatPart then
			return
		end
		if (root.Position - seat.Position).Magnitude > Personal.SeatDistance + 5 then
			return
		end
		if role == "Remero" and player ~= entry.owner then
			notify(player, "CANOA_NOT_YOURS", { owner = entry.owner.DisplayName })
			return
		end
		CanoeModels.Sit(seat, humanoid)
	end)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = seat.Occupant
		prompt.Enabled = humanoid == nil
		entry.lastUsed = os.clock()
		if role ~= "Remero" then
			return
		end
		local character = if humanoid then humanoid.Parent else nil
		local rider = if character and character:IsA("Model") then Players:GetPlayerFromCharacter(character) else nil
		local hull = entry.built.hull
		if rider and rider == entry.owner then
			entry.driver = rider
			pcall(function()
				hull:SetNetworkOwner(rider)
			end)
			notify(rider, "CANOA_CONTROLS")
		elseif humanoid then
			-- Sentado ahí sin ser el dueño: se baja.
			humanoid.Sit = false
		else
			stopRowing(entry)
			entry.driver = nil
			pcall(function()
				hull:SetNetworkOwner(nil)
			end)
			BoatDrive.Idle(entry.built.boat)
		end
	end)
end

-- Pone la canoa del jugador en `cframe` (la anterior se guarda). Sienta al dueño de remero.
local function spawnCanoe(player: Player, cframe: CFrame, board: boolean): Entry
	destroyCanoe(player)
	local built = CanoeModels.Build("Personal", cframe, canoeFolder())
	built.model.Name = `Canoa_{player.Name}`
	built.model:SetAttribute("Dueno", player.UserId)
	local entry: Entry = {
		owner = player,
		built = built,
		driver = nil,
		rowing = false,
		lastUsed = os.clock(),
		lastGood = cframe,
		badSince = nil,
	}
	entries[player] = entry
	pcall(function()
		built.hull:SetNetworkOwner(nil)
	end)
	BoatDrive.Idle(built.boat)
	for _, seat in built.seats do
		setupSeat(entry, seat)
	end
	if board then
		local humanoid = humanoidOf(player)
		local first = built.seats[1]
		if humanoid and first and not humanoid.SeatPart then
			task.defer(function()
				if entries[player] == entry and humanoid.Parent and not humanoid.SeatPart then
					CanoeModels.Sit(first, humanoid)
				end
			end)
		end
	end
	return entry
end

---------------------------------------------------------------- pedir la canoa

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or data.op ~= "obtener" then
		return
	end
	local deck = data.dock
	local dock = if typeof(deck) == "Instance" then docks[deck :: BasePart] else nil
	if not dock then
		return
	end
	local root = rootOf(player)
	if not root or (root.Position - dock.deck.Position).Magnitude > Personal.MaxDistance then
		notify(player, "CANOA_TOO_FAR")
		return
	end
	local role = RoleSpawnService.RoleOf(player)
	if role and Personal.ForbiddenRoles[role.Id] then
		notify(player, "CANOA_CRIMINAL")
		return
	end
	local humanoid = humanoidOf(player)
	if humanoid and humanoid.SeatPart then
		return
	end

	local berth = CanoeModels.FindBerth(dock.deck.Position, Personal.Spec, dock.inner, nil)
	if not berth then
		notify(player, "CANOA_NO_WATER")
		return
	end

	if not owned[player] then
		local price = EconomyService.Price(Personal.Price)
		local emperor = EconomyService.GetEmperor()
		local paid = if Personal.PayToEmperor
				and emperor
				and emperor ~= player
			then DataService.TransferCacao(player, emperor, price, "Canoa")
			else DataService.SpendCacao(player, price, "Canoa")
		if not paid then
			notify(player, "NOT_ENOUGH_CACAO")
			return
		end
		owned[player] = true
		player:SetAttribute("CanoaPropia", true)
		notify(player, "CANOA_BOUGHT")
	else
		notify(player, "CANOA_BROUGHT")
	end
	spawnCanoe(player, berth, true)
end

---------------------------------------------------------------- embarcaderos

local function setupDock(instance: Instance)
	local deck: BasePart? = nil
	if instance:IsA("Model") then
		deck = instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true)
	elseif instance:IsA("BasePart") then
		deck = instance
	end
	if not deck or docks[deck] or isImperial(deck.Position) then
		return
	end
	docks[deck] = { deck = deck, inner = math.min(deck.Size.X, deck.Size.Z) / 2 }
	local attachment = Instance.new("Attachment")
	attachment.Name = "CanoaAviso"
	attachment.Position = Vector3.new(0, 3, 0)
	attachment.Parent = deck
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CanoaPrompt"
	Strings.Bind(prompt, "ActionText", "CANOA_ACTION")
	Strings.Bind(prompt, "ObjectText", "CANOA_DOCK")
	prompt.MaxActivationDistance = Personal.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	-- Tecla F: en el muelle del mercado también está el barquero (E).
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.Parent = attachment
end

---------------------------------------------------------------- ciclo

local function tick(now: number)
	for player, entry in entries do
		local built = entry.built
		if not built.model.Parent then
			entries[player] = nil
			continue
		end
		local velocity = built.hull.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude

		-- Remar: el remero mueve los brazos mientras avanza.
		local driver = entry.driver
		if driver then
			local moving = speed > 1.2
			if moving and not entry.rowing then
				ActionAnim.Play(driver, "Remar")
				entry.rowing = true
			elseif not moving and entry.rowing then
				stopRowing(entry)
			end
		end
		local sound = built.root:FindFirstChild("Remo")
		if sound and sound:IsA("Sound") then
			sound.Volume = math.clamp(speed / built.boat.spec.MaxSpeed, 0, 1) * 0.45
			if speed > 1.5 and not sound.Playing then
				sound:Play()
			elseif speed <= 1.5 and sound.Playing then
				sound:Stop()
			end
		end

		-- Siempre sobre el agua: si se sale, vuelve al último lugar bueno.
		local position = built.root.Position
		local water = BoatDrive.WaterY(position.X, position.Z, position.Y)
		if water and math.abs(position.Y - water) < 4 then
			entry.lastGood = built.root.CFrame
			entry.badSince = nil
		elseif not entry.badSince then
			entry.badSince = now
		elseif now - entry.badSince > 3 then
			entry.badSince = nil
			built.model:PivotTo(entry.lastGood)
			built.hull.AssemblyLinearVelocity = Vector3.zero
			if driver then
				notify(driver, "CANOA_BACK_ON_WATER")
			end
		end

		-- Sin nadie a bordo mucho tiempo: se guarda.
		local occupied = false
		for _, seat in built.seats do
			if seat.Occupant then
				occupied = true
			end
		end
		if occupied then
			entry.lastUsed = now
		elseif now - entry.lastUsed > Personal.IdleSeconds then
			destroyCanoe(player)
		end
	end
end

local function tagDocks()
	local details = Workspace:WaitForChild(Canoes.DockFolder, 30)
	if not details then
		warn("[Canoa] No encuentro Workspace." .. Canoes.DockFolder .. ": no hay embarcaderos con canoa")
		return
	end
	local count = 0
	for _, item in details:GetDescendants() do
		if item.Name == Canoes.DockName and item:IsA("Model") then
			CollectionService:AddTag(item, Canoes.DockTag)
			count += 1
		end
	end
	print(`[Canoa] {count} embarcaderos con canoa personal`)
end

function CanoaService.Start()
	Net.OnAction("Canoa", onRequest)
	task.spawn(tagDocks)
	Tagged.Each(Canoes.DockTag, setupDock)

	task.spawn(function()
		while true do
			task.wait(0.25)
			tick(os.clock())
		end
	end)

	local function hook(player: Player)
		player.CharacterRemoving:Connect(function()
			destroyCanoe(player)
		end)
		if RunService:IsStudio() then
			player.Chatted:Connect(function(message: string)
				local lowered = string.lower(message)
				if lowered == "/canoa embarcadero" then
					-- Prueba: te lleva al embarcadero (a ras del agua) más cercano.
					local here = rootOf(player)
					if here then
						local best: BasePart? = nil
						local bestDistance = math.huge
						for deck in docks do
							local flat =
								Vector3.new(deck.Position.X - here.Position.X, 0, deck.Position.Z - here.Position.Z)
							if math.abs(deck.Position.Y - Canoes.WaterY) < 4 and flat.Magnitude < bestDistance then
								best, bestDistance = deck, flat.Magnitude
							end
						end
						if best then
							here.CFrame = best.CFrame + Vector3.new(0, best.Size.Y / 2 + 4, 0)
							print(
								`[Canoa] Te llevé al embarcadero {best:GetFullName()} ({math.floor(bestDistance)} studs)`
							)
						end
					end
					return
				end
				if lowered == "/canoa donde" then
					-- Prueba: dónde está todo (sale en la Salida).
					local here = rootOf(player)
					local humanoid = humanoidOf(player)
					print(
						`[Canoa] tú: {if here then here.Position else "?"}, asiento: {if humanoid
								and humanoid.SeatPart
							then humanoid.SeatPart:GetFullName()
							else "ninguno"}`
					)
					for owner, entry in entries do
						local hull = entry.built.hull
						local owner2 = hull:GetNetworkOwner()
						print(
							`[Canoa] canoa de {owner.Name}: {entry.built.root.Position}, mira {entry.built.root.CFrame.LookVector}, velocidad {hull.AssemblyLinearVelocity.Magnitude}, conductor {if entry.driver
								then entry.driver.Name
								else "nadie"}, dueño de red {if owner2 then owner2.Name else "servidor"}, masa {hull.AssemblyMass}`
						)
					end
					local ferry = Workspace:FindFirstChild("Canoa_Comercio_Barquero")
					local ferryModel = ferry and ferry:FindFirstChildOfClass("Model")
					if ferryModel then
						local pivot = ferryModel:GetPivot().Position
						print(`[Canoa] canoa de comercio: {pivot}`)
					end
					return
				end
				if lowered ~= "/canoa" then
					return
				end
				local root = rootOf(player)
				if not root then
					return
				end
				local berth = CanoeModels.FindBerth(root.Position, Personal.Spec, 2, root.CFrame.LookVector)
				if berth then
					owned[player] = true
					player:SetAttribute("CanoaPropia", true)
					spawnCanoe(player, berth, true)
				else
					notify(player, "CANOA_NO_WATER")
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		destroyCanoe(player)
		owned[player] = nil
	end)
end

return CanoaService
