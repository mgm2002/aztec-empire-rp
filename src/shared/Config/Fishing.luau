--!strict
-- Pesca (Maxi 15-dic, mecánica v3 aprobada: /pesca-mineria/MECANICA.md).
--
--   * Red en la mano: clic o toque en el agua del lago o de los canales, a
--     CastRange studs como máximo. No se puede nadando. En las aguas del
--     Emperador (Canal Imperial y su jardín) solo pesca el Emperador.
--   * Espera de WaitSeconds; al amanecer y al atardecer pican más rápido y con
--     lluvia también. "¡Jala!": hay BiteWindow segundos para dar clic, E o
--     tocar la pantalla; si no, el pez se escapa. El servidor lleva el tiempo.
--   * Lo que sale depende de lo hondo del agua donde cayó la red: canal
--     (menos de DeepFrom studs) o lago hondo.
--   * Ajolote: se regresa al agua y sube la Alegría de los Dioses.
--   * Pueden todos menos los Criminales. Al morir se pierde lo que traes.
--   * Ley "La pesca es libre" (FreeFishing): apagada, hace falta un permiso
--     de pesca que se compra en la Pescadería (dura la vida; el cacao va al
--     Emperador).
--
-- Los objetos (red, batea, pico, pescados y acociles asados) están en
-- Config.Agriculture.Items; las recetas del caldo, en Config.Agriculture.Recipes.
-- Precios en cacao a índice 1 (EconomyService.Price les suma la inflación).

export type Catch = { Id: string, Chance: number }
export type MarketFish = {
	Id: string, -- objeto de Config.Agriculture.Items
	Pays: number, -- lo que paga la Pescadería por 1 (antes del tributo)
	Sells: number, -- lo que cuesta comprarle 1 para cocinar
	Cap: number, -- tope de existencias
	Much: string, -- clave de Strings: "muchos charales"
}
export type Box = { Name: string, Min: Vector3, Max: Vector3 }

