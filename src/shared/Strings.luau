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

	-- Calendario azteca (Shared.Calendar)
	CAL_NAME = "{number} {sign}",
	CAL_DATE = "{day} · Año {year}",
	CAL_SIGN_01 = "Cipactli",
	CAL_MEANING_01 = "Cocodrilo",
	CAL_SIGN_02 = "Ehécatl",
	CAL_MEANING_02 = "Viento",
	CAL_SIGN_03 = "Calli",
	CAL_MEANING_03 = "Casa",
	CAL_SIGN_04 = "Cuetzpalin",
	CAL_MEANING_04 = "Lagartija",
	CAL_SIGN_05 = "Cóatl",
	CAL_MEANING_05 = "Serpiente",
	CAL_SIGN_06 = "Miquiztli",
	CAL_MEANING_06 = "Muerte",
	CAL_SIGN_07 = "Mázatl",
	CAL_MEANING_07 = "Venado",
	CAL_SIGN_08 = "Tochtli",
	CAL_MEANING_08 = "Conejo",
	CAL_SIGN_09 = "Atl",
	CAL_MEANING_09 = "Agua",
	CAL_SIGN_10 = "Itzcuintli",
	CAL_MEANING_10 = "Perro",
	CAL_SIGN_11 = "Ozomatli",
	CAL_MEANING_11 = "Mono",
	CAL_SIGN_12 = "Malinalli",
	CAL_MEANING_12 = "Hierba",
	CAL_SIGN_13 = "Ácatl",
	CAL_MEANING_13 = "Caña",
	CAL_SIGN_14 = "Océlotl",
	CAL_MEANING_14 = "Jaguar",
	CAL_SIGN_15 = "Cuauhtli",
	CAL_MEANING_15 = "Águila",
	CAL_SIGN_16 = "Cozcacuauhtli",
	CAL_MEANING_16 = "Zopilote",
	CAL_SIGN_17 = "Ollin",
	CAL_MEANING_17 = "Movimiento",
	CAL_SIGN_18 = "Técpatl",
	CAL_MEANING_18 = "Pedernal",
	CAL_SIGN_19 = "Quiáhuitl",
	CAL_MEANING_19 = "Lluvia",
	CAL_SIGN_20 = "Xóchitl",
	CAL_MEANING_20 = "Flor",
	NEW_FIRE = "Se cumplió una atadura de 52 años: ¡Fuego Nuevo sobre Tenochtitlan!",

	-- Clima (avisos al empezar cada clima especial)
	WEATHER_TORMENTA = "Tláloc está furioso: se acerca una tormenta.",
	WEATHER_NEBLINA = "Una neblina espesa sube del lago.",
	WEATHER_TOLVANERA = "El viento levanta una tolvanera desde el lago de Texcoco.",
	WEATHER_GRANIZO = "¡Cae granizo! Busca techo.",
	WEATHER_NIEVE = "Algo nunca visto: cae nieve sobre el valle.",
	WEATHER_SEQUIA = "Los dioses están enojados: hoy no caerá una gota. Hay sequía.",
	WEATHER_INUNDACION = "Los dioses están enojados: Tláloc manda una inundación.",
	WEATHER_ECLIPSE = "¡El sol se apaga! Los dioses castigan a Tenochtitlan con un eclipse.",
	WEATHER_TERREMOTO = "¡La tierra tiembla! Los dioses están enojados.",

	-- Vida, necesidades y enfermedad
	NEED_LOW_HUNGER = "Tienes mucha hambre. Come algo o perderás vida.",
	NEED_LOW_THIRST = "Tienes mucha sed. Bebe agua o perderás vida.",
	NEED_LOW_ENERGY = "Estás agotado. Duerme en un petate o perderás vida.",
	NEED_LOW_CLEANLINESS = "Estás muy sucio. Lávate o báñate antes de enfermarte.",
	SICK_DIRTY = "Te enfermaste por estar sucio. Busca a un Sumo Sacerdote.",
	SICK_LAKE = "El agua del lago te enfermó. Busca a un Sumo Sacerdote.",
	SICK_CURED = "Ya estás sano.",
	AGE_ELDER = "Ya eres anciano: tus huesos pesan y los dioses te esperan.",
	DEATH_OLD_AGE = "Moriste de viejo a los {age} años.",
	NEW_LIFE = "Empiezas una nueva vida a los {age} años.",
	BATH_ACTION = "Bañarse",
	BATH_OBJECT = "Baño",
	BATH_DONE = "Quedaste limpio.",

	-- Salario y tributo
	WAGE_UNPAID = "El Emperador no tuvo cacao para pagar tu salario.",
	TREASURY_EMPTY = "Tu cacao no alcanzó para pagar todos los salarios.",
	WAGE_CHANGED = "El Emperador fijó el salario en {amount} cacao.",
	TAX_CHANGED = "El Emperador fijó el tributo en {percent}%.",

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
	DOCK_AVATAR = "Avatar",
	DOCK_REWARDS = "Premios",
	DOCK_FAVORITE = "Favorito",
	DOCK_SETTINGS = "Ajustes",
	DOCK_HELP = "Ayuda",
	DOCK_INVENTORY = "Inventario",
	DOCK_REPORT = "Reportar",
	DOCK_SOON = "{name}: próximamente",

	-- Altares de los dioses (AltarService)
	GOD_TLALOC = "Tláloc",
	GOD_HUITZILOPOCHTLI = "Huitzilopochtli",
	GOD_QUETZALCOATL = "Quetzalcóatl",
	GOD_LUCERO = "Lucero de la mañana",
	ALTAR_OFFER = "Ofrendar",
	ALTAR_PRAY = "Rezar",
	ALTAR_WANTS_TAG = "{god} · ¡pide ofrenda!",
	ALTAR_OFFERED = "{god} recibió tu ofrenda: +{amount} Alegría de los Dioses",
	ALTAR_OFFERED_WANTED = "¡{god} estaba esperando tu ofrenda! +{amount} Alegría de los Dioses",
	ALTAR_PRAYED = "Rezaste a {god}: +1 Alegría de los Dioses",
	ALTAR_PRAY_WAIT = "Ya rezaste. Puedes volver a rezar en {minutes} min.",
	ALTAR_WAIT = "Ya ofrendaste aquí. Espera {seconds} s.",
	ALTAR_BUSY = "Alguien acaba de ofrendar en este altar. Espera un momento.",
	ALTAR_ONLY_PRIESTS = "Solo quien sirve a {god} puede ofrendar aquí.",
	ALTAR_GOD_WANTS = "{god} pide una ofrenda en su altar.",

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
