--!strict
-- Etiquetas de CollectionService, pero solo lo que está en el mundo (Workspace).
--
-- CollectionService:GetTagged devuelve TODO lo que tiene la etiqueta, también
-- los respaldos y plantillas de ServerStorage o ReplicatedStorage
-- (_Respaldo_Casas_v5, _Respaldo_Muebles_Imperiales, plantillas de la cocina...).
-- Los servicios registraban esas copias viejas: por ejemplo, la cocina veía los
-- puestos v4/v6 del respaldo y solo 2 de 8 puestos tenían [E] en Play.
--
-- Uso:
--   Tagged.Get(tag)              -> lista de lo que está en Workspace
--   Tagged.Each(tag, callback)   -> llama callback con cada uno que ya está en
--                                   Workspace y con cada uno que entre después
--                                   (también si algo de ServerStorage se mueve a
--                                   Workspace, que la etiqueta no vuelve a avisar)
--   Tagged.InWorld(instance)     -> true si está dentro de Workspace
--
-- Each llama una sola vez por objeto mientras siga etiquetado; si se quita la
-- etiqueta o se borra, puede volver a llamarse cuando regrese.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Tagged = {}

type Callback = (Instance) -> ()

-- tag -> funciones registradas con Each
local watchers: { [string]: { Callback } } = {}
-- tag -> objetos que ya se entregaron (claves débiles: no detienen el borrado)
local delivered: { [string]: { [Instance]: boolean } } = {}
local descendantConnection: RBXScriptConnection? = nil

function Tagged.InWorld(instance: Instance): boolean
	return instance:IsDescendantOf(Workspace)
end

function Tagged.Get(tag: string): { Instance }
	local list = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsDescendantOf(Workspace) then
			table.insert(list, instance)
		end
	end
	return list
end

local function deliver(tag: string, instance: Instance)
	if not instance:IsDescendantOf(Workspace) then
		return
	end
	local seen = delivered[tag]
	if seen[instance] then
		return
	end
	seen[instance] = true
	for _, callback in watchers[tag] do
		task.spawn(callback, instance)
	end
end

-- Una sola conexión para todas las etiquetas: lo que entra a Workspace ya
-- etiquetado desde otro lugar del juego (ServerStorage, ReplicatedStorage).
local function ensureDescendantWatch()
	if descendantConnection then
		return
	end
	descendantConnection = Workspace.DescendantAdded:Connect(function(instance)
		for _, tag in instance:GetTags() do
			if watchers[tag] then
				deliver(tag, instance)
			end
		end
	end)
end

function Tagged.Each(tag: string, callback: Callback)
	local first = watchers[tag] == nil
	if first then
		watchers[tag] = {}
		delivered[tag] = setmetatable({}, { __mode = "k" }) :: any
	end
	table.insert(watchers[tag], callback)
	ensureDescendantWatch()

	-- Los que ya están: solo a este callback (los demás ya los recibieron).
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsDescendantOf(Workspace) then
			delivered[tag][instance] = true
			task.spawn(callback, instance)
		end
	end

	if first then
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
			deliver(tag, instance)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
			delivered[tag][instance] = nil
		end)
	end
end

return Tagged
