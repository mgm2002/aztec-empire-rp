--!strict
-- LocalizeController: traduce, solo en la pantalla de cada jugador, los textos
-- que arma el SERVIDOR y ven todos (letreros de [E] de ProximityPrompt, carteles
-- del mundo, nombres sobre NPC).
--
-- El servidor los deja en inglés con Strings.Bind(instancia, "Propiedad", clave,
-- datos), que además guarda la clave en un atributo "Loc_<Propiedad>" y etiqueta
-- la instancia con "Localized". Aquí se lee esa clave y se cambia la propiedad
-- localmente al idioma del jugador (Strings.Language). Con inglés no se hace nada.
--
-- Si el servidor cambia el texto después (otro Bind o un cambio de la propiedad),
-- se vuelve a poner el idioma del jugador.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.Strings)

local LocalizeController = {}
LocalizeController.Priority = 5 -- antes que los demás: que no se vea inglés un instante

local PREFIX = Strings.AttributePrefix
local TAG = Strings.LocalizedTag

-- Texto de una propiedad ya atada: lo traduce y lo pone si cambió.
local function apply(instance: Instance, property: string)
	local raw = instance:GetAttribute(PREFIX .. property)
	if type(raw) ~= "string" then
		return
	end
	local ok, ref = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(ref) ~= "table" or type(ref.k) ~= "string" then
		return
	end
	local text = Strings.Resolve(ref)
	local inst: any = instance
	local okRead, current = pcall(function()
		return inst[property]
	end)
	if okRead and current ~= text then
		pcall(function()
			inst[property] = text
		end)
	end
end

local function track(instance: Instance)
	local watched: { [string]: boolean } = {}
	local function watch(property: string)
		apply(instance, property)
		if watched[property] then
			return
		end
		watched[property] = true
		-- Si el servidor vuelve a escribir la propiedad en inglés, la traducimos otra vez.
		local okSignal, signal = pcall(function()
			return instance:GetPropertyChangedSignal(property)
		end)
		if okSignal then
			signal:Connect(function()
				apply(instance, property)
			end)
		end
	end
	for name in instance:GetAttributes() do
		if string.sub(name, 1, #PREFIX) == PREFIX then
			watch(string.sub(name, #PREFIX + 1))
		end
	end
	-- El atributo puede llegar después que la etiqueta, o cambiar con otro Bind.
	instance.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, #PREFIX) == PREFIX then
			watch(string.sub(name, #PREFIX + 1))
		end
	end)
end

function LocalizeController.Start()
	if Strings.Language() == "en" then
		return
	end
	local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function handle(instance: Instance)
		if seen[instance] then
			return
		end
		seen[instance] = true
		track(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(handle)
	for _, instance in CollectionService:GetTagged(TAG) do
		handle(instance)
	end
end

return LocalizeController
