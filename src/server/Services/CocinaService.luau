--!strict
-- CocinaService: cocinar en el fogón y vender en los puestos de comida
-- (Max, 14-dic).
--
-- Cocinar:
--   * Fogones: el "Fogon" de cada casa con dueño (lo usa quien puede comer
--     ahí: dueño, llave con permiso de comer o casa abierta para todos) y las
--     piezas con la etiqueta FogonComunal (cualquiera menos Criminales).
--   * [E] en el fogón abre el menú (CocinaController). El cliente pide
--     RequestAction("Cocina", { op = "cocinar", receta = Id }); el servidor
--     revisa que esté junto a un fogón que pueda usar, que traiga los
--     ingredientes y que le quepa lo que sale. Quita los ingredientes y,
--     después de Seconds, le da los platillos. Si se aleja o muere, se
--     cancela y le regresa los ingredientes (si siguen cabiendo).
--   * Atributo "Cocinando" del jugador = Id de la receta, y "CocinandoHasta"
--     = hora del servidor (GetServerTimeNow) en que termina.
--
-- Puestos de comida (Config.Agriculture.Stalls):
--   * Modelos con la etiqueta PuestoComida. El estado se ve en atributos del
--     modelo: Dueno (UserId, 0 = libre), DuenoNombre y Existencias (JSON
--     { Tamal = 4, ... }).
--   * RequestAction("Puesto", { op = "atender" | "dejar" | "surtir" |
--     "retirar" | "comprar", puesto = número, item = Id, n = número }).
--   * Un jugador atiende un puesto a la vez. Al salir del juego el puesto
--     queda libre y lo que tenía se pierde. Lo que surte se vende aunque se
--     aleje; si muere, sigue atendiendo.
--   * Comprar: precio fijo × inflación; el tributo va al Emperador.
--   * Clientes NPC: con menos de Npc.FewPlayers jugadores, cada
--     Npc.EverySeconds un puesto atendido puede vender 1 platillo a la
--     ciudad (más probable con menos jugadores).
--
-- Nopaleras (Config.Agriculture.Nopaleras): modelos o piezas con la
-- etiqueta Nopalera. [E] corta Gives tunas gratis; las partes cuyo nombre
-- lleva "Tunas" se esconden y vuelven tras RegrowSeconds (atributo
-- ConTunas del modelo).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local HouseRules = require(Shared.HouseRules)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local RoleSpawnService = require(script.Parent.RoleSpawnService)

local Agriculture = Config.Agriculture
local Cooking = Agriculture.Cooking
local Stalls = Agriculture.Stalls
local Nopaleras = Agriculture.Nopaleras

local CocinaService = {
	Priority = 80,
}

type Job = {
	recipe: any,
	stove: BasePart,
	token: number,
}

local cooking: { [Player]: Job } = {}
local tokens = 0

---------------------------------------------------------------- fogones

local function itemName(id: string, lower: boolean?): any
	local item = Agriculture.ItemsById[id]
	return if item then Strings.Ref(item.Name, nil, if lower then "lower" else nil) else id
end

-- Pieza del fogón donde va el [E] (y desde donde se mide la distancia).
local function stovePart(stove: Instance): BasePart?
	if stove:IsA("BasePart") then
		return stove
	end
	if stove:IsA("Model") then
		local primary = stove.PrimaryPart
		if primary then
			return primary
		end
		local best: BasePart? = nil
		for _, part in stove:GetDescendants() do
			if part:IsA("BasePart") and (not best or part.Size.Magnitude > best.Size.Magnitude) then
				best = part
			end
		end
		return best
	end
	return nil
end

local function isHouseStove(instance: Instance): boolean
	if not instance:IsA("Model") and not instance:IsA("BasePart") then
		return false
	end
	if not string.find(string.lower(instance.Name), string.lower(Cooking.HouseWord), 1, true) then
		return false
	end
	local parent = instance.Parent
	return parent ~= nil and table.find(Config.Houses.FurnitureFolders, parent.Name) ~= nil
		and HouseRules.HouseOf(instance) ~= nil
end

local function isCommunal(stove: Instance): boolean
	return CollectionService:HasTag(stove, Cooking.CommunalTag)
end

