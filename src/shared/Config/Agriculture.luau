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
	Kind: string, -- "Tool" | "Seed" | "Sack" | "Food"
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
}

local CropsById: { [string]: Crop } = {}
for _, crop in Crops do
	CropsById[crop.Id] = crop
end
local ItemsById: { [string]: Item } = {}
for _, item in Items do
	ItemsById[item.Id] = item
end

return {
	Crops = Crops,
	CropsById = CropsById,
	Items = Items,
	ItemsById = ItemsById,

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

	-- Objetos con los que nace cada jugador (en cada vida nueva).
	StartItems = { Coa = 1 },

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
