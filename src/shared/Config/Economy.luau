--!strict
-- Economía (ver "Economía e inflación" en el documento maestro).
-- Precios en cacao a precios normales (índice = 1).

return {
	StartingCacao = 0,

	-- Salario que paga el Emperador de su bolsillo a todos cada 30 s.
	Wage = { Default = 3, Min = 0, Max = 25, IntervalSeconds = 30 },

	-- Tributo sobre cada venta, de 0 a 0.95. Va al Emperador.
	Tax = { Default = 0.10, Min = 0, Max = 0.95 },

	-- Inflación: índice objetivo = 1 + Factor × salario.
	-- Cada 30 s el índice avanza Smoothing de lo que le falta.
	Inflation = { Factor = 0.04, Smoothing = 0.10, IntervalSeconds = 30 },

	-- Compras grandes (se multiplican por el índice de precios).
	Citizenship = 50,
	Houses = { 150, 500, 1500 }, -- básica, media, alta
	Exams = { Jaguar = 300, Eagle = 600, Sage = 1000 },
	BailPerMinute = 25,
}
