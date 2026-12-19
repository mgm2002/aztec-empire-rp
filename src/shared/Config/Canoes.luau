--!strict
-- Canoas que flotan y se manejan en el agua (Maxi, 15-dic).
--
--   * Canoa personal: se compra en cualquier embarcadero por 50 cacao (una
--     sola vez en el servidor; si te alejas o mueres, la traes gratis a otro
--     embarcadero). Cabe el remero y 1 pasajero. Se maneja con W/S y A/D (o el
--     joystick); saltar para bajar.
--   * Canoa de comercio: la usa el barquero (BarqueroService). Lleva hasta 6
--     pasajeros con el barquero a bordo y navega de verdad entre el muelle del
--     mercado y el de la cantera; si no hay ruta por el agua, el barquero usa
--     la pantalla negra de la v1.
--
-- Se lee con require(Shared.Config.Canoes) (no está en Config/init para no
-- chocar con otros sistemas). Precios a índice 1: se multiplican por la
-- inflación (EconomyService.Price).
--
-- Los modelos (glb de Blender) van en ServerStorage.Canoas como Model:
-- "Canoa_Personal" y "Canoa_Comercio", con las mallas Casco y Origen (el
-- origen está en la línea de flotación; la proa mira a -Z). Si no están, el
-- servicio arma canoas provisionales con partes.

export type Spec = {
	MaxSpeed: number, -- studs/s hacia adelante
	ReverseSpeed: number,
	Accel: number, -- studs/s²
	Brake: number, -- al soltar o frenar
	TurnRate: number, -- rad/s con el timón a tope y a velocidad
	SlipDrag: number, -- qué tan rápido se quita el deslizamiento de lado
	LeanDegrees: number, -- inclinación al girar (solo se ve)
	Length: number, -- para las sondas de la orilla
	Width: number,
	ForcePerMass: number, -- fuerza máxima de los motores por unidad de masa
	WaterY: number, -- por si no se encuentra el agua bajo la canoa
}

export type Seat = { Role: string, Pos: Vector3 }

local Canoes = {
	DockTag = "Embarcadero", -- el servidor se la pone a los Model "Embarcadero" del terreno
	DockFolder = "TenochtitlanDetalles", -- dónde los busca en Workspace
	DockName = "Embarcadero",
	TemplateFolder = "Canoas", -- ServerStorage.Canoas.Canoa_Personal / Canoa_Comercio
	WaterY = 48, -- agua plana del terreno (Config del terreno: 48 studs)

	Personal = {
		Template = "Canoa_Personal",
		Price = 50, -- cacao, una sola vez por servidor
		PayToEmperor = true, -- como el barquero: el cacao va al Emperador
		ForbiddenRoles = { Criminal = true } :: { [string]: boolean },
		PromptDistance = 10,
		MaxDistance = 20, -- para comprar o traer la canoa hay que estar en el embarcadero
		SeatDistance = 9,
		IdleSeconds = 300, -- sin nadie a bordo se guarda sola (se trae gratis otra vez)
		LoseOnDeath = false, -- al morir se guarda la canoa, pero sigue siendo tuya
		Spec = {
			MaxSpeed = 26,
			ReverseSpeed = 8,
			Accel = 11,
			Brake = 16,
			TurnRate = 1.7,
			SlipDrag = 2.2,
			LeanDegrees = 4,
			Length = 13.6,
			Width = 2.9,
			ForcePerMass = 260,
			WaterY = 48,
		} :: Spec,
		Seats = {
			{ Role = "Remero", Pos = Vector3.new(0, 0.33, 3.4) },
			{ Role = "Pasajero", Pos = Vector3.new(0, 0.33, -2.6) },
		} :: { Seat },
		-- Provisional (sin glb): casco y remo
		Hull = Vector3.new(2.9, 0.9, 13.6),
	},

	Ferry = {
		Enabled = true,
		Template = "Canoa_Comercio",
		BerthTag = "CanoaComercio", -- Part invisible opcional (atributo Muelle): dónde espera la canoa
		BoardWait = 10, -- segundos que espera pasajeros después del primero
		MinSeconds = 18, -- el viaje no dura menos que esto
		UnloadSeconds = 2,
		Spec = {
			MaxSpeed = 40,
			ReverseSpeed = 6,
			Accel = 9,
			Brake = 14,
			TurnRate = 0.9,
			SlipDrag = 3,
			LeanDegrees = 1.5,
			Length = 26.6,
			Width = 6.2,
			ForcePerMass = 260,
			WaterY = 48,
		} :: Spec,
		Seats = {
			{ Role = "Pasajero", Pos = Vector3.new(1.2, 0.64, -1.0) },
			{ Role = "Pasajero", Pos = Vector3.new(-1.2, 0.64, -1.0) },
			{ Role = "Pasajero", Pos = Vector3.new(1.2, 0.65, 2.2) },
			{ Role = "Pasajero", Pos = Vector3.new(-1.2, 0.65, 2.2) },
			{ Role = "Pasajero", Pos = Vector3.new(1.2, 0.72, 5.4) },
			{ Role = "Pasajero", Pos = Vector3.new(-1.2, 0.72, 5.4) },
		} :: { Seat },
		PilotPos = Vector3.new(0, 0.05, 10.2), -- dónde para el barquero (pies)
		-- Dónde espera la canoa en cada muelle (si se pone; si no, busca agua libre
		-- junto al muelle). Mercado: agua libre al sur de la punta del muelle central
		-- del mercado (z > 1253), de lado al muelle. Medido en el terreno de MALLAS.
		Berths = {
			Mercado = { Position = Vector3.new(845.6, 48, 1263), Look = Vector3.new(1, 0, 0) },
		} :: { [string]: { Position: Vector3, Look: Vector3 } },
		Hull = Vector3.new(6.2, 0.9, 26.6),
		-- Ruta por el agua (se calcula una vez con el agua del terreno).
		Route = {
			Margin = 500, -- studs de agua que se leen alrededor de los dos muelles
			Clearances = { 5, 4, 3, 2, 1 }, -- celdas (4 studs) libres a cada lado: primero lo más ancho (con 5 = 20 studs la canoa larga no roza las orillas al girar)
			WaypointEvery = 18,
			Reach = 14, -- a cuántos studs de un punto se pasa al siguiente
		},
	},

	-- Rutas de la orilla: sondas que miran el agua por delante.
	Probe = {
		Rise = 6, -- el rayo sale de aquí arriba de la canoa
		Drop = 40,
		LookAhead = 0.2, -- segundos de velocidad que se miran por delante
	},

	Sounds = {
		Row = "rbxasset://sounds/impact_water.mp3",
	},
}

return Canoes
