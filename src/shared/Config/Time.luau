--!strict
-- Reloj del mundo y calendario (pedido de Max, 2026-12-08).
-- Un ciclo dura 10 minutos: el día (6:00 a 18:00) dura 7 y la noche
-- (18:00 a 6:00) dura 3. Todo se calcula desde el inicio del ciclo que
-- guarda el servidor en GameState.CycleOrigin (ver Shared.Clock).

return {
	DaySeconds = 7 * 60, -- de 6:00 a 18:00
	NightSeconds = 3 * 60, -- de 18:00 a 6:00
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
