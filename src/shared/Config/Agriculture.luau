--!strict
-- Agricultura: cultivos, objetos del inventario y Granero (decisiones de Max,
-- 12-dic, ver /actividades-materias en la memoria del proyecto).
--
--   * 1 bolsita de semillas siembra 1 sembrío completo y da 1 costal.
--   * Las semillas no se acaban; los precios son fijos y solo se mueven
--     con el índice de inflación.
--   * Todos los cultivos dejan más o menos lo mismo por hora.
--   * El Granero tiene existencias reales con tope; si ya está lleno de un
--     cultivo no compra más costales de ese y avisa.
--   * Para cosechar hay que tener la coa en la mano. Todos la traen en la
--     barra desde que nacen (Max): no se compra.
--   * Al morir se pierde todo lo que traes menos el cacao.
--   * Siembran todos menos los Criminales, en los sembríos de su casa o
--     rentando uno comunal.
--
-- Precios en cacao a índice 1 (EconomyService.Price los ajusta).

export type Crop = {
	Id: string, -- "Maiz" (atributo Cultivo del sembrío)
	Name: string, -- clave de Strings
	Much: string, -- clave de Strings: "mucho maíz", "mucha calabaza"
	GrowSeconds: number,
	SeedPrice: number, -- lo que cuesta la bolsita en el Granero
	SackPrice: number, -- lo que paga el Granero por el costal (antes del tributo)
	Portions: number, -- porciones procesadas que salen de 1 costal
	PortionPrice: number, -- lo que cuesta 1 porción en el Granero
	CapSacks: number, -- tope de existencias, en costales
	Seed: string, -- Id del objeto
	Sack: string,
	Food: string,
	Plant: string, -- modelo en ServerStorage.Plantas_Parcela
}

export type Item = {
	Id: string,
	Name: string, -- clave de Strings
	Short: string, -- clave de Strings (nombre corto para la barra)
	Model: string, -- pieza en ServerStorage.Agricultura.Objetos
	Stack: number, -- cuántos caben en una casilla
	Kind: string, -- "Tool" | "Seed" | "Sack" | "Food" | "Fish" (pescado crudo: no se come, es ingrediente)
	Crop: string?,
	Hunger: number?, -- comida: cuánto sube el hambre al comer 1
	Thirst: number?,
}

local Crops: { Crop } = {
	{
		Id = "Maiz", Name = "CROP_MAIZ", Much = "CROP_MAIZ_MUCH", GrowSeconds = 60, SeedPrice = 8, SackPrice = 29,
		Portions = 5, PortionPrice = 7, CapSacks = 60,
		Seed = "Semilla_Maiz", Sack = "Costal_Maiz", Food = "Masa_Nixtamal", Plant = "Parcela_Maiz",
	},
	{
		Id = "Frijol", Name = "CROP_FRIJOL", Much = "CROP_FRIJOL_MUCH", GrowSeconds = 90, SeedPrice = 10, SackPrice = 39,
		Portions = 9, PortionPrice = 5, CapSacks = 30,
		Seed = "Semilla_Frijol", Sack = "Costal_Frijol", Food = "Frijol_Desgranado", Plant = "Parcela_Frijol",
	},
	{
		Id = "Calabaza", Name = "CROP_CALABAZA", Much = "CROP_CALABAZA_MUCH", GrowSeconds = 120, SeedPrice = 12, SackPrice = 48,
		Portions = 9, PortionPrice = 6, CapSacks = 30,
		Seed = "Semilla_Calabaza", Sack = "Costal_Calabaza", Food = "Calabaza_Picada", Plant = "Parcela_Calabaza",
	},
	{
		Id = "Chile", Name = "CROP_CHILE", Much = "CROP_CHILE_MUCH", GrowSeconds = 180, SeedPrice = 14, SackPrice = 65,
		Portions = 18, PortionPrice = 4, CapSacks = 30,
		Seed = "Semilla_Chile", Sack = "Costal_Chile", Food = "Chile_Molido", Plant = "Parcela_Chile",
	},
	-- Chía (Max, 14-dic). Deja por hora lo mismo que los demás (entre la
	-- calabaza y el chile); la chía remojada quita más sed que hambre.
	{
		Id = "Chia", Name = "CROP_CHIA", Much = "CROP_CHIA_MUCH", GrowSeconds = 150, SeedPrice = 13, SackPrice = 56,
		Portions = 13, PortionPrice = 5, CapSacks = 30,
		Seed = "Semilla_Chia", Sack = "Costal_Chia", Food = "Chia_Remojada", Plant = "Parcela_Chia",
	},
}

