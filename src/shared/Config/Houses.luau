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
--   * Nobles: residencia gratis en el recinto (CasaId 76-80) y 1 casa más.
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

	-- Residencias del recinto imperial: gratis para los Nobles mientras lo sean.
	NobleResidences = { 76, 77, 78, 79, 80 },

	-- "Ir a mi casa"
	Teleport = {
		Cooldown = 300, -- segundos
		CombatSeconds = 20, -- no se puede si te hicieron daño hace menos de esto
		OutsideStuds = 8, -- qué tan afuera de la puerta apareces
	},

	-- Letrero flotante sobre la puerta.
	Sign = { MaxDistance = 60, Height = 7 },

	-- Fotos del menú por letra (rbxassetid://...). Vacío = tarjeta con la letra.
	Photos = {
		A = "", B = "", C = "", D = "", E = "", F = "", G = "",
		H = "", I = "", J = "", K = "", L = "", M = "", N = "",
	} :: { [string]: string },
}
