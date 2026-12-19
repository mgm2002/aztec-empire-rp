--!strict
-- InventoryService: lo que trae cada jugador en la barra de objetos.
--
-- Reglas (Max, 12-dic):
--   * Cada objeto ocupa una casilla de la barra (Config.Agriculture.InventorySlots)
--     y se apila hasta su Stack. La canasta (Config.Economy.Basket, se compra en el
--     local de Herramientas) suma casillas hasta que muera el jugador (17-dic).
--   * Lo que está en la casilla elegida es lo que tienes "en la mano": se ve
--     en el personaje (una Tool hecha con la pieza de ServerStorage.Agricultura.Objetos).
--   * Al morir se pierde todo menos el cacao. Al salir del juego también
--     (solo el cacao y la sabiduría se guardan).
--   * Cada vida empieza con Config.Agriculture.StartItems, cada objeto en su
--     casilla fija: antorcha en la 1 y coa en la 2 (Maxi, 15-dic).
--   * La comida se come con clic teniéndola en la mano.
--
-- El cliente elige casilla con RequestAction("Sostener", número). Nunca
-- manda objetos ni cantidades.
--
-- API:
--   InventoryService.Add(player, "Semilla_Maiz", 5)  --> cuántos sí cupieron
--   InventoryService.Remove(player, "Costal_Maiz", 2) --> true si tenía y los quitó
--   InventoryService.Count(player, "Coa")             --> número
--   InventoryService.Room(player, "Costal_Maiz")      --> cuántos caben todavía
--   InventoryService.Held(player)                     --> Item de Config o nil
--   InventoryService.Clear(player)
--   InventoryService.Slots(player)                    --> casillas que tiene ahora
--   InventoryService.HasBasket(player)                --> true si ya compró la canasta
--   InventoryService.GrantBasket(player)              --> true si la puso (false si ya tenía)
--   InventoryService.OnUse("Jewel", function(player, item) ... end)
--       --> qué pasa al dar clic con un objeto de ese Kind en la mano (la comida
--           se come sola; los demás Kind se registran aquí, p. ej. la joya del Noble)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Inventory = require(Shared.Inventory)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local LifeService = require(script.Parent.LifeService)

local Agriculture = Config.Agriculture
local BASE_SLOTS = Agriculture.InventorySlots
local EAT_COOLDOWN = 1

local InventoryService = {
	Priority = 60,
}

type Stack = Inventory.Stack
type State = {
	slots: { [number]: Stack },
	held: number,
	tool: Tool?,
	lastEat: number,
	extra: number, -- casillas de la canasta (0 si no la tiene)
}

local states: { [Player]: State } = {}
local useHandlers: { [string]: (Player, any) -> () } = {}

local function templatesFolder(): Instance?
	local root = ServerStorage:FindFirstChild("Agricultura")
	return root and root:FindFirstChild("Objetos")
end

local function slotsOf(state: State): number
	return BASE_SLOTS + state.extra
end

local function sync(player: Player, state: State)
	player:SetAttribute(Inventory.Attribute, Inventory.Encode(state.slots))
	player:SetAttribute(Inventory.HeldAttribute, state.held)
	player:SetAttribute(Inventory.SlotsAttribute, slotsOf(state))
end

local function heldStack(state: State): Stack?
	return if state.held > 0 then state.slots[state.held] else nil
end

---------------------------------------------------------------- en la mano

local function dropTool(state: State)
	local tool = state.tool
	state.tool = nil
	if tool then
		tool:Destroy()
	end
end

local function eat(player: Player, state: State)
	local stack = heldStack(state)
	local item = stack and Agriculture.ItemsById[stack.Id]
	if stack and item and item.Kind ~= "Food" then
		local handler = useHandlers[item.Kind]
		if handler then
			local now = os.clock()
			if now - state.lastEat >= EAT_COOLDOWN then
				state.lastEat = now
				handler(player, item)
			end
		end
		return
	end
	if not (stack and item and item.Kind == "Food") then
		return
	end
	local now = os.clock()
	if now - state.lastEat < EAT_COOLDOWN then
		return
	end
	state.lastEat = now
	InventoryService.Remove(player, stack.Id, 1)
	if item.Hunger then
		LifeService.AddNeed(player, "Hunger", item.Hunger)
	end
	if item.Thirst then
		LifeService.AddNeed(player, "Thirst", item.Thirst)
	end
	Net.Fire(player, "Notify", "FOOD_EATEN", { item = string.lower(Strings.Get(item.Name)) })
end