local Items: { Item } = {
	{ Id = "Coa", Name = "ITEM_COA", Short = "ITEM_COA", Model = "Herramienta_Coa", Stack = 1, Kind = "Tool" },
	-- Herramientas del local de Herramientas del mercado (Maxi 15-dic, 10 cacao c/u;
	-- Config.Fishing.ToolShop). La red pesca (FishingService); la batea y el pico minan.
	{ Id = "Red_Pesca", Name = "ITEM_RED", Short = "ITEM_RED_SHORT", Model = "Herramienta_Red", Stack = 1, Kind = "Tool" },
	{ Id = "Batea", Name = "ITEM_BATEA", Short = "ITEM_BATEA", Model = "Herramienta_Batea", Stack = 1, Kind = "Tool" },
	{ Id = "Pico", Name = "ITEM_PICO", Short = "ITEM_PICO", Model = "Herramienta_Pico", Stack = 1, Kind = "Tool" },

	-- Pesca (Config.Fishing): se venden en la Pescadería y se cocinan en caldo.
	{ Id = "Charales", Name = "ITEM_CHARALES", Short = "ITEM_CHARALES_SHORT", Model = "Pez_Charales", Stack = 20, Kind = "Fish" },
	{ Id = "Acocil", Name = "ITEM_ACOCIL", Short = "ITEM_ACOCIL_SHORT", Model = "Pez_Acocil", Stack = 20, Kind = "Fish" },
	{ Id = "Pescado_Blanco", Name = "ITEM_PESCADO_BLANCO", Short = "ITEM_PESCADO_BLANCO_SHORT", Model = "Pez_Blanco", Stack = 20, Kind = "Fish" },
	-- Antorcha personal (Maxi, 15-dic): la arma Shared.Torch por código; no se vende.
	{ Id = "Antorcha", Name = "ITEM_TORCH", Short = "ITEM_TORCH", Model = "Antorcha_Mano", Stack = 1, Kind = "Tool" },

	{ Id = "Semilla_Maiz", Name = "ITEM_SEED_MAIZ", Short = "CROP_MAIZ", Model = "Semillas_Maiz", Stack = 20, Kind = "Seed", Crop = "Maiz" },
	{ Id = "Semilla_Frijol", Name = "ITEM_SEED_FRIJOL", Short = "CROP_FRIJOL", Model = "Semillas_Frijol", Stack = 20, Kind = "Seed", Crop = "Frijol" },
	{ Id = "Semilla_Calabaza", Name = "ITEM_SEED_CALABAZA", Short = "CROP_CALABAZA", Model = "Semillas_Calabaza", Stack = 20, Kind = "Seed", Crop = "Calabaza" },
	{ Id = "Semilla_Chile", Name = "ITEM_SEED_CHILE", Short = "CROP_CHILE", Model = "Semillas_Chile", Stack = 20, Kind = "Seed", Crop = "Chile" },
	{ Id = "Semilla_Chia", Name = "ITEM_SEED_CHIA", Short = "CROP_CHIA", Model = "Semillas_Chia", Stack = 20, Kind = "Seed", Crop = "Chia" },

	{ Id = "Costal_Maiz", Name = "ITEM_SACK_MAIZ", Short = "CROP_MAIZ", Model = "Costal_Maiz", Stack = 20, Kind = "Sack", Crop = "Maiz" },
	{ Id = "Costal_Frijol", Name = "ITEM_SACK_FRIJOL", Short = "CROP_FRIJOL", Model = "Costal_Frijol", Stack = 20, Kind = "Sack", Crop = "Frijol" },
	{ Id = "Costal_Calabaza", Name = "ITEM_SACK_CALABAZA", Short = "CROP_CALABAZA", Model = "Costal_Calabaza", Stack = 20, Kind = "Sack", Crop = "Calabaza" },
	{ Id = "Costal_Chile", Name = "ITEM_SACK_CHILE", Short = "CROP_CHILE", Model = "Costal_Chile", Stack = 20, Kind = "Sack", Crop = "Chile" },
	{ Id = "Costal_Chia", Name = "ITEM_SACK_CHIA", Short = "CROP_CHIA", Model = "Costal_Chia", Stack = 20, Kind = "Sack", Crop = "Chia" },

	-- Comida procesada que vende el Granero: se come con clic (o tocando
	-- la pantalla) teniéndola en la mano.
	{ Id = "Masa_Nixtamal", Name = "ITEM_FOOD_MAIZ", Short = "ITEM_FOOD_MAIZ_SHORT", Model = "Masa_Nixtamal", Stack = 10, Kind = "Food", Crop = "Maiz", Hunger = 25 },
	{ Id = "Frijol_Desgranado", Name = "ITEM_FOOD_FRIJOL", Short = "ITEM_FOOD_FRIJOL_SHORT", Model = "Frijol_Desgranado", Stack = 10, Kind = "Food", Crop = "Frijol", Hunger = 20 },
	{ Id = "Calabaza_Picada", Name = "ITEM_FOOD_CALABAZA", Short = "ITEM_FOOD_CALABAZA_SHORT", Model = "Calabaza_Picada", Stack = 10, Kind = "Food", Crop = "Calabaza", Hunger = 15, Thirst = 10 },
	{ Id = "Chile_Molido", Name = "ITEM_FOOD_CHILE", Short = "ITEM_FOOD_CHILE_SHORT", Model = "Chile_Molido", Stack = 10, Kind = "Food", Crop = "Chile", Hunger = 10 },
	{ Id = "Chia_Remojada", Name = "ITEM_FOOD_CHIA", Short = "ITEM_FOOD_CHIA_SHORT", Model = "Chia_Remojada", Stack = 10, Kind = "Food", Crop = "Chia", Hunger = 8, Thirst = 20 },

	-- Platillos (Max, 14-dic): se cocinan en un fogón con lo del Granero y
	-- llenan como 1.7 veces más que los ingredientes crudos.
	{ Id = "Tortillas", Name = "ITEM_DISH_TORTILLAS", Short = "ITEM_DISH_TORTILLAS_SHORT", Model = "Tortillas", Stack = 20, Kind = "Food", Hunger = 11 },
	{ Id = "Tamal", Name = "ITEM_DISH_TAMAL", Short = "ITEM_DISH_TAMAL_SHORT", Model = "Tamales", Stack = 10, Kind = "Food", Hunger = 30 },
	{ Id = "Atole", Name = "ITEM_DISH_ATOLE", Short = "ITEM_DISH_ATOLE_SHORT", Model = "Atole", Stack = 10, Kind = "Food", Hunger = 12, Thirst = 25 },
	{ Id = "Calabaza_Guisada", Name = "ITEM_DISH_GUISADO", Short = "ITEM_DISH_GUISADO_SHORT", Model = "Calabaza_Guisada", Stack = 10, Kind = "Food", Hunger = 15, Thirst = 6 },
	{ Id = "Taco_Frijol", Name = "ITEM_DISH_TACO", Short = "ITEM_DISH_TACO_SHORT", Model = "Tacos_Frijol", Stack = 10, Kind = "Food", Hunger = 19 },
	{ Id = "Elote_Asado", Name = "ITEM_DISH_ELOTE", Short = "ITEM_DISH_ELOTE_SHORT", Model = "Elote_Asado", Stack = 10, Kind = "Food", Hunger = 25 },
	{ Id = "Agua_Tuna", Name = "ITEM_DISH_AGUA_TUNA", Short = "ITEM_DISH_AGUA_TUNA_SHORT", Model = "Agua_Tuna", Stack = 10, Kind = "Food", Hunger = 4, Thirst = 35 },
	{ Id = "Agua_Chia", Name = "ITEM_DISH_AGUA_CHIA", Short = "ITEM_DISH_AGUA_CHIA_SHORT", Model = "Agua_Chia", Stack = 10, Kind = "Food", Hunger = 6, Thirst = 35 },
	-- Tunas: se cortan gratis en las nopaleras de la ciudad (Max, 14-dic).
	{ Id = "Tuna", Name = "ITEM_TUNA", Short = "ITEM_TUNA_SHORT", Model = "Tuna", Stack = 20, Kind = "Food", Hunger = 5, Thirst = 6 },
	-- Con la pesca (Maxi 15-dic): caldo de pescado blanco o de charales, y acociles asados.
	{ Id = "Caldo_Pescado", Name = "ITEM_DISH_CALDO", Short = "ITEM_DISH_CALDO_SHORT", Model = "Caldo_Pescado", Stack = 10, Kind = "Food", Hunger = 30, Thirst = 15 },
	{ Id = "Acociles_Asados", Name = "ITEM_DISH_ACOCILES", Short = "ITEM_DISH_ACOCILES_SHORT", Model = "Acociles_Asados", Stack = 10, Kind = "Food", Hunger = 18 },

	-- Minerales (Maxi, 15-dic): oro y jade con la batea, obsidiana, cobre y
	-- turquesa con el pico; se venden en el Puesto de minerales (Config.Mining).
	{ Id = "Obsidiana", Name = "MINERAL_OBSIDIANA", Short = "MINERAL_OBSIDIANA", Model = "Mineral_Obsidiana", Stack = 50, Kind = "Mineral" },
	{ Id = "Cobre", Name = "MINERAL_COBRE", Short = "MINERAL_COBRE", Model = "Mineral_Cobre", Stack = 50, Kind = "Mineral" },
	{ Id = "Turquesa", Name = "MINERAL_TURQUESA", Short = "MINERAL_TURQUESA", Model = "Mineral_Turquesa", Stack = 50, Kind = "Mineral" },
	{ Id = "Oro", Name = "MINERAL_ORO", Short = "MINERAL_ORO", Model = "Mineral_Oro", Stack = 50, Kind = "Mineral" },
	{ Id = "Jade", Name = "MINERAL_JADE", Short = "MINERAL_JADE", Model = "Mineral_Jade", Stack = 50, Kind = "Mineral" },

	-- Joyas del taller de joyería (Maxi, 17-dic; Config.Jewelry). Un MeshPart
	-- por joya en ServerStorage.Agricultura.Objetos.
	{ Id = "Joya_Cobre", Name = "JEWEL_COBRE", Short = "JEWEL_COBRE_SHORT", Model = "Joya_Cobre", Stack = 10, Kind = "Jewel" },
	{ Id = "Joya_Obsidiana", Name = "JEWEL_OBSIDIANA", Short = "JEWEL_OBSIDIANA_SHORT", Model = "Joya_Obsidiana", Stack = 10, Kind = "Jewel" },
	{ Id = "Joya_Jade", Name = "JEWEL_JADE", Short = "JEWEL_JADE_SHORT", Model = "Joya_Jade", Stack = 10, Kind = "Jewel" },
	{ Id = "Joya_Turquesa", Name = "JEWEL_TURQUESA", Short = "JEWEL_TURQUESA_SHORT", Model = "Joya_Turquesa", Stack = 10, Kind = "Jewel" },
	{ Id = "Joya_Oro", Name = "JEWEL_ORO", Short = "JEWEL_ORO_SHORT", Model = "Joya_Oro", Stack = 10, Kind = "Jewel" },
	-- Carne y plumas del Corral (Maxi, 17-dic; Config.Livestock). La carne se vende en el
	-- Corral; las plumas (guajolote y pato) son materia prima de la Plumería.
	{ Id = "Carne_Guajolote", Name = "ITEM_MEAT_GUAJOLOTE", Short = "ITEM_MEAT_GUAJOLOTE", Model = "Carne_Guajolote", Stack = 10, Kind = "Meat" },
	{ Id = "Carne_Pato", Name = "ITEM_MEAT_PATO", Short = "ITEM_MEAT_PATO", Model = "Carne_Pato", Stack = 10, Kind = "Meat" },
	{ Id = "Carne_Conejo", Name = "ITEM_MEAT_CONEJO", Short = "ITEM_MEAT_CONEJO", Model = "Carne_Conejo", Stack = 10, Kind = "Meat" },
	{ Id = "Carne_Codorniz", Name = "ITEM_MEAT_CODORNIZ", Short = "ITEM_MEAT_CODORNIZ", Model = "Carne_Codorniz", Stack = 10, Kind = "Meat" },
	{ Id = "Plumas", Name = "ITEM_PLUMAS", Short = "ITEM_PLUMAS", Model = "Plumas", Stack = 50, Kind = "Material" },
}

