--!strict
-- Cerámica, Textiles, Copal y Plumería (Maxi, 17-dic; plan "Economía v2").
--
--   * Picar en la cantera da el mineral + 4 escombros (MiningService). El
--     escombro se apila de a 200 y se vende al local de Cerámica, que paga
--     1 cacao por cada 4 (0.25 c/u; el doc propone esto para no duplicar el
--     ingreso del minero) y lo "quema" en sus hornos (Use por minuto).
--   * Cerámica y Textiles (locales de la nave sur): venden materia prima sin
--     límite (barro e hilo, como las semillas) y compran las piezas que el
--     jugador hace en CASA con un minijuego corto (torno / telar). Las
--     revenden: precio fijo con existencias y tope (como la Pescadería).
--   * Copal y ofrendas (puesto de la plaza): vende copal con existencias que se
--     reponen solas. AltarService pide 1 copal por ofrenda; las grandes (altares
--     del Templo Mayor) piden además una pieza de cerámica o una joya.
--   * Plumería (puesto de la plaza): compra plumas (las dan las aves maduras
--     del Corral) y vende adornos de pluma que su artesano hace con ellas.
--   * Los NPC compran (y entregan) en todos los mostradores. Precios fijos:
--     los NPC solo mueven existencias (MarketNpcService).
--   * El Séquito NO ayuda con las ofrendas (decisión de Maxi).
--
-- Precios a índice de inflación 1 (se multiplican con EconomyService.Price).
-- Todo ajustable aquí sin tocar el código. Enabled = false apaga las ventas
-- ("Coming soon") y deja los objetos y el escombro sin efecto.

export type Entry = {
	Id: string, -- objeto de Config.Agriculture.Items
	Buy: number?, -- cacao que paga el local por Bundle unidades (nil = no las compra)
	Bundle: number?, -- se compra de a N (por defecto 1)
	Sell: number?, -- cacao que cobra el local por 1 (nil = no la vende)
	Cap: number?, -- tope de existencias del local (nil = ilimitado, sin existencias)
	Start: number?, -- fracción del tope con que abre
	Use: number?, -- lo que gasta la ciudad por minuto (con 10 jugadores o menos)
	Restock: number?, -- lo que se repone solo por minuto (mercaderes que traen mercancía)
	Make: { [string]: number }?, -- el artesano del local la fabrica con esto (Plumería)
	MakeSeconds: number?,
}

export type Shop = {
	Id: string,
	Title: string, -- clave de Strings (ventana y [E])
	Action: string, -- clave de Strings
	Words: { string }, -- pedazos del nombre del local (minúsculas, sin acentos) para hallarlo
	Tag: string?, -- etiqueta del Model del puesto (Copal, Plumería)
	Fallback: Vector3, -- mostrador si no hay modelo ni local (y centro de la mesa provisional)
	Facing: Vector3,
	Entries: { Entry },
}

export type Recipe = {
	Id: string, -- pieza que sale (objeto de Agriculture.Items)
	Station: string, -- "Torno" | "Telar"
	Needs: { [string]: number }, -- materia prima
	OfferJoy: number?, -- Alegría extra al ofrendarla en un altar grande
}

