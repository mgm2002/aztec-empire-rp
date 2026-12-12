--!strict
-- Ídolos y figuras de los dioses dentro de los templos (IdolService e
-- IdolController). Pedido de Max (2026-12-11):
--   * Al acercarte sale el aviso [E] Rezar y, junto, un pergamino que
--     cuenta en palabras simples quién es ese dios.
--   * Al pulsar [E] el jugador se hinca y reza unos segundos; el dios le
--     da +1 en una de sus barras (Tláloc +1% de Hidratación, etc.).
--   * Se puede rezar 1 vez cada 60 segundos (en cualquier ídolo).
--
-- En el mapa: cualquier pieza o Model con la etiqueta "Idolo" (Tags.Idol)
-- y el atributo Dios (una clave de Gods). Si tiene una Attachment o Part
-- llamada "Aviso", el aviso sale ahí; si no, en la pieza misma.
-- Los murales de los templos ya lo traen (tools/arte/ColocarArte.luau).

export type IdolGod = {
	Name: string, -- clave en Strings (nombre)
	Title: string, -- clave en Strings ("Dios de la lluvia")
	Info: string, -- clave en Strings (historia corta)
	Need: string, -- barra de Config.Needs.Bars que sube
	Amount: number,
}

return {
	Gods = {
		Tlaloc = { Name = "GOD_TLALOC", Title = "GOD_TITLE_TLALOC", Info = "GOD_INFO_TLALOC", Need = "Thirst", Amount = 1 },
		Huitzilopochtli = {
			Name = "GOD_HUITZILOPOCHTLI",
			Title = "GOD_TITLE_HUITZILOPOCHTLI",
			Info = "GOD_INFO_HUITZILOPOCHTLI",
			Need = "Hunger",
			Amount = 1,
		},
		Quetzalcoatl = {
			Name = "GOD_QUETZALCOATL",
			Title = "GOD_TITLE_QUETZALCOATL",
			Info = "GOD_INFO_QUETZALCOATL",
			Need = "Wisdom",
			Amount = 1,
		},
		Serpiente = { Name = "GOD_SERPIENTE", Title = "GOD_TITLE_SERPIENTE", Info = "GOD_INFO_SERPIENTE", Need = "Cleanliness", Amount = 1 },
		Lucero = { Name = "GOD_LUCERO", Title = "GOD_TITLE_LUCERO", Info = "GOD_INFO_LUCERO", Need = "Wisdom", Amount = 1 },
		Guerrero = { Name = "GOD_GUERRERO", Title = "GOD_TITLE_GUERRERO", Info = "GOD_INFO_GUERRERO", Need = "Energy", Amount = 1 },
	} :: { [string]: IdolGod },

	Cooldown = 60, -- segundos entre rezos del mismo jugador (en cualquier ídolo)
	KneelSeconds = 4, -- cuánto dura hincado
	HoldDuration = 0, -- 0 = basta con pulsar [E]
	MaxDistance = 10, -- studs desde el aviso
	ExcludedRoles = {} :: { string }, -- roles que no pueden rezar (Config.Roles Id)

	-- Animación de hincarse subida a Roblox ("rbxassetid://..."). Vacío =
	-- pose hecha por código (rodillas al suelo, manos juntas, cabeza baja).
	KneelAnimation = "",
}
