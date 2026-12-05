-- Punto de entrada del cliente (StarterPlayerScripts > Client).
--
-- Carga los ModuleScripts de la carpeta Controllers igual que el servidor
-- carga sus servicios: primero Init() de todos y luego Start() de cada uno
-- en su propio hilo. Priority opcional (menor = antes, por defecto 100).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

type Controller = {
	Priority: number?,
	Init: (() -> ())?,
	Start: (() -> ())?,
}

local loaded: { { name: string, controller: Controller } } = {}

for _, module in script.Controllers:GetChildren() do
	if module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			table.insert(loaded, { name = module.Name, controller = result })
		else
			warn(`[Cliente] No se pudo cargar {module.Name}: {result}`)
		end
	end
end

table.sort(loaded, function(a, b)
	local pa = a.controller.Priority or 100
	local pb = b.controller.Priority or 100
	if pa == pb then
		return a.name < b.name
	end
	return pa < pb
end)

for _, entry in loaded do
	local init = entry.controller.Init
	if init then
		local ok, err = pcall(init)
		if not ok then
			warn(`[Cliente] Error en {entry.name}.Init: {err}`)
		end
	end
end

for _, entry in loaded do
	local start = entry.controller.Start
	if start then
		task.spawn(function()
			local ok, err = pcall(start)
			if not ok then
				warn(`[Cliente] Error en {entry.name}.Start: {err}`)
			end
		end)
	end
end

print(`[{Config.GameName} {Config.Version}] Cliente listo con {#loaded} controladores`)
