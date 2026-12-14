--!strict
-- Economía (ver "Economía e inflación" en el documento maestro).
-- Precios en cacao a precios normales (índice = 1).

local Economy = {
	StartingCacao = 0,

	-- Salario que paga el Emperador de su bolsillo a todos cada 30 s
	-- (Max, 9-dic: de 0 a 100 cacao).
	Wage = { Default = 3, Min = 0, Max = 100, IntervalSeconds = 30 },

	-- Tributo sobre cada venta, de 0 a 1 (100 %). Va al Emperador (Max, 9-dic).
	Tax = { Default = 0.20, Min = 0, Max = 1 },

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

	-- Compras grandes (se multiplican por el índice de precios).
	Citizenship = 50,
	-- Alistarse como Guerrero (Max, 13-dic): menú de roles o letrero del cuartel.
	Warrior = 200,
	WarriorMinAge = 16,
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

return Economy
