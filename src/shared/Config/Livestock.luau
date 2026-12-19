--!strict
-- Corral y cría de animales (Maxi, 17-dic; plan "Economía v2", sector ganadería).
--
--   * El Corral (local Pescadería + Corral, pórtico este del mercado) vende crías
--     SIN LÍMITE de guajolote, pato, conejo y codorniz.
--   * La cría aparece VISIBLE en la casa del jugador (afuera de su casa, en un
--     lugar fijo). El cupo depende del tamaño (clase) de la casa.
--   * Los animales comen comida PROCESADA del Granero (masa, frijol desgranado,
--     calabaza picada, chile molido, chía remojada): se la das con la comida en
--     la mano y [E] sobre el animal. Solo crece mientras está alimentado: con
--     comida a tiempo madura en ~GrowSeconds (10 min).
--   * El animal adulto se "cosecha" con [E] y da 1 carne (objeto Carne_*); el
--     guajolote y el pato dan además plumas (objeto "Plumas", materia prima de
--     la Plumería). La carne se vende al Corral a precio fijo (con inflación y
--     tributo). Sin huevos.
--   * El Corral tiene existencias con tope por carne. La ciudad consume cada
--     minuto (EatsPerMinute x Config.Economy.DemandScale) y los NPC compradores
--     (MarketNpcService, mostrador "Corral") se llevan algo sin pasar de Floor.
--   * Al morir (o al perder la casa) se pierden los animales, como la casa.
--
-- Números (precios, tiempos, topes) míos, SIN ok de Maxi: se ajustan aquí sin
-- tocar el código. Precios a índice 1 (se multiplican por la inflación).

export type Species = {
	Id: string, -- "Guajolote"
	Name: string, -- clave de Strings: "Turkey"
	Much: string, -- clave de Strings: "plenty of turkey meat"
	Meat: string, -- Id del objeto (Config.Agriculture.Items)
	ChickPrice: number, -- lo que cuesta 1 cría
	Pays: number, -- lo que paga el Corral por 1 carne (antes del tributo)
	Cap: number, -- tope de existencias de carne del Corral
	EatsPerMinute: number, -- lo que gasta la ciudad por minuto (con 10 jugadores o menos)
	Portions: number, -- porciones procesadas que necesita para madurar
	Feathers: number, -- plumas que da al cosecharlo
	Kind: string, -- "bird" | "rabbit" (forma de la pieza provisional)
	Length: number, -- largo del adulto en studs (pieza provisional)
	Body: Color3,
	Head: Color3,
	Accent: Color3, -- pico / patas / orejas
}

local Species: { Species } = {
	{
		Id = "Guajolote", Name = "LIVE_GUAJOLOTE", Much = "LIVE_MUCH_GUAJOLOTE", Meat = "Carne_Guajolote",
		ChickPrice = 45, Pays = 90, Cap = 40, EatsPerMinute = 0.3, Portions = 4, Feathers = 3,
		Kind = "bird", Length = 3.2,
		Body = Color3.fromRGB(88, 58, 36), Head = Color3.fromRGB(170, 52, 44), Accent = Color3.fromRGB(214, 168, 70),
	},
	{
		Id = "Pato", Name = "LIVE_PATO", Much = "LIVE_MUCH_PATO", Meat = "Carne_Pato",
		ChickPrice = 30, Pays = 62, Cap = 40, EatsPerMinute = 0.3, Portions = 3, Feathers = 2,
		Kind = "bird", Length = 2.4,
		Body = Color3.fromRGB(226, 220, 205), Head = Color3.fromRGB(52, 104, 70), Accent = Color3.fromRGB(232, 150, 40),
	},
	{
		Id = "Conejo", Name = "LIVE_CONEJO", Much = "LIVE_MUCH_CONEJO", Meat = "Carne_Conejo",
		ChickPrice = 25, Pays = 50, Cap = 50, EatsPerMinute = 0.4, Portions = 3, Feathers = 0,
		Kind = "rabbit", Length = 2.0,
		Body = Color3.fromRGB(150, 140, 126), Head = Color3.fromRGB(160, 150, 136), Accent = Color3.fromRGB(226, 190, 190),
	},
	{
		Id = "Codorniz", Name = "LIVE_CODORNIZ", Much = "LIVE_MUCH_CODORNIZ", Meat = "Carne_Codorniz",
		ChickPrice = 12, Pays = 26, Cap = 60, EatsPerMinute = 0.5, Portions = 2, Feathers = 0,
		Kind = "bird", Length = 1.3,
		Body = Color3.fromRGB(136, 108, 76), Head = Color3.fromRGB(96, 74, 52), Accent = Color3.fromRGB(80, 60, 44),
	},
}

