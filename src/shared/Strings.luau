--!strict
-- Textos visibles del juego, por clave. Regla del documento maestro:
-- ningún texto escrito directo en el código. Todo pasa por aquí.
--
-- Idiomas (Max, 16-dic y 19-dic-2026): el idioma BASE es el inglés
-- (StringsEn). El español (StringsEs, el texto original del juego) se usa
-- cuando el jugador tiene Roblox en español (Player.LocaleId "es-..."):
-- cada quien ve su idioma, sin mezclar en una misma frase.
-- Si falta una clave en el idioma elegido se usa la de StringsEn.
--
-- Uso: Strings.Get("CACAO_GAINED", { amount = 50 })  -->  "+50 cacao"
--      Strings.Get("DATA_LOAD_FAILED", nil, player)  -->  en el idioma de ese jugador
--      (en el cliente se usa el idioma del jugador local; en el servidor,
--      sin jugador, siempre inglés).
--
-- Textos que arma el SERVIDOR y ven todos (letreros de [E], carteles del mundo,
-- nombres sobre NPC): el servidor no sabe en qué idioma los verá cada jugador,
-- así que deja el texto en inglés y lo "ata" a su clave:
--      Strings.Bind(prompt, "ActionText", "FARM_HARVEST")
--      Strings.Bind(prompt, "ObjectText", "FARM_GROWING_OBJECT", { crop = Strings.Ref("CROP_MAIZE") })
-- Controllers/LocalizeController cambia ese texto, solo en la pantalla del
-- jugador que tiene Roblox en español.
--
-- Avisos (Notify) y otros mensajes con nombres traducibles dentro: el servidor
-- manda la clave y los nombres como Strings.Ref(clave) (nunca Strings.Get), y
-- el cliente los traduce al mostrarlos:
--      notify(player, "FARM_SOWN", { crop = Strings.Ref(crop.Name), seconds = 30 })
--      Strings.Ref("ITEM_MAIZ", nil, "lower")   -- en minúsculas

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local en: { [string]: string } = require(script.Parent.StringsEn)
local es: { [string]: string } = require(script.Parent.StringsEs)

-- Textos de la economía v2 (tributo por ley, Tesorería, canasta, inventario): un
-- archivo aparte, sumado aquí (17-dic). Una clave de StringsEn/StringsEs gana.
do
	local eco: { en: { [string]: string }, es: { [string]: string } } = require(script.Parent.StringsEco)
	for key, text in eco.en do
		if en[key] == nil then
			en[key] = text
		end
	end
	for key, text in eco.es do
		if es[key] == nil then
			es[key] = text
		end
	end
end

-- Textos de la artesanía (Cerámica, Textiles, Copal y Plumería; 17-dic): archivo
-- aparte, sumado aquí. Una clave de StringsEn/StringsEs gana.
do
	local crafts: { en: { [string]: string }, es: { [string]: string } } = require(script.Parent.StringsArtesania)
	for key, text in crafts.en do
		if en[key] == nil then
			en[key] = text
		end
	end
	for key, text in crafts.es do
		if es[key] == nil then
			es[key] = text
		end
	end
end

-- Textos de la creación de personaje al entrar (Max, 19-dic; Config.Onboarding):
-- archivo aparte, sumado aquí. Una clave de StringsEn/StringsEs gana.
do
	local onboarding: { en: { [string]: string }, es: { [string]: string } } = require(script.Parent.StringsOnboarding)
	for key, text in onboarding.en do
		if en[key] == nil then
			en[key] = text
		end
	end
	for key, text in onboarding.es do
		if es[key] == nil then
			es[key] = text
		end
	end
end

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local Strings = {}

-- Español por jugador (Max, 19-dic): encendido. Si algo del español falla en
-- una prueba, poner false hace que todos vean inglés.
Strings.SpanishEnabled = true

-- Texto del servidor atado a su clave (ver Strings.Bind).
Strings.LocalizedTag = "Localized"
Strings.AttributePrefix = "Loc_"

local tables: { [string]: { [string]: string } } = { en = en, es = es }

-- Una clave con sus datos, para mandarla por un Remote o meterla dentro de los
-- datos de otro texto. case: "lower" o "upper" (opcional).
export type Ref = { k: string, a: { [string]: any }?, c: string? }

function Strings.Ref(key: string, args: { [string]: any }?, case: string?): Ref
	return { k = key, a = args, c = case }
end

local function isRef(value: any): boolean
	return type(value) == "table" and type(value.k) == "string"
end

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

local format: (key: string, args: { [string]: any }?, lang: string) -> string

local function resolveRef(ref: Ref, lang: string): string
	local text = format(ref.k, ref.a, lang)
	if ref.c == "lower" then
		return string.lower(text)
	elseif ref.c == "upper" then
		return string.upper(text)
	end
	return text
end

-- Un dato de un texto: número o texto tal cual; un Strings.Ref se traduce aquí, en
-- el idioma de quien lo ve; una lista de Strings.Ref se une con ", ".
local function resolveValue(value: any, lang: string): string
	if isRef(value) then
		return resolveRef(value :: Ref, lang)
	elseif type(value) == "table" then
		local parts = {}
		for _, item in value do
			table.insert(parts, resolveValue(item, lang))
		end
		return table.concat(parts, ", ")
	end
	return tostring(value)
end

function format(key: string, args: { [string]: any }?, lang: string): string
	local text = tables[lang][key] or en[key]
	if not text then
		warn(`[Strings] Falta la clave {key}`)
		return key
	end
	if args then
		text = string.gsub(text, "{(%w+)}", function(name)
			local value = args[name]
			if value == nil then
				return "{" .. name .. "}"
			end
			return resolveValue(value, lang)
		end)
	end
	return text
end

function Strings.Get(key: string, args: { [string]: any }?, who: (Player | string)?): string
	return format(key, args, Strings.Language(who))
end

-- Lo mismo que Get, pero desde un Strings.Ref (aplica mayúsculas/minúsculas).
function Strings.Resolve(ref: Ref, who: (Player | string)?): string
	return resolveRef(ref, Strings.Language(who))
end

-- SERVIDOR: pone un texto en una propiedad (ActionText, ObjectText, Text,
-- DisplayName...) en inglés y lo ata a su clave para que cada jugador lo vea en
-- su idioma. Llamarlo de nuevo con otra clave cambia el texto para todos.
function Strings.Bind(instance: Instance, property: string, key: string, args: { [string]: any }?, case: string?)
	local ref = Strings.Ref(key, args, case)
	local inst: any = instance
	inst[property] = Strings.Resolve(ref, "en")
	instance:SetAttribute(Strings.AttributePrefix .. property, HttpService:JSONEncode(ref))
	CollectionService:AddTag(instance, Strings.LocalizedTag)
end

return Strings