export type Recipe = {
	Id: string,
	Name: string, -- clave de Strings
	Needs: { [string]: number }, -- Id del objeto -> cuántos
	Gives: string, -- Id del platillo
	Count: number, -- cuántos salen
	Seconds: number, -- tiempo en el fogón
}

-- Recetas (Max, 14-dic). En orden para el menú del fogón.
local Recipes: { Recipe } = {
	{ Id = "Tortillas", Name = "RECIPE_TORTILLAS", Needs = { Masa_Nixtamal = 1 }, Gives = "Tortillas", Count = 4, Seconds = 6 },
	{ Id = "Tamal_Frijol", Name = "RECIPE_TAMAL_FRIJOL", Needs = { Masa_Nixtamal = 2, Frijol_Desgranado = 1 }, Gives = "Tamal", Count = 4, Seconds = 10 },
	{ Id = "Tamal_Chile", Name = "RECIPE_TAMAL_CHILE", Needs = { Masa_Nixtamal = 2, Chile_Molido = 1 }, Gives = "Tamal", Count = 4, Seconds = 10 },
	{ Id = "Atole", Name = "RECIPE_ATOLE", Needs = { Masa_Nixtamal = 1 }, Gives = "Atole", Count = 2, Seconds = 8 },
	{ Id = "Calabaza_Guisada", Name = "RECIPE_GUISADO", Needs = { Calabaza_Picada = 1, Chile_Molido = 1 }, Gives = "Calabaza_Guisada", Count = 3, Seconds = 10 },
	{ Id = "Tacos_Frijol", Name = "RECIPE_TACOS", Needs = { Masa_Nixtamal = 1, Frijol_Desgranado = 1 }, Gives = "Taco_Frijol", Count = 4, Seconds = 8 },
	-- Los elotes usan el costal de maíz sin moler, directo del sembrío.
	{ Id = "Elotes", Name = "RECIPE_ELOTES", Needs = { Costal_Maiz = 1, Chile_Molido = 1 }, Gives = "Elote_Asado", Count = 8, Seconds = 10 },
	{ Id = "Agua_Tuna", Name = "RECIPE_AGUA_TUNA", Needs = { Tuna = 3 }, Gives = "Agua_Tuna", Count = 4, Seconds = 6 },
	{ Id = "Agua_Chia", Name = "RECIPE_AGUA_CHIA", Needs = { Chia_Remojada = 1 }, Gives = "Agua_Chia", Count = 3, Seconds = 6 },
	-- Pesca (Maxi 15-dic): el pescado se compra en la Pescadería o se pesca.
	{ Id = "Caldo_Pescado", Name = "RECIPE_CALDO_PESCADO", Needs = { Pescado_Blanco = 1, Chile_Molido = 1 }, Gives = "Caldo_Pescado", Count = 3, Seconds = 10 },
	{ Id = "Caldo_Charales", Name = "RECIPE_CALDO_CHARALES", Needs = { Charales = 3, Chile_Molido = 1 }, Gives = "Caldo_Pescado", Count = 3, Seconds = 10 },
	{ Id = "Acociles_Asados", Name = "RECIPE_ACOCILES", Needs = { Acocil = 2, Chile_Molido = 1 }, Gives = "Acociles_Asados", Count = 3, Seconds = 8 },
}