-- Pone en la mano del personaje la pieza del objeto elegido.
local function refreshTool(player: Player, state: State)
	local stack = heldStack(state)
	local current = state.tool
	if current and stack and current:GetAttribute("Objeto") == stack.Id and current.Parent == player.Character then
		return
	end
	dropTool(state)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local item = stack and Agriculture.ItemsById[stack.Id]
	local folder = templatesFolder()
	local template = item and folder and folder:FindFirstChild(item.Model)
	if not (character and humanoid and humanoid.Health > 0 and item and template and template:IsA("BasePart")) then
		return
	end

	local handle = template:Clone()
	handle.Name = "Handle"
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true

	local tool = Instance.new("Tool")
	tool.Name = item.Id
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Objeto", item.Id)
	-- La coa se lleva parada como bastón (probado en Studio: con el giro de
	-- -90° en X salía acostada hacia el frente); lo demás se carga al frente.
	-- Una pieza con atributo Grip (CFrame) dice ella misma cómo se agarra
	-- (la antorcha de Shared.Torch).
	local grip = template:GetAttribute("Grip")
	if typeof(grip) == "CFrame" then
		tool.Grip = grip
	elseif item.Kind == "Tool" then
		tool.Grip = CFrame.new(0, handle.Size.Y * 0.2, 0)
	else
		tool.Grip = CFrame.new(0, 0, -handle.Size.Z * 0.25)
	end
	handle.Parent = tool
	tool.Activated:Connect(function()
		eat(player, state)
	end)
	-- Si el personaje suelta la Tool por su cuenta (p. ej. Backspace),
	-- se deja de sostener el objeto.
	tool.AncestryChanged:Connect(function()
		if state.tool == tool and tool.Parent ~= player.Character then
			local toBackpack = tool:IsDescendantOf(player)
			state.tool = nil
			task.defer(tool.Destroy, tool)
			if toBackpack and states[player] == state and state.held ~= 0 then
				state.held = 0
				sync(player, state)
			end
		end
	end)
	state.tool = tool
	tool.Parent = character
end

local function setHeld(player: Player, state: State, index: number)
	state.held = index
	sync(player, state)
	refreshTool(player, state)
end

local function onHold(player: Player, index: any)
	local state = states[player]
	if not state or type(index) ~= "number" or index ~= index then
		return
	end
	index = math.floor(index)
	if index < 0 or index > slotsOf(state) then
		return
	end
	setHeld(player, state, index)
end

---------------------------------------------------------------- API

function InventoryService.Count(player: Player, id: string): number
	local state = states[player]
	local total = 0
	if state then
		for _, stack in state.slots do
			if stack.Id == id then
				total += stack.Count
			end
		end
	end
	return total
end

function InventoryService.Room(player: Player, id: string): number
	local state = states[player]
	local item = Agriculture.ItemsById[id]
	if not (state and item) then
		return 0
	end
	local room = 0
	for index = 1, slotsOf(state) do
		local stack = state.slots[index]
		if not stack then
			room += item.Stack
		elseif stack.Id == id then
			room += math.max(0, item.Stack - stack.Count)
		end
	end
	return room
end

function InventoryService.Add(player: Player, id: string, amount: number): number
	local state = states[player]
	local item = Agriculture.ItemsById[id]
	if not (state and item) or type(amount) ~= "number" or amount < 1 then
		return 0
	end
	local left = math.floor(amount)
	-- Primero completa las casillas que ya tienen ese objeto, luego usa vacías.
	local total = slotsOf(state)
	for index = 1, total do
		local stack = state.slots[index]
		if left > 0 and stack and stack.Id == id and stack.Count < item.Stack then
			local put = math.min(left, item.Stack - stack.Count)
			stack.Count += put
			left -= put
		end
	end
	for index = 1, total do
		if left > 0 and not state.slots[index] then
			local put = math.min(left, item.Stack)
			state.slots[index] = { Id = id, Count = put }
			left -= put
		end
	end
	local added = math.floor(amount) - left
	if added > 0 then
		sync(player, state)
		refreshTool(player, state)
	end
	return added
end

function InventoryService.Remove(player: Player, id: string, amount: number): boolean
	local state = states[player]
	if not state or type(amount) ~= "number" or amount < 1 then
		return false
	end
	amount = math.floor(amount)
	if InventoryService.Count(player, id) < amount then
		return false
	end
	-- Quita primero de la casilla en la mano, luego de las demás (de la última a la primera).
	local order = { state.held }
	for index = slotsOf(state), 1, -1 do
		if index ~= state.held then
			table.insert(order, index)
		end
	end
	local left = amount
	for _, index in order do
		local stack = state.slots[index]
		if left > 0 and stack and stack.Id == id then
			local take = math.min(left, stack.Count)
			stack.Count -= take
			left -= take
			if stack.Count <= 0 then
				state.slots[index] = nil
			end
		end
	end
	sync(player, state)
	refreshTool(player, state)
	return true
