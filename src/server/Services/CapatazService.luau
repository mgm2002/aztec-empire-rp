--!strict
-- CapatazService: el capataz de la chinampa de los campesinos.
--
-- Max (12-dic): los campesinos cosechan los sembríos que crecen solos en su
-- chinampa y llevan los costales al capataz, que los compra más barato que el
-- Granero (Config.Agriculture.Campesinos.PayFraction). Lo que compra va a las
-- existencias del Granero, con su tope: si el Granero ya está lleno de un
-- cultivo, el capataz tampoco lo recibe.
--
-- En el lugar: una pieza con la etiqueta "Capataz" (la pone el script de
-- tools/campesinos). Aquí se pone encima un personaje y el [E] "Vender costales".
--
-- Pesca y minería (Maxi 15-dic): los campesinos también le venden al capataz su
-- pescado (a la mitad de lo que paga la Pescadería; entra a sus existencias,
-- con su tope) y sus minerales (MineralShopService.SellToCapataz, si existe).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tagged = require(Shared.Util.Tagged)
local Config = require(Shared.Config)
local Strings = require(Shared.Strings)
local Net = require(script.Parent.Parent.Util.Net)
local Npc = require(script.Parent.Parent.Util.Npc)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GraneroService = require(script.Parent.GraneroService)
local InventoryService = require(script.Parent.InventoryService)
local PescaderiaService = require(script.Parent.PescaderiaService)

local Agriculture = Config.Agriculture
local Campesinos = Agriculture.Campesinos
local PEASANT_TEAM = Config.Roles.ById.Peasant.Team

local CapatazService = {
	Priority = 80,
}

local function notify(player: Player, key: string, args: { [string]: any }?)
	Net.Fire(player, "Notify", key, args)
end

-- Lo que paga el capataz por un costal (con la inflación).
function CapatazService.SackPrice(crop: any): number
	return math.max(1, math.floor(EconomyService.Price(crop.SackPrice) * Campesinos.PayFraction))
end

local function sellAll(player: Player, spot: BasePart)
	if player.Team and player.Team.Name ~= PEASANT_TEAM then -- sin Team = rol inicial (campesino)
		notify(player, "CAPATAZ_ONLY_PEASANTS")
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - spot.Position).Magnitude > Campesinos.MaxDistance then
		return
	end
	local count, total, had = 0, 0, 0
	for _, crop in Agriculture.Crops do
		local have = InventoryService.Count(player, crop.Sack)
		if have > 0 then
			had += have
			local amount = math.min(have, GraneroService.Room(crop))
			if amount < 1 then
				notify(player, "CAPATAZ_FULL", { crop = Strings.Ref(crop.Name) })
			elseif InventoryService.Remove(player, crop.Sack, amount) then
				local accepted = GraneroService.AddRaw(crop, amount)
				if accepted < amount then
					-- No debería pasar (se revisó el espacio), pero no se pierden.
					InventoryService.Add(player, crop.Sack, amount - accepted)
				end
				count += accepted
				total += accepted * CapatazService.SackPrice(crop)
			end
		end
	end
	-- Pescado: a la mitad de lo que paga la Pescadería, hasta su tope.
	local fishCount, fishTotal = 0, 0
	for _, fish in Config.Fishing.Market.Fish do
		local have = InventoryService.Count(player, fish.Id)
		if have > 0 then
			had += have
			local amount = math.min(have, PescaderiaService.Room(fish.Id))
			if amount < 1 then
				notify(player, "CAPATAZ_FULL_FISH", { much = Strings.Ref(fish.Much) })
			elseif InventoryService.Remove(player, fish.Id, amount) then
				local accepted = PescaderiaService.AddStock(fish.Id, amount)
				if accepted < amount then
					InventoryService.Add(player, fish.Id, amount - accepted)
				end
				fishCount += accepted
				fishTotal += accepted * math.max(1, math.floor(PescaderiaService.Pays(fish.Id) * Campesinos.PayFraction))
			end
		end
	end
	-- Minerales (los vende y paga MineralShopService).
	local mineralCount, mineralTotal = 0, 0
	local okShop, shop = pcall(require, script.Parent:FindFirstChild("MineralShopService") :: any)
	if okShop and type(shop) == "table" and type(shop.SellToCapataz) == "function" then
		local okSell, n, cacao, key = pcall(shop.SellToCapataz, player)
		if okSell then
			if type(key) == "string" then
				had += 1
				notify(player, key)
			end
			if type(n) == "number" and n > 0 then
				had += n
				mineralCount = n
				mineralTotal = if type(cacao) == "number" then cacao else 0
			end
		end
	end

	if had == 0 then
		notify(player, "CAPATAZ_NO_SACKS")
		return
	end
	-- Max, 17-dic: el tributo se cobra en toda venta, también al Capataz.
	if count > 0 then
		local net = EconomyService.ApplyTax(player, total)
		DataService.AddCacao(player, net, "Capataz")
		notify(player, "CAPATAZ_SOLD", { count = count, price = net })
	end
	if fishCount > 0 then
		local net = EconomyService.ApplyTax(player, fishTotal)
		DataService.AddCacao(player, net, "Capataz (pescado)")
		notify(player, "CAPATAZ_SOLD_FISH", { count = fishCount, price = net })
	end
	if mineralCount > 0 then
		notify(player, "CAPATAZ_SOLD_MINERALS", { count = mineralCount, price = mineralTotal })
	end
end

local function setupSpot(instance: Instance)
	if not instance:IsA("BasePart") or instance:FindFirstChild("CapatazPrompt") then
		return
	end
	local spot = instance :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CapatazPrompt"
	Strings.Bind(prompt, "ActionText", "CAPATAZ_ACTION")
	Strings.Bind(prompt, "ObjectText", "CAPATAZ_TITLE")
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		sellAll(player, spot)
	end)
	prompt.Parent = spot
	task.spawn(Npc.Spawn, spot, "CapatazPersonaje", Strings.Ref("CAPATAZ_TITLE"))
end

function CapatazService.Start()
	Tagged.Each(Campesinos.CapatazTag, setupSpot)
end

return CapatazService