local RecipesById: { [string]: Recipe } = {}
for _, recipe in Recipes do
	RecipesById[recipe.Id] = recipe
end

local CropsById: { [string]: Crop } = {}
for _, crop in Crops do
	CropsById[crop.Id] = crop
end
-- Objetos de la Herbolaria (Config.Herbolaria: semillas, costales y remedios) y del
-- Puesto de Códices (Config.Codices) (Maxi, 17-dic): se suman a Items.
for _, extra in { require(script.Parent.Herbolaria).Items, require(script.Parent.Codices).Items } do
	for _, item in extra do
		table.insert(Items, item :: any)
	end
end

-- Escombro, barro, hilo, copal, piezas de cerámica y tela y adornos de pluma
-- (Maxi, 17-dic; Config.Crafts). Las plumas las define el hilo del Corral.
for _, def in require(script.Parent.Crafts).Items do
	local key = "ITEM_" .. string.upper(def.Id)
	table.insert(Items, { Id = def.Id, Name = key, Short = key .. "_SHORT", Model = def.Id, Stack = def.Stack, Kind = def.Kind })
end

local ItemsById: { [string]: Item } = {}
for _, item in Items do
	ItemsById[item.Id] = item
end

-- Lo que se puede sembrar: los cultivos del Granero y las hierbas de la Herbolaria.
-- (El Granero y el Capataz solo ven Crops / CropsById, nunca las hierbas.)
local PlantsById: { [string]: any } = table.clone(CropsById)
for _, herb in require(script.Parent.Herbolaria).Herbs do
	PlantsById[herb.Id] = herb
