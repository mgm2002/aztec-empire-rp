--!strict
-- Clima del Valle de México (pedido de Max, 2026-12-08).
--
-- Clima variable (Max, 2026-12-12: "Tenochtitlan era un lugar con un clima
-- impredecible y continuo"): en un día normal el clima no se elige una sola
-- vez, sino que cambia cada 1.5 a 4 horas del juego. Cada cambio sale al azar
-- según el clima de ese momento (Variable.Next): de despejado a medio nublado,
-- de nublado a llovizna, de lluvia a tormenta... Cada día tiene además su
-- humedad (unos días son más secos que otros) y por la tarde llueve más.
--   * Si los dioses están enojados (GodsJoy < OmenBelow): muchas veces llega
--     un castigo (sequía, inundación, terremoto o eclipse).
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
	Amount: number?, -- cuánto de partículas y sonido (1 = todo; llovizna 0.35)
}

local C = Color3.fromRGB

return {
	-- Por debajo de esta Felicidad de los Dioses llegan los castigos.
	OmenBelow = 35,
	OmenChance = 0.6, -- probabilidad de castigo en un día con dioses enojados

	-- Pesos de los castigos (más peso = más seguido).
	Omens = { Sequia = 3, Inundacion = 2, Terremoto = 2, Eclipse = 1 } :: { [string]: number },

	-- Clima variable de los días normales (horas del juego).
	Variable = {
		Hours = { 1.5, 4 } :: { number }, -- cuánto dura cada tramo
		ShortHours = { 0.75, 1.5 } :: { number }, -- tramos de clima fuerte (Short)
		Short = { Tormenta = true, Granizo = true, Tolvanera = true, Nieve = true } :: { [string]: boolean },
		Wetness = { 0.4, 1.4 }, -- humedad del día: multiplica los pesos de Wet
		Wet = { Llovizna = true, Lluvia = true, Tormenta = true, Granizo = true } :: { [string]: boolean },
		Afternoon = { 11, 18, 1.6 }, -- de 11:00 a 18:00 la lluvia pesa x1.6
		-- Climas que solo salen entre esas horas del reloj.
		OnlyBetween = { Neblina = { 3, 10 }, Tolvanera = { 11, 18 }, Nieve = { 5, 12 } } :: { [string]: { number } },
		-- Siguiente clima: pesos según el clima actual. Simulado en 20 000 días:
		-- despejado 26 %, medio nublado 28 %, nublado 22 %, llovizna 13 %,
		-- lluvia 9 %; unos 6-7 cambios al día, llueve en ~46 % de los días,
		-- tormenta ~1 cada 11 días, granizo, neblina y tolvanera aún más raros.
		Next = {
			Despejado = { Despejado = 4, MedioNublado = 3.5, Nublado = 0.8, Neblina = 1.5, Tolvanera = 0.25 },
			MedioNublado = { Despejado = 4, MedioNublado = 1.5, Nublado = 3, Llovizna = 0.8 },
			Nublado = {
				MedioNublado = 3.5,
				Nublado = 1,
				Llovizna = 2,
				Lluvia = 1.5,
				Despejado = 0.6,
				Granizo = 0.12,
				Nieve = 0.03,
			},
			Llovizna = { Nublado = 2.5, Llovizna = 0.8, Lluvia = 1.3, MedioNublado = 2 },
			Lluvia = { Llovizna = 3, Nublado = 2.5, Lluvia = 1, Tormenta = 0.8 },
			Tormenta = { Lluvia = 4, Nublado = 1 },
			Granizo = { Lluvia = 3, Nublado = 1 },
			Nieve = { Nublado = 3 },
			Neblina = { MedioNublado = 3, Despejado = 2, Nublado = 1 },
			Tolvanera = { Despejado = 3, MedioNublado = 1 },
		} :: { [string]: { [string]: number } },
	},

	-- Terremoto: cuántas sacudidas al día y cuánto dura cada una.
	Quake = { Count = { 2, 3 }, Seconds = 8 },

	-- Segundos que tarda en cambiar de un clima a otro en pantalla (lento,
	-- para que las nubes entren y se vayan poco a poco).
	BlendSeconds = 40,

	-- Cómo se ve cada clima. Lo que no aparece se queda como lo pone la hora.
	Looks = {
		Despejado = { Clouds = { Cover = 0.25, Density = 0.3 } },
		MedioNublado = {
			Clouds = { Cover = 0.5, Density = 0.45 },
			AtmosphereDensity = 0.02,
			Brightness = 0.9,
			Saturation = -0.03,
		},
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
		Llovizna = {
			Clouds = { Cover = 0.82, Density = 0.7 },
			AtmosphereDensity = 0.07,
			AtmosphereHaze = 0.6,
			AtmosphereTint = C(165, 172, 176),
			Brightness = 0.65,
			Saturation = -0.1,
			Particles = "Rain",
			Amount = 0.35,
			Wind = 3,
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
