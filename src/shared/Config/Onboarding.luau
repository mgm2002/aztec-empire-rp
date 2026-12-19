--!strict
-- Creación de personaje al entrar (Max, 19-dic): después del título y de dar
-- Jugar, el jugador elige género, tono de piel, rostro y rol viendo su
-- personaje en vivo; luego aparece en el lugar de su rol.
--
-- NADA de esto se guarda (solo el cacao y las compras con Robux): cada vez
-- que entra crea un personaje nuevo. Cuesta cacao ya ganado en otras sesiones.
--
-- OnboardingService (servidor) valida la compra y mueve al jugador;
-- Cinematic/Onboarding (cliente) dibuja las pantallas.

export type RoleChoice = {
	Id: string, -- Id de Config.Roles
	PriceKey: string?, -- campo de Config.Economy con el precio (nil = gratis)
	Locked: string?, -- "Gamepass" = todavía no se vende (Max: "luego vemos eso")
	StartAge: number?, -- edad con la que nace (si falta, Config.Needs.Age.Start)
	LawId: string?, -- ley del Emperador que debe estar abierta para elegirlo
}

local Onboarding = {
	-- false = como antes (aparece Campesino sin menú).
	Enabled = true,

	-- Escenario: el personaje se queda quieto aquí mientras elige. Es la
	-- plataforma al pie de la escalinata del Templo Mayor (suelo Y 68.6, entre
	-- los dos braseros y delante de las cabezas de serpiente), de cara al
	-- poniente; la cámara lo ve de frente con la escalinata detrás.
	-- El servidor busca el suelo con un rayo hacia abajo desde
	-- Position.Y + RaycastUp y solo lo acepta si queda a menos de MaxGroundDiff
	-- de Position.Y (si no, usa Position.Y): así un techo o una malla rara no lo
	-- suben ni lo entierran.
	-- Para moverlo: ponerse donde se quiere, mirar hacia donde mirará la cámara
	-- y cambiar Position (con la Y del suelo) / Facing.
	Stage = {
		Position = Vector3.new(1378, 68.6, 544.5),
		Facing = Vector3.new(-1, 0, 0), -- hacia donde mira el personaje (hacia la cámara)
		RaycastUp = 30,
		MaxGroundDiff = 6,
	},

	-- Cámara del escenario (cliente).
	Camera = {
		Distance = 14, -- studs entre la cámara y el personaje (cuerpo entero con la tarima)
		FocusUp = 0.2, -- a qué altura sobre la cintura apunta la cámara (centro del cuerpo)
		Height = 0.6, -- cuánto más arriba que ese punto va la cámara (mira apenas hacia abajo)
		Fov = 38,
		-- Cuánto del ancho de la pantalla se corre el personaje hacia la derecha
		-- (el panel de elección queda a la izquierda). En pantallas altas (celular
		-- vertical) se centra y se sube.
		SideShift = 0.34,
		TweenSeconds = 1.2,
	},

	-- Roles del menú (en este orden). Cuánto cuesta lo pone Config.Economy.
	Roles = {
		{ Id = "Peasant" },
		{ Id = "Citizen", PriceKey = "Citizenship", LawId = "PeasantCitizenship" },
		{ Id = "Warrior", PriceKey = "Warrior", StartAge = 16, LawId = "WarriorEnlistment" },
		{ Id = "HighPriest", Locked = "Gamepass" },
		{ Id = "Noble", Locked = "Gamepass" },
	} :: { RoleChoice },

	-- Dónde aparece cada rol al terminar: la primera etiqueta que tenga piezas
	-- en el mapa. El Emperador siempre aparece en el trono.
	SpawnTags = {
		Peasant = { "PeasantSpawn" },
		Citizen = { "MarketSpawn", "CitySpawn" },
		Warrior = { "ThroneRoomSpawn", "ThroneSpawn" },
		Emperor = { "ThroneSpawn" },
	} :: { [string]: { string } },

	-- Puntos de aparición que pone el servidor al arrancar (pieza invisible con
	-- esa etiqueta) cuando el mapa no tiene ninguna pieza con ella. Si Max pone
	-- piezas a mano con la etiqueta en Studio, mandan las suyas.
	-- Facing = hacia dónde mira el jugador al aparecer; Size = área (al azar
	-- dentro de ella, ±3 studs) para que varios no aparezcan encimados.
	SpawnPoints = {
		-- Ciudadano (Max, 19-dic, con captura): ARRIBA, en la galería del piso
		-- superior del mercado (piso rojo Y 72.6) a donde llega la escalinata,
		-- entre las columnas x 840.4 / 850.8 (fila z 776.5) y el borde de la
		-- escalinata (z ~799), mirando hacia la plaza (sur).
		MarketSpawn = {
			Position = Vector3.new(845.6, 72.6, 789),
			Facing = Vector3.new(0, 0, 1),
			Size = Vector3.new(6, 1, 4),
		},
	} :: { [string]: { Position: Vector3, Facing: Vector3, Size: Vector3 } },

	-- Si el cliente no responde (error de pantalla), el servidor termina la
	-- creación solo con Campesino y lo que ya hubiera elegido.
	FallbackSeconds = 600,
}

-- Precio del rol. Max (19-dic): los precios de rol son FIJOS (50, 250...);
-- la inflación (PriceIndex) no los toca.
function Onboarding.PriceOf(choice: RoleChoice): number
	local Economy = require(script.Parent.Economy)
	local base = if choice.PriceKey then (Economy :: any)[choice.PriceKey] else 0
	if type(base) ~= "number" or base <= 0 then
		return 0
	end
	return math.floor(base)
end

function Onboarding.Choice(roleId: string): RoleChoice?
	for _, choice in Onboarding.Roles do
		if choice.Id == roleId then
			return choice
		end
	end
	return nil
end

return Onboarding