local Fishing = {
	Tool = "Red_Pesca", -- Id del objeto que hay que traer en la mano
	ForbiddenRoles = { Criminal = true } :: { [string]: boolean },

	CastRange = 35, -- studs desde el personaje hasta donde cae la red
	CastSeconds = 0.9, -- lanzar la red (la red vuela y cae)
	WaitSeconds = { 4, 12 } :: { number }, -- espera hasta que pican
	BiteWindow = 1.5, -- segundos para jalar
	Latency = 0.35, -- el servidor da este tiempo extra por la conexión
	PullSeconds = 0.6, -- jalar la red
	ShowSeconds = 1.0, -- levantar el pez para que se vea
	ReleaseSeconds = 1.8, -- agacharse y soltar el ajolote
	MoveCancel = 8, -- si te alejas más de esto de donde lanzaste, recoges la red

	-- Profundidad: canal si el agua mide menos que esto; lago hondo desde aquí.
	DeepFrom = 14,
	MaxDepthProbe = 80, -- hasta dónde se busca el fondo

	-- Pican más rápido: al amanecer y al atardecer (hora del reloj) y con lluvia
	-- (los climas mojados de Config.Weather.Variable.Wet).
	FastHours = { { 5, 7.5 }, { 17, 19.5 } } :: { { number } },
	FastMultiplier = 1.3,
	RainMultiplier = 1.15,

	-- Lo que sale (porcentajes; suman 100).
	Catches = {
		Canal = {
			{ Id = "Charales", Chance = 59 },
			{ Id = "Acocil", Chance = 30 },
			{ Id = "Pescado_Blanco", Chance = 10 },
			{ Id = "Ajolote", Chance = 1 },
		} :: { Catch },
		Lake = {
			{ Id = "Charales", Chance = 35 },
			{ Id = "Acocil", Chance = 15 },
			{ Id = "Pescado_Blanco", Chance = 50 },
		} :: { Catch },
	},

	-- Ajolote: no entra a la barra; se regresa al agua (v1). Pescarlo será
	-- ilegal con la ley "Proteger al ajolote" de la actualización de crimen.
	Axolotl = { Id = "Ajolote", Model = "Pez_Ajolote", GodsJoy = 1 },

	-- Aguas del Emperador (medidas en MALLAS del 9 al 14-dic): solo él pesca.
	ImperialWaters = {
		{ Name = "Canal Imperial y su embarcadero", Min = Vector3.new(1758, 20, -8), Max = Vector3.new(2018, 80, 106) },
		{ Name = "Jardín del Emperador", Min = Vector3.new(1783, 20, 102), Max = Vector3.new(1862, 80, 327) },
	} :: { Box },

	-- Pescadería (puesto grande como los de comida, con su comedor, en la plaza
	-- del mercado junto al de Caldo). Modelo con la etiqueta Pescaderia; adentro
	-- "Mostrador" (el [E]), "Letrero_Pescaderia" (existencias, cara Front) y
	-- "Vendedor" (pies del NPC). Lo coloca tools/pesca/PescaStudio.luau.
	Market = {
		Tag = "Pescaderia",
		PromptDistance = 10,
		MaxDistance = 20, -- para comprar y vender hay que estar junto al mostrador
		Fish = {
			{ Id = "Charales", Pays = 2, Sells = 3, Cap = 80, Much = "FISH_MUCH_CHARALES" },
			{ Id = "Acocil", Pays = 3, Sells = 4, Cap = 40, Much = "FISH_MUCH_ACOCIL" },
			{ Id = "Pescado_Blanco", Pays = 6, Sells = 8, Cap = 40, Much = "FISH_MUCH_BLANCO" },
		} :: { MarketFish },
		StartFraction = 0.15, -- existencias al abrir el servidor (parte del tope)
		WarnFraction = 0.8, -- desde aquí avisa "hay muchos charales"
		CityEatsPerMinute = 2, -- de cada pescado
		BuyAmounts = { 1, 5 } :: { number },
		PermitPrice = 15, -- permiso de pesca cuando la ley FreeFishing está apagada
		-- Los campesinos le venden su pescado al Capataz (la mitad), no aquí.
		SellForbiddenRoles = { Criminal = true, Peasant = true } :: { [string]: boolean },
		-- Lugar de la Pescadería: el ala oriente de la plaza del mercado (plano B
		-- de los puestos, Maxi 15-dic: x 938 a 987), mirando al poniente, hacia
		-- los puestos de comida. Mientras no se coloque la de verdad, ahí se pone
		-- un mostrador provisional para poder probar en Play.
		Place = { X = 962, Z = 891, Giro = 90 }, -- giro 0 = el frente mira a -Z (como los puestos)
	},

	-- Mostrador del local de Herramientas (nave sur del mercado). El taller
	-- sigue con "Próximamente" (Config.Features.Talleres); el mostrador abre en
	-- la v1. El [E] va enfrente del vendedor del local (pieza VendedorLocal
	-- dentro del modelo Local_Herramientas); si no está, en FallbackCounter.
	ToolShop = {
		LocalName = "Local_Herramientas",
		PromptDistance = 10,
		MaxDistance = 18,
		FallbackCounter = Vector3.new(782.77, 65.4, 978),
		Sells = {
			{ Id = "Red_Pesca", Price = 10, Use = "TOOLS_USE_RED" },
			{ Id = "Batea", Price = 10, Use = "TOOLS_USE_BATEA" },
			{ Id = "Pico", Price = 10, Use = "TOOLS_USE_PICO" },
		} :: { { Id: string, Price: number, Use: string } },
	},

	-- Piezas provisionales mientras llegan los modelos de Blender (se crean en
	-- ServerStorage.Agricultura.Objetos solo si no existen).
	Placeholders = {
		Herramienta_Red = {
			Size = Vector3.new(0.3, 4.6, 0.3),
			Color = Color3.fromRGB(120, 86, 52),
			Material = Enum.Material.Wood,
		},
		Herramienta_Batea = {
			Size = Vector3.new(2.4, 0.4, 2.4),
			Color = Color3.fromRGB(136, 96, 58),
			Material = Enum.Material.Wood,
		},
		Herramienta_Pico = {
			Size = Vector3.new(0.3, 3.6, 0.3),
			Color = Color3.fromRGB(96, 70, 44),
			Material = Enum.Material.Wood,
		},
		Pez_Charales = {
			Size = Vector3.new(0.5, 0.3, 1.4),
			Color = Color3.fromRGB(196, 200, 196),
			Material = Enum.Material.SmoothPlastic,
		},
		Pez_Acocil = {
			Size = Vector3.new(0.4, 0.3, 0.9),
			Color = Color3.fromRGB(176, 82, 56),
			Material = Enum.Material.SmoothPlastic,
		},
		Pez_Blanco = {
			Size = Vector3.new(0.45, 0.6, 1.9),
			Color = Color3.fromRGB(222, 226, 222),
			Material = Enum.Material.SmoothPlastic,
		},
		Pez_Ajolote = {
			Size = Vector3.new(0.5, 0.35, 1.3),
			Color = Color3.fromRGB(236, 156, 170),
			Material = Enum.Material.SmoothPlastic,
		},
		Acociles_Asados = {
			Size = Vector3.new(1.4, 0.6, 1.4),
			Color = Color3.fromRGB(170, 84, 50),
			Material = Enum.Material.Slate,
		},
		Red_Lanzada = {
			Size = Vector3.new(6, 0.1, 6),
			Color = Color3.fromRGB(196, 170, 120),
			Material = Enum.Material.Fabric,
		},
	} :: { [string]: { Size: Vector3, Color: Color3, Material: Enum.Material } },
}

-- Busca un pescado de la Pescadería por su Id.
function Fishing.MarketFish(id: string): MarketFish?
	for _, fish in Fishing.Market.Fish do
		if fish.Id == id then
			return fish
		end
	end
	return nil
end

-- true si el punto está en aguas del Emperador.
function Fishing.IsImperial(point: Vector3): boolean
	for _, box in Fishing.ImperialWaters do
		local a, b = box.Min, box.Max
		if
			point.X >= a.X
			and point.X <= b.X
			and point.Y >= a.Y
			and point.Y <= b.Y
			and point.Z >= a.Z
			and point.Z <= b.Z
		then
			return true
		end
	end
	return false
end

return Fishing
