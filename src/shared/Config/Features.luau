--!strict
-- Interruptores de lo que todavía NO sale (lanzamiento v1: miércoles 23 dic).
--
-- false = apagado: el código y el mapa siguen en el juego, pero nadie lo ve
-- ni lo puede usar. El día de su actualización se cambia a true, se publica
-- y listo; no hay que reprogramar nada.
--
-- Qué hace un interruptor apagado:
--   * Roles (Config.Roles, campo Feature): no salen en la tabla de jugadores,
--     nadie los puede recibir (RoleSpawnService.SetRole dice que no) y sus
--     pases de Robux no se ofrecen.
--   * Mapa (FeatureWorldService), al arrancar cada servidor:
--       - lo que tenga la etiqueta "SoloCon" y el atributo Funcion = "<nombre>"
--         se quita mientras el interruptor esté apagado;
--       - lo que tenga la etiqueta "SoloSin" y el atributo Funcion = "<nombre>"
--         (por ejemplo un letrero de "Próximamente" o un jardín provisional)
--         solo está mientras esté apagado;
--       - lo de la tabla World de abajo (casas por CasaId) se quita y, si se
--         pide, en su lugar se planta un jardín.
--     El lugar guardado (MALLAS) NO cambia: al prender el interruptor todo
--     vuelve a aparecer tal cual.
--
-- En Studio, /funciones en el chat dice cuáles están prendidos.

local Features: { [string]: boolean } = {
	-- Viernes 25 dic
	GreatSages = false,
	-- Viernes 1 ene: crimen, Criminals, prisión, fuga, apelación, Eagle Warriors
	Crime = false,
	EagleWarriors = false,
	-- Viernes 8 ene: conquista
	JaguarWarriors = false,
	MilitiaGeneral = false,
	-- Viernes 15 ene (+ pase de Robux)
	EliteCitizens = false,
}

export type WorldRule = {
	HouseIds: { number }?, -- CasaId de Workspace.Casas que se quitan (con sus sembríos)
	Gardens: boolean?, -- plantar jardín donde estaban la casa y sus sembríos
}

-- Qué se quita del mapa con cada interruptor apagado.
local World: { [string]: WorldRule } = {
	-- Max 13-dic: los 4 palacios de las calzadas (los de los Elite, con jardín
	-- privado y sembríos) quedan como jardines hasta que salgan los Elite.
	-- 72 = A (calzada sur), 73 = B (norte), 74 = C y 75 = D (poniente).
	EliteCitizens = { HouseIds = { 72, 73, 74, 75 }, Gardens = true },
}

local function isOn(name: string?): boolean
	if name == nil then
		return true
	end
	local value = Features[name]
	if value == nil then
		warn(`[Funciones] No existe el interruptor "{name}" en Config.Features`)
		return false
	end
	return value == true
end

return {
	Flags = Features,
	World = World,
	-- true si el interruptor está prendido (sin nombre = siempre prendido).
	IsOn = isOn,
	-- Etiquetas para piezas del mapa (con el atributo Funcion).
	OnlyWithTag = "SoloCon",
	OnlyWithoutTag = "SoloSin",
}
