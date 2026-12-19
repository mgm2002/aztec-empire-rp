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

	-- Si el cliente no responde (error de pantalla), el servidor termina la
	-- creación solo con Campesino y lo que ya hubiera elegido.
	FallbackSeconds = 600,
}

-- Precio que ve el jugador con el índice de precios de ahora (mismo
-- redondeo que EconomyService.Price).
function Onboarding.PriceOf(choice: RoleChoice, priceIndex: number): number
	local Economy = require(script.Parent.Economy)
	local base = if choice.PriceKey then (Economy :: any)[choice.PriceKey] else 0
	if type(base) ~= "number" or base <= 0 then
		return 0
	end
	return math.max(1, math.floor(base * priceIndex + 0.5))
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