local SpeciesById: { [string]: Species } = {}
for _, species in Species do
	SpeciesById[species.Id] = species
end

return {
	Enabled = true, -- false = el Corral dice "Coming soon" y no hace nada
	BuyMeat = false, -- Max, 17-dic: los animales son solo adorno; el Corral vende crías pero NO compra carne
	Species = Species,
	SpeciesById = SpeciesById,

	Tag = "Corral", -- Model o pieza del mostrador; el [E] va en "Punto_E_Corral" (ver LivestockService)
	AnimalTag = "AnimalCorral", -- cada animal visible (Model)
	Folder = "Corral", -- ReplicatedStorage.Corral: atributo por carne = existencias
	AnimalsFolder = "Corral_Animales", -- Workspace: los animales de todas las casas
	PlayerAttribute = "CorralAnimales", -- atributo del Player (JSON): cupo y animales, para el menú
	TemplatesFolder = "Corral", -- ServerStorage.Corral.<Id>: modelo de Blender del adulto (opcional)

	PromptDistance = 10,
	MaxDistance = 20, -- para comprar y vender hay que estar junto al mostrador
	StartFraction = 0.1, -- abre con 10 % de existencias
	WarnFraction = 0.8, -- desde aquí avisa "hay mucha carne de guajolote"
	BuyAmounts = { 1, 3 } :: { number },
	SellForbiddenRoles = { Criminal = true } :: { [string]: boolean },
	BuyForbiddenRoles = { Criminal = true } :: { [string]: boolean },

	-- Crianza.
	GrowSeconds = 600, -- segundos CON comida para madurar (~10 min)
	BufferPortions = 2, -- cuántas porciones acepta de una vez (más = "no tiene hambre")
	TickSeconds = 2,
	CareDistance = 16, -- para alimentar o cosechar hay que estar junto al animal
	-- Tamaño visible según el avance (cría, joven, casi adulto, adulto).
	StageScales = { 0.42, 0.62, 0.82, 1.0 } :: { number },

	-- Cupo por clase de casa (Config.Houses.Classes).
	HouseCapacity = { Baja = 2, Media = 4, MediaAlta = 6, Alta = 8, Palacio = 12 } :: { [string]: number },

	-- Dónde se paran. 1) Piezas con la etiqueta CorralSlot dentro de la casa (o con
	-- el atributo CasaId): una por lugar; si hay, mandan (el cupo es cuántas hay,
	-- hasta el de la clase). 2) Si no, un anillo alrededor de la caja de la casa:
	-- se prueban Candidates puntos y se queda con los de suelo firme, sin agua ni
	-- obstáculos, separados Spacing studs.
	Slots = {
		Tag = "CorralSlot",
		Ring = { Margin = 7, Spacing = 4.5, Candidates = 48, StartAngle = 0.4, MaxRise = 12 },
	},

	-- Los animales se mueven solos, pero solo en cada cliente (cuesta cero al servidor).
	Wander = { Radius = 3.2, Speed = 1.1, PickSeconds = { 3, 8 }, ViewDistance = 140 },

	-- Mostrador provisional (mientras no esté el local de verdad): junto al lugar
	-- de la Pescadería, hacia el sur.
	Placeholder = { Enabled = true, X = 962, Z = 916, Giro = 90 },

	-- Piezas provisionales de los objetos del inventario (hasta tener los de Blender).
	Items = {
		Carne_Guajolote = { Size = Vector3.new(0.9, 0.5, 0.6), Color = Color3.fromRGB(198, 120, 96) },
		Carne_Pato = { Size = Vector3.new(0.8, 0.45, 0.55), Color = Color3.fromRGB(190, 110, 90) },
		Carne_Conejo = { Size = Vector3.new(0.7, 0.4, 0.5), Color = Color3.fromRGB(206, 130, 110) },
		Carne_Codorniz = { Size = Vector3.new(0.5, 0.3, 0.4), Color = Color3.fromRGB(196, 124, 100) },
		Plumas = { Size = Vector3.new(0.2, 0.9, 0.5), Color = Color3.fromRGB(236, 226, 206) },
	} :: { [string]: { Size: Vector3, Color: Color3 } },
	FeatherItem = "Plumas",
}
