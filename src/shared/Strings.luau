--!strict
-- Textos visibles del juego, por clave. Regla del documento maestro:
-- ningún texto escrito directo en el código. Todo pasa por aquí para
-- poder traducirlo después (tabla de localización de Roblox).
--
-- Uso: Strings.Get("CACAO_GAINED", { amount = 50 })  -->  "+50 cacao"

local Strings = {}

local es: { [string]: string } = {
	-- Roles: lo que ve el jugador (los Teams internos siguen en inglés,
	-- ver Config/Roles). Cambiar aquí cambia HUD y leaderboard.
	ROLE_EMPEROR = "Emperador Azteca",
	ROLE_NOBLE = "Nobles",
	ROLE_HIGH_PRIEST = "Sumos Sacerdotes",
	ROLE_GENERAL = "General Azteca",
	ROLE_EAGLE = "Guerreros Águila",
	ROLE_JAGUAR = "Guerreros Jaguar",
	ROLE_SAGE = "Grandes Sabios",
	ROLE_ELITE = "Ciudadanos de Élite",
	ROLE_CITIZEN = "Ciudadanos",
	ROLE_PEASANT = "Campesinos",
	ROLE_CRIMINAL = "Criminales",

	-- Cacao y datos
	CACAO = "Cacao",
	CACAO_GAINED = "+{amount} cacao",
	CACAO_SPENT = "-{amount} cacao",

	-- Puertas de las casas
	DOOR_OPEN = "Abrir puerta",
	DOOR_CLOSE = "Cerrar puerta",
	DOOR_KNOCK = "Tocar la puerta",
	DOOR_KNOCKED = "{name} toca a tu puerta",
	NOT_ENOUGH_CACAO = "No tienes suficiente cacao",
	DATA_LOAD_FAILED = "No se pudieron cargar tus datos. Vuelve a entrar en un momento.",
	DATA_SESSION_ENDED = "Tu partida se abrió en otro servidor.",

	-- HUD
	HUD_GODS = "FELICIDAD DE LOS DIOSES",
	HUD_REPUTATION = "REPUTACIÓN DEL IMPERIO",
	HUD_PERCENT = "{value}%",
	HUD_CACAO = "Cacao: {amount}",
	HUD_HEALTH = "VIDA: {health}/{max}",
	HUD_ENERGY = "ENERGÍA: {value}%",
	HUD_ROLE_AGE = "{role} | {age} años",
	HUD_AGE = "{age} años",

	-- Necesidades
	NEED_HUNGER = "Alimentación",
	NEED_THIRST = "Hidratación",
	NEED_ENERGY = "Energía",
	NEED_CLEANLINESS = "Limpieza",
	NEED_WISDOM = "Sabiduría",

	-- Tabla de jugadores
	LEADERBOARD_PLAYER = "Jugador",
	LEADERBOARD_AGE = "Edad",
	LEADERBOARD_CACAO = "Cacao",

	HUD_CLOCK = "{hour}:{minute}",
	INVENTORY_SOON = "El inventario completo llegará pronto",

	-- Columna derecha
	DOCK_EMPIRE = "Imperio",
	DOCK_TAX = "Tributo",
	DOCK_WAGE = "Salario",
	DOCK_WAGE_VALUE = "{amount} cacao",
	DOCK_INFLATION = "Inflación",
	DOCK_INFLATION_VALUE = "+{value}%",
	DOCK_APPROVAL = "Aprobación del Emperador",
	DOCK_APPROVAL_NOTE = "Tu voto: {vote}% · votos: {voters}",
	DOCK_APPROVAL_EMPEROR = "Tu pueblo opina · votos: {voters}",
	DOCK_HOUSE = "Casa",
	DOCK_SHOP = "Tienda",
	DOCK_LAWS = "Leyes",
	DOCK_MAP = "Mapa",
	DOCK_ROLE = "Rol",
	DOCK_FAVORITE = "Favorito",
	DOCK_SETTINGS = "Ajustes",
	DOCK_HELP = "Ayuda",
	DOCK_SOON = "{name}: próximamente",

	-- Aviso de interacción (ProximityPrompt)
	PROMPT_KEY = "[{key}]",
	PROMPT_TEXT = "{action} {object}",
	LEADERBOARD_TOGGLE = "Jugadores",
}

local current = es

function Strings.Get(key: string, args: { [string]: any }?): string
	local text = current[key] or es[key]
	if not text then
		warn(`[Strings] Falta la clave {key}`)
		return key
	end
	if args then
		text = string.gsub(text, "{(%w+)}", function(name)
			local value = args[name]
			return if value ~= nil then tostring(value) else "{" .. name .. "}"
		end)
	end
	return text
end

return Strings
