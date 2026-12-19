--!strict
-- Economía (ver "Economía e inflación" en el documento maestro).
-- Precios en cacao a precios normales (índice = 1).

local Economy = {
	StartingCacao = 0,

	-- Salario que paga el Emperador de su bolsillo a todos cada 30 s
	-- (Max, 9-dic: de 0 a 100 cacao).
	Wage = { Default = 3, Min = 0, Max = 100, IntervalSeconds = 30 },

	-- Tributo sobre cada venta. Va al Emperador (Max, 9-dic). Maxi, 17-dic: lo fija
	-- el Emperador POR LEY, de 10 a 30 %, en la pestaña Leyes de Gobierno (una
	-- ley cada Config.Laws.ChangeCooldown segundos); Steps son los valores que
	-- puede elegir. Hoy 20 %.
	Tax = { Default = 0.20, Min = 0.10, Max = 0.30, Steps = { 0.10, 0.15, 0.20, 0.25, 0.30 } },

	-- Tesorería y reserva (Maxi, 17-dic): el banco de los jugadores, en el local
	-- del pórtico este (Local_Tesoreria). Se deposita y se retira cacao sin
	-- cobro ni intereses. El depósito se guarda en el perfil (campo Bank) y
	-- sobrevive a la muerte, igual que el cacao del bolsillo. Sin el modelo del
	-- local, el mostrador provisional va en FallbackCounter.
	Bank = {
		LocalName = "Local_Tesoreria",
		PromptDistance = 10,
		MaxDistance = 18,
		FallbackCounter = Vector3.new(994, 65.4, 850),
		Steps = { 10, 50, 100 } :: { number }, -- botones de depositar y retirar
		MaxBalance = 10000000, -- tope del depósito (seguridad)
	},

	-- Canasta (Maxi, 17-dic): +Extra casillas de inventario por Price cacao, se
	-- compra en el local de Herramientas. Como todo lo que se trae, se pierde al
	-- morir (decisión mía, Maxi puede cambiarla: ver InventoryService.GrantBasket).
	Basket = { Price = 60, Extra = 5 },

	-- Inflación (Max, 9-dic): índice objetivo =
	--   1 + WageFactor × salario − TaxFactor × (tributo − TaxNeutral),
	-- entre Min y Max. Cada 30 s el índice avanza Smoothing de lo que le falta.
	Inflation = {
		WageFactor = 0.01,
		TaxFactor = 0.4,
		TaxNeutral = 0.20,
		Min = 0.7,
		Max = 2.5,
		Smoothing = 0.10,
		IntervalSeconds = 30,
	},

	-- Panel del Emperador: el tributo cobrado se suma en esta ventana de tiempo.
	TributeWindowSeconds = 600,

	-- Trono (Max, 13-dic): sin Emperador NPC. Si el trono está vacío lo toma
	-- el jugador de mayor rango (orden de Config.Roles), luego el de más
	-- edad y luego el de más cacao. Se pierde al salir, morir, volverse
	-- criminal o pasar AfkSeconds sin moverse (si hay alguien más que lo tome).
	Throne = { AfkSeconds = 600, AfkMoveStuds = 2, CheckSeconds = 5, ResignSeconds = 300 },

	-- Consumo de la ciudad (Maxi, 17-dic): lo que la ciudad gasta cada minuto
	-- en la Pescadería y el Puesto de minerales (y el taller de joyería) se
	-- multiplica por jugadores / PlayersPerStep, entre Min y Max. Con 10 o
	-- menos jugadores vale 1; con 40 o más, 4.
	CityDemand = { PlayersPerStep = 10, Min = 1, Max = 4 },

	-- Precios de rol: FIJOS (Max, 19-dic), la inflación no los toca.
	Citizenship = 50,
	-- Alistarse como Guerrero (Max, 13-dic): menú de roles o letrero del cuartel.
	Warrior = 250,
	WarriorMinAge = 16,
	-- Compras grandes (se multiplican por el índice de precios).
	Houses = { 150, 500, 1500 }, -- básica, media, alta
	Exams = { Jaguar = 300, Eagle = 600, Sage = 1000 },
	BailPerMinute = 25,
}

-- Índice de precios al que tiende la economía con este salario y tributo.
function Economy.InflationTarget(wage: number, tax: number): number
	local inflation = Economy.Inflation
	local target = 1 + inflation.WageFactor * wage - inflation.TaxFactor * (tax - inflation.TaxNeutral)
	return math.clamp(target, inflation.Min, inflation.Max)
end

-- Multiplicador del consumo de la ciudad para `players` jugadores.
function Economy.DemandScale(players: number): number
	local demand = Economy.CityDemand
	return math.clamp(players / demand.PlayersPerStep, demand.Min, demand.Max)
end

return Economy
