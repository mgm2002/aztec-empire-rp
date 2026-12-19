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

	-- Escenario: el personaje se queda quieto aquí mientras elige. Es el patio
	-- frente al Templo Mayor, de cara al poniente; la cámara lo ve de frente
	-- con el templo detrás. El servidor busca el suelo con un rayo hacia abajo
	-- desde Position.Y + RaycastUp (si no encuentra, usa Position.Y).
	-- Para moverlo: ponerse donde se quiere, mirar hacia donde mirará la cámara
	-- y cambiar Position / Facing.
	Stage = {
		Position = Vector3.new(1425, 56, 550),
		Facing = Vector3.new(-1, 0, 0), -- hacia donde mira el personaje (hacia la cámara)
		RaycastUp = 60,
	},

	-- Cámara del escenario (cliente).
	Camera = {
		Distance = 11, -- studs entre la cámara y el personaje
		Height = 0.4, -- altura de la cámara sobre el pecho del personaje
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