local Shops: { Shop } = {
	{
		Id = "Ceramica",
		Title = "CRAFT_CERAMICA_TITLE",
		Action = "CRAFT_ACTION",
		Words = { "ceramic", "cerámic" },
		Fallback = Vector3.new(905.5, 65.4, 978),
		Facing = Vector3.new(0, 0, -1),
		Entries = {
			{ Id = "Escombro", Buy = 1, Bundle = 4, Cap = 800, Start = 0.1, Use = 8 },
			{ Id = "Barro", Sell = 1 },
			{ Id = "Cuenco", Buy = 4, Sell = 7, Cap = 15, Start = 0.25, Use = 0.4 },
			{ Id = "Olla", Buy = 7, Sell = 12, Cap = 12, Start = 0.25, Use = 0.3 },
			{ Id = "Incensario", Buy = 12, Sell = 20, Cap = 10, Start = 0.25, Use = 0.2 },
		},
	},
	{
		Id = "Textiles",
		Title = "CRAFT_TEXTILES_TITLE",
		Action = "CRAFT_ACTION",
		Words = { "textil" },
		Fallback = Vector3.new(869.5, 65.4, 978),
		Facing = Vector3.new(0, 0, -1),
		Entries = {
			{ Id = "Hilo", Sell = 1 },
			{ Id = "Ayate", Buy = 4, Sell = 7, Cap = 15, Start = 0.25, Use = 0.4 },
			{ Id = "Manta", Buy = 6, Sell = 10, Cap = 12, Start = 0.25, Use = 0.35 },
			{ Id = "Huipil", Buy = 9, Sell = 15, Cap = 10, Start = 0.25, Use = 0.3 },
		},
	},
	{
		Id = "Copal",
		Title = "CRAFT_COPAL_TITLE",
		Action = "CRAFT_ACTION_BUY",
		Words = {},
		Tag = "PuestoCopal",
		Fallback = Vector3.new(876, 0, 916),
		Facing = Vector3.new(-1, 0, 0),
		-- Copal ilimitado a precio fijo (Max, 17-dic 8:14 PM): sin Cap, como el hilo.
		Entries = {
			{ Id = "Copal", Sell = 2 },
		},
	},
	{
		Id = "Plumeria",
		Title = "CRAFT_PLUMERIA_TITLE",
		Action = "CRAFT_ACTION",
		Words = {},
		Tag = "PuestoPlumeria",
		Fallback = Vector3.new(876, 0, 866),
		Facing = Vector3.new(-1, 0, 0),
		-- Compra plumas (Id "Plumas", lo define el hilo del Corral) y el artesano
		-- hace con ellas los adornos que vende.
		Entries = {
			{ Id = "Plumas", Buy = 2, Cap = 150, Start = 0.1 },
			{ Id = "Abanico", Sell = 14, Cap = 10, Start = 0.2, Use = 0.3, Make = { Plumas = 4 }, MakeSeconds = 20 },
			{ Id = "Diadema", Sell = 22, Cap = 8, Start = 0.2, Use = 0.2, Make = { Plumas = 6 }, MakeSeconds = 30 },
			{ Id = "Capa", Sell = 40, Cap = 6, Start = 0.2, Use = 0.1, Make = { Plumas = 10 }, MakeSeconds = 45 },
		},
	},
}

-- Piezas que el jugador hace en casa (torno = cerámica, telar = textiles).
local Recipes: { Recipe } = {
	{ Id = "Cuenco", Station = "Torno", Needs = { Barro = 2 }, OfferJoy = 1 },
	{ Id = "Olla", Station = "Torno", Needs = { Barro = 3 }, OfferJoy = 2 },
	{ Id = "Incensario", Station = "Torno", Needs = { Barro = 4 }, OfferJoy = 4 },
	{ Id = "Ayate", Station = "Telar", Needs = { Hilo = 2 } },
	{ Id = "Manta", Station = "Telar", Needs = { Hilo = 3 } },
	{ Id = "Huipil", Station = "Telar", Needs = { Hilo = 4 } },
}

local ShopsById: { [string]: Shop } = {}
for _, shop in Shops do
	ShopsById[shop.Id] = shop
end
local RecipesById: { [string]: Recipe } = {}
for _, recipe in Recipes do
	RecipesById[recipe.Id] = recipe
end

-- Objetos nuevos (Config.Agriculture los agrega a Items). Model = pieza en
-- ServerStorage.Agricultura.Objetos; si no existe, ArtesaniaService crea una
-- provisional con Placeholder (Size, Color, Material, Shape).
export type ItemDef = {
	Id: string,
	Kind: string, -- "Material" | "Craft"
	Stack: number,
	Shape: Enum.PartType?,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material,
}
local Items: { ItemDef } = {
	{ Id = "Escombro", Kind = "Material", Stack = 200, Size = Vector3.new(0.9, 0.6, 0.8), Color = Color3.fromRGB(122, 112, 100), Material = Enum.Material.Slate },
	{ Id = "Barro", Kind = "Material", Stack = 50, Size = Vector3.new(0.9, 0.5, 0.8), Color = Color3.fromRGB(150, 98, 62), Material = Enum.Material.Mud },
	{ Id = "Hilo", Kind = "Material", Stack = 50, Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), Color = Color3.fromRGB(235, 226, 200), Material = Enum.Material.Fabric },
	{ Id = "Copal", Kind = "Material", Stack = 20, Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), Color = Color3.fromRGB(236, 196, 96), Material = Enum.Material.Glass },
	{ Id = "Cuenco", Kind = "Craft", Stack = 10, Size = Vector3.new(0.9, 0.5, 0.9), Color = Color3.fromRGB(176, 108, 66), Material = Enum.Material.Sand },
	{ Id = "Olla", Kind = "Craft", Stack = 10, Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Color = Color3.fromRGB(168, 96, 60), Material = Enum.Material.Sand },
	{ Id = "Incensario", Kind = "Craft", Stack = 10, Size = Vector3.new(0.9, 0.8, 0.9), Color = Color3.fromRGB(120, 78, 52), Material = Enum.Material.Sand },
	{ Id = "Ayate", Kind = "Craft", Stack = 10, Size = Vector3.new(1, 0.15, 0.8), Color = Color3.fromRGB(214, 196, 150), Material = Enum.Material.Fabric },
	{ Id = "Manta", Kind = "Craft", Stack = 10, Size = Vector3.new(1, 0.2, 0.8), Color = Color3.fromRGB(176, 52, 44), Material = Enum.Material.Fabric },
	{ Id = "Huipil", Kind = "Craft", Stack = 10, Size = Vector3.new(0.9, 0.2, 1), Color = Color3.fromRGB(240, 236, 224), Material = Enum.Material.Fabric },
	{ Id = "Abanico", Kind = "Craft", Stack = 5, Size = Vector3.new(1, 0.1, 1), Color = Color3.fromRGB(40, 150, 120), Material = Enum.Material.Fabric },
	{ Id = "Diadema", Kind = "Craft", Stack = 5, Size = Vector3.new(1, 0.4, 0.3), Color = Color3.fromRGB(60, 170, 200), Material = Enum.Material.Fabric },
	{ Id = "Capa", Kind = "Craft", Stack = 5, Size = Vector3.new(1, 1, 0.1), Color = Color3.fromRGB(44, 160, 90), Material = Enum.Material.Fabric },
}

