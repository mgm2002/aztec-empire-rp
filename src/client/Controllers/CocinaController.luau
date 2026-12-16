--!strict
-- CocinaController: menú del fogón y ventana del puesto de comida (Max, 14-dic).
--
--   * [E] "Cocinar" en un fogón (CocinarPrompt): lista de recetas con lo que
--     necesitas, lo que traes y lo que sale. "Cocinar" pide
--     RequestAction("Cocina", { op = "cocinar", receta = Id }).
--   * [E] en un puesto (PuestoComidaPrompt, atributo Puesto): lo que está a la
--     venta con su precio; quien lo atiende pone y quita sus platillos.
--
-- Estilo de códice (Max, 15-dic: todos los menús del mercado con el GUI del
-- branding y fondo de amate): marco de piedra con plumas, hoja de amate,
-- título con greca roja, tinta y botones de sello (UI/CodexMenu). Sale al
-- centro, se mueve arrastrando el título y abajo dice tu cacao.
--
-- Solo pide; CocinaService revisa todo.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameState = require(Shared.GameState)
local Inventory = require(Shared.Inventory)
local Remotes = require(Shared.Remotes)
local Strings = require(Shared.Strings)
local Codex = require(script.Parent.Parent.UI.Codex)
local CodexMenu = require(script.Parent.Parent.UI.CodexMenu)

local Theme = CodexMenu.Theme
local Agriculture = Config.Agriculture
local Stalls = Agriculture.Stalls

local CocinaController = {}

local WIDTH, HEIGHT = 540, 600
local CLOSE_DISTANCE = 18

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local window: CodexMenu.Window? = nil
local title: TextLabel? = nil
local status: TextLabel? = nil
local list: ScrollingFrame? = nil
local mode: string? = nil -- "cocina" | "puesto"
local openPart: BasePart? = nil
local stallModel: Instance? = nil
local stallNumber = 0

local function itemName(id: string, lower: boolean?): string
	local item = Agriculture.ItemsById[id]
	local text = if item then Strings.Get(item.Name) else id
	return if lower then string.lower(text) else text
end

local function counts(): { [string]: number }
	local result: { [string]: number } = {}
	for _, stack in Inventory.Read(player) do
		result[stack.Id] = (result[stack.Id] or 0) + stack.Count
	end
	return result
end

local function price(id: string): number
	local base = (Stalls.Prices :: any)[id] or 0
	return math.ceil(base * (GameState.Get("PriceIndex") or 1))
end

local function close()
	if gui then
		gui.Enabled = false
	end
	mode = nil
	openPart = nil
	stallModel = nil
end

local function build(): ScreenGui
	local win = CodexMenu.window("Cocina", "", WIDTH, HEIGHT, close)
	window = win
	title = win.Title
	CodexMenu.footer(win)

	status = Codex.label({
		Name = "Estado",
		Position = UDim2.fromOffset(win.Inset, win.Top),
		Size = UDim2.new(1, -win.Inset * 2, 0, 40),
		TextColor3 = Theme.TextDim,
		TextSize = 13,
		TextWrapped = true,
		ZIndex = 3,
	})
	;(status :: TextLabel).Parent = win.Panel

	list = CodexMenu.list(win, win.Top + 46, CodexMenu.footerSpace(win), 6)

	return win.Screen
end

local function clear()
	if list then
		for _, child in list:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
	end
end

-- Botón de sello; apagado se ve en papel (el servidor revisa de todos modos).
local function button(parent: Instance, text: string, x: number, width: number, enabled: boolean, onClick: () -> ())
	local hit = CodexMenu.button(parent, text, x, width, 28, onClick)
	CodexMenu.setOn(hit, enabled)
end

local function card(order: number, height: number): Frame
	return CodexMenu.card(list :: ScrollingFrame, order, height)
end

local function text(parent: Instance, value: string, x: number, y: number, width: number, height: number, color: Color3?, size: number?)
	Codex.label({
		Position = UDim2.new(x, 10, 0, y),
		Size = UDim2.new(width, -12, 0, height),
		Text = value,
		TextColor3 = color or Codex.INK,
		TextSize = size or 14,
		TextWrapped = true,
		ZIndex = 3,
	}).Parent = parent
end

local function heading(order: number, value: string)
	CodexMenu.section(list :: ScrollingFrame, order, value)
end

---------------------------------------------------------------- cocina

