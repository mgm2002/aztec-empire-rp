--!strict
-- PurchaseService: todo lo que se compra con Robux.
--
-- Gamepasses (se compran una vez y son para siempre):
--   PurchaseService.HasPass(player, "Elite")     --> true/false
--   PurchaseService.PromptPass(player, "Elite")  abre la ventana de compra
--   Señal PassChanged(player, nombre, tiene)
--   Atributo del Player "Pass_<nombre>" = true para la interfaz.
-- Quien decide si alguien tiene un pase es Roblox
-- (UserOwnsGamePassAsync). El perfil guarda un respaldo que solo se usa
-- si Roblox no contesta, para no quitarle el pase a quien pagó.
--
-- Productos de desarrollador (se pueden comprar muchas veces):
--   PurchaseService.PromptProduct(player, "Cacao_100")
--   PurchaseService.RegisterProduct("Nombre", function(player) ... return true end)
--     para productos que no son solo cacao (lo registra el servicio dueño).
-- Cada recibo se entrega una sola vez (DataService.ProcessPurchaseAsync
-- guarda el PurchaseId y espera a que quede guardado). Si el jugador no
-- está en este servidor, Roblox lo vuelve a intentar cuando entre (así
-- también llegan las compras hechas fuera del juego, en la Tienda).
--
-- ESTE es el único lugar que asigna MarketplaceService.ProcessReceipt.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Monetization = require(Shared.Config.Monetization)
local Features = require(Shared.Config.Features)
local Strings = require(Shared.Strings)
local Signal = require(Shared.Util.Signal)
local DataService = require(script.Parent.DataService)
local Net = require(script.Parent.Parent.Util.Net)

local PurchaseService = {
	Priority = 2, -- justo después de DataService
	PassChanged = Signal.new(),
}

type Handler = (player: Player) -> boolean

local owned: { [Player]: { [string]: boolean } } = {}
local passById: { [number]: string } = {}
local productById: { [number]: string } = {}
local handlers: { [string]: Handler } = {}

local OWNERSHIP_TRIES = 3

local function notify(player: Player, key: string, args: { [string]: any }?)
	if player.Parent == Players then
		Net.Fire(player, "Notify", key, args)
	end
end

local function setOwned(player: Player, name: string, has: boolean)
	local list = owned[player]
	if not list or list[name] == has then
		return
	end
	list[name] = has
	player:SetAttribute(`Pass_{name}`, if has then true else nil)
	PurchaseService.PassChanged:Fire(player, name, has)
end

-- Pregunta a Roblox. Devuelve (tiene, contestó).
local function askRoblox(player: Player, passId: number): (boolean, boolean)
	for attempt = 1, OWNERSHIP_TRIES do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return result == true, true
		end
		warn(`[PurchaseService] UserOwnsGamePassAsync falló ({attempt}/{OWNERSHIP_TRIES}): {result}`)
		if attempt < OWNERSHIP_TRIES then
			task.wait(2 * attempt)
		end
		if player.Parent ~= Players then
			break
		end
	end
	return false, false
end

local function loadPasses(player: Player)
	owned[player] = owned[player] or {}
	for name, pass in Monetization.GamePasses do
		if pass.Id > 0 then
			task.spawn(function()
				local has, answered = askRoblox(player, pass.Id)
				if player.Parent ~= Players then
					return
				end
				if answered then
					DataService.SetPassRecord(player, name, has)
				else
					-- Roblox no contestó: se usa el respaldo del perfil.
					has = DataService.GetPassRecord(player, name) == true
				end
				-- Si mientras tanto lo compró aquí, no se le quita.
				if not (owned[player] and owned[player][name]) then
					setOwned(player, name, has)
				end
			end)
		end
	end
end

local function grantFor(player: Player, name: string): () -> boolean
	return function(): boolean
		local product = Monetization.Products[name]
		local custom = handlers[name]
		local ok = false
		if custom then
			ok = custom(player) == true
		elseif product and product.Cacao then
			ok = DataService.AddCacao(player, product.Cacao, `Robux: {name}`)
		end
		if ok and product then
			notify(player, "PURCHASE_THANKS", { item = Strings.Ref(product.LabelKey) })
		end
		return ok
	end
end

local function processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local name = productById[receipt.ProductId]
	if not name then
		-- Producto desconocido: no se marca como entregado. Cuando se
		-- agregue a Config.Monetization, el recibo se entrega solo.
		warn(`[PurchaseService] Recibo de un producto que no está en Config.Monetization: {receipt.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not DataService.WaitForProfile(player, 60) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return DataService.ProcessPurchaseAsync(
		player,
		tostring(receipt.PurchaseId),
		name,
		tonumber(receipt.CurrencySpent) or 0,
		grantFor(player, name)
	)
end

-- API --------------------------------------------------------------------

function PurchaseService.HasPass(player: Player, name: string): boolean
	local list = owned[player]
	return list ~= nil and list[name] == true
end

function PurchaseService.PromptPass(player: Player, name: string)
	local pass = Monetization.GamePasses[name]
	-- Un pase de algo que aún no sale (Config.Features apagado) no se ofrece.
	if pass and pass.Id > 0 and Features.IsOn(pass.Feature) and not PurchaseService.HasPass(player, name) then
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	end
end

function PurchaseService.PromptProduct(player: Player, name: string)
	local product = Monetization.Products[name]
	if product and product.Id > 0 and not product.Retired then
		MarketplaceService:PromptProductPurchase(player, product.Id)
	end
end

-- Para productos que entregan algo más que cacao. handler(player) debe
-- devolver true solo si entregó todo; si devuelve false o falla, Roblox
-- reintenta el recibo más tarde.
function PurchaseService.RegisterProduct(name: string, handler: Handler)
	assert(Monetization.Products[name], `PurchaseService: {name} no está en Config.Monetization.Products`)
	handlers[name] = handler
end

-- Ciclo de vida -------------------------------------------------------------

function PurchaseService.Init()
	for name, pass in Monetization.GamePasses do
		if pass.Id > 0 then
			assert(passById[pass.Id] == nil, `PurchaseService: el pase {pass.Id} está dos veces`)
			passById[pass.Id] = name
		end
	end
	for name, product in Monetization.Products do
		if product.Id > 0 then
			assert(productById[product.Id] == nil, `PurchaseService: el producto {product.Id} está dos veces`)
			productById[product.Id] = name
		end
	end

	-- Conectar en Init: DataService dispara ProfileLoaded desde su Start.
	DataService.ProfileLoaded:Connect(loadPasses)
end

function PurchaseService.Start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local name = passById[passId]
		if not purchased or not name or player.Parent ~= Players then
			return
		end
		owned[player] = owned[player] or {}
		DataService.SetPassRecord(player, name, true)
		setOwned(player, name, true)
		local pass = Monetization.GamePasses[name]
		if pass then
			notify(player, "PURCHASE_PASS_THANKS", { item = Strings.Ref(pass.LabelKey) })
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)

	for _, player in Players:GetPlayers() do
		if DataService.IsLoaded(player) and not owned[player] then
			task.spawn(loadPasses, player)
		end
	end
end

return PurchaseService
