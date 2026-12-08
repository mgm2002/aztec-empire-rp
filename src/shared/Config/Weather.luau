--!strict
-- Clima del Valle de México (pedido de Max, 2026-12-08).
--
-- Cada amanecer (6:00) el servidor elige el clima del día:
--   * Si los dioses están contentos (GodsJoy >= OmenBelow): un día llueve
--     y otro no, y de muy vez en cuando sale un clima raro.
--   * Si están enojados: muchas veces llega un castigo (sequía,
--     inundación, terremoto o eclipse).
-- El estado actual queda en GameState.Weather y cada cliente lo dibuja.

export type Look = {
	Clouds: { Cover: number, Density: number }?, -- nubes de Roblox (0 a 1)
	AtmosphereDensity: number?, -- se suma a la densidad de la hora
	AtmosphereHaze: number?, -- se suma al haze de la hora
	AtmosphereTint: Color3?, -- color hacia el que se tiñe la bruma
	Brightness: number?, -- multiplica el brillo del sol
	Saturation: number?, -- se suma a la saturación
	Particles: string?, -- "Rain", "Heavy", "Snow", "Hail" o "Dust"
	Wind: number?, -- fuerza del viento (studs/s)
	Lightning: boolean?, -- relámpagos y truenos
	Sound: string?, -- clave de Sounds
}

local C = Color3.fromRGB

return {
	-- Por debajo de esta Felicidad de los Dioses llegan los castigos.
	OmenBelow = 35,
	OmenChance = 0.6, -- probabilidad de castigo en un día con dioses enojados
	RainDayChance = 0.45, -- con dioses contentos
	RareChance = 0.08, -- clima raro, con dioses contentos o no

	-- Pesos de los climas raros y de los castigos (más peso = más seguido).
	Rare = { Tormenta = 3, Neblina = 3, Tolvanera = 2, Granizo = 1.5, Nieve = 0.5 },
	Omens = { Sequia = 3, Inundacion = 2, Terremoto = 2, Eclipse = 1 },

	-- Terremoto: cuántas sacudidas al día y cuánto dura cada una.
	Quake = { Count = { 2, 3 }, Seconds = 8 },

	-- Segundos que tarda en cambiar de un clima a otro en pantalla.
	BlendSeconds = 15,

	-- Cómo se ve cada clima. Lo que no aparece se queda como lo pone la hora.
	Looks = {
		Despejado = { Clouds = { Cover = 0.25, Density = 0.3 } },
		Nublado = {
			Clouds = { Cover = 0.75, Density = 0.6 },
			AtmosphereDensity = 0.05,
			Brightness = 0.75,
			Saturation = -0.08,
		},
		Lluvia = {
			Clouds = { Cover = 0.9, Density = 0.85 },
			AtmosphereDensity = 0.12,
			AtmosphereHaze = 1,
			AtmosphereTint = C(150, 158, 165),
			Brightness = 0.5,
			Saturation = -0.15,
			Particles = "Rain",
			Wind = 6,
			Sound = "Rain",
		},
		Tormenta = {
			Clouds = { Cover = 0.97, Density = 1 },
			AtmosphereDensity = 0.18,
			AtmosphereHaze = 1.5,
			AtmosphereTint = C(110, 118, 128),
			Brightness = 0.3,
			Saturation = -0.25,
			Particles = "Heavy",
			Wind = 18,
			Lightning = true,
			Sound = "Storm",
		},
		Neblina = {
			Clouds = { Cover = 0.6, Density = 0.4 },
			AtmosphereDensity = 0.35,
			AtmosphereHaze = 3,
			AtmosphereTint = C(205, 210, 212),
			Brightness = 0.7,
			Saturation = -0.1,
		},
		Granizo = {
			Clouds = { Cover = 0.95, Density = 0.95 },
			AtmosphereDensity = 0.12,
			AtmosphereTint = C(170, 178, 186),
			Brightness = 0.45,
			Saturation = -0.2,
			Particles = "Hail",
			Wind = 8,
			Sound = "Hail",
		},
		Nieve = {
			Clouds = { Cover = 0.9, Density = 0.7 },
			AtmosphereDensity = 0.2,
			AtmosphereHaze = 1.5,
			AtmosphereTint = C(225, 230, 238),
			Brightness = 0.8,
			Saturation = -0.3,
			Particles = "Snow",
			Wind = 3,
			Sound = "Wind",
		},
		Tolvanera = {
			Clouds = { Cover = 0.3, Density = 0.3 },
			AtmosphereDensity = 0.3,
			AtmosphereHaze = 2.5,
			AtmosphereTint = C(196, 160, 112),
			Brightness = 0.7,
			Saturation = -0.05,
			Particles = "Dust",
			Wind = 30,
			Sound = "Wind",
		},
		-- Castigos de los dioses
		Sequia = {
			Clouds = { Cover = 0, Density = 0 },
			AtmosphereDensity = 0.08,
			AtmosphereHaze = 2,
			AtmosphereTint = C(230, 196, 140),
			Brightness = 1.2,
			Saturation = -0.12,
		},
		Inundacion = {
			Clouds = { Cover = 1, Density = 1 },
			AtmosphereDensity = 0.2,
			AtmosphereHaze = 1.5,
			AtmosphereTint = C(110, 120, 126),
			Brightness = 0.35,
			Saturation = -0.25,
			Particles = "Heavy",
			Wind = 12,
			Lightning = true,
			Sound = "Storm",
		},
		Eclipse = {
			Clouds = { Cover = 0.1, Density = 0.2 },
			AtmosphereTint = C(60, 50, 70),
			Brightness = 0.08,
			Saturation = -0.4,
		},
	} :: { [string]: Look },

	-- Necesidades: cuánto más rápido bajan con cada clima (1 = normal).
	NeedRates = {
		Sequia = { Thirst = 1.6 },
		Tolvanera = { Cleanliness = 1.5, Thirst = 1.2 },
		Inundacion = { Cleanliness = 1.3, Energy = 1.2 },
		Nieve = { Energy = 1.3, Hunger = 1.2 },
		Granizo = { Energy = 1.2 },
		Tormenta = { Energy = 1.1 },
	} :: { [string]: { [string]: number } },

	-- Sonidos (pon el ID de un audio de la Creator Store; vacío = sin sonido).
	Sounds = {
		Rain = "",
		Storm = "",
		Hail = "",
		Wind = "",
		Thunder = "",
	} :: { [string]: string },

	-- Texturas de las partículas (vacío = textura incluida en Roblox).
	Textures = {
		Rain = "",
		Snow = "",
		Hail = "",
		Dust = "",
	} :: { [string]: string },
}