end

local Agriculture = {
	PlantsById = PlantsById,
	Crops = Crops,
	CropsById = CropsById,
	Items = Items,
	ItemsById = ItemsById,
	Recipes = Recipes,
	RecipesById = RecipesById,

	-- Inventario: casillas de la barra (la 8 es el "+"). En celular se ven 5.
	InventorySlots = 7,

	-- Sembríos (Parts con etiqueta "Sembrio" que puso tools/casas/ColocarSembrios.luau).
	Plot = {
		Tag = "Sembrio",
		SowSeconds = 0.5, -- mantener [E] para sembrar
		HarvestSeconds = 10, -- mantener [E] para cosechar (como el SEMBRIO de Max)
		PromptDistance = 14,
		PromptHeight = 3, -- studs arriba del sembrío
		GrowSteps = 12, -- cuántas veces cambia de tamaño la planta al crecer
		StartScale = 0.6, -- la planta nace al 60% y sube del suelo hasta el 100%
		Fill = 0.95, -- la planta ocupa el 95% del sembrío
		-- Sembríos comunales (para quien no tiene casa): se paga por cada siembra.
		ComunalRentPerSow = 3,
		ComunalMaxPerPlayer = 10, -- un lote completo a la vez
	},

	-- Objetos con los que nace cada jugador de cualquier rol (en cada vida
	-- nueva), cada uno en su casilla fija de la barra (Maxi, 15-dic):
	-- antorcha en la 1 y coa en la 2. Si la casilla está ocupada, va a la
	-- primera libre.
	StartItems = {
		{ Id = "Antorcha", Count = 1, Slot = 1 },
		{ Id = "Coa", Count = 1, Slot = 2 },
	},

	-- Chinampa de los campesinos (Max, 12-dic): sembríos que crecen solos
	-- (nadie siembra); solo los campesinos cosechan, y venden los costales a
	-- un capataz que paga menos que el Granero. Lo que compra el capataz va a
	-- las existencias del Granero (con su tope).
	Campesinos = {
		Attribute = "Campesino", -- atributo del sembrío: cultivo fijo ("Maiz"...)
		CapatazTag = "Capataz", -- pieza donde está el capataz (con [E])
		PayFraction = 0.5, -- parte del precio del costal del Granero
		MaxDistance = 14, -- para venderle hay que estar junto a él
	},

	-- Cocina (Max, 14-dic). Fogones: el "Fogon" de cada casa (lo usa quien
	-- puede comer ahí: dueño, llaves con permiso de comer o casa abierta) y
	-- las piezas con la etiqueta FogonComunal (cualquiera menos Criminales).
	Cooking = {
		CommunalTag = "FogonComunal",
		HouseWord = "Fogon", -- muebles de Mobiliario cuyo nombre lleva esta palabra
		PromptDistance = 10,
		MaxDistance = 14, -- para cocinar hay que seguir junto al fogón
		PromptHeight = 2.5, -- studs arriba del fogón
	},

	-- Puestos de comida del mercado (Max, 14-dic). Modelos con la etiqueta
	-- PuestoComida (atributo Puesto = 1, 2...). Un jugador atiende un puesto a
	-- la vez, deja ahí sus platillos y otros los compran a precio fijo (con la
	-- inflación); el tributo va al Emperador. Lo que deja se vende mientras
	-- siga en el servidor, aunque se aleje.
	Stalls = {
		Tag = "PuestoComida",
		PromptDistance = 10,
		MaxDistance = 16, -- para comprar o surtir hay que estar junto al puesto
		MaxStock = 40, -- platillos en total
		ForbiddenRoles = { Criminal = true, Peasant = true },
		-- Precio de cada platillo a índice 1.
		-- Max 17-dic: comida ~x1.3 por el tributo en cada venta (antes: Tamal 7, Atole 6, Agua_Tuna 5, Agua_Chia 5, Caldo 8, Acociles 5, Guisado 6, Taco 5, Elote 6).
		Prices = { Tamal = 9, Atole = 8, Agua_Tuna = 7, Agua_Chia = 7, Caldo_Pescado = 10, Acociles_Asados = 7, Calabaza_Guisada = 8, Taco_Frijol = 7, Elote_Asado = 8 },
		-- Max (14-dic): 6 puestos, uno por comida. El modelo lleva el atributo
		-- Tipo (si no, se usa el orden: Puesto 1 = el primero de esta lista).
		-- Soon = cerrado con "Próximamente" hasta que salga lo que le falta.
		Kinds = {
			{ Id = "Tamales", Name = "STALL_KIND_TAMALES", Sign = "STALL_SIGN_TAMALES", Sells = { "Tamal" } },
			{ Id = "Atole", Name = "STALL_KIND_ATOLE", Sign = "STALL_SIGN_ATOLE", Sells = { "Atole", "Agua_Tuna" } },
			-- Abre con la pesca (Maxi 15-dic); también vende acociles asados.
			{ Id = "Caldo", Name = "STALL_KIND_CALDO", Sign = "STALL_SIGN_CALDO", Sells = { "Caldo_Pescado", "Acociles_Asados" } },
			{ Id = "Guisado", Name = "STALL_KIND_GUISADO", Sign = "STALL_SIGN_GUISADO", Sells = { "Calabaza_Guisada" } },
			{ Id = "Tacos", Name = "STALL_KIND_TACOS", Sign = "STALL_SIGN_TACOS", Sells = { "Taco_Frijol" } },
			{ Id = "Elotes", Name = "STALL_KIND_ELOTES", Sign = "STALL_SIGN_ELOTES", Sells = { "Elote_Asado" } },
			-- Max (14-dic): 2 puestos chicos de aguas (modelo Puesto_Chico).
			{ Id = "AguaChia", Name = "STALL_KIND_AGUA_CHIA", Sign = "STALL_SIGN_AGUA_CHIA", Sells = { "Agua_Chia" }, Small = true },
			{ Id = "AguaTuna", Name = "STALL_KIND_AGUA_TUNA", Sign = "STALL_SIGN_AGUA_TUNA", Sells = { "Agua_Tuna" }, Small = true },
		},
		-- Clientes NPC (Max, 14-dic): con pocos jugadores, cada tanto compran 1
		-- platillo de un puesto atendido (paga la ciudad; el tributo igual).
		Npc = {
			EverySeconds = 45,
			FewPlayers = 6, -- con 6 o más jugadores ya no hay clientes NPC
		},
	},

	-- Nopaleras (Max, 14-dic): nopales con tunas por la ciudad (etiqueta
	-- Nopalera). Cualquiera corta tunas gratis con [E]; la planta se queda
	-- sin tunas un rato (se esconde lo que se llame "Tunas") y vuelven solas.
	Nopaleras = {
		Tag = "Nopalera",
		FruitWord = "Tunas", -- partes del modelo que se esconden al cortar
		HoldSeconds = 2, -- mantener [E]
		Gives = 3, -- tunas por corte
		RegrowSeconds = 120,
		PromptDistance = 9,
		PromptHeight = 3,
	},

	Granero = {
		Tag = "Granero", -- opcional; si no, se busca Workspace.Granero
		MaxDistance = 24, -- para comprar y vender hay que estar junto al Granero
		-- Existencias al abrir el servidor (parte del tope): costales sin moler
		-- y comida ya hecha.
		StartRawFraction = 0.15,
		StartFraction = 0.10,
		WarnFraction = 0.8, -- desde aquí avisa "hay mucho maíz"
		-- La ciudad se come algo cada minuto (en costales de cada cultivo; primero
		-- de los costales sin moler), para que el Granero no se quede lleno.
		CityEatsSacksPerMinute = 1,
		-- Sin encargado el Granero muele solo esto por minuto (en total).
		AutoSacksPerMinute = 1,
		BuyAmounts = { 1, 5 }, -- botones de compra de semillas y porciones

		-- Encargado del Granero (Max, 12-dic: "las dos cosas"): un jugador a la
		-- vez, cualquiera menos los Criminales. Muele costales en el metate
		-- (mantener [E]) y cobra por costal; mientras está en turno además se
		-- lleva una comisión de lo que otros compran y venden. Paga el imperio,
		-- no el cliente.
		Encargado = {
			GrindSeconds = 5, -- mantener [E] para moler un costal
			PayPerSack = 4, -- cacao por costal molido (fijo, sin inflación)
			Commission = 0.10, -- parte de cada compra y venta de otros
			PromptDistance = 10,
			LeaveDistance = 60, -- más lejos del Granero...
			LeaveAfterSeconds = 20, -- ...por este tiempo, pierde el puesto
			IdleSeconds = 180, -- sin moler habiendo costales, pierde el puesto
			-- Dónde va el [E] si el Granero no trae una pieza "Metate_Encargado":
			-- encima del primer metate del taller, medido desde Granero_Piso.
			MetateOffset = Vector3.new(3, 2, 6.7),
		},
	},
}

-- Tipo de un puesto de comida: por su atributo Tipo o, si no lo trae, por su número.
function Agriculture.StallKind(tipo: any, number: number?): any
	for _, kind in Agriculture.Stalls.Kinds do
		if kind.Id == tipo then
			return kind
		end
	end
	return if number then Agriculture.Stalls.Kinds[number] else nil
end

return Agriculture
