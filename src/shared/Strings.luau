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

	-- Inventario
	INVENTORY_FULL = "Ya no te cabe nada más en la barra",
	FOOD_EATEN = "Comiste {item}",
	ITEM_COA = "Coa",
	ITEM_SEED_MAIZ = "Semillas de maíz",
	ITEM_SEED_FRIJOL = "Semillas de frijol",
	ITEM_SEED_CALABAZA = "Semillas de calabaza",
	ITEM_SEED_CHILE = "Semillas de chile",
	ITEM_SACK_MAIZ = "Costal de maíz",
	ITEM_SACK_FRIJOL = "Costal de frijol",
	ITEM_SACK_CALABAZA = "Costal de calabaza",
	ITEM_SACK_CHILE = "Costal de chile",
	ITEM_FOOD_MAIZ = "Masa de nixtamal",
	ITEM_FOOD_FRIJOL = "Frijoles desgranados",
	ITEM_FOOD_CALABAZA = "Calabaza picada",
	ITEM_FOOD_CHILE = "Chile molido",
	ITEM_FOOD_MAIZ_SHORT = "Masa",
	ITEM_FOOD_FRIJOL_SHORT = "Frijoles",
	ITEM_FOOD_CALABAZA_SHORT = "Calabaza",
	ITEM_FOOD_CHILE_SHORT = "Chile",

	-- Cultivos y sembríos
	CROP_MAIZ = "Maíz",
	CROP_FRIJOL = "Frijol",
	CROP_CALABAZA = "Calabaza",
	CROP_CHILE = "Chile",
	CROP_MAIZ_MUCH = "mucho maíz",
	CROP_FRIJOL_MUCH = "mucho frijol",
	CROP_CALABAZA_MUCH = "mucha calabaza",
	CROP_CHILE_MUCH = "mucho chile",
	FARM_SOW = "Sembrar",
	FARM_CHECK = "Revisar",
	FARM_HARVEST = "Cosechar",
	FARM_PLOT = "Sembrío",
	FARM_PLOT_COMUNAL = "Sembrío comunal ({price} cacao)",
	FARM_GROWING_OBJECT = "{crop} creciendo",
	FARM_CRIMINAL = "Los criminales no pueden sembrar",
	FARM_NEED_SEED = "Ten en la mano una bolsita de semillas para sembrar",
	FARM_NEED_COA = "Ten la coa en la mano para cosechar",
	FARM_NOT_YOURS = "Este sembrío es de otra casa",
	FARM_HOUSE_FREE = "Este sembrío es de una casa sin dueño. Compra la casa o renta un sembrío comunal",
	FARM_COMUNAL_MAX = "Solo puedes rentar {max} sembríos comunales a la vez",
	FARM_NOT_YOUR_CROP = "Esta siembra no es tuya",
	FARM_SOWN = "Sembraste {crop}: estará listo en {seconds} s",
	FARM_GROWING = "{crop}: faltan {seconds} s",
	FARM_HARVESTED = "Cosechaste un costal de {crop}",
	FARM_ONLY_PEASANTS = "Solo los campesinos cosechan en esta chinampa",
	CAPATAZ_TITLE = "Capataz",
	CAPATAZ_ACTION = "Vender costales",
	CAPATAZ_ONLY_PEASANTS = "El capataz solo le compra a los campesinos",
	CAPATAZ_NO_SACKS = "No traes costales",
	CAPATAZ_SOLD = "El capataz te pagó {price} cacao por {count} costal(es)",
	CAPATAZ_FULL = "El capataz ya no recibe {crop}: el Granero está lleno",
	CITIZEN_NPC = "Señor azteca",
	CITIZEN_ACTION = "Hacerme ciudadano",
	CITIZEN_OBJECT = "Ciudadanía: {price} cacao",
	CITIZEN_DONE = "¡Ya eres ciudadano! Pagaste {price} cacao",
	CITIZEN_ALREADY = "Ya eres ciudadano",
	CITIZEN_HIGHER_ROLE = "Ya eres {role}: no necesitas la ciudadanía",
	CITIZEN_NO_CRIMINALS = "Los criminales no pueden hacerse ciudadanos",
	CITIZEN_NO_CACAO = "La ciudadanía cuesta {price} cacao: te faltan {missing}",

	-- Granero
	GRANERO_TITLE = "Granero",
	GRANERO_ACTION = "Comprar y vender",
	GRANERO_SIGN_HEADER = "Existencias (costales)",
	GRANERO_SIGN_ROW = "{crop}  {sacks} / {cap}",
	GRANERO_SIGN_NOTE = "Compramos costales y vendemos semillas",
	GRANERO_TOO_MUCH = "¡Hay {much}, intenta sembrar otra cosa!",
	GRANERO_TOO_FAR = "Acércate al mostrador del Granero",
	GRANERO_NO_STOCK = "Al Granero solo le quedan {count} de {item}",
	GRANERO_NO_SACKS = "No traes costales de {crop}",
	GRANERO_BOUGHT = "Compraste {count} {item} por {price} cacao",
	GRANERO_SOLD = "Vendiste {count} costal(es) de {crop}: +{price} cacao (tributo {tax})",
	GRANERO_CROPS = "Cultivos",
	GRANERO_FOOD = "Comida",
	GRANERO_COL_CROP = "Cultivo",
	GRANERO_COL_TIME = "Crece en",
	GRANERO_COL_SEED = "Semilla",
	GRANERO_COL_SACK = "Te pagan",
	GRANERO_COL_HOUR = "Gana 1 sembrío",
	GRANERO_COL_STOCK = "Existencias",
	GRANERO_COL_BUY = "Comprar semilla",
	GRANERO_SECONDS = "{seconds} s",
	GRANERO_CACAO = "{amount} cacao",
	GRANERO_PER_HOUR = "{amount}/h",
	GRANERO_STOCK = "{sacks} / {cap}",
	GRANERO_BUY_SEED = "+{count}",
	GRANERO_BUY_COUNT = "Comprar {count}",
	GRANERO_SELL = "Vender {count} de {crop}",
	GRANERO_FOOD_LINE = "{item}: {price} cacao (+{hunger} hambre) · quedan {stock}",
	GRANERO_JOB_TITLE = "Encargado del Granero",
	GRANERO_JOB_TAKE = "Ser encargado",
	GRANERO_JOB_LEAVE = "Dejar el puesto",
	GRANERO_JOB_OF = "Encargado: {name}",
	GRANERO_GRIND = "Moler un costal",
	GRANERO_METATE = "Metate",
	GRANERO_JOB_START = "Ahora eres el Encargado del Granero: muele costales en el metate ({pay} cacao cada uno) y ganas el {percent}% de lo que otros compran y venden aquí",
	GRANERO_JOB_LEFT = "Dejaste el puesto de Encargado del Granero",
	GRANERO_JOB_LOST_AWAY = "Perdiste el puesto de encargado por alejarte del Granero",
	GRANERO_JOB_LOST_IDLE = "Perdiste el puesto de encargado por no moler",
	GRANERO_JOB_TAKEN = "El Granero ya tiene encargado: {name}",
	GRANERO_JOB_NO_CRIMINAL = "Los criminales no pueden ser encargados del Granero",
	GRANERO_JOB_ONLY = "Solo el encargado muele en el metate. Toma el puesto si está libre",
	GRANERO_NOTHING_TO_GRIND = "No hay costales por moler",
	GRANERO_GROUND = "Moliste un costal de {crop}: +{portions} {food} para vender, +{pay} cacao",
	GRANERO_COMMISSION = "Comisión del Granero: +{amount} cacao",
	GRANERO_SIGN_JOB = "Encargado: {name}",
	GRANERO_SIGN_NO_JOB = "Se busca encargado: {pay} cacao por costal",
	GRANERO_JOB_LINE = "Encargado: {name} · costales por moler: {raw}",
	GRANERO_NO_JOB_LINE = "Sin encargado: el Granero muele solo {auto} costal por minuto. Toma el puesto en el metate del taller: {pay} cacao por costal y {percent}% de las ventas.",
	GRANERO_HELP = "Compra semillas, elige la bolsita en tu barra y siembra en los sembríos de tu casa (o renta uno comunal). Cosecha con la coa en la mano (ya la traes en tu barra) y trae aquí los costales. Si mueres pierdes lo que traes, menos el cacao.",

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
