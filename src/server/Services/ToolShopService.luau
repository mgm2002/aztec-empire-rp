--!strict
-- ToolShopService: el mostrador del local de Herramientas del mercado
-- (Maxi 15-dic: la red, la batea y el pico se compran ahí; Config.Fishing.ToolShop).
--
-- El taller sigue con su letrero de "Próximamente" (Config.Features.Talleres);
-- en la v1 solo abre el mostrador. El [E] va enfrente del vendedor del local
-- (la pieza VendedorLocal dentro de Local_Herramientas, que pone
-- tools/mercado/LocalesStudio.luau). Si no está, en ToolShop.FallbackCounter.
--
-- El cliente abre la ventana (HerramientasController) y pide
-- RequestAction("Herramientas", { op = "comprar", item = Id }).
-- Cada herramienta ocupa una casilla; si ya traes una, no te vende otra.
-- También vende la canasta (op = "canasta", Config.Economy.Basket): +5 casillas de
-- inventario hasta que mueras (Maxi, 17-dic). Una sola a la vez.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Tagged = require(Shared.Util.Tagged)
local Net = require(script.Parent.Parent.Util.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)

local animModule = Shared:FindFirstChild("ActionAnim")
local ActionAnim: any = if animModule and animModule:IsA("ModuleScript") then require(animModule) :: any else nil

local Shop = Config.Fishing.ToolShop
local Agriculture = Config.Agriculture

local ToolShopService = {
	Priority = 125, -- después de LocalesService (120), que pone al vendedor
}

local counter: BasePart? = nil
local vendorSpot: BasePart? = nil

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

local function entryOf(id: any): { Id: string, Price: number, Use: string }?
	for _, entry in Shop.Sells do
		if entry.Id == id then
			return entry
		end
	end
	return nil
end

-- Pieza invisible del [E], sobre el mostrador y enfrente del vendedor.
local function makeCounter(at: Vector3, facing: Vector3)
	local old = Workspace:FindFirstChild("Herramientas_Mostrador")
	if old then
		old:Destroy()
	end
	local part = Instance.new("Part")
	part.Name = "Herramientas_Mostrador"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(2, 1, 2)
	part.CFrame = CFrame.lookAt(at, at + facing)
	part.Parent = Workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HerramientasPrompt"
	Strings.Bind(prompt, "ActionText", "TOOLS_ACTION")
	Strings.Bind(prompt, "ObjectText", "SHOP_HERRAMIENTAS")
	prompt.MaxActivationDistance = Shop.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	counter = part
end

local function onVendor(spot: Instance)
	if not spot:IsA("BasePart") or counter ~= nil then
		return
	end
	local owner = spot:FindFirstAncestor(Shop.LocalName)
	if not owner then
		return
	end
	vendorSpot = spot
	-- El local ya vende: se quita su letrero de "Próximamente" (los de
	-- Textiles y Cerámica se quedan hasta la actualización de talleres).
	for _, d in owner:GetDescendants() do
		if d.Name == "Letrero_Proximamente" then
			d:Destroy()
		end
	end
	-- El vendedor mira hacia el pasillo; el mostrador está entre él y la gente.
	local look = Vector3.new(spot.CFrame.LookVector.X, 0, spot.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local feet = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	makeCounter(feet + look * 3 + Vector3.new(0, 4.3, 0), look)
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spot = counter
	return root ~= nil
		and root:IsA("BasePart")
		and spot ~= nil
		and (root.Position - spot.Position).Magnitude <= Shop.MaxDistance
end

local function handOver(player: Player)
	if not ActionAnim then
		return
	end
	if player.Character then
		ActionAnim.Play(player.Character, "Entregar", 0.9)
	end
	local spot = vendorSpot
	local vendors = Workspace:FindFirstChild("Vendedores_Locales")
	if spot and vendors then
		for _, npc in vendors:GetChildren() do
			if npc:IsA("Model") and (npc:GetPivot().Position - spot.Position).Magnitude < 6 then
				ActionAnim.Play(npc, "Asentir", 0.9)
				break
			end
		end
	end
end

local function buy(player: Player, id: any)
	local entry = entryOf(id)
	local item = entry and Agriculture.ItemsById[entry.Id]
	if not (entry and item) then
		return
	end
	local name = Strings.Ref(item.Name, nil, "lower")
	if InventoryService.Count(player, entry.Id) > 0 then
		notify(player, "TOOLS_HAVE", { item = name })
		return
	end
	if InventoryService.Room(player, entry.Id) < 1 then
		notify(player, "INVENTORY_FULL")
		return
	end
	local price = EconomyService.Price(entry.Price)
	if not DataService.SpendCacao(player, price, "Herramientas") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	InventoryService.Add(player, entry.Id, 1)
	notify(player, "TOOLS_BOUGHT", { item = name, price = price })
	handOver(player)
end

local function buyBasket(player: Player)
	if InventoryService.HasBasket(player) then
		notify(player, "BASKET_HAVE")
		return
	end
	local basket = Config.Economy.Basket
	local price = EconomyService.Price(basket.Price)
	if not DataService.SpendCacao(player, price, "Canasta") then
		notify(player, "NOT_ENOUGH_CACAO")
		return
	end
	if not InventoryService.GrantBasket(player) then
		-- No debería pasar (ya se revisó arriba); si pasa, el cacao se devuelve.
		DataService.AddCacao(player, price, "Canasta (devuelto)")
		return
	end
	notify(player, "BASKET_BOUGHT", { price = price, extra = basket.Extra })
	handOver(player)
end

local function onRequest(player: Player, data: any)
	if type(data) ~= "table" or (data.op ~= "comprar" and data.op ~= "canasta") then
		return
	end
	if not nearCounter(player) then
		notify(player, "TOOLS_FAR")
		return
	end
	if data.op == "canasta" then
		buyBasket(player)
	else
		buy(player, data.item)
	end
end

function ToolShopService.Start()
	Net.OnAction("Herramientas", onRequest)
	Tagged.Each("VendedorLocal", onVendor)
	task.delay(4, function()
		if not counter then
			warn(
				"[Herramientas] No encontré al vendedor de Local_Herramientas: uso el mostrador de Config.Fishing.ToolShop.FallbackCounter"
			)
			makeCounter(Shop.FallbackCounter, Vector3.new(0, 0, -1))
		end
	end)
end

return ToolShopService
