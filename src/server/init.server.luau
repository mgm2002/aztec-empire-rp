-- Punto de entrada del servidor (ServerScriptService > Server).
--
-- Carga todos los ModuleScripts de la carpeta Services en dos pasos:
--   1. Init()  de todos (preparar tablas, conectar señales; sin esperas largas)
--   2. Start() de todos, cada uno en su propio hilo (bucles y eventos)
-- Un servicio puede tener Priority (número; menor = carga antes, por defecto 100).
-- Si un servicio falla, se avisa en la consola y los demás siguen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local GameState = require(Shared.GameState)

Remotes.Setup()
GameState.Setup()

type Service = {
	Priority: number?,
	Init: (() -> ())?,
	Start: (() -> ())?,
}

local loaded: { { name: string, service: Service } } = {}

for _, module in script.Services:GetChildren() do
	if module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			table.insert(loaded, { name = module.Name, service = result })
		else
			warn(`[Servidor] No se pudo cargar {module.Name}: {result}`)
		end
	end
end

table.sort(loaded, function(a, b)
	local pa = a.service.Priority or 100
	local pb = b.service.Priority or 100
	if pa == pb then
		return a.name < b.name
	end
	return pa < pb
end)

for _, entry in loaded do
	local init = entry.service.Init
	if init then
		local ok, err = pcall(init)
		if not ok then
			warn(`[Servidor] Error en {entry.name}.Init: {err}`)
		end
	end
end

for _, entry in loaded do
	local start = entry.service.Start
	if start then
		task.spawn(function()
			local ok, err = pcall(start)
			if not ok then
				warn(`[Servidor] Error en {entry.name}.Start: {err}`)
			end
		end)
	end
end

local names = {}
for _, entry in loaded do
	table.insert(names, entry.name)
end
print(`[{Config.GameName} {Config.Version}] Servidor listo con {#loaded} servicios: {table.concat(names, ", ")}`)
