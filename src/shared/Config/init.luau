--!strict
-- Configuración general del juego (ReplicatedStorage > Shared > Config).
-- Los valores de cada sistema viven en los módulos hijos:
--   Config.Roles    Teams, orden de sucesión, cupos y colores
--   Config.Economy  salario, tributo, inflación y precios grandes
--   Config.Needs    necesidades y edad
-- Cambiar números aquí no requiere tocar el código de los sistemas.

local Config = {
	GameName = "Aztec Empire RP",
	Version = "0.1.0-dev",

	-- Mundo. El terreno se generó a escala 4x: unos 12,300 studs de lado
	-- y la ciudad mide unos 4,800 (cruzarla caminando toma unos 5 minutos).
	-- Las distancias de los sistemas (spawns, calzadas, velocidad) deben
	-- leerse de aquí.
	World = {
		TerrainScale = 4,
		MapSizeStuds = 12288,
		CitySizeStuds = 4800,
		WalkSpeed = 16, -- velocidad normal de Roblox
	},

	-- Guardado de datos (ProfileStore).
	Data = {
		StoreName = "PlayerData_v1",
		-- En Studio se usa otra tienda para que las pruebas no toquen
		-- los datos de los jugadores reales.
		StudioStoreName = "PlayerData_Studio_v1",
	},

	-- Cuántas veces por ventana puede un cliente usar cada RemoteEvent.
	RateLimits = {
		Default = { Max = 10, Window = 1 },
		EmperorCommand = { Max = 4, Window = 1 },
	},

	Roles = require(script.Roles),
	Economy = require(script.Economy),
	Needs = require(script.Needs),
}

return Config
