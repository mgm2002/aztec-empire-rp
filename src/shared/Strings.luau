--!strict
-- Textos visibles del juego, por clave. Regla del documento maestro:
-- ningún texto escrito directo en el código. Todo pasa por aquí para
-- poder traducirlo después (tabla de localización de Roblox).
--
-- Uso: Strings.Get("CACAO_GAINED", { amount = 50 })  -->  "+50 cacao"

local Strings = {}

local es: { [string]: string } = {
	-- Roles
	ROLE_EMPEROR = "Huey Tlatoani (Emperador)",
	ROLE_NOBLE = "Noble (Pilli)",
	ROLE_HIGH_PRIEST = "Sumo Sacerdote",
	ROLE_GENERAL = "Gran General (Tlacochcálcatl)",
	ROLE_EAGLE = "Guerrero Águila (Cuauhtli)",
	ROLE_JAGUAR = "Guerrero Jaguar (Océlotl)",
	ROLE_SAGE = "Gran Sabio (Tlamatini)",
	ROLE_ELITE = "Pochteca (Ciudadano de élite)",
	ROLE_CITIZEN = "Ciudadano Tenochca",
	ROLE_PEASANT = "Macehual (Campesino)",
	ROLE_CRIMINAL = "Prisionero",

	-- Cacao y datos
	CACAO = "Cacao",
	CACAO_GAINED = "+{amount} cacao",
	CACAO_SPENT = "-{amount} cacao",
	NOT_ENOUGH_CACAO = "No tienes suficiente cacao",
	DATA_LOAD_FAILED = "No se pudieron cargar tus datos. Vuelve a entrar en un momento.",
	DATA_SESSION_ENDED = "Tu partida se abrió en otro servidor.",

	-- HUD
	HUD_GODS = "ALEGRÍA DE LOS DIOSES",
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
