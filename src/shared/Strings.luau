--!strict
-- Textos visibles del juego, por clave. Regla del documento maestro:
-- ningún texto escrito directo en el código. Todo pasa por aquí.
--
-- Idiomas (decisión de Maxi, 16-dic-2026): el idioma BASE es el inglés
-- (StringsEn). El español (StringsEs, el texto original del juego) se usa
-- cuando el jugador tiene idioma español Y Strings.SpanishEnabled es true.
-- Si falta una clave en el idioma elegido se usa la de StringsEn.
--
-- SpanishEnabled queda en false mientras los textos que arma el SERVIDOR
-- (letreros de [E], carteles del mundo, nombres de NPC, nombres que van
-- dentro de un aviso) no se puedan traducir por jugador: con false todos
-- ven inglés y no se mezclan idiomas en una misma frase.
--
-- Uso: Strings.Get("CACAO_GAINED", { amount = 50 })  -->  "+50 cacao"
--      Strings.Get("DATA_LOAD_FAILED", nil, player)  -->  en el idioma de ese jugador
--      (en el cliente se usa el idioma del jugador local; en el servidor,
--      sin jugador, siempre inglés).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local en: { [string]: string } = require(script.Parent.StringsEn)
local es: { [string]: string } = require(script.Parent.StringsEs)

local Strings = {}

-- Pasar a true cuando el español esté completo y probado en el mundo.
Strings.SpanishEnabled = false

local tables: { [string]: { [string]: string } } = { en = en, es = es }

-- "en" o "es" para un jugador (o un LocaleId como "es-mx"). Sin argumento:
-- el jugador local en el cliente; en el servidor, "en".
function Strings.Language(who: (Player | string)?): string
	local locale: string? = nil
	if type(who) == "string" then
		locale = who
	elseif who ~= nil then
		locale = (who :: Player).LocaleId
	elseif RunService:IsClient() then
		local localPlayer = Players.LocalPlayer
		locale = if localPlayer then localPlayer.LocaleId else nil
	end
	local code = if locale and #locale >= 2 then string.lower(string.sub(locale, 1, 2)) else "en"
	if code == "es" and Strings.SpanishEnabled then
		return "es"
	end
	return "en"
end

-- true si existe el texto (para textos opcionales, sin aviso en la consola).
function Strings.Has(key: string): boolean
	return en[key] ~= nil
end

function Strings.Get(key: string, args: { [string]: any }?, who: (Player | string)?): string
	local text = tables[Strings.Language(who)][key] or en[key]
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