return {
	Enabled = true,

	Shops = Shops,
	ShopsById = ShopsById,
	Recipes = Recipes,
	RecipesById = RecipesById,
	Items = Items,

	-- Folder en ReplicatedStorage con las existencias: un atributo "<Tienda>_<Id>" por objeto.
	Folder = "Artesania",
	PromptDistance = 12,
	MaxDistance = 18, -- para comprar y vender hay que estar junto al mostrador
	WarnFraction = 0.9, -- desde aquí avisa "Hay mucho..."
	BuyBatch = 5, -- el menú compra de 1 en 1 o de BuyBatch en BuyBatch
	ForbiddenRoles = { Criminal = true }, -- los criminales no entran

	-- Escombro de la cantera: cuántos salen con cada golpe que rompe la veta.
	Rubble = { Id = "Escombro", PerStrike = 4 },

	-- Peso de cada mostrador para los NPC (MarketNpcService) y cuánto llevan.
	Npc = {
		Weights = { Ceramica = 1.5, Textiles = 1.5, Copal = 1, Plumeria = 1 },
		Take = { 1, 2 },
	},

	-- Producción en casa: el torno (cerámica) y el telar (textiles). Muebles de
	-- Mobiliario cuyo nombre lleva la palabra, o piezas con la etiqueta comunal
	-- (como el fogón). Sin muebles reales se ponen unos provisionales junto al
	-- fogón de cada casa (Provisional = false lo apaga).
	Home = {
		Provisional = true,
		PromptDistance = 10,
		MaxDistance = 16,
		MoveCancel = 14, -- si te alejas más que esto del torno o del telar, se cancela
		Stations = {
			Torno = { Word = "torno", Tag = "TornoComunal", Shop = "Ceramica", Title = "CRAFT_TORNO_TITLE", Action = "CRAFT_TORNO_ACTION", Offset = 3.4 },
			Telar = { Word = "telar", Tag = "TelarComunal", Shop = "Textiles", Title = "CRAFT_TELAR_TITLE", Action = "CRAFT_TELAR_ACTION", Offset = -3.4 },
		},
		-- Minijuego de tiempo: en cada ronda un marcador va y viene por la barra
		-- y hay que pararlo dentro de la zona verde. El servidor sortea las
		-- rondas y revisa a qué hora se presionó. 2 aciertos = sale la pieza;
		-- 3 = sale y se devuelve 1 de la materia prima.
		Game = {
			Rounds = 3,
			RoundSeconds = 3.6,
			StartDelay = 1.6,
			Periods = { 2.0, 1.8, 1.6 }, -- segundos de ida y vuelta del marcador
			ZoneHalf = { 0.16, 0.14, 0.12 }, -- media anchura de la zona verde (0 a 1)
			Tolerance = 0.05, -- por el lag
			MinHits = 2,
			PerfectRefund = 1,
			Attribute = "ArtesaniaJuego", -- JSON en el Player (lo lee ArtesaniaTallerController)
		},
	},
}
