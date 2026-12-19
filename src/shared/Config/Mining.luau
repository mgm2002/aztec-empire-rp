--!strict
-- Minería (aprobada por Maxi el 15-dic; diseño en pesca-mineria/MECANICA.md v3).
--
--   * Dos minerías: de placer (lavar arena con batea en las pozas del Arroyo
--     del Oro) y de cantera (picar vetas con pico en la Cantera de Iztapalapa,
--     al final de la calzada sur).
--   * La batea y el pico se compran en el local de Herramientas del mercado
--     (los vende el sistema de pesca, Config.Agriculture.Items).
--   * Los minerales se venden en el Puesto de minerales del mercado, que tiene
--     existencias con tope y la ciudad usa un poco cada minuto. Los campesinos
--     le venden al Capataz, que paga la mitad.
--   * Barquero entre el muelle del mercado y el de la cantera: 5 cacao.
--   * Pueden minar todos menos los Criminales. Al morir se pierde lo que traes.
--   * Cada actividad deja ~900 cacao por hora de juego activo.
--
-- Este módulo se lee con require(Shared.Config.Mining) (no está en
-- Config/init para no chocar con otros sistemas). Precios a índice 1: se
-- multiplican por la inflación (EconomyService.Price).

export type Mineral = {
	Id: string, -- Id del objeto en Config.Agriculture.Items
	Name: string, -- clave de Strings
	Much: string, -- clave de Strings: "mucho oro", "mucha obsidiana"
	Price: number, -- lo que paga el Puesto de minerales por 1
	Cap: number, -- tope de existencias del puesto
	UsePerMinute: number, -- lo que usa la ciudad cada minuto
	Color: Color3, -- color de la pieza provisional y de la veta
	Material: Enum.Material,
	Model: string, -- pieza en ServerStorage.Agricultura.Objetos
}

local Minerals: { Mineral } = {
	{
		Id = "Obsidiana",
		Name = "MINERAL_OBSIDIANA",
		Much = "MINERAL_OBSIDIANA_MUCH",
		Price = 2,
		Cap = 150,
		UsePerMinute = 3,
		Color = Color3.fromRGB(28, 26, 32),
		Material = Enum.Material.Glass,
		Model = "Mineral_Obsidiana",
	},
	{
		Id = "Cobre",
		Name = "MINERAL_COBRE",
		Much = "MINERAL_COBRE_MUCH",
		Price = 4,
		Cap = 60,
		UsePerMinute = 1,
		Color = Color3.fromRGB(176, 104, 64),
		Material = Enum.Material.Metal,
		Model = "Mineral_Cobre",
	},
	{
		Id = "Turquesa",
		Name = "MINERAL_TURQUESA",
		Much = "MINERAL_TURQUESA_MUCH",
		Price = 10,
		Cap = 25,
		UsePerMinute = 0.5,
		Color = Color3.fromRGB(64, 192, 184),
		Material = Enum.Material.Marble,
		Model = "Mineral_Turquesa",
	},
	{
		Id = "Oro",
		Name = "MINERAL_ORO",
		Much = "MINERAL_ORO_MUCH",
		Price = 6, -- Max 17-dic: oro 4 -> 6 (Joya_Oro sube a 36 para conservar el margen)
		Cap = 80,
		UsePerMinute = 2,
		Color = Color3.fromRGB(236, 186, 58),
		Material = Enum.Material.Foil,
		Model = "Mineral_Oro",
	},
	{
		Id = "Jade",
		Name = "MINERAL_JADE",
		Much = "MINERAL_JADE_MUCH",
		Price = 10,
		Cap = 25,
		UsePerMinute = 0.5,
		Color = Color3.fromRGB(60, 150, 96),
		Material = Enum.Material.Marble,
		Model = "Mineral_Jade",
	},
}

local MineralsById: { [string]: Mineral } = {}
for _, mineral in Minerals do
	MineralsById[mineral.Id] = mineral
end

