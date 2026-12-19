--!strict
-- MarketNpcService: los NPC del mercado compran y venden de verdad
-- (Maxi, 16-dic; Config.Npcs.Economy).
--
-- NpcService arma los viajes de los NPC de ambiente (solo se dibujan en los
-- clientes). Este servicio le dice DÓNDE están los mostradores (Stalls) y,
-- cuando un NPC llega a uno, hace la compra o la venta en el servidor (Trade).
-- No hay ningún personaje del lado del servidor: cada operación es una cuenta
-- sobre las existencias, así que no cuesta lag.
--
-- Mostradores: puestos de comida (CocinaService), Granero, Pescadería, Puesto
-- de minerales, taller de joyería (17-dic), Herbolaria, Puesto de Códices y mostrador de Herramientas. Id:
-- "Comida<número>", "Granero", "Pescaderia", "Minerales<n>", "Joyeria", "Corral", "Herbolaria",
-- "Codices", "Herramientas".
--
-- Reglas para no romper la economía de los jugadores:
--   * Precios fijos (solo inflación): los NPC solo mueven existencias.
--   * Nunca bajan una existencia de Economy.Floor ni la suben de
--     Economy.Ceiling (fracción del tope).
--   * Los puestos de comida de jugadores cobran a la ciudad como siempre
--     (con tributo), con tope de frecuencia y menos con más jugadores.
--   * No toca PlayerData, cacao ni Robux de nadie.
--
-- Acciones de Trade: "buy" (el NPC compra) y "deliver" (un cargador deja
-- mercancía). Devuelve true si hubo un cambio real.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Mining = require(Shared.Config.Mining)
local Tagged = require(Shared.Util.Tagged)
local ArtesaniaService = require(script.Parent.ArtesaniaService)
local CocinaService = require(script.Parent.CocinaService)
local CodicesService = require(script.Parent.CodicesService)
local GraneroService = require(script.Parent.GraneroService)
local HerbolariaService = require(script.Parent.HerbolariaService)
local JewelryService = require(script.Parent.JewelryService)
local LivestockService = require(script.Parent.LivestockService)
local MineralShopService = require(script.Parent.MineralShopService)
local PescaderiaService = require(script.Parent.PescaderiaService)

local E = Config.Npcs.Economy
local Agriculture = Config.Agriculture
local Fishing = Config.Fishing

export type Stall = { id: string, kind: string, part: BasePart }

local MarketNpcService = {
	Priority = 130, -- después de los servicios de los mostradores
}

local rng = Random.new()
local lastFoodSale: { [string]: number } = {}
local stats = { buy = 0, deliver = 0, skipped = 0 }

local function between(range: { number }): number
	return rng:NextInteger(range[1], range[2])
end

local function kindOf(id: string): string
	if string.sub(id, 1, 6) == "Comida" then
		return "Comida"
	elseif string.sub(id, 1, 8) == "Minerales" then
		return "Minerales"
	end
	return id
end

-- Pieza del mostrador de un modelo (la misma que usan los servicios del [E]).
local function counterOf(model: Instance, names: { string }): BasePart?
	for _, name in names do
		local found = model:FindFirstChild(name, true)
		if found and found:IsA("BasePart") then
			return found
		end
	end
	return nil
end

-- Los mostradores que existen ahora mismo (NpcService los pide al armar su red).
function MarketNpcService.Stalls(): { Stall }
	local list: { Stall } = {}
	if not E.Enabled then
		return list
	end
	for _, stall in CocinaService.NpcStalls() do
		table.insert(list, { id = "Comida" .. stall.number, kind = "Comida", part = stall.part })
	end
	local granero = GraneroService.CounterPart()
	if granero and granero:IsDescendantOf(Workspace) then
		table.insert(list, { id = "Granero", kind = "Granero", part = granero })
	end
	for _, model in Tagged.Get(Fishing.Market.Tag) do
		local part = counterOf(model, { "Punto_E", "Mostrador" })
		if part then
			table.insert(list, { id = "Pescaderia", kind = "Pescaderia", part = part })
			break
		end
	end
	for index, model in Tagged.Get(Mining.Shop.Tag) do
		local part = counterOf(model, { "Mostrador" })
		if part then
			table.insert(list, { id = "Minerales" .. index, kind = "Minerales", part = part })
		end
	end
	local jewelry = JewelryService.CounterPart()
	if jewelry then
		table.insert(list, { id = "Joyeria", kind = "Joyeria", part = jewelry })
	end
	local herbolaria = HerbolariaService.CounterPart()
	if herbolaria then
		table.insert(list, { id = "Herbolaria", kind = "Herbolaria", part = herbolaria })
	end
	local codices = CodicesService.CounterPart()
	if codices then
		table.insert(list, { id = "Codices", kind = "Codices", part = codices })
	end
	local corral = LivestockService.CounterPart()
	if corral then
		table.insert(list, { id = "Corral", kind = "Corral", part = corral })
	end
	-- Cerámica, Textiles, Copal y Plumería (17-dic; Config.Crafts)
	for _, shop in Config.Crafts.Shops do
		local part = ArtesaniaService.CounterPart(shop.Id)
		if part then
			table.insert(list, { id = shop.Id, kind = shop.Id, part = part })
		end
	end
	local tools = Workspace:FindFirstChild("Herramientas_Mostrador")
	if tools and tools:IsA("BasePart") then
		table.insert(list, { id = "Herramientas", kind = "Herramientas", part = tools })
	end
	return list
end