-- ¿Puede este jugador cocinar en este fogón?
local function canUse(player: Player, stove: Instance): (boolean, string?)
	local role = RoleSpawnService.RoleOf(player).Id
	if role == "Criminal" then
		return false, "COOK_NOT_ALLOWED"
	end
	if isCommunal(stove) then
		return true
	end
	local house = HouseRules.HouseOf(stove)
	if not house or HouseRules.Owner(house) == nil then
		return false, "COOK_HOUSE_FREE"
	end
	if not HouseRules.CanEat(house, player.UserId) then
		return false, "COOK_NOT_YOURS"
	end
	return true
end

local stoves: { [Instance]: BasePart } = {}

local function addPrompt(stove: Instance)
	if stoves[stove] then
		return
	end
	local part = stovePart(stove)
	if not part then
		return
	end
	local old = part:FindFirstChild("CocinarAncla")
	if old then
		old:Destroy()
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "CocinarAncla"
	local top = if stove:IsA("Model")
		then (stove :: Model):GetBoundingBox().Position + Vector3.new(0, Cooking.PromptHeight, 0)
		else part.Position + Vector3.new(0, part.Size.Y / 2 + Cooking.PromptHeight, 0)
	anchor.Parent = part -- primero el padre: sin padre, WorldPosition se guarda como posición local
	anchor.WorldPosition = top
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CocinarPrompt"
	Strings.Bind(prompt, "ActionText", "COOK_ACTION")
	Strings.Bind(prompt, "ObjectText", "COOK_OBJECT")
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = Cooking.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = anchor
	stoves[stove] = part
	stove.Destroying:Connect(function()
		stoves[stove] = nil
	end)
end

local function watchInstance(instance: Instance)
	if isHouseStove(instance) then
		addPrompt(instance)
	end
end

