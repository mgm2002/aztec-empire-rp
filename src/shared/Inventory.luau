--!strict
-- Lo que trae cada jugador, como lo ve el cliente. Lo escribe el servidor
-- (InventoryService) en dos atributos del Player:
--   Inventario  texto JSON: { ["1"] = { i = "Coa", n = 1 }, ... } por casilla
--   Sostiene    número de la casilla que tiene en la mano (0 = nada)
--   Casillas    cuántas casillas tiene ahora (las base + las de la canasta)
--
-- Cliente: Inventory.Read(player) --> { [casilla] = { Id = "Coa", Count = 1 } }

local HttpService = game:GetService("HttpService")

local Inventory = {}

Inventory.Attribute = "Inventario"
Inventory.HeldAttribute = "Sostiene"
Inventory.SlotsAttribute = "Casillas"

export type Stack = { Id: string, Count: number }

function Inventory.Encode(slots: { [number]: Stack }): string
	local out: { [string]: { i: string, n: number } } = {}
	for index, stack in slots do
		out[tostring(index)] = { i = stack.Id, n = stack.Count }
	end
	return HttpService:JSONEncode(out)
end

function Inventory.Decode(text: any): { [number]: Stack }
	local slots: { [number]: Stack } = {}
	if type(text) ~= "string" or text == "" then
		return slots
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(data) ~= "table" then
		return slots
	end
	for key, entry in data do
		local index = tonumber(key)
		if index and type(entry) == "table" and type(entry.i) == "string" and type(entry.n) == "number" then
			slots[index] = { Id = entry.i, Count = entry.n }
		end
	end
	return slots
end

function Inventory.Read(player: Player): { [number]: Stack }
	return Inventory.Decode(player:GetAttribute(Inventory.Attribute))
end

-- Cuántas casillas tiene el jugador (las base si el servidor aún no lo dice).
function Inventory.Slots(player: Player, base: number): number
	local slots = player:GetAttribute(Inventory.SlotsAttribute)
	return if type(slots) == "number" then slots else base
end

function Inventory.Held(player: Player): number
	local held = player:GetAttribute(Inventory.HeldAttribute)
	return if type(held) == "number" then held else 0
end

return Inventory
