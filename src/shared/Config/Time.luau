--!strict
-- Reloj del mundo y calendario (pedido de Max).
-- El reloj avanza a distinta velocidad por tramos (Max, 2026-12-10):
-- de 5:00 a 23:00 tarda 15 minutos y de 23:00 a 5:00 tarda 5, así que un
-- día completo dura 20 minutos. Todo se calcula desde el inicio del ciclo
-- que guarda el servidor en GameState.CycleOrigin (ver Shared.Clock).

return {
	-- Tramos del reloj, en orden y cubriendo las 24 horas. El primero
	-- empieza en el segundo 0 de cada día del juego.
	Segments = {
		{ FromHour = 5, ToHour = 23, Seconds = 15 * 60 },
		{ FromHour = 23, ToHour = 5, Seconds = 5 * 60 },
	},

	-- Qué cuenta como noche para el juego (Clock.IsNight) y a qué hora
	-- amanece para el clima. No cambian la velocidad del reloj.
	DayStartHour = 6,
	NightStartHour = 18,

	-- Hora con la que arranca un servidor nuevo.
	ServerStartHour = 8,

	-- Fuegos y antorchas automáticos: se prenden cuando ya se siente oscuro
	-- y se apagan al amanecer (TimeService.LightsChanged → FireService).
	LightsOnHour = 18 + 40 / 60, -- 18:40
	LightsOffHour = 6 + 20 / 60, -- 6:20

	-- Calendario azteca: un año pasa cada SecondsPerYear y cada año
	-- todos cumplen un año de edad (Config.Needs.Age). Cada ciclo de
	-- día y noche avanza un día del tonalpohualli.
	SecondsPerYear = 60, -- 1 año por minuto (Max, 2026-12-10)
	-- Un servidor nuevo empieza en el año 2 Ácatl, el del Fuego Nuevo,
	-- y cada 52 años (52 minutos) se completa la "atadura de años".
	YearsPerBundle = 52,
}