local function cookingText(): string?
	local recipeId = player:GetAttribute("Cocinando")
	local untilTime = player:GetAttribute("CocinandoHasta")
	if type(recipeId) ~= "string" or type(untilTime) ~= "number" then
		return nil
	end
	local recipe = Agriculture.RecipesById[recipeId]
	local left = math.max(0, math.ceil(untilTime - Workspace:GetServerTimeNow()))
	return Strings.Get("COOK_PROGRESS", { item = if recipe then string.lower(Strings.Get(recipe.Name)) else "", s = left })
end

local function rebuildCocina()
	clear()
	if title then
		title.Text = Strings.Get("COOK_TITLE")
	end
	local have = counts()
	local busy = player:GetAttribute("Cocinando") ~= nil
	for index, recipe in Agriculture.Recipes do
		local frame = card(index, 76)
		text(frame, Strings.Get(recipe.Name), 0, 4, 0.66, 22, Codex.SEAL_RED, 16)
		local parts = {}
		local ready = not busy
		for id, amount in recipe.Needs do
			local got = have[id] or 0
			if got < amount then
				ready = false
			end
			table.insert(parts, `{amount} {itemName(id, true)} ({got})`)
		end
		table.sort(parts)
		text(frame, Strings.Get("COOK_NEEDS", { list = table.concat(parts, ", ") }), 0, 26, 0.66, 30, Theme.TextDim, 12)
		text(frame, Strings.Get("COOK_GIVES", { n = recipe.Count }) .. " " .. itemName(recipe.Gives, true), 0, 54, 0.66, 18, Codex.INK, 12)
		local recipeId = recipe.Id
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromScale(0.66, 0)
		holder.Size = UDim2.new(0.34, -6, 1, 0)
		holder.Parent = frame
		button(holder, Strings.Get("COOK_BUTTON", { s = recipe.Seconds }), 0, 1, ready, function()
			Remotes.Get("RequestAction"):FireServer("Cocina", { op = "cocinar", receta = recipeId })
		end)
	end
end

---------------------------------------------------------------- puesto

local function stock(): { [string]: number }
	local raw = stallModel and stallModel:GetAttribute("Existencias")
	if type(raw) ~= "string" then
		return {}
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and type(data) == "table" then data else {}
end

local function puesto(data: { [string]: any })
	data.puesto = stallNumber
	Remotes.Get("RequestAction"):FireServer("Puesto", data)
end

local function rebuildPuesto()
	clear()
	local model = stallModel
	if not model then
		return
	end
	local kind = Agriculture.StallKind(model:GetAttribute("Tipo"), stallNumber)
	if title then
		title.Text = if kind then Strings.Get(kind.Name) else Strings.Get("STALL_ACTION")
	end
	local ownerId = model:GetAttribute("Dueno")
	local mine = ownerId == player.UserId
	local free = ownerId == nil or ownerId == 0
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	if kind then
		local names = {}
		for _, id in kind.Sells do
			table.insert(names, string.lower(itemName(id)))
		end
		text(card(nextOrder(), 28), Strings.Get("STALL_SELLS", { list = table.concat(names, ", ") }), 0, 4, 1, 20, Codex.SEAL_RED, 13)
		if kind.Soon then
			text(card(nextOrder(), 40), Strings.Get("STALL_SOON"), 0, 4, 1, 32, Theme.TextDim, 13)
			return
		end
	end
	local top = card(nextOrder(), 40)
	if free then
		text(top, Strings.Get("STALL_FREE_TEXT"), 0, 2, 0.6, 36, Theme.TextDim, 12)
		button(top, Strings.Get("STALL_TAKE"), 0.6, 0.4, true, function()
			puesto({ op = "atender" })
		end)
	else
		text(top, Strings.Get("STALL_OWNER", { name = tostring(model:GetAttribute("DuenoNombre") or "") }), 0, 8, 0.6, 24, Codex.INK, 14)
		if mine then
			button(top, Strings.Get("STALL_LEAVE"), 0.6, 0.4, true, function()
				puesto({ op = "dejar" })
			end)
		end
	end

	-- A la venta.
	local forSale = stock()
	local total = 0
	for _, n in forSale do
		total += n
	end
	heading(nextOrder(), Strings.Get("STALL_FOR_SALE") .. "  ·  " .. Strings.Get("STALL_COUNT", { n = total, max = Stalls.MaxStock }))
	local ids = {}
	for id in forSale do
		table.insert(ids, id)
	end
	table.sort(ids)
	if #ids == 0 then
		text(card(nextOrder(), 30), Strings.Get("STALL_EMPTY"), 0, 6, 1, 20, Theme.TextDim, 13)
	end
	for _, id in ids do
		local row = card(nextOrder(), 36)
		text(row, `{itemName(id)} × {forSale[id]}`, 0, 8, 0.45, 20)
		text(row, Strings.Get("STALL_PRICE", { price = price(id) }), 0.45, 8, 0.2, 20, Theme.TextDim, 13)
		local dish = id
		if mine then
			button(row, Strings.Get("STALL_TAKE_BACK"), 0.66, 0.34, true, function()
				puesto({ op = "retirar", item = dish, n = 99 })
			end)
		elseif not free then
			button(row, Strings.Get("STALL_BUY", { price = price(id) }), 0.66, 0.34, true, function()
				puesto({ op = "comprar", item = dish, n = 1 })
			end)
		end
	end

	-- Lo que trae quien atiende.
	if mine then
		heading(nextOrder(), Strings.Get("STALL_YOUR_DISHES"))
		local have = counts()
		local any = false
		for _, item in Agriculture.Items do
			local n = have[item.Id] or 0
			if n > 0 and (Stalls.Prices :: any)[item.Id] and (not kind or table.find(kind.Sells, item.Id)) then
				any = true
				local row = card(nextOrder(), 36)
				text(row, `{itemName(item.Id)} × {n}`, 0, 8, 0.4, 20)
				local dish = item.Id
				button(row, Strings.Get("STALL_PUT"), 0.4, 0.28, true, function()
					puesto({ op = "surtir", item = dish, n = 1 })
				end)
				button(row, Strings.Get("STALL_PUT_ALL"), 0.68, 0.32, true, function()
					puesto({ op = "surtir", item = dish, n = n })
				end)
			end
		end
		if not any then
			text(card(nextOrder(), 30), Strings.Get("STALL_NO_DISHES"), 0, 6, 1, 20, Theme.TextDim, 13)
		end
	end