end

-- Objeto en la mano (definición de Config.Agriculture.Items) o nil.
function InventoryService.Held(player: Player): any
	local state = states[player]
	local stack = state and heldStack(state)
	return if stack then Agriculture.ItemsById[stack.Id] else nil
end

-- Registra qué hace el clic con un objeto de ese Kind en la mano (no comida).
function InventoryService.OnUse(kind: string, handler: (Player, any) -> ())
	useHandlers[kind] = handler
end

function InventoryService.Slots(player: Player): number
	local state = states[player]
	return if state then slotsOf(state) else BASE_SLOTS
end

function InventoryService.HasBasket(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.extra > 0
end

-- Pone la canasta (+Config.Economy.Basket.Extra casillas) hasta la próxima vida.
-- Quien la cobra es el local de Herramientas (ToolShopService). Devuelve false si
-- ya la tiene. Para que la canasta sobreviva a la muerte, no reiniciar
-- state.extra en LifeService.NewLife (abajo) y guardarla en el perfil.
function InventoryService.GrantBasket(player: Player): boolean
	local state = states[player]
	if not state or state.extra > 0 then
		return false
	end
	state.extra = Config.Economy.Basket.Extra
	sync(player, state)
	return true
end

function InventoryService.Clear(player: Player)
	local state = states[player]
	if not state then
		return
	end
	table.clear(state.slots)
	state.held = 0
	dropTool(state)
	sync(player, state)
end

---------------------------------------------------------------- ciclo

-- Lo que trae todo jugador al nacer (si ya lo tiene, no se repite), cada
-- objeto en su casilla fija si está libre; si no, en la primera libre.
type StartItem = { Id: string, Count: number, Slot: number? }

local function giveStartItems(player: Player)
	local state = states[player]
	if not state then
		return
	end
	for _, entry: StartItem in Agriculture.StartItems :: { StartItem } do
		local item = Agriculture.ItemsById[entry.Id]
		local missing = entry.Count - InventoryService.Count(player, entry.Id)
		if item and missing > 0 then
			local slot = entry.Slot
			if slot and slot >= 1 and slot <= slotsOf(state) and not state.slots[slot] then
				local put = math.min(missing, item.Stack)
				state.slots[slot] = { Id = entry.Id, Count = put }
				missing -= put
			end
			if missing > 0 then
				InventoryService.Add(player, entry.Id, missing)
			end
		end
	end
	sync(player, state)
	refreshTool(player, state)
end

local function onPlayerAdded(player: Player)
	local state: State = { slots = {}, held = 0, tool = nil, lastEat = 0, extra = 0 }
	states[player] = state
	sync(player, state)
	giveStartItems(player)
	player.CharacterAdded:Connect(function()
		-- Personaje nuevo sin morir (cambio de rol): vuelve a poner el objeto en la mano.
		task.defer(function()
			if states[player] == state then
				refreshTool(player, state)
			end
		end)
	end)
end

function InventoryService.Init()
	-- Copia de las piezas para que el cliente dibuje los iconos de la barra.
	local folder = templatesFolder()
	if folder and not ReplicatedStorage:FindFirstChild("ObjetosVista") then
		local view = Instance.new("Folder")
		view.Name = "ObjetosVista"
		for _, piece in folder:GetChildren() do
			if piece:IsA("BasePart") then
				local copy = piece:Clone()
				copy.Anchored = true
				copy.CanCollide = false
				copy.Parent = view
			end
		end
		view.Parent = ReplicatedStorage
	elseif not folder then
		warn("[Inventario] No está ServerStorage.Agricultura.Objetos: los objetos no se verán en la mano")
	end
end

function InventoryService.Start()
	Net.OnAction("Sostener", onHold)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		if not states[player] then
			onPlayerAdded(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		if state then
			dropTool(state)
		end
		states[player] = nil
	end)
	-- Al morir se pierde todo menos el cacao (empieza una vida nueva).
	LifeService.NewLife:Connect(function(player: Player)
		local state = states[player]
		if state then
			state.extra = 0 -- la canasta también se pierde al morir
		end
		InventoryService.Clear(player)
		giveStartItems(player)
	end)
end

return InventoryService