return {
	Minerals = Minerals,
	MineralsById = MineralsById,

	-- Cuántos caben en una casilla de la barra.
	Stack = 50,

	-- Minería de placer: parado dentro de una poza (pieza con la etiqueta
	-- PozaOro; puede ser invisible) con la batea en la mano: [E], clic o tocar.
	Placer = {
		Tag = "PozaOro",
		Tool = "Batea", -- Id del objeto
		Seconds = 6, -- lavando arena
		GrabSeconds = 1.5, -- "¡Brilla algo!": tiempo para tocar
		GrabGrace = 0.4, -- tolerancia por el retraso de la red
		Margin = 4, -- studs de tolerancia alrededor de la poza
		MoveCancel = 8, -- si te alejas más que esto mientras lavas, se cancela
		-- Lo que sale (pesos): 64 % nada, 30 % oro, 6 % jade.
		Odds = { { Id = "", Weight = 64 }, { Id = "Oro", Weight = 30 }, { Id = "Jade", Weight = 6 } },
	},

	-- Minería de cantera: mantener [E] sobre una veta (Model o pieza con la
	-- etiqueta Veta) con el pico en la mano.
	Quarry = {
		Tag = "Veta",
		Tool = "Pico",
		HoldSeconds = 8,
		RegrowSeconds = 60, -- Max 17-dic: veta vuelve en 60 s (antes 90)
		PromptDistance = 9,
		-- La veta sortea qué trae cuando aparece y lo muestra: 70 % obsidiana,
		-- 22 % cobre, 8 % turquesa (Maxi). Partes "Mineral_<Id>" = se ve solo la
		-- sorteada; una sola parte "Mineral" = se pinta del color del mineral.
		Odds = { { Id = "Obsidiana", Weight = 70 }, { Id = "Cobre", Weight = 22 }, { Id = "Turquesa", Weight = 8 } },
		MineralWord = "Mineral", -- partes que se esconden al romperse
		RubbleWord = "Escombro", -- partes que se ven mientras vuelve
	},

	-- Puesto de minerales del mercado (Model con la etiqueta PuestoMinerales:
	-- Mostrador = [E], Letrero_Minerales = letrero, Vendedor = NPC).
	Shop = {
		Tag = "PuestoMinerales",
		PromptDistance = 12,
		MaxDistance = 18, -- para vender hay que estar junto al mostrador
		StartFraction = 0.1, -- abre con 10 % de existencias
		WarnFraction = 0.9, -- desde aquí el letrero avisa "Hay mucho..."
		ReputationEvery = 100, -- cada 100 minerales vendidos en el servidor: +1 Reputación
		Folder = "Minerales", -- ReplicatedStorage.Minerales: atributo por mineral = existencias
	},

	-- Barquero (pieza con la etiqueta MuelleBarquero y atributo Muelle =
	-- "Mercado" o "Cantera"; el barquero se para encima, mirando a su LookVector).
	-- v1: pantalla negra con "Viajando en canoa..." y apareces en el otro muelle.
	Barquero = {
		Tag = "MuelleBarquero",
		Price = 5, -- el cacao va al Emperador
		TravelSeconds = 6,
		BoardSeconds = 1.2, -- se sube a la canoa antes de la pantalla negra
		PromptDistance = 10,
		MaxDistance = 16,
		Docks = { "Mercado", "Cantera" },
	},

	-- Sonidos (cámbialos por los de la biblioteca de Roblox si quieres otros).
	Sounds = {
		Pick = "rbxasset://sounds/action_jump_land.mp3", -- golpe de pico
		PickSpeed = 1.7,
		Water = "rbxasset://sounds/impact_water.mp3", -- batea
		Break = "rbxasset://sounds/action_jump_land.mp3", -- se rompe la veta
		BreakSpeed = 0.8,
		Sparkle = "rbxasset://sounds/electronicpingshort.wav", -- ¡Brilla algo!
	},

	-- Piezas provisionales (hasta que se coloquen los modelos de Blender en
	-- Studio). Se ponen SOLO si en Workspace no hay nada con esa etiqueta, así
	-- que al colocar los modelos de verdad dejan de salir solas. La altura se
	-- busca con un rayo hacia el suelo. Coordenadas medidas en el terreno.
	Placeholders = {
		Enabled = true,
		-- Gran Cantera de Iztapalapa (Terrain construido 16-dic): piso en óvalo
		-- 520x420 a Y 52 centrado aquí; las vetas van en los bancos del sur y el
		-- este (radio 260 a 400; puntos exactos en /mnt/project-files/cantera/puntos_vetas.json).
		QuarryCenter = Vector3.new(2000, 0, 4220),
		QuarryRadius = 290,
		QuarryVetas = 12,
		-- Campamento de canteros (plataforma a Y 64): donde aparece /mina tp cantera.
		QuarryEntry = Vector3.new(1650, 0, 4120),
		-- Pozas del Arroyo del Oro, junto a la cantera (bajan hacia el lago).
		Pools = {
			Vector3.new(1440, 0, 3985),
			Vector3.new(1420, 0, 3968),
			Vector3.new(1400, 0, 3951),
			Vector3.new(1380, 0, 3934),
		},
		PoolSize = Vector3.new(14, 3, 10),
		-- Puesto de minerales: ala poniente de la plaza del mercado (x 705 a 753,
		-- la deja libre el plano B de los puestos de comida), mirando al oriente.
		Shop = Vector3.new(729, 0, 891),
		ShopFacing = Vector3.new(1, 0, 0),
		-- Muelle de la cantera (Plaza del Muelle, Y 52); el agua queda hacia -X.
		QuarryDock = Vector3.new(1352, 0, 3884),
		QuarryDockWater = Vector3.new(-1, 0, 0), -- hacia dónde está el agua
		-- Punto de referencia del mercado (comandos de prueba).
		MarketPoint = Vector3.new(822, 0, 996),
		-- Muelle del barquero en el embarcadero DEL MERCADO (Workspace.Model.Embarcadero:
		-- el muelle largo de la plaza, con 3 rampas en z 1247). Spot = donde se para
		-- el barquero (punta del muelle central, cubierta a Y 49.5); mira hacia la
		-- plaza (-Z). Arrival = donde bajan los pasajeros que llegan. La canoa de
		-- comercio espera en el agua justo al sur de la punta (Canoes.Ferry.Berths).
		MarketDock = {
			Spot = Vector3.new(840.3, 49.5, 1244),
			Facing = Vector3.new(0, 0, -1),
			Arrival = Vector3.new(840.3, 49.5, 1234),
		},
	},
}