-- El fogón más cercano que el jugador pueda usar (o el motivo de que no).
local function nearStove(player: Player): (BasePart?, string?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil, nil
	end
	local best: BasePart? = nil
	local bestDistance = Cooking.MaxDistance
	local reason: string? = "COOK_FAR"
	for stove, part in stoves do
		if part.Parent and part:IsDescendantOf(Workspace) then
			local distance = (part.Position - root.Position).Magnitude
			if distance <= bestDistance then
				local ok, why = canUse(player, stove)
				if ok then
					best, bestDistance = part, distance
				else
					reason = why
				end
			end
		end
	end
	return best, if best then nil else reason
end

local function stopCooking(player: Player)
	cooking[player] = nil
	player:SetAttribute("Cocinando", nil)
	player:SetAttribute("CocinandoHasta", nil)
end

local function refund(player: Player, recipe: any)
	for id, amount in recipe.Needs do
		InventoryService.Add(player, id, amount)
	end
end

local function cook(player: Player, recipeId: any)
	if type(recipeId) ~= "string" then
		return
	end
	local recipe = Agriculture.RecipesById[recipeId]
	if not recipe then
		return
	end
	if cooking[player] then
		Net.Fire(player, "Notify", "COOK_BUSY")
		return
	end
	local stove, why = nearStove(player)
	if not stove then
		Net.Fire(player, "Notify", why or "COOK_FAR")
		return
	end
	for id, amount in recipe.Needs do
		if InventoryService.Count(player, id) < amount then
			Net.Fire(player, "Notify", "COOK_MISSING", { item = itemName(id, true), n = amount })
			return
		end
	end
	-- Lo que sale tiene que caber (contando las casillas que se vacían).
	for id, amount in recipe.Needs do
		InventoryService.Remove(player, id, amount)
	end
	if InventoryService.Room(player, recipe.Gives) < recipe.Count then
		refund(player, recipe)
		Net.Fire(player, "Notify", "COOK_NO_ROOM")
		return
	end
	tokens += 1
	local token = tokens
	cooking[player] = { recipe = recipe, stove = stove, token = token }
	player:SetAttribute("Cocinando", recipe.Id)
	player:SetAttribute("CocinandoHasta", Workspace:GetServerTimeNow() + recipe.Seconds)
	Net.Fire(player, "Notify", "COOK_STARTED", { item = itemName(recipe.Gives, true) })

	task.spawn(function()
		local finish = os.clock() + recipe.Seconds
		while os.clock() < finish do
			task.wait(0.5)
			local job = cooking[player]
			if not job or job.token ~= token or player.Parent ~= Players then
				return
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local far = not (root and root:IsA("BasePart"))
				or (root.Position - stove.Position).Magnitude > Cooking.MaxDistance
			if far or not humanoid or humanoid.Health <= 0 then
				stopCooking(player)
				if humanoid and humanoid.Health > 0 then
					refund(player, recipe)
					Net.Fire(player, "Notify", "COOK_CANCELLED")
				end
				return
			end
		end
		local job = cooking[player]
		if not job or job.token ~= token then
			return
		end
		stopCooking(player)
		local added = InventoryService.Add(player, recipe.Gives, recipe.Count)
		Net.Fire(player, "Notify", "COOK_DONE", { n = added, item = itemName(recipe.Gives, true) })
	end)
end

---------------------------------------------------------------- puestos

type Stall = {
	model: Instance,
	part: BasePart,
	owner: Player?,
	stock: { [string]: number },
	kind: any, -- Stalls.Kinds (o nil = vende todo)
	helper: string?, -- nombre del sirviente del Séquito que lo atiende
}

-- Lista de Strings.Ref: Strings.Get la une con ", " en el idioma de quien la ve.
local function sellsList(stall: Stall): any
	local names = {}
	for _, id in (stall.kind and stall.kind.Sells or {}) do
		table.insert(names, itemName(id, true))
	end
	return names
end

local function sells(stall: Stall, id: string): boolean
	return stall.kind == nil or table.find(stall.kind.Sells, id) ~= nil
end

local stalls: { [number]: Stall } = {}

local function stallTotal(stall: Stall): number
	local total = 0
	for _, count in stall.stock do
		total += count
	end
	return total
end

local function publish(stall: Stall)
	local model = stall.model
	model:SetAttribute("Dueno", if stall.owner then stall.owner.UserId else 0)
	model:SetAttribute("DuenoNombre", if stall.owner then stall.owner.DisplayName else "")
	model:SetAttribute("Existencias", HttpService:JSONEncode(stall.stock))
	local prompt = stall.part:FindFirstChild("PuestoComidaPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		if stall.owner and stall.helper then
			Strings.Bind(prompt, "ObjectText", "STALL_OBJECT_HELPER", { name = stall.owner.DisplayName, helper = stall.helper })
		elseif stall.owner then
			Strings.Bind(prompt, "ObjectText", "STALL_OBJECT_OWNER", { name = stall.owner.DisplayName })
		else
			Strings.Bind(prompt, "ObjectText", "STALL_OBJECT_FREE")
		end
	end
end

local function stallOf(player: Player): Stall?
	for _, stall in stalls do
		if stall.owner == player then
			return stall
		end
	end
	return nil
end

local function release(stall: Stall)
	stall.owner = nil
	stall.helper = nil
	table.clear(stall.stock)
	publish(stall)
end

local function near(player: Player, part: BasePart, distance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and (root.Position - part.Position).Magnitude <= distance
end

local function dishPrice(id: string): number?
	local base = (Stalls.Prices :: any)[id]
	return if type(base) == "number" then EconomyService.Price(base) else nil
end

-- Vende n platillos del puesto. buyer = nil es un cliente NPC (paga la ciudad).
local function sell(stall: Stall, id: string, n: number, buyer: Player?): number
	local owner = stall.owner
	local price = dishPrice(id)
	local have = stall.stock[id] or 0
	if not (owner and price) or have <= 0 then
		return 0
	end
	n = math.min(n, have)
	if buyer == owner then
		return 0 -- para eso está "retirar"
	end
	if buyer then
		n = math.min(n, InventoryService.Room(buyer, id))
		if n <= 0 then
			Net.Fire(buyer, "Notify", "STALL_NO_ROOM")
			return 0
		end
		if not DataService.SpendCacao(buyer, price * n, "Comida") then
			Net.Fire(buyer, "Notify", "STALL_NO_CACAO", { price = price * n })
			return 0
		end
		InventoryService.Add(buyer, id, n)
	end
	stall.stock[id] = have - n
	if stall.stock[id] <= 0 then
		stall.stock[id] = nil
	end
	local net = EconomyService.ApplyTax(owner, price * n)
	DataService.AddCacao(owner, net, "Food stall")
	publish(stall)
	local args = { n = n, item = itemName(id, true), amount = net }
	if buyer then
		Net.Fire(buyer, "Notify", "STALL_BOUGHT", { n = n, item = itemName(id, true), price = price * n })
		if buyer ~= owner then
			Net.Fire(owner, "Notify", "STALL_SOLD", args)
		end
	else
		Net.Fire(owner, "Notify", "STALL_SOLD_NPC", args)
	end
	return n
end

local function onStall(player: Player, data: any)
	if type(data) ~= "table" then
		return
	end
	local stall = stalls[tonumber(data.puesto) or -1]
	if not stall or type(data.op) ~= "string" then
		return
	end
	local op: string = data.op
	local leaving = op == "dejar" -- dejar el puesto se puede desde lejos
	if not leaving and not near(player, stall.part, Stalls.MaxDistance) then
		Net.Fire(player, "Notify", "STALL_FAR")
		return
	end
	if op == "atender" then
		local role = RoleSpawnService.RoleOf(player).Id
		if stall.kind and stall.kind.Soon then
			Net.Fire(player, "Notify", "STALL_SOON")
		elseif (Stalls.ForbiddenRoles :: any)[role] then
			Net.Fire(player, "Notify", "STALL_ROLE")
		elseif stall.owner and stall.owner ~= player then
			Net.Fire(player, "Notify", "STALL_TAKEN", { name = stall.owner.DisplayName })
		elseif stallOf(player) and stallOf(player) ~= stall then
			Net.Fire(player, "Notify", "STALL_ONE")
		else
			stall.owner = player
			publish(stall)
			Net.Fire(player, "Notify", "STALL_YOURS")
		end
	elseif op == "dejar" then
		if stall.owner == player then
			-- Lo que quedaba regresa a su barra (lo que quepa).
			for id, count in stall.stock do
				InventoryService.Add(player, id, count)
			end
			release(stall)
			Net.Fire(player, "Notify", "STALL_LEFT")
		end
	elseif op == "surtir" or op == "retirar" then
		local id = data.item
		local n = math.floor(tonumber(data.n) or 0)
		if stall.owner ~= player or type(id) ~= "string" or not dishPrice(id) or n < 1 then
			return
		end
		if op == "surtir" then
			if not sells(stall, id) then
				Net.Fire(player, "Notify", "STALL_WRONG_DISH", { list = sellsList(stall) })
				return
			end
			n = math.min(n, InventoryService.Count(player, id), Stalls.MaxStock - stallTotal(stall))
			if n <= 0 then
				Net.Fire(player, "Notify", "STALL_FULL", { max = Stalls.MaxStock })
				return
			end
			if InventoryService.Remove(player, id, n) then
				stall.stock[id] = (stall.stock[id] or 0) + n
			end
		else
			n = math.min(n, stall.stock[id] or 0)
			local added = InventoryService.Add(player, id, n)
			stall.stock[id] = (stall.stock[id] or 0) - added
			if stall.stock[id] <= 0 then
				stall.stock[id] = nil
			end
		end
		publish(stall)
	elseif op == "comprar" then
		local id = data.item
		local n = math.clamp(math.floor(tonumber(data.n) or 1), 1, 10)
		if type(id) == "string" then
			sell(stall, id, n, player)
		end
	end
end

-- Letrero con texto (Max, 14-dic): la tabla Puesto_Tabla del comedor lleva el
-- nombre del puesto pintado (SurfaceGui, así se traduce con Strings).
local function signText(model: Instance, kind: any)
	local board = model:FindFirstChild("Puesto_Tabla", true)
	if not (board and board:IsA("BasePart") and kind.Sign) then
		return
	end
	local old = board:FindFirstChild("LetreroTexto")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LetreroTexto"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.MaxDistance = 220
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.86, 0.62)
	label.FontFace = Font.new(Font.fromEnum(Enum.Font.Fondamento).Family, Enum.FontWeight.Bold)
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(130, 30, 20)
	Strings.Bind(label, "Text", kind.Sign, nil, "upper")
	label.Parent = gui
	gui.Parent = board
end

local function addStall(model: Instance)
	local number = tonumber(model:GetAttribute("Puesto"))
	if not number or stalls[number] then
		if not number then
			warn(`[Cocina] {model:GetFullName()} no tiene atributo Puesto`)
		end
		return
	end
	local part = model:FindFirstChild("Puesto_Mostrador", true) or model:FindFirstChild("Mostrador", true) or stovePart(model)
	if not (part and part:IsA("BasePart")) then
		return
	end
	local old = part:FindFirstChild("PuestoComidaPrompt")
	if old then
		old:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PuestoComidaPrompt"
	Strings.Bind(prompt, "ActionText", "STALL_ACTION")
	prompt.MaxActivationDistance = Stalls.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Puesto", number)
	prompt.Parent = part
	local kind = Agriculture.StallKind(model:GetAttribute("Tipo"), number)
	if kind then
		model:SetAttribute("Tipo", kind.Id)
		Strings.Bind(prompt, "ActionText", kind.Name)
		signText(model, kind)
	end
	local stall: Stall = { model = model, part = part, owner = nil, stock = {}, kind = kind }
	stalls[number] = stall
	publish(stall)
end

---------------------------------------------------------------- Séquito

local function numberOf(stall: Stall): number?
	for number, other in stalls do
		if other == stall then
			return number
		end
	end
	return nil
end

-- Puesto que atiende el jugador: número y mostrador (nil si no tiene).
function CocinaService.StallOf(player: Player): (number?, BasePart?)
	local stall = stallOf(player)
	if not stall then
		return nil, nil
	end
	return numberOf(stall), stall.part
end

-- Pasa al puesto del jugador los platillos de su barra que ese puesto vende
-- (hasta llenarlo). Devuelve cuántos pasó.
function CocinaService.SupplyFor(player: Player): number
	local stall = stallOf(player)
	if not stall then
		return 0
	end
	local moved = 0
	for _, id in (stall.kind and stall.kind.Sells or {}) do
		local n = math.min(InventoryService.Count(player, id), Stalls.MaxStock - stallTotal(stall))
		if n > 0 and dishPrice(id) and InventoryService.Remove(player, id, n) then
			stall.stock[id] = (stall.stock[id] or 0) + n
			moved += n
		end
	end
	if moved > 0 then
		publish(stall)
	end
	return moved
end

-- Lo que queda en el puesto del jugador (platillos en total).
function CocinaService.StockOf(player: Player): number
	local stall = stallOf(player)
	return if stall then stallTotal(stall) else 0
end

-- Un sirviente que atiende el puesto le vende 1 platillo a un cliente de la
-- ciudad (paga la ciudad; el tributo igual). true si vendió.
function CocinaService.SellToCity(player: Player): boolean
	local stall = stallOf(player)
	if not stall or stallTotal(stall) <= 0 then
		return false
	end
	local ids = {}
	for id in stall.stock do
		table.insert(ids, id)
	end
	return sell(stall, ids[math.random(1, #ids)], 1, nil) > 0
end

-- Nombre del sirviente que atiende el puesto del jugador (nil = nadie); sale en el [E].
function CocinaService.SetHelper(player: Player, name: string?)
	local stall = stallOf(player)
	if stall and stall.helper ~= name then
		stall.helper = name
		publish(stall)
	end
end

-- Clientes NPC de verdad (MarketNpcService, 16-dic): los NPC del mercado
-- caminan hasta el mostrador y compran 1 platillo.
function CocinaService.NpcStalls(): { { number: number, part: BasePart, model: Instance } }
	local list = {}
	for number, stall in stalls do
		if stall.part:IsDescendantOf(Workspace) then
			table.insert(list, { number = number, part = stall.part, model = stall.model })
		end
	end
	return list
end

-- true si el puesto tiene dueño y algo que vender (los NPC prefieren esos).
function CocinaService.NpcActive(number: number): boolean
	local stall = stalls[number]
	return stall ~= nil and stall.owner ~= nil and stallTotal(stall) > 0
end

-- Un cliente NPC compra 1 platillo (paga la ciudad; el tributo igual). true si vendió.
function CocinaService.NpcBuy(number: number): boolean
	local stall = stalls[number]
	if not stall or not stall.owner or stallTotal(stall) <= 0 then
		return false
	end
	local ids = {}
	for id in stall.stock do
		table.insert(ids, id)
	end
	return sell(stall, ids[math.random(1, #ids)], 1, nil) > 0
end

---------------------------------------------------------------- clientes NPC

local function npcLoop()
	while true do
		task.wait(Stalls.Npc.EverySeconds)
		local players = #Players:GetPlayers()
		if players < Stalls.Npc.FewPlayers then
			local chance = (Stalls.Npc.FewPlayers - players) / Stalls.Npc.FewPlayers
			for _, stall in stalls do
				if stall.owner and stallTotal(stall) > 0 and math.random() < chance then
					local ids = {}
					for id in stall.stock do
						table.insert(ids, id)
					end
					sell(stall, ids[math.random(1, #ids)], 1, nil)
				end
			end
		end
	end
end

---------------------------------------------------------------- nopaleras

local function fruitParts(nopalera: Instance): { BasePart }
	local parts = {}
	local list: { Instance } = if nopalera:IsA("BasePart") then { nopalera } else nopalera:GetDescendants()
	for _, item in list do
		if item:IsA("BasePart") and string.find(item.Name, Nopaleras.FruitWord, 1, true) then
			table.insert(parts, item)
		end
	end
	return parts
end

local function setFruit(nopalera: Instance, visible: boolean)
	nopalera:SetAttribute("ConTunas", visible)
	for _, part in fruitParts(nopalera) do
		if part ~= nopalera then
			local saved = part:GetAttribute("TunasAlfa")
			if saved == nil then
				part:SetAttribute("TunasAlfa", part.Transparency)
				saved = part.Transparency
			end
			part.Transparency = if visible then saved :: number else 1
		end
	end
end

local nopaleras: { [Instance]: boolean } = {}

local function addNopalera(nopalera: Instance)
	if nopaleras[nopalera] then
		return
	end
	local part: BasePart? = nil
	local top: Vector3
	if nopalera:IsA("Model") then
		local model = nopalera :: Model
		part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		-- A media altura de la planta: se ve al acercarse por cualquier lado.
		top = model:GetBoundingBox().Position
	elseif nopalera:IsA("BasePart") then
		local single = nopalera :: BasePart
		part = single
		top = single.Position + Vector3.new(0, Nopaleras.PromptHeight, 0)
	else
		return
	end
	if not part then
		return
	end
	local holder: BasePart = part
	nopaleras[nopalera] = true
	local anchor = Instance.new("Attachment")
	anchor.Name = "NopalAncla"
	anchor.Parent = holder
	anchor.WorldPosition = top
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "NopalPrompt"
	Strings.Bind(prompt, "ActionText", "NOPAL_ACTION")
	Strings.Bind(prompt, "ObjectText", "NOPAL_OBJECT")
	prompt.HoldDuration = Nopaleras.HoldSeconds
	prompt.MaxActivationDistance = Nopaleras.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	setFruit(nopalera, true)

	prompt.Triggered:Connect(function(player)
		if nopalera:GetAttribute("ConTunas") == false then
			Net.Fire(player, "Notify", "NOPAL_EMPTY")
			return
		end
		if InventoryService.Room(player, "Tuna") < 1 then
			Net.Fire(player, "Notify", "NOPAL_NO_ROOM")
			return
		end
		local n = math.min(Nopaleras.Gives, InventoryService.Room(player, "Tuna"))
		local added = InventoryService.Add(player, "Tuna", n)
		if added > 0 then
			Net.Fire(player, "Notify", "NOPAL_GOT", { n = added })
			setFruit(nopalera, false)
			prompt.Enabled = false
			task.delay(Nopaleras.RegrowSeconds, function()
				if nopalera.Parent then
					setFruit(nopalera, true)
					prompt.Enabled = true
				end
			end)
		end
	end)
	nopalera.Destroying:Connect(function()
		nopaleras[nopalera] = nil
	end)
end

---------------------------------------------------------------- arranque

function CocinaService.Start()
	Net.OnAction("Cocina", function(player, data)
		if type(data) == "table" and data.op == "cocinar" then
			cook(player, data.receta)
		end
	end)
	Net.OnAction("Puesto", onStall)

	Tagged.Each(Cooking.CommunalTag, addPrompt)
	local houses = HouseRules.Folder()
	if houses then
		for _, instance in houses:GetDescendants() do
			watchInstance(instance)
		end
		houses.DescendantAdded:Connect(watchInstance)
	end

	Tagged.Each(Stalls.Tag, addStall)

	Players.PlayerRemoving:Connect(function(player)
		cooking[player] = nil
		local stall = stallOf(player)
		if stall then
			release(stall)
		end
	end)
	task.spawn(npcLoop)

	Tagged.Each(Nopaleras.Tag, addNopalera)
end

return CocinaService
