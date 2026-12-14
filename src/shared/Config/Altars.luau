--!strict
-- Altares de ofrenda de los dioses (AltarService y AltarController).
--
-- Reglas (decididas con Max el 2026-12-11):
--   * Cada dios tiene su altar. Los Sumos Sacerdotes ofrendan en Tláloc,
--     Huitzilopochtli y Quetzalcóatl; los Grandes Sabios en el Lucero.
--   * Una ofrenda sube la Alegría de los Dioses: +15 en los altares del
--     Templo Mayor (Principal = true) y +8 en los demás.
--   * Cada 10 minutos un dios "pide ofrenda": la siguiente ofrenda en su
--     altar vale el doble, y después pide otro.
--   * Cualquier jugador puede rezar en cualquier altar: +1, una vez cada
--     5 minutos por jugador.
--   * El Emperador paga 20 cacao al sacerdote por cada ofrenda (de su bolsillo).
--   * La Alegría baja sola: 1 punto por minuto + 1 por cada 10 jugadores,
--     con 15 minutos de gracia al abrir el servidor.

export type GodInfo = {
	Name: string, -- clave en Strings
	Main: boolean, -- true = altar del Templo Mayor (vale más)
	Roles: { string }, -- Config.Roles Id que pueden ofrendar
}

return {
	Gods = {
		Tlaloc = { Name = "GOD_TLALOC", Main = true, Roles = { "HighPriest" } },
		Huitzilopochtli = { Name = "GOD_HUITZILOPOCHTLI", Main = true, Roles = { "HighPriest" } },
		Quetzalcoatl = { Name = "GOD_QUETZALCOATL", Main = false, Roles = { "HighPriest" } },
		Lucero = { Name = "GOD_LUCERO", Main = false, Roles = { "Sage" } },
	} :: { [string]: GodInfo },

	Offering = {
		MainGain = 15,
		OtherGain = 8,
		WantedMultiplier = 2, -- el dios que pide ofrenda
		PlayerCooldown = 180, -- segundos entre ofrendas del mismo jugador en el mismo altar
		AltarCooldown = 20, -- segundos entre ofrendas en el mismo altar (de quien sea)
		Reward = 20, -- cacao para el sacerdote, lo paga el Emperador
		HoldDuration = 1.5, -- segundos con [E] presionada
	},

	Wanted = {
		RotateSeconds = 600, -- cada cuánto cambia el dios que pide ofrenda
	},

	Prayer = {
		Gain = 1,
		PlayerCooldown = 300, -- una vez cada 5 minutos por jugador (en cualquier altar)
		HoldDuration = 2,
		ExcludedRoles = { "Criminal" },
	},

	Decay = {
		Enabled = true,
		GraceSeconds = 15 * 60, -- al abrir el servidor no baja
		PerMinute = 1,
		ExtraPerPlayers = 10, -- +1 por minuto por cada 10 jugadores
	},

	MaxDistance = 12, -- studs desde el aviso
	-- Efecto al ofrendar: el fuego del brasero crece un rato.
	BurstSeconds = 45,
	BurstFireSize = 9,
}