end

---------------------------------------------------------------- abrir y refrescar

local function rebuild()
	if not (gui and gui.Enabled) then
		return
	end
	if mode == "cocina" then
		rebuildCocina()
	elseif mode == "puesto" then
		rebuildPuesto()
	end
end

local function updateStatus()
	local line = status
	if not (gui and gui.Enabled and line) then
		return
	end
	if mode == "cocina" then
		line.Text = cookingText() or Strings.Get("COOK_HELP")
		line.TextColor3 = if player:GetAttribute("Cocinando") then Theme.Good else Theme.TextDim
	else
		line.Text = Strings.Get("STALL_HELP")
		line.TextColor3 = Theme.TextDim
	end
end

local function fit()
	if window then
		window.Fit()
	end
end

local stallConnections: { RBXScriptConnection } = {}

local function open(newMode: string, prompt: ProximityPrompt)
	if not gui then
		gui = build()
	end
	for _, connection in stallConnections do
		connection:Disconnect()
	end
	table.clear(stallConnections)
	mode = newMode
	local parent = prompt.Parent
	openPart = if parent and parent:IsA("Attachment")
		then (parent.Parent :: any)
		else (if parent and parent:IsA("BasePart") then parent else nil)
	if newMode == "puesto" then
		stallNumber = tonumber(prompt:GetAttribute("Puesto")) or 0
		local model: Instance? = prompt
		while model and model.Parent and model:GetAttribute("Existencias") == nil do
			model = model.Parent
		end
		stallModel = model
		if model then
			for _, name in { "Dueno", "DuenoNombre", "Existencias" } do
				table.insert(stallConnections, model:GetAttributeChangedSignal(name):Connect(rebuild))
			end
		end
	end
	fit()
	if window and not (gui :: ScreenGui).Enabled then
		window.Recenter() -- sale en el centro, aunque la hayas movido antes
	end
	;(gui :: ScreenGui).Enabled = true
	rebuild()
	updateStatus()
end

function CocinaController.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player then
			return
		end
		if prompt.Name == "CocinarPrompt" then
			open("cocina", prompt)
		elseif prompt.Name == "PuestoComidaPrompt" then
			open("puesto", prompt)
		end
	end)
	player:GetAttributeChangedSignal(Inventory.Attribute):Connect(rebuild)
	player:GetAttributeChangedSignal("Cocinando"):Connect(function()
		rebuild()
		updateStatus()
	end)
	task.spawn(function()
		GameState.Changed("PriceIndex"):Connect(rebuild)
	end)
	-- Cuenta atrás de lo que se cocina y cerrar si se aleja.
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.25 then
			return
		end
		elapsed = 0
		if not (gui and gui.Enabled) then
			return
		end
		updateStatus()
		local part = openPart
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if part and root and root:IsA("BasePart") and (root.Position - part.Position).Magnitude > CLOSE_DISTANCE then
			close()
		end
	end)
end

return CocinaController
