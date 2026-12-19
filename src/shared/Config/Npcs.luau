--!strict
-- NPC de ambiente que caminan por Tenochtitlan (NpcService + NpcController).
--
-- Cómo funciona:
--   * El servidor arma al arrancar una red de caminos con lo que ya hay en el mapa:
--     puertas de las casas (etiqueta HouseDoor), sembríos (etiqueta Sembrio),
--     el mercado, el recinto, los ídolos (etiqueta Idolo), el Granero y las
--     3 calzadas de abajo. Los tramos que no son rectos los calcula Roblox
--     (PathfindingService) una sola vez.
--   * Cada NPC es un "viaje": aparece (en una puerta, la orilla de la calzada o
--     lejos de los jugadores), camina, se detiene, y desaparece. El servidor solo
--     decide los viajes; cada celular o PC dibuja los que tiene cerca.
--   * Los NPC se atraviesan: no chocan con nadie.
--   * En Studio: /rutas dibuja la red y /npc imprime cuántos hay.

export type Curve = { { number } } -- { {hora, fracción}, ... } en orden, de 0 a 24

return {
	Enabled = true,

	-- Cuántos NPC hay a la vez en TODA la ciudad cuando está llena (de 7 a 18 h).
	-- No todos se dibujan: cada jugador ve solo los cercanos (Visible).
	Population = {
		-- Prueba 2 (13-dic): con 90 y 30 las chinampas y las calzadas se veían vacías.
		-- Cuántos hay en el servidor casi no cuesta; lo caro es cuántos se dibujan.
		Campesino = 160, -- chinampas: de su casa a sus sembríos
		Cargador = 80, -- calzadas, mercado y Granero, con cacaxtli
		Comerciante = 36, -- compradores del mercado
		Sacerdote = 16, -- recinto: entre templos e ídolos
		Guardia = 12, -- recinto (sale con los Guerreros Águila)
	},

	-- Un tipo con interruptor (Config.Features) no sale mientras esté apagado.
	Feature = {
		Guardia = "EagleWarriors",
	},

	-- Qué fracción de la población hay según la hora (se interpola entre puntos).
	-- El reloj: de 5 a 22 h tarda 15 minutos y de 22 a 5 h tarda 5 (Config.Time).
	Density = {
		{ 0, 0.1 },
		{ 5, 0.1 },
		{ 7, 1 },
		{ 18, 1 },
		{ 22, 0.35 },
		{ 24, 0.1 },
	} :: Curve,
	-- Curvas propias por tipo (si no, Density). Los sacerdotes velan de noche.
	DensityByType = {
		Sacerdote = { { 0, 0.5 }, { 5, 0.5 }, { 7, 1 }, { 22, 0.6 }, { 24, 0.5 } } :: Curve,
		Guardia = { { 0, 0.6 }, { 24, 0.6 } } :: Curve,
	},

	-- Compradores del mercado: fracción de Comerciante que en realidad son
	-- campesinos con su canasta.
	ShopperPeasantShare = 0.3,
	-- Viajeros de las calzadas: fracción de Cargador que son campesinos o
	-- comerciantes (sin cacaxtli).
	TravelerShare = 0.35,

	-- Economía de los NPC (Max, 16-dic): los compradores del mercado van a los
	-- mostradores de verdad y compran o venden (MarketNpcService). Los precios
	-- NO cambian (fijos por inflación, decisión de Max): solo se mueven las
	-- existencias, con topes que protegen a los jugadores.
	Economy = {
		Enabled = true,
		ShopShare = 0.85, -- de las paradas de un comprador, fracción que va a un mostrador
		-- Los NPC nunca dejan una existencia por debajo de Floor ni la llenan
		-- arriba de Ceiling (fracciones del tope): siempre queda para los
		-- jugadores y siempre hay espacio para que vendan.
		Floor = 0.08, -- menor que lo que tienen al abrir (10-15 %), si no nunca compran
		Ceiling = 0.35,
		-- A qué mostrador prefieren ir (peso). Los puestos de comida sin dueño
		-- ni platillos pesan InactiveFood veces menos.
		Weights = { Comida = 3, Granero = 2, Pescaderia = 2, Minerales = 1.5, Joyeria = 1, Corral = 1.5, Herramientas = 1, Herbolaria = 1, Codices = 1 },
		InactiveFood = 0.25,
		-- Puestos de comida de jugadores: la ciudad paga como hoy, pero con tope
		-- de frecuencia por puesto y menos cuantos más jugadores hay.
		FoodCooldown = 20, -- segundos entre dos ventas a NPC en el mismo puesto
		FoodChanceFew = 0.9, -- con 1 jugador
		FoodChanceMany = 0.25, -- con FewPlayers o más (Config.Agriculture.Stalls.Npc)
		-- Cuánto se llevan por visita (min, max).
		Take = { Granero = { 1, 3 }, Pescaderia = { 1, 3 }, Minerales = { 1, 2 }, Joyeria = { 1, 1 }, Corral = { 1, 2 }, Herbolaria = { 1, 2 }, Codices = { 1, 1 } },
		-- Cargadores: probabilidad de que su descarga sea de verdad, y cuánto dejan.
		DeliverChance = 0.5,
		Deliver = { Granero = { 1, 1 }, Pescaderia = { 2, 5 } }, -- costales / pescados
		-- Dónde se paran los clientes frente a cada mostrador.
		SpotsPerStall = 2,
		SpotRadii = { 4.5, 6.5, 9, 12, 15, 18 },
		SpotMinApart = 4,
		LinkStuds = 60, -- cada punto se une con los 2 puntos del mercado más cercanos
	},

	-- Velocidad al caminar (studs por segundo; un jugador corre a 16).
	Speed = {
		Default = { 6, 7.5 },
		Cargador = { 5, 6 }, -- van cargados
		Sacerdote = { 4.5, 5.5 },
	},

	-- Cuánto se detienen (segundos, de min a max).
	Stops = {
		Work = { 15, 35 }, -- campesino en un sembrío
		Shop = { 5, 16 }, -- comprador en un puesto
		Unload = { 12, 25 }, -- cargador en el Granero o el mercado
		Pray = { 12, 30 }, -- sacerdote frente a un ídolo
		Look = { 4, 10 }, -- parada corta en el recinto
		Guard = { 20, 45 }, -- guardia de pie
	},

	-- Cuántas paradas tiene cada viaje (min, max).
	Visits = {
		Campesino = { 2, 4 },
		Comerciante = { 3, 6 },
		Sacerdote = { 2, 4 },
		Guardia = { 2, 3 },
	},

	-- Aparecer y desaparecer: se prefiere hacerlo a esta distancia de todos los
	-- jugadores; en puertas y orillas de calzada se vale cerca (con desvanecido).
	HiddenDistance = 150,
	FadeSeconds = 0.8,
	-- Al abrir el servidor los viajes ya van a medias para que la ciudad no
	-- empiece vacía.
	SpawnPerSecond = 6,
	MaxPerHouse = 2, -- campesinos a la vez en la misma casa

	-- Lo que dibuja cada jugador.
	Visible = {
		Radius = 260, -- studs desde la cámara
		-- Medido 13-dic en la laptop de Max: 35 dibujados bajaban de 33 a 27 FPS.
		MaxPhone = 10, -- celulares y tabletas
		MaxDesktop = 20, -- PC y consola
		ChooseEvery = 0.4, -- segundos entre cada repaso de quién se ve
		AnimateRadius = 90, -- más lejos se mueven pero sin animar las piernas
	},

	-- Animaciones de Roblox (R15) que todos pueden usar.
	Animations = {
		Walk = "rbxassetid://507777826",
		Idle = "rbxassetid://507766666",
		WalkSpeedForAnimation = 13, -- a esta velocidad la animación de caminar va a 1x
	},

	-- Moldes vestidos que se copian en el cliente (por tipo; distinta ropa cada uno).
	Molds = {
		Campesino = 8,
		Cargador = 4,
		Comerciante = 6,
		Sacerdote = 4,
		Guardia = 4,
	},

	-- Red de caminos ---------------------------------------------------------------
	Network = {
		-- Zonas que se buscan en Workspace por nombre (el primer Model con ese nombre).
		Zones = {
			Mercado = "Mercado",
			Recinto = "Coatepantli",
		},
		MarketPoints = 28, -- puntos para pasear en el mercado
		RecintoPoints = 40, -- puntos para pasear en el recinto
		SampleStep = 10, -- rejilla para buscar el piso de una zona (studs)
		PlotsPerHouse = 6, -- sembríos por casa que usan los NPC
		PlotsPerCommunal = 6,
		PeasantFieldPlots = 12, -- chinampa de los campesinos (Workspace.Campesinos)
		Neighbors = 3, -- con cuántos vecinos se une cada punto
		MaxLinkStuds = 180, -- vecinos más lejos que esto no se unen
		EntryLinks = 2, -- cada entrada de calzada se une con 2 puntos de la isla
		StraightMaxStuds = 70, -- tramo recto si no hay nada en medio (si no, Pathfinding)
		SampleStuds = 8, -- cada cuánto se mide la altura del piso en un tramo recto
		MaxStepStuds = 2.6, -- escalón máximo en un tramo recto
		PathfindingPause = 0.05, -- segundos entre cálculos para no trabar el servidor
		Agent = { AgentRadius = 2, AgentHeight = 5.5, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 8 },
		WaterLevel = 48, -- un tramo que baja de aquí cruza agua: no sirve
		-- Manual: piezas con la etiqueta "NpcPunto" y atributo Zona ("Mercado" o
		-- "Recinto") se agregan a la red. Sirven para corregir en Studio.
		PointTag = "NpcPunto",
		-- Calzadas (medidas del generador de terreno, tools/terrain): centro de
		-- 84 studs de ancho. From = tierra firme, To = orilla de la isla.
		Causeways = {
			{ Name = "Norte", From = Vector3.new(1218, 0, -4150), To = Vector3.new(1218, 0, -200) },
			{ Name = "Poniente", From = Vector3.new(-3120, 0, 560), To = Vector3.new(470, 0, 560) },
			{ Name = "Sur", From = Vector3.new(1218, 0, 3860), To = Vector3.new(1218, 0, 1335) },
		},
		-- Isla de la ciudad (del generador de terreno): los puntos del mercado y
		-- del recinto nunca salen de aquí.
		Island = { Min = Vector3.new(462, 0, -210), Max = Vector3.new(2002, 0, 1344) },
		CausewayLane = { 6, 16 }, -- studs a la derecha del centro (ida y vuelta no chocan)
		CausewayBlend = 40, -- al llegar a la isla se juntan al centro en estos studs
	},
}
