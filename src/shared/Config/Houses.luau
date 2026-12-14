--!strict
-- Casas: clases, precios, quién puede tener cuáles, renta, llaves.
-- Decisiones de Max (12-dic, hilo "Diseñar el menú de casas"):
--   * 80 casas (Workspace.Casas, atributo CasaId y Plantilla "CASA_X").
--   * Precio por letra; la renta cuesta el 20% del precio cada 10 min.
--   * Citizens para arriba compran cualquier casa (hasta palacios); los
--     Peasants solo de clase baja; los Criminals ninguna.
--   * Lo que se paga va al Emperador; lo de las casas de un Elite, al Elite.
--   * Elite: hasta 3 casas y puede rentarlas; quien le renta puede
--     proponerle comprarla.
--   * Nobles: palacio gratis en el recinto (CasaId 76-79 = A-D) y 1 casa más.
--     Max 13-dic: los palacios no están en el catálogo y conservan sus
--     muebles; al 1er Noble que nombra el Emperador le toca el A, al 2o el B...
--     Si muere, sube al trono, cambia de rol o sale, el palacio queda vacante
--     para el siguiente Noble que se nombre.
--   * La casa se pierde al morir o salir del juego.
-- Precios en cacao a índice 1 (EconomyService.Price los ajusta).

export type HouseClass = {
	Id: string,
	Name: string, -- clave de Strings
	Letters: { string },
}

local Classes: { HouseClass } = {
	{ Id = "Baja", Name = "HOUSE_CLASS_BAJA", Letters = { "N", "M", "L", "K", "J" } },
	{ Id = "Media", Name = "HOUSE_CLASS_MEDIA", Letters = { "I", "H" } },
	{ Id = "MediaAlta", Name = "HOUSE_CLASS_MEDIA_ALTA", Letters = { "G", "F" } },
	{ Id = "Alta", Name = "HOUSE_CLASS_ALTA", Letters = { "E" } },
	{ Id = "Palacio", Name = "HOUSE_CLASS_PALACIO", Letters = { "D", "C", "B", "A" } },
}

local ClassOfLetter: { [string]: HouseClass } = {}
for _, class in Classes do
	for _, letter in class.Letters do
		ClassOfLetter[letter] = class
	end
end

return {
	Classes = Classes,
	ClassOfLetter = ClassOfLetter,

	-- Precio de compra por letra de plantilla.
	Prices = {
		N = 100, M = 120, L = 140, K = 160, J = 200,
		I = 350, H = 400,
		G = 600, F = 700,
		E = 1200,
		D = 2500, C = 2700, B = 2900, A = 3000,
	},

	-- Renta de la ciudad: fracción del precio cada RentPeriod segundos.
	RentFraction = 0.20,
	-- Max 13-dic: al dejar una casa comprada se devuelve esta parte de lo que se
	-- pagó por ella (la renta no se devuelve; morir o salir del juego no devuelve nada).
	LeaveRefund = 0.5,

	-- Max 13-dic: las casas sin dueño quedan sin muebles; aparecen al comprarla o
	-- rentarla y se guardan otra vez al dejarla. Carpetas de cada casa que se
	-- guardan en ServerStorage.MueblesCasasLibres mientras está libre.
	EmptyWhenFree = true,
	FurnitureFolders = { "Mobiliario" },
	-- Lo que SÍ se queda en la casa libre (Max 13-dic): todas las antorchas y
	-- luces (nombre con estas palabras o con fuego/luz adentro) y 1 de cada básico (sin petate).
	-- Los básicos van primero: si hay 2 fogones, solo se queda 1.
	KeepLights = { "Antorcha", "Pebetero", "Brasero", "Lampara" },
	KeepBasics = { "Fogon", "Metate" },
	-- Segundos tras arrancar antes de vaciar las libres (que SistemaMuebles y los
	-- demás scripts del lugar terminen de preparar los muebles).
	EmptyDelay = 5,
	RentPeriod = 600,
	RentGrace = 60, -- segundos para juntar la renta antes de perder la casa

	-- Renta que un Elite puede pedir por cada 10 min.
	EliteRent = { Min = 1, Max = 5000 },

	-- Cuántas casas puede tener cada quien (sin contar la residencia de Noble).
	MaxHouses = 1,
	MaxHousesElite = 3,
	MaxKeys = 5,

	-- Letras que puede comprar o rentar cada rol. nil = todas.
	-- Criminals: ninguna (lista vacía).
	LettersByRole = {
		Peasant = { "N", "M", "L", "K", "J" },
		Criminal = {},
	} :: { [string]: { string } },

	-- Palacios de los Nobles en el recinto imperial, en orden de entrega (A, B, C, D).
	NobleResidences = { 76, 77, 78, 79 },

	-- "Ir a mi casa"
	Teleport = {
		Cooldown = 300, -- segundos
		CombatSeconds = 20, -- no se puede si te hicieron daño hace menos de esto
		OutsideStuds = 8, -- qué tan afuera de la puerta apareces
	},

	-- Letrero flotante sobre la puerta.
	-- Letrero de la puerta (dueño o "se vende"). Max 13-dic: chico y solo de cerca.
	Sign = { MaxDistance = 45, Height = 7, Width = 170, Tall = 24 },

	-- Fotos del menú por letra (rbxassetid://...). Vacío = tarjeta con la letra.
	-- Subidas por Max el 13-dic (assets/casas/Casa_<letra>.png).
	Photos = {
		A = "rbxassetid://73869475434259",
		B = "rbxassetid://78985887655446",
		C = "rbxassetid://139019938559701",
		D = "rbxassetid://125261757331771",
		E = "rbxassetid://87127610332437",
		F = "rbxassetid://81917329492204",
		G = "rbxassetid://100877970185781",
		H = "rbxassetid://95359304666340",
		I = "rbxassetid://82258994166081",
		J = "rbxassetid://98315270968304",
		K = "rbxassetid://115128173113128",
		L = "rbxassetid://70677343327952",
		M = "rbxassetid://130887282230161",
		N = "rbxassetid://83473034866376",
	} :: { [string]: string },
}
