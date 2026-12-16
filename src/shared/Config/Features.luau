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
--         pide, en su lugar se planta un jardín;
--       - los lugares de la tabla Closed se tapan con una pared invisible y un
--         letrero de "Próximamente".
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
	-- Actualización por definir: talleres del mercado (Herramientas, Textiles,
	-- Cerámica). Mientras esté apagado, los 3 locales están amueblados, con su
	-- vendedor y un letrero de "Próximamente" (Max 14-dic).
	Talleres = false,
}

export type ClosedPlace = {
	Name: string,
	Min: Vector3, -- caja (en studs del mundo) que se tapa con una pared invisible
	Max: Vector3,
	Out: Vector3, -- hacia afuera: ahí va el letrero de "Próximamente"
}

-- Lugares cerrados con pared invisible y letrero de "Próximamente" mientras
-- el interruptor esté apagado.
local Closed: { [string]: { ClosedPlace } } = {
	-- Max 13-dic: la Casa de Jaguar (cuartel) se cierra con letrero. La prisión
	-- está adentro, así que abre con el crimen (vie 1 ene). Los 3 pórticos son
	-- las entradas (plano 10_casa_jaguar_usos_roleplay, v3 de 50 cm; piso Y 63.3).
	Crime = {
		{ Name = "Casa de Jaguar: pórtico principal", Min = Vector3.new(1510.4, 60, 758.4), Max = Vector3.new(1573.1, 88, 776.7), Out = Vector3.new(0, 0, -1) },
		{ Name = "Casa de Jaguar: pórtico de patrullas", Min = Vector3.new(1379.7, 60, 758.4), Max = Vector3.new(1484.3, 88, 776.7), Out = Vector3.new(0, 0, -1) },
		{ Name = "Casa de Jaguar: pórtico poniente", Min = Vector3.new(1327.4, 60, 800.2), Max = Vector3.new(1345.7, 88, 894.3), Out = Vector3.new(-1, 0, 0) },
	},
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
	-- Max 15-dic: para que tampoco se vean en modo Edit, las 4 casas (Models
	-- Casa_72_A a Casa_75_D) y sus 4 carpetas de sembríos (Casa_72 a Casa_75)
	-- están sueltas en ServerStorage. Con EliteCitizens = true, al arrancar el
	-- servidor las regresa a Workspace.Casas y Workspace.Sembrios.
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
	Closed = Closed,
	-- true si el interruptor está prendido (sin nombre = siempre prendido).
	IsOn = isOn,
	-- Etiquetas para piezas del mapa (con el atributo Funcion).
	OnlyWithTag = "SoloCon",
	OnlyWithoutTag = "SoloSin",
}