-- Qué tanto le conviene a un NPC ir a este mostrador (peso para escoger).
function MarketNpcService.Weight(id: string): number
	local kind = kindOf(id)
	local weight = (E.Weights :: any)[kind] or (Config.Crafts.Npc.Weights :: any)[kind] or 1
	if kind == "Comida" then
		local number = tonumber(string.sub(id, 7))
		if number and not CocinaService.NpcActive(number) then
			weight *= E.InactiveFood
		end
	end
	return weight
end

---------------------------------------------------------------- compras

local function foodBuy(id: string): boolean
	local number = tonumber(string.sub(id, 7))
	if not number or not CocinaService.NpcActive(number) then
		return false
	end
	local now = os.clock()
	if now - (lastFoodSale[id] or -math.huge) < E.FoodCooldown then
		return false
	end
	local few = Agriculture.Stalls.Npc.FewPlayers
	local t = math.clamp((#Players:GetPlayers() - 1) / math.max(1, few - 1), 0, 1)
	local chance = E.FoodChanceFew + (E.FoodChanceMany - E.FoodChanceFew) * t
	if rng:NextNumber() > chance then
		return false
	end
	if CocinaService.NpcBuy(number) then
		lastFoodSale[id] = now
		return true
	end
	return false
end

local function shuffled<T>(list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function graneroBuy(): boolean
	for _, crop in shuffled(Agriculture.Crops) do
		if GraneroService.NpcTake(crop, between(E.Take.Granero), E.Floor) > 0 then
			return true
		end
	end
	return false
end

local function graneroDeliver(): boolean
	for _, crop in shuffled(Agriculture.Crops) do
		if GraneroService.FillOf(crop) < E.Ceiling then
			local amount = between(E.Deliver.Granero)
			if GraneroService.AddRaw(crop, amount) > 0 then
				return true
			end
		end
	end
	return false
end

-- Las existencias de la Pescadería son un atributo de ReplicatedStorage.Pescaderia
-- (PescaderiaService.Stock lo lee); bajarlas se hace aquí sin tocar ese archivo.
local function fishFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("Pescaderia")
end

local function pescaderiaBuy(): boolean
	local folder = fishFolder()
	if not folder then
		return false
	end
	for _, fish in shuffled(Fishing.Market.Fish) do
		local stock = PescaderiaService.Stock(fish.Id)
		local taken = math.min(between(E.Take.Pescaderia), stock - math.ceil(fish.Cap * E.Floor))
		if taken > 0 then
			folder:SetAttribute(fish.Id, stock - taken)
			return true
		end
	end
	return false
end

local function pescaderiaDeliver(): boolean
	for _, fish in shuffled(Fishing.Market.Fish) do
		local stock = PescaderiaService.Stock(fish.Id)
		local amount = math.min(between(E.Deliver.Pescaderia), math.floor(fish.Cap * E.Ceiling) - stock)
		if amount > 0 and PescaderiaService.AddStock(fish.Id, amount) > 0 then
			return true
		end
	end
	return false
end

local function mineralsBuy(): boolean
	for _, mineral in shuffled(Mining.Minerals) do
		if MineralShopService.NpcTake(mineral.Id, between(E.Take.Minerales), E.Floor) > 0 then
			return true
		end
	end
	return false
end

local function jewelryBuy(): boolean
	for _, jewel in shuffled(Config.Jewelry.Jewels) do
		if JewelryService.NpcTake(jewel.Id, between(E.Take.Joyeria), E.Floor) > 0 then
			return true
		end
	end
	return false
end

local function herbolariaBuy(): boolean
	for _, herb in shuffled(Config.Herbolaria.Herbs) do
		if HerbolariaService.NpcTake(herb.Remedy.Id, between(E.Take.Herbolaria), E.Floor) > 0 then
			return true
		end
	end
	return false
end

local function codicesBuy(): boolean
	return CodicesService.NpcTake(between(E.Take.Codices), E.Floor) > 0
end

local function corralBuy(): boolean
	for _, species in shuffled(Config.Livestock.Species) do
		if LivestockService.NpcTake(species.Id, between(E.Take.Corral), E.Floor) > 0 then
			return true
		end
	end
	return false
end

-- Un NPC llegó al mostrador `id`: compra ("buy") o deja mercancía ("deliver").
function MarketNpcService.Trade(id: string, act: string): boolean
	if not E.Enabled then
		return false
	end
	local kind = kindOf(id)
	local done = false
	if act == "buy" then
		if kind == "Comida" then
			done = foodBuy(id)
		elseif kind == "Granero" then
			done = graneroBuy()
		elseif kind == "Pescaderia" then
			done = pescaderiaBuy()
		elseif kind == "Minerales" then
			done = mineralsBuy()
		elseif kind == "Joyeria" then
			done = jewelryBuy()
		elseif kind == "Corral" then
			done = corralBuy()
		elseif kind == "Herbolaria" then
			done = herbolariaBuy()
		elseif kind == "Codices" then
			done = codicesBuy()
		elseif Config.Crafts.ShopsById[kind] then
			done = ArtesaniaService.NpcTake(kind, between(Config.Crafts.Npc.Take), E.Floor)
		end -- Herramientas: solo se paran a mirar
	elseif act == "deliver" then
		if kind == "Granero" then
			done = graneroDeliver()
		elseif kind == "Pescaderia" then
			done = pescaderiaDeliver()
		end
	end
	if done then
		if act == "buy" then
			stats.buy += 1
		else
			stats.deliver += 1
		end
	else
		stats.skipped += 1
	end
	return done
end

function MarketNpcService.Stats(): string
	return `[Mercado NPC] compras {stats.buy}, entregas {stats.deliver}, sin efecto {stats.skipped}`
end

return MarketNpcService
