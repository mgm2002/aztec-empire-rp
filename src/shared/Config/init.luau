--!strict
-- Configuración general del juego (ReplicatedStorage > Shared > Config).
-- Los valores de cada sistema viven en los módulos hijos:
--   Config.Features interruptores de lo que aún no sale (roles y mapa)
--   Config.Roles    Teams, orden de sucesión, cupos y colores
--   Config.Outfits  vestimenta de roles y NPC (cuerpo, ropa 2D, accesorios)
--   Config.Economy  salario, tributo, inflación y precios grandes
--   Config.Needs    necesidades, edad y enfermedad
--   Config.Time     reloj del día y la noche, calendario azteca
--   Config.Weather  clima del Valle de México
--   Config.Lighting luz por hora del día, agua del lago y fuegos
--   Config.Altars   altares de ofrenda y Alegría de los Dioses
--   Config.Idols    rezar a los ídolos de los templos (+1 en una barra)
--   Config.Agriculture cultivos, objetos del inventario y Granero
--   Config.Map      mapa a pantalla completa (imágenes, acercamiento, lugares)
--   Config.Npcs     gente de ambiente que camina (cuánta, por dónde y a qué hora)
--   Config.Laws     las leyes del Imperio (interruptores del Emperador)
--   Config.Crime    golpes, delitos, arrestos, prisión y justicia (apagado hasta el 1 ene)
--   Config.Fishing  pesca, Pescadería y mostrador del local de Herramientas
--   Config.Jewelry  taller de joyería del Local Minerales (joyas, existencias, distintivo)
--   Config.Livestock Corral y cría de animales en casa (guajolote, pato, conejo, codorniz)
--   Config.Herbolaria hierbas de chinampa y remedios de la Herbolaria
--   Config.Codices  Puesto de Códices: materias del Calmécac y libros
--   Config.Crafts   Cerámica, Textiles, Copal y Plumería (tiendas, torno y telar en casa, ofrendas)
--   Config.Onboarding creación de personaje al entrar (género, piel, rostro, rol) y dónde aparece cada rol
-- Cambiar números aquí no requiere tocar el código de los sistemas.

local Config = {
	GameName = "Aztec Empire RP",
	Version = "0.1.0-dev",

	-- Mundo. El terreno se generó a escala 3.5x: 10,752 studs de lado
	-- y la ciudad mide unos 4,200 (cruzarla caminando toma unos 4 minutos).
	-- Las distancias de los sistemas (spawns, calzadas, velocidad) deben
	-- leerse de aquí.
	World = {
		TerrainScale = 3.5,
		MapSizeStuds = 10752,
		CitySizeStuds = 4200,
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
		ApprovalVote = { Max = 4, Window = 1 },
		RequestAction = { Max = 12, Window = 1 },
		RespondRequest = { Max = 6, Window = 1 },
		NpcSync = { Max = 2, Window = 10 }, -- el cliente solo saluda al entrar
	},

	-- Aprobación del Emperador: cada jugador mueve su voto con - y + en
	-- pasos de Step; la barra muestra el promedio de quienes votaron.
	-- Al cambiar de Emperador los votos vuelven a empezar.
	Approval = { Start = 50, Step = 10, Min = 0, Max = 100 },

	-- Lo que sale en cada actualización (false = apagado). Ver Config.Features.
	Features = require(script.Features),

	Roles = require(script.Roles),
	Outfits = require(script.Outfits),
	Economy = require(script.Economy),
	Needs = require(script.Needs),
	Time = require(script.Time),
	Weather = require(script.Weather),
	Lighting = require(script.Lighting),
	Altars = require(script.Altars),
	Idols = require(script.Idols),
	Agriculture = require(script.Agriculture),
	Houses = require(script.Houses),
	Map = require(script.Map),
	Npcs = require(script.Npcs),
	Laws = require(script.Laws),
	Crime = require(script.Crime),
	Fishing = require(script.Fishing),
	Jewelry = require(script.Jewelry),
	Livestock = require(script.Livestock),
	Herbolaria = require(script.Herbolaria),
	Codices = require(script.Codices),
	Crafts = require(script.Crafts),
	Onboarding = require(script.Onboarding),
}

return Config
